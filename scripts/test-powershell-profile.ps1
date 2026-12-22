# run_after_powershell-profile.ps1 のテスト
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
  $stub = Join-Path $root "run_after_powershell-profile.ps1"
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

# スクリプトの cd が zoxide の z に置き換わらない (z は別の場所に移動しうる)
Check "cd is Set-Location when non-interactive" { Test-Profile '(Get-Alias cd).Definition -eq "Set-Location"' }

# abbreviation: コマンドの位置の略語だけを展開する
$abbrCases = @(
  # 行, カーソル (-1 は行末), 展開後の行 ($null は展開しない)
  , @("gs", -1, "git status")
  , @("ls; gs", -1, "ls; git status")
  , @("ls | gs", -1, "ls | git status")
  , @("(gs", -1, "(git status")
  , @("gc", -1, "git commit -v")
  , @("echo gs", -1, $null)
  , @("`"gs", -1, $null)
  , @("gsx", -1, $null)
  , @("gstatus", 2, $null)
  , @("gs --short", 2, "git status --short")
)
foreach ($c in $abbrCases) {
  $lineText = $c[0].Replace("'", "''")
  $cursorValue = if ($c[1] -lt 0) { $c[0].Length } else { $c[1] }
  $assert = if ($null -eq $c[2]) {
    "`$null -eq (Get-AbbreviationExpansion '$lineText' $cursorValue)"
  } else {
    "(`$x = Get-AbbreviationExpansion '$lineText' $cursorValue) -and " +
    "('$lineText'.Remove(`$x.Start, `$x.Length).Insert(`$x.Start, `$x.Replacement) -eq '$($c[2].Replace("'", "''"))')"
  }
  Check "abbr [$($c[0])] at $cursorValue" { Test-Profile $assert }
}

# eza, bat, yazi は, 偽のコマンド (引数をそのまま表示する .cmd) を PATH の先頭に置いて確かめる
$fake = Join-Path $env:TEMP "test-powershell-profile-fake-$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory -Force $fake | Out-Null
try {
  foreach ($tool in "eza", "bat") {
    [IO.File]::WriteAllText((Join-Path $fake "$tool.cmd"), "@echo %*`r`n")
  }
  # cmd は = でも引数を区切るので, --cwd-file=<ファイル> の <ファイル> は %2 に入る
  [IO.File]::WriteAllText((Join-Path $fake "yazi.cmd"), "@echo %SystemRoot%> `"%~2`"`r`n")
  $withFake = "`$env:Path = '$fake;' + `$env:Path"
  $withoutTools = "`$env:Path = '$minimalPath'"

  Check "eza defines ll" {
    Test-Profile '@("la", "ll", "lt", "llt" | Where-Object { (Get-Command $_ -ErrorAction Ignore).CommandType -eq "Function" }).Count -eq 4' $withFake
  }
  Check "eza passes args" {
    Test-Profile '($o = ll C:\Windows | Out-String) -and $o.Contains("-alh") -and $o.Contains("--group-directories-first") -and $o.Contains("C:\Windows")' $withFake
  }
  Check "eza missing" {
    Test-Profile '(-not (Get-Command ll -ErrorAction Ignore)) -and $Error.Count -eq 0' $withoutTools
  }
  # 偽の yazi は --cwd-file=<ファイル> に %SystemRoot% を書く (q で終了したときと同じ)
  Check "yazi y moves to cwd-file" {
    Test-Profile '(Get-Command y).CommandType -eq "Function" -and $(y; $PWD.Path -eq $env:SystemRoot)' $withFake
  }
  Check "yazi missing" {
    Test-Profile '(-not (Get-Command y -ErrorAction Ignore)) -and $Error.Count -eq 0' $withoutTools
  }
  Check "preview with bat" {
    Test-Profile "`$env:FZF_DEFAULT_OPTS.Contains(`"--preview='bat --color=always --style=numbers {}'`")" $withFake
  }
  Check "preview without bat" {
    Test-Profile "`$env:FZF_DEFAULT_OPTS.Contains(`"--preview='type {}'`")" $withoutTools
  }
} finally {
  Remove-Item -Recurse -Force $fake -ErrorAction SilentlyContinue
}

if ($failed) { exit 1 }
