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

# dot_config/powershell/profile.ps1 のテスト
#   別の pwsh で読み込み, 確かめる式の結果を exit code で返す (0 なら成功)
$profileBody = Join-Path $root "dot_config\powershell\profile.ps1"
$pwshExe = (Get-Process -Id $PID).Path
function Test-Profile([string]$Assert, [string]$Setup = "") {
  $command = "$Setup; . '$profileBody'; if ($Assert) { exit 0 } else { exit 1 }"
  & $pwshExe -NoProfile -NonInteractive -Command $command | Out-Null
  $LASTEXITCODE -eq 0
}

# 出力がリダイレクトされているので, 対話用の設定は飛ばされる
Check "non-interactive" { Test-Profile '$Error.Count -eq 0' }

# ツールが 1 つも無くてもエラーを出さない
$minimalPath = "$env:SystemRoot\System32;$(Split-Path $pwshExe)"
Check "missing tools" { Test-Profile '$Error.Count -eq 0' "`$env:Path = '$minimalPath'" }

$fdCommand = "fd --hidden --follow --exclude .git --exclude node_modules"
$fzfAssert = "`$env:FZF_DEFAULT_OPTS.Contains('--layout=reverse') -and `$env:FZF_DEFAULT_OPTS.Contains(`"--prompt='$([char]0x223C) '`")"
if (Get-Command fd -ErrorAction SilentlyContinue) {
  $fzfAssert += " -and `$env:FZF_DEFAULT_COMMAND -eq '$fdCommand' -and `$env:FZF_ALT_C_COMMAND -eq '$fdCommand --type d'"
}
Check "env FZF" { Test-Profile $fzfAssert }

if (Get-Command zoxide -ErrorAction SilentlyContinue) {
  Check "cd is z" { Test-Profile '(Get-Alias cd).Definition -eq "z"' }
} else {
  Write-Host "skip cd is z (zoxide is not installed)"
}

if ($failed) { exit 1 }
