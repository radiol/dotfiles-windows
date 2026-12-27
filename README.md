# dotfiles-windows

Windows 用の dotfiles。[chezmoi](https://github.com/twpayne/chezmoi) で管理する。
macOS / Linux 用は [radiol/dotfiles](https://github.com/radiol/dotfiles)。

## インストール

Windows PowerShell で実行し、終わったらターミナルを開き直す（`chezmoi` を PATH に通すため）。

```powershell
winget install -e --id twpayne.chezmoi
winget install -e --id Git.Git
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
```

```powershell
chezmoi init --apply radiol/dotfiles-windows
```

途中で管理者権限を求められる。管理者のウィンドウは、終わると Enter を押すまで待つ（出力は `~/.local/state/dotfiles/setup.log` にも残る）。終わったら再起動する（キーボードの設定は再起動後に反映）。

ウィジェットは、Windows の保護機能（UCPD）がスクリプトからの変更を止めることがあるので、「設定 > 個人用設定 > タスク バー」で手動でオフにする。

## 構成

| ファイル | 内容 |
|---|---|
| `run_onchange_before_setup.ps1` | アプリのインストール、広告・おすすめの停止、Microsoft IME の除外、キーボード設定、WSL（Ubuntu）のインストール。入れるアプリ・削除するアプリ・Office の種類・キーボード・WSL のディストリビューションは先頭の「設定」で変える。このファイルが変わると再実行される |
| `run_after_hide-dotfiles.ps1` | ホームフォルダの `.` で始まるファイルを隠す（毎回実行） |
| `run_onchange_after_install-yazi-packages.ps1` | yazi のプラグイン（smart-enter、full-border）とテーマ（flavor の catppuccin-frappe）を `ya pkg` で入れる。radiol/dotfiles の `.chezmoidata/yazi.toml` と同じもの。このファイルが変わると再実行される |
| `run_after_powershell-profile.ps1` | `$PROFILE`（PowerShell 7）に `~/.config/powershell/profile.ps1` を読み込む 1 行を書く。OneDrive でドキュメントが移っていても動く。既存の内容は消さない |
| `dot_config/git/` | git の設定（credential helper は Git Credential Manager） |
| `dot_config/autohotkey/ime.ahk` | 無変換で IME オフ、変換で IME オン。キーはアプリに渡さない。セットアップでサインイン時に自動起動するよう登録する |
| `dot_config/powershell/profile.ps1` | PowerShell 7 の設定。starship、zoxide（`cd` は `z`、Ctrl+Z で `zi`）、carapace の補完、PSReadLine の履歴からの予測と色付け、PSFzf（Ctrl+T・Ctrl+R・Alt+C）、ghq（Ctrl+]）、eza の `la`・`ll`・`lt`・`llt`（`ls` はそのまま）、fzf のプレビュー（`?` キー、bat があれば色付き）、yazi の `y`（終了した場所に移動）。zsh と同じキー割り当て |
| `dot_config/wezterm/wezterm.lua` | WezTerm（既定のシェルは PowerShell 7） |
| `AppData/Roaming/topgrade.toml` | topgrade（Windows では `%APPDATA%` から読まれる）。最初に `upgrade-winget-machine.ps1` を実行する |
| `dot_local/bin/upgrade-winget-machine.ps1` | マシン全体に入れた winget の portable パッケージ（codex、fzf など）を管理者で更新する。更新があるときだけ管理者権限を求める。管理者でない `winget upgrade --all` では `0x80070005 : Access is denied` で失敗するので、手動で更新するときは先にこれを実行する |
| `AppData/Roaming/bat/config` | bat のテーマ（Catppuccin Frappe）。Windows では `%APPDATA%` から読まれる |
| `AppData/Roaming/fd/ignore` | fd が探さないフォルダ（AppData、OneDrive など）。Windows では `%APPDATA%` だけを読む |
| `.chezmoiexternal.toml` | `~/.claude`、`~/.config/nvim`、`~/.config/lazygit`、`~/.config/starship.toml`、yazi の設定（`%APPDATA%\yazi\config`。Windows では `~/.config/yazi` を読まない）を radiol/dotfiles から取り込む。gh の拡張機能 [gh-q](https://github.com/HikaruEgashira/gh-q)（ghq の代替。`gh q get` で `~/ghq` に clone、`gh q --` で fzf で選んだリポジトリに移動）を `~/.local/share/gh/extensions` に clone する |
| `.github/workflows/windows.yml` | CI。スクリプトの構文チェックと、Windows のランナーで `chezmoi init --apply` して結果を確かめる（Office と WSL は入れない）。push・PR・毎週月曜に実行 |

## 開発

ツールは [mise](https://mise.jdx.dev) で入れる（`mise.toml`。ホームフォルダには配置しない）。
clone したら一度だけ実行する。

```powershell
winget install -e --id jdx.mise
mise trust
mise install
mise run setup   # lefthook の git hook を有効にする
```

`git commit` の前に lefthook（`lefthook.yml`）が、コミットするファイルを整形・チェックする。整形で変わったファイルは自動でステージし直す。

| 対象 | ツール |
|---|---|
| `*.toml` | taplo（整形） |
| `*.lua` | StyLua（整形） |
| `*.ps1` | PSScriptAnalyzer（整形とチェック。設定は `PSScriptAnalyzerSettings.psd1`）。日本語を含むのに BOM が無ければ付ける |
| `.github/workflows/*.yml` | actionlint |

PSScriptAnalyzer は mise で入れられないので、`scripts/powershell.ps1` が初回に `%LOCALAPPDATA%\cache\psmodules` へダウンロードする。
全ファイルをまとめて整形・チェックするには `mise run lint`（CI でも同じものを実行する）。
PowerShell の profile と `upgrade-winget-machine.ps1` のテストは `mise run test`。

## radiol/dotfiles との関係

- `~/.claude`、`~/.config/nvim`、`~/.config/lazygit`、yazi の設定は radiol/dotfiles から取り込んでいるので、編集はそちらで行う。
  取り込みは 1 週間ごと。すぐ反映するには `chezmoi apply --refresh-externals`。
- `wezterm.lua` と git の設定はコピーなので、radiol/dotfiles 側を変えたら手で合わせる。

## Google 日本語入力のキー設定

無変換・変換の割り当ては `ime.ahk` で行うので、Google 日本語入力の側では設定しなくてよい。
それ以外のキー設定を変えた場合、設定はバイナリファイルに保存されるので、次のコマンドで登録する。

```powershell
chezmoi add "$env:USERPROFILE\AppData\LocalLow\Google\Google Japanese Input\config1.db"
```
