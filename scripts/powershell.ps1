# PowerShell スクリプトの整形とチェック（lefthook と CI から呼ぶ）
#   pwsh -File scripts/powershell.ps1 [-Fix] <files...>
# - Invoke-Formatter で整形する（-Fix が無ければ、整形が要るものをエラーにする）
# - PSScriptAnalyzer で警告以上が出たらエラー（設定は PSScriptAnalyzerSettings.psd1）
# - 日本語などを含むのに BOM が無いものはエラー（Windows PowerShell 5.1 が文字化けする）。-Fix なら BOM を付ける
param(
  [switch]$Fix,
  [Parameter(ValueFromRemainingArguments)]
  [string[]]$Files
)

$ErrorActionPreference = 'Stop'
$settings = Join-Path (Split-Path $PSScriptRoot) 'PSScriptAnalyzerSettings.psd1'

# PSScriptAnalyzer は mise で入れられないので、キャッシュに置いて読み込む
$version = '1.25.0'
$cacheRoot = if ($env:XDG_CACHE_HOME) { $env:XDG_CACHE_HOME } else { Join-Path $env:LOCALAPPDATA 'cache' }
$modules = Join-Path $cacheRoot 'psmodules'
$module = Join-Path $modules "PSScriptAnalyzer\$version\PSScriptAnalyzer.psd1"
if (-not (Test-Path $module)) {
  New-Item -ItemType Directory -Force $modules | Out-Null
  Save-PSResource -Name PSScriptAnalyzer -Version $version -Path $modules -Repository PSGallery -TrustRepository -SkipDependencyCheck
}
Import-Module $module

$utf8 = [Text.UTF8Encoding]::new($false)
$utf8Bom = [Text.UTF8Encoding]::new($true)
$failed = $false

foreach ($file in $Files) {
  $path = (Resolve-Path $file).Path
  $bytes = [IO.File]::ReadAllBytes($path)
  $hadBom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
  $skip = if ($hadBom) { 3 } else { 0 }
  $text = $utf8.GetString($bytes, $skip, $bytes.Length - $skip)
  $hasBom = $hadBom

  $formatted = Invoke-Formatter -ScriptDefinition $text -Settings $settings
  if ($formatted -ne $text) {
    if ($Fix) { Write-Host "formatted: $file" }
    else { Write-Host "${file}: needs formatting (run with -Fix)"; $failed = $true }
  }
  if ($text -match '[^\x00-\x7F]' -and -not $hasBom) {
    if ($Fix) { $hasBom = $true; Write-Host "added BOM: $file" }
    else { Write-Host "${file}: contains non-ASCII text but has no UTF-8 BOM"; $failed = $true }
  }
  if ($Fix -and ($formatted -ne $text -or $hasBom -ne $hadBom)) {
    [IO.File]::WriteAllText($path, $formatted, $(if ($hasBom) { $utf8Bom } else { $utf8 }))
  }

  foreach ($r in Invoke-ScriptAnalyzer -Path $path -Settings $settings) {
    Write-Host "${file}:$($r.Line) [$($r.Severity)] $($r.RuleName): $($r.Message)"
    $failed = $true
  }
}

if ($failed) { exit 1 }
