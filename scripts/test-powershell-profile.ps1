# run_onchange_after_powershell-profile.ps1 のテスト
#   pwsh -NoProfile -File scripts/test-powershell-profile.ps1
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot
$failed = [Collections.Generic.List[string]]::new()
function Check($Name, [scriptblock]$Test) {
  try { $ok = & $Test } catch { $ok = $false; Write-Host $_ }
  if ($ok) { Write-Host "ok   $Name" } else { Write-Host "FAIL $Name"; $failed.Add($Name) }
}

$tmp = Join-Path $env:TEMP "test-powershell-profile-$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory -Force $tmp | Out-Null
try {
  # chezmoi と同じく Windows PowerShell 5.1 で動かす
  $stub = Join-Path $root "run_onchange_after_powershell-profile.ps1"
  function Invoke-Stub($Path) {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $stub -ProfilePath $Path | Out-Null
    $script:lastExit = $LASTEXITCODE
  }
  $line = '$p = Join-Path $HOME ".config\powershell\profile.ps1"; if (Test-Path $p) { . $p }'
  $exits = [Collections.Generic.List[int]]::new()

  # 存在しないフォルダにも作る
  $new = Join-Path $tmp "a\b\profile.ps1"
  Invoke-Stub $new
  $exits.Add($script:lastExit)
  Check "creates file" {
    (Test-Path $new) -and (@(Get-Content $new).Count -eq 1) -and ((Get-Content $new) -eq $line)
  }

  # 既存の内容は消さずに追記する
  $old = Join-Path $tmp "existing.ps1"
  [IO.File]::WriteAllText($old, "Set-Alias ll Get-ChildItem", [Text.UTF8Encoding]::new($false))
  Invoke-Stub $old
  $exits.Add($script:lastExit)
  Check "keeps existing content" {
    $lines = @(Get-Content $old)
    ($lines.Count -eq 2) -and ($lines[0] -eq "Set-Alias ll Get-ChildItem") -and ($lines[1] -eq $line)
  }

  # 2 回実行しても重複しない
  $twice = Join-Path $tmp "twice.ps1"
  Invoke-Stub $twice
  $exits.Add($script:lastExit)
  Invoke-Stub $twice
  $exits.Add($script:lastExit)
  Check "idempotent" {
    @(Get-Content $twice | Where-Object { $_ -eq $line }).Count -eq 1
  }

  Check "exit code" { $exits.Count -gt 0 -and @($exits | Where-Object { $_ -ne 0 }).Count -eq 0 }
} finally {
  Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}

if ($failed) { exit 1 }
