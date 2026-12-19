# $PROFILE (PowerShell 7) に ~/.config/powershell/profile.ps1 を読み込む 1 行を書く
#   $PROFILE はドキュメントフォルダの下にあり, OneDrive に移ることがあるので chezmoi では直接管理しない
#   既にある内容は消さず, 読み込み行が無いときだけ末尾に追記する
param([string]$ProfilePath = (Join-Path ([Environment]::GetFolderPath("MyDocuments")) "PowerShell\Microsoft.PowerShell_profile.ps1"))

$ErrorActionPreference = "Stop"

$line = '$p = Join-Path $HOME ".config\powershell\profile.ps1"; if (Test-Path $p) { . $p }'
$marker = ".config\powershell\profile.ps1"

New-Item -ItemType Directory -Force (Split-Path $ProfilePath) | Out-Null

$text = ""
if (Test-Path $ProfilePath) { $text = [IO.File]::ReadAllText($ProfilePath) }
if ($text.Contains($marker)) { exit 0 }

# 末尾に改行が無ければ足してから追記する (BOM なし UTF-8)
$prefix = ""
if ($text.Length -gt 0 -and -not $text.EndsWith("`n")) { $prefix = "`r`n" }
[IO.File]::AppendAllText($ProfilePath, $prefix + $line + "`r`n", [Text.UTF8Encoding]::new($false))
