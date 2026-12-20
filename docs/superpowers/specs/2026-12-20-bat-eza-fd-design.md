# bat / eza の追加と fd の除外設定

## 目的

mac/linux (radiol/dotfiles) で使っている bat と eza を Windows の PowerShell 7 でも使えるようにし、fd (fzf の Ctrl+T / Alt+C で使う) が Windows の大きなフォルダを探さないようにする。

## ゴール

- bat と eza を winget で入れる
- bat のテーマを Catppuccin Frappe にする (zsh と同じ)
- eza で `la` / `ll` / `lt` / `llt` を使えるようにする (zsh の abbr と同じ)
- fd が AppData や OneDrive などを探さないようにする
- fzf のプレビュー (`?` キー) を bat にする

## 対象外

- `ls` を eza に置き換えること (PowerShell の `ls` は Get-ChildItem でオブジェクトを返すので, 置き換えると `ls | Where-Object ...` が壊れる)
- radiol/dotfiles の bat のテーマファイル (`.tmTheme`) の取り込み (Windows 版 bat には Catppuccin が最初から入っている)

## 制約

- bat は Windows では `%APPDATA%\bat\config` を読む (`BAT_CONFIG_DIR` で変えられるが, その環境変数が無い経路では読まれない)
- fd の global ignore は Windows では `%APPDATA%\fd\ignore` だけ (場所を変える方法が無い)
- 設定ファイルは, ツールが読む場所に置く方針 (`~/.config` を読むツールは `~/.config`, AppData しか読まないツールは AppData。topgrade と同じ)

## 検討した方式

1. **bat と fd の設定を `AppData/Roaming/` に置く (採用)**: ツールの既定の場所なので, どこから起動しても読まれる
2. bat だけ `~/.config/bat` に置き, `BAT_CONFIG_DIR` を設定する: fd はどのみち AppData にしか置けないので統一にならず, 環境変数を見ない経路では設定が読まれない
3. radiol/dotfiles の bat の設定とテーマを `.chezmoiexternal.toml` で取り込む: テーマ名が違い (`Catppuccin-frappe` の独自ファイル), `bat cache --build` も要る

## 設計

- `run_onchange_before_setup.ps1` の `$WingetApps` に `sharkdp.bat` と `eza-community.eza` を追加
- `AppData/Roaming/bat/config`: `--theme="Catppuccin Frappe"` (名前は `bat --list-themes` で確かめる)
- `AppData/Roaming/fd/ignore`: `AppData/`, `OneDrive*/`, `Google Drive/`, `NTUSER.DAT*`
- `dot_config/powershell/profile.ps1`:
  - eza があれば `la` / `ll` / `lt` / `llt` を関数で定義する。オプションは zsh の alias.zsh と同じ (`-F --group-directories-first --icons --git --time-style relative`) に, abbr の各オプション (`-a`, `-alh`, `-a -T -L 3 -I '.git'`, `-alh -T -L 3 -I '.git'`) を足す
  - bat があれば `FZF_DEFAULT_OPTS` の `--preview` を `bat --color=always --style=numbers {}` にする (無ければ今の `type {}`)
- CI (`Verify dotfiles`): コマンド `bat` / `eza`, ファイル `AppData\Roaming\bat\config` / `AppData\Roaming\fd\ignore`, bat のテーマが使えること (`bat --list-themes` に含まれる)
- テスト (`scripts/test-powershell-profile.ps1`): eza があるときだけ `ll` などが定義されること, bat があるときだけ fzf のプレビューが bat になること
- README の構成の表を更新

## 実装者に任せること

- eza の関数で, 引数 (パス) をそのまま eza に渡す書き方
- fd の除外パターンの細部 (gitignore と同じ書式)
