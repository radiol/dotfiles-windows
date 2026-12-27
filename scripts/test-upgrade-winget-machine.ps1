# dot_local/bin/upgrade-winget-machine.ps1 のテスト
#   pwsh -NoProfile -File scripts/test-upgrade-winget-machine.ps1
# 偽の winget と仮のレジストリキーを使い, 昇格だけを省いて実際に子プロセスを動かす
$ErrorActionPreference = "Stop"
$script = Join-Path (Split-Path $PSScriptRoot) "dot_local\bin\upgrade-winget-machine.ps1"
$failed = [Collections.Generic.List[string]]::new()
function Check($Name, [scriptblock]$Test) {
  try { $ok = & $Test } catch { $ok = $false; Write-Host $_ }
  if ($ok) { Write-Host "ok   $Name" } else { Write-Host "FAIL $Name"; $failed.Add($Name) }
}

$name = "test-upgrade-winget-machine-$([guid]::NewGuid().ToString('N'))"
$tmp = Join-Path $env:TEMP $name
$key = "HKCU:\Software\$name"
$oldPath = $env:Path
New-Item -ItemType Directory -Force $tmp | Out-Null
try {
  # 偽の winget: <ID>.new があれば更新あり. upgrade で消える (<ID>.fail があれば失敗して残る)
  # 本物と同じく, list は更新が無くても exit code 0 を返す
  @'
@echo off
echo %*>>"%~dp0log.txt"
if "%1"=="list" goto list
if exist "%~dp0%4.fail" exit /b 5
del "%~dp0%4.new"
exit /b 0
:list
if not exist "%~dp0%4.new" (
  echo No installed package found matching input criteria.
  exit /b 0
)
echo Name Id Version Available Source
echo ---------------------------------
echo App  %4 1.0 2.0 winget
exit /b 0
'@ | Set-Content -Encoding ascii (Join-Path $tmp "winget.cmd")
  $env:Path = "$tmp;$oldPath"

  New-Item $key | Out-Null
  foreach ($app in @("Test.A", "portable"), @("Test.B", "portable"), @("Test.Msi", "msi")) {
    New-Item "$key\$($app[0])" | Out-Null
    Set-ItemProperty "$key\$($app[0])" WinGetPackageIdentifier $app[0]
    Set-ItemProperty "$key\$($app[0])" WinGetInstallerType $app[1]
  }
  # winget 以外で入れたアプリ
  New-Item "$key\Other" | Out-Null
  Set-ItemProperty "$key\Other" DisplayName "Other"

  # UAC を出さないように Verb だけ外して, 渡された引数のまま起動する
  # 本体から呼ばれると $script: は本体のスコープになるので, 状態は hashtable で共有する
  $state = @{ Verbs = @(); DenyUac = $false }
  Set-Item function:Start-Process {
    param($FilePath, $Verb, [switch]$Wait, $ArgumentList)
    $state.Verbs += @($Verb)
    if ($state.DenyUac) { throw "canceled by the user" }
    Microsoft.PowerShell.Management\Start-Process $FilePath -ArgumentList $ArgumentList -Wait:$Wait -NoNewWindow
  }
  function Invoke-Upgrade([string[]]$New, [string[]]$Fail = @(), [switch]$DenyUac) {
    Get-ChildItem $tmp -Exclude winget.cmd | Remove-Item
    foreach ($id in $New) { New-Item (Join-Path $tmp "$id.new") | Out-Null }
    foreach ($id in $Fail) { New-Item (Join-Path $tmp "$id.fail") | Out-Null }
    $state.Verbs = @()
    $state.DenyUac = [bool]$DenyUac
    $script:warnings = @(& $script -UninstallKey $key 3>&1 | Where-Object { $_ -is [Management.Automation.WarningRecord] })
    $script:exit = $LASTEXITCODE
    $script:upgrades = @(Get-Content (Join-Path $tmp "log.txt") -ErrorAction SilentlyContinue | Where-Object { $_ -like "upgrade *" })
  }

  Invoke-Upgrade -New @("Test.Msi")
  Check "no UAC without portable updates" { $state.Verbs.Count -eq 0 -and $upgrades.Count -eq 0 -and $exit -eq 0 }

  Invoke-Upgrade -New @("Test.B")
  Check "upgrades only what has an update" { $upgrades.Count -eq 1 -and $upgrades[0] -like "upgrade -e --id Test.B --scope machine *" }

  Invoke-Upgrade -New @("Test.A", "Test.B")
  Check "one elevation for all packages" { $upgrades.Count -eq 2 -and $state.Verbs.Count -eq 1 -and $state.Verbs[0] -eq "RunAs" }
  Check "no warnings on success" { $warnings.Count -eq 0 -and $exit -eq 0 }

  # topgrade の pre_commands は失敗すると全体が止まるので, 失敗しても exit code は 0
  Invoke-Upgrade -New @("Test.A", "Test.B") -Fail @("Test.A")
  Check "warns about the failed package and continues" {
    $upgrades.Count -eq 2 -and $warnings.Count -eq 1 -and "$($warnings[0])" -like "*Test.A*" -and $exit -eq 0
  }

  Invoke-Upgrade -New @("Test.A") -DenyUac
  Check "denied UAC warns with exit code 0" { $state.Verbs.Count -eq 1 -and $upgrades.Count -eq 0 -and $warnings.Count -eq 1 -and $exit -eq 0 }
} finally {
  $env:Path = $oldPath
  Remove-Item -Recurse -Force $tmp, $key -ErrorAction SilentlyContinue
}

if ($failed.Count) { Write-Host "$($failed.Count) check(s) failed"; exit 1 }
exit 0
