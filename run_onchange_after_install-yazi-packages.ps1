# yazi のプラグインを ya pkg で入れる (radiol/dotfiles の .chezmoidata/yazi.toml と同じもの)
#   設定 (%APPDATA%\yazi\config) は .chezmoiexternal.toml で radiol/dotfiles から取り込む.
#   chezmoi はこのファイルの中身が変わると再実行する. 版の更新は ya pkg upgrade (topgrade) に任せる
$ErrorActionPreference = "Stop"

$Packages = @(
  "yazi-rs/plugins:smart-enter"   # Enter でフォルダーに入り, ファイルなら開く (keymap.toml)
  "yazi-rs/plugins:full-border"
  "yazi-rs/flavors:catppuccin-frappe"   # テーマ (theme.toml の [flavor])
)

# 新しい PC では winget が書いた PATH がこのプロセスにはまだ無いので, レジストリから読み直す
$env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
[Environment]::GetEnvironmentVariable("Path", "User")
if (-not (Get-Command ya -ErrorAction SilentlyContinue)) {
  Write-Warning "ya が見つからないので yazi のプラグインは入れません"
  exit 0
}

function Invoke-Ya {
  & ya @args
  if ($LASTEXITCODE) { throw "ya $args に失敗しました (exit $LASTEXITCODE)" }
}

# 一覧にあって, まだ入っていないものを足す (ya pkg list は "<名前> (<版>)" の形で出す)
$installed = Invoke-Ya pkg list | Out-String
foreach ($p in $Packages) {
  if (-not $installed.Contains("$p (")) { Invoke-Ya pkg add $p }
}

# package.toml にあるものがすべて入っているようにする
Invoke-Ya pkg install
