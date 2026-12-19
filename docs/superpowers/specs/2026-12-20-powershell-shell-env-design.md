# PowerShell のシェル環境 (starship / carapace / zoxide / PSReadLine / PSFzf)

## 目的

mac/linux の zsh (radiol/dotfiles の `dot_config/zsh/`) と同じ操作感を、Windows の PowerShell 7 でも使えるようにする。OS を行き来しても手が迷わないことが成功の基準。

## ゴール

- starship, zoxide, carapace, ghq を winget で入れ、pwsh で有効にする
- PSReadLine: 履歴からの予測表示 (zsh-autosuggestions 相当) と色付け (fast-syntax-highlighting 相当)
- PSFzf: fzf で履歴検索などを行う
- zsh と同じキー割り当て・fzf 設定

## 対象外

- Windows PowerShell 5.1 (PSReadLine 2.0 は予測表示が無い。WezTerm の既定シェルは pwsh 7)
- eza / gomi / xcp のエイリアス (Windows では入れていない)

## 制約

- `$PROFILE` はドキュメントフォルダの下にあり、OneDrive のバックアップが有効な PC ではドキュメントが OneDrive 配下に移る。chezmoi の固定パスでは置けない
- `.ps1` は PSScriptAnalyzer (5.1 と 7.0 の構文互換) を通す。日本語を含むなら BOM 付き UTF-8
- setup スクリプトは管理者の Windows PowerShell 5.1 で動く

## 検討した方式

1. **profile 本体を `~/.config/powershell/profile.ps1` に置き、`$PROFILE` からはそれを dot-source する 1 行だけ書く (採用)**: OneDrive の有無によらず動く。XDG の置き場所に揃う
2. chezmoi で `Documents/PowerShell/Microsoft.PowerShell_profile.ps1` に直接置く: OneDrive でドキュメントが移った PC で読まれない
3. chezmoi のテンプレートでドキュメントの場所を解決する: chezmoi は対象パスをファイルごとに変えられず、ソースの置き場所自体が変わるので使えない

## 設計

### インストール (`run_onchange_before_setup.ps1`)

- `$WingetApps` に `Starship.Starship`, `ajeetdsouza.zoxide`, `rsteube.Carapace`, `x-motemen.ghq` を追加
- PSFzf を PSGallery から AllUsers で入れる (PSWindowsUpdate と同じ理由: CurrentUser だと OneDrive のドキュメントに入る)

### `$PROFILE` の stub (`run_onchange_after_powershell-profile.ps1`, 管理者不要)

- `[Environment]::GetFolderPath("MyDocuments")\PowerShell\Microsoft.PowerShell_profile.ps1` に、`~/.config/powershell/profile.ps1` を dot-source する行を書く
- 既存の profile があれば、その行が無いときだけ追記する (既存の内容は消さない)

### profile 本体 (`dot_config/powershell/profile.ps1`)

各ツールは、コマンドがあるときだけ有効にする。

- starship: `starship init powershell`。`starship.toml` は `.chezmoiexternal.toml` で radiol/dotfiles の `dot_config/starship.toml` を取り込む
- zoxide: `zoxide init powershell`。`cd` を `z` にする。Ctrl+Z で `zi`
- carapace: `carapace _carapace powershell`。Tab を MenuComplete にする
- PSReadLine: `EditMode Emacs`, `PredictionSource History`, `PredictionViewStyle InlineView` (→ で確定)。色は Catppuccin Frappe
- PSFzf: Ctrl+R 履歴検索, Ctrl+T ファイル, Alt+C ディレクトリ移動
- ghq: Ctrl+] で `ghq list` を fzf で選んで移動 (zsh の fzf_ghq.zsh と同じ)
- fzf: `FZF_DEFAULT_OPTS` を zsh と同じにする (Windows ではクリップボードに `Set-Clipboard` 相当, エディタは nvim)。`FZF_DEFAULT_COMMAND` / `FZF_ALT_C_COMMAND` は fd を使う

### CI (`.github/workflows/windows.yml`)

- コマンド starship, zoxide, carapace, ghq を確認
- `~/.config/powershell/profile.ps1` と `~/.config/starship.toml` が置かれたか確認
- `$PROFILE` が profile 本体を読み込むか確認
- pwsh で profile を読み込んでエラーが出ないか確認

## 実装者に任せること

- Catppuccin Frappe の具体的な色の値
- fzf のクリップボード・エディタ連携の Windows での書き方
- PSFzf / PSReadLine のキー割り当ての細部 (zsh の割り当てに合わせる範囲で)
