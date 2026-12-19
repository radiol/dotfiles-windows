# PowerShell のシェル環境 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** starship / zoxide / carapace / PSReadLine / PSFzf を PowerShell 7 で使えるようにし、mac/linux の zsh と同じ操作感にする。

**Architecture:** 設定の本体は chezmoi で `~/.config/powershell/profile.ps1` に置く。`$PROFILE` (ドキュメントフォルダの下。OneDrive に移ることがある) には、本体を読み込む 1 行だけを `run_onchange_after_powershell-profile.ps1` が書く。ツールは既存の setup スクリプトで winget / PSGallery から入れる。

**Tech Stack:** PowerShell 7 (PSReadLine 2.4), Windows PowerShell 5.1 (chezmoi スクリプトの実行), chezmoi, winget, PSFzf, starship, zoxide, carapace, fzf, fd

**Spec:** `docs/superpowers/specs/2026-12-20-powershell-shell-env-design.md`

## Global Constraints

- `.ps1` は lefthook の `scripts/powershell.ps1` (PSScriptAnalyzer, 設定 `PSScriptAnalyzerSettings.psd1`) を通す。構文は 5.1 と 7.0 の両方で有効なこと (三項演算子 `? :`, `??`, `&&` は使わない)
- 非 ASCII を含む `.ps1` は BOM 付き UTF-8 (lefthook が `-Fix` で付ける)
- `Invoke-Expression` は PSScriptAnalyzer の警告になるので使わない。外部ツールの init スクリプトは `. ([scriptblock]::Create((& tool init ... | Out-String)))` で読み込む
- インデント 2 スペース、`{` は同じ行 (`PSScriptAnalyzerSettings.psd1`)
- コードのコメントに全角記号を使わない (日本語の語は可)
- 改行は LF (`.gitattributes`)
- 対象は PowerShell 7 のみ。Windows PowerShell 5.1 の profile は扱わない

## Review Focus

- ツールが入っていない環境で profile を読み込む: エラーを出さず、入っているものだけ有効にする (Task 2 のテスト `missing tools`)
- 非対話・出力リダイレクトの pwsh (`pwsh -Command`, CI, エディタのタスク) で profile が読まれる: PSReadLine / PSFzf の設定を飛ばし、エラーを出さない (Task 2 のテスト `non-interactive`)
- `$PROFILE` に既にユーザーの設定がある: 消さずに 1 行だけ追記する (Task 1 のテスト `keeps existing content`)
- `chezmoi apply` を何度も実行する: `$PROFILE` の読み込み行が重複しない (Task 1 のテスト `idempotent`)
- ドキュメントフォルダが無い / `PowerShell` フォルダが無い新しい PC: フォルダを作って書く (Task 1 のテスト `creates file`)

---

### Task 1: `$PROFILE` に読み込み行を書くスクリプト

**Files:**
- Create: `run_onchange_after_powershell-profile.ps1`
- Create: `scripts/test-powershell-profile.ps1`
- Modify: `mise.toml` (タスク `test` を追加)
- Modify: `.github/workflows/windows.yml` (lint ジョブに `mise run test` の step を追加)

**Interfaces:**
- Produces: `run_onchange_after_powershell-profile.ps1 [-ProfilePath <string>]`。既定値は `Join-Path ([Environment]::GetFolderPath("MyDocuments")) "PowerShell\Microsoft.PowerShell_profile.ps1"`。chezmoi は引数なしで実行する
- Produces: 書き込む行 (完全一致で使う。Task 3 の CI チェックもこの文字列を探す):
  `$p = Join-Path $HOME ".config\powershell\profile.ps1"; if (Test-Path $p) { . $p }`
- Produces: `scripts/test-powershell-profile.ps1`。テストごとに `ok   <name>` / `FAIL <name>` を出し、1 つでも失敗したら exit 1。Task 2 がテストを追記する
- Produces: `mise run test` = `pwsh -NoProfile -File scripts/test-powershell-profile.ps1`

- [ ] **Step 1: テストを書く**

`scripts/test-powershell-profile.ps1` に、一時フォルダの `-ProfilePath` に対してスクリプトを `powershell.exe -NoProfile -ExecutionPolicy Bypass -File` で実行するテストを書く (chezmoi と同じく 5.1 で動かす):
  - `creates file`: 存在しないフォルダ `<tmp>\a\b\profile.ps1` を渡す -> ファイルができ、内容が上の行 1 行だけ
  - `keeps existing content`: `Set-Alias ll Get-ChildItem` の 1 行だけのファイル -> 1 行目はそのまま、読み込み行が追記される
  - `idempotent`: 同じパスで 2 回実行 -> 読み込み行の出現回数が 1
  - `exit code`: 各実行の `$LASTEXITCODE` が 0

- [ ] **Step 2: 失敗を確認**

Run: `pwsh -NoProfile -File scripts/test-powershell-profile.ps1`
Expected: スクリプトが無いので FAIL が出て exit 1

- [ ] **Step 3: `run_onchange_after_powershell-profile.ps1` を実装**

`param([string]$ProfilePath = <既定値>)`。親フォルダを `New-Item -Force` で作る。ファイルが無い、または `.config\powershell\profile.ps1` を含む行が無いときだけ `Add-Content` で読み込み行を追記する (BOM なし UTF-8 で書く。5.1 の `Add-Content -Encoding UTF8` は BOM を付けるので、`[IO.File]::AppendAllText` と `UTF8Encoding($false)` を使う)。既存ファイルの末尾に改行が無ければ改行を足してから追記する。先頭にコメントで目的を書く。

- [ ] **Step 4: テストが通ることを確認**

Run: `pwsh -NoProfile -File scripts/test-powershell-profile.ps1`
Expected: すべて `ok`、exit 0

- [ ] **Step 5: `mise.toml` に `[tasks.test]` (description: "PowerShell の profile のテスト"), CI の lint ジョブの `Parse with Windows PowerShell 5.1` の後に `- name: Test PowerShell profile` / `run: mise run test` を追加。`mise run lint` が通ることを確認**

- [ ] **Step 6: Commit**

```bash
git add run_onchange_after_powershell-profile.ps1 scripts/test-powershell-profile.ps1 mise.toml .github/workflows/windows.yml
git commit -m "feat: load ~/.config/powershell/profile.ps1 from \$PROFILE"
```

### Task 2: profile 本体と starship.toml の取り込み

**Files:**
- Create: `dot_config/powershell/profile.ps1`
- Modify: `.chezmoiexternal.toml`
- Modify: `scripts/test-powershell-profile.ps1` (テストを追記)

**Interfaces:**
- Consumes: Task 1 のテストスクリプトの形式 (`ok` / `FAIL`, exit 1)
- Produces: `~/.config/powershell/profile.ps1`, `~/.config/starship.toml`

- [ ] **Step 1: テストを追記**

`dot_config/powershell/profile.ps1` を、別の `pwsh -NoProfile` プロセスで dot-source して確かめる:
  - `non-interactive`: `pwsh -NoProfile -NonInteractive -Command ". <profile>; exit `$Error.Count"` -> exit 0 (出力はリダイレクトされているので PSReadLine の設定は飛ばされる)
  - `missing tools`: `$env:Path` を `C:\Windows\System32;<pwsh のフォルダ>` だけにして同じく実行 -> exit 0
  - `env FZF`: 読み込み後 `$env:FZF_DEFAULT_OPTS` に `--layout=reverse` と `--prompt='∼ '` を含み、fd がある環境なら `$env:FZF_DEFAULT_COMMAND` が `fd --hidden --follow --exclude .git --exclude node_modules`、`$env:FZF_ALT_C_COMMAND` がそれに ` --type d` を足したもの
  - `cd is z`: zoxide がある環境なら、読み込み後 `(Get-Alias cd).Definition` が `z` (無ければ skip と出す)

- [ ] **Step 2: 失敗を確認**

Run: `pwsh -NoProfile -File scripts/test-powershell-profile.ps1`
Expected: 追記したテストが FAIL

- [ ] **Step 3: `dot_config/powershell/profile.ps1` を実装**

各部分は `Get-Command <tool> -ErrorAction SilentlyContinue` (PSFzf は `Get-Module -ListAvailable PSFzf`) があるときだけ有効にする。順序と内容:
  1. fzf の環境変数 (常に設定)。`FZF_DEFAULT_OPTS` は radiol/dotfiles の `dot_config/zsh/defe/fzf.zsh` と同じ項目を改行区切りで。ただし Windows 用に `--preview='type {}'`, `ctrl-e:execute(nvim {+})`, `ctrl-y:execute-silent(echo {+} | clip)` にする。fd があれば `FZF_DEFAULT_COMMAND` / `FZF_ALT_C_COMMAND` (値は Step 1 のテストのとおり)
  2. 対話的なときだけ (`-not [Console]::IsOutputRedirected` かつ `$Host.Name -eq 'ConsoleHost'`) PSReadLine: `-EditMode Emacs`, `-PredictionSource History`, `-PredictionViewStyle InlineView`, `-Colors` を Catppuccin Frappe に (値は実装者が選ぶ。`InlinePrediction` は控えめな灰色)。`Tab` を `MenuComplete` に
  3. starship: `starship init powershell` を Global Constraints の方法で読み込む
  4. zoxide: `zoxide init powershell` を読み込み、`Set-Alias -Name cd -Value z -Option AllScope -Scope Global -Force`。対話的なら `Ctrl+z` に「行を消して `zi` を入力して実行」するキーハンドラ
  5. carapace: `carapace _carapace powershell` を読み込む
  6. 対話的で PSFzf があれば `Import-Module PSFzf` し、`Ctrl+t` をファイル、`Ctrl+r` を履歴検索、`Alt+c` をディレクトリ移動に (`Get-Help Set-PsFzfOption` で使えるパラメーターを確かめる。Alt+c に専用のパラメーターが無ければ `Set-PSReadLineKeyHandler` で `Invoke-FuzzySetLocation` を呼ぶ)

  PSReadLine の設定は carapace と PSFzf より前に置く (`EditMode` の変更でキー割り当てが初期化されるため)。

- [ ] **Step 4: `.chezmoiexternal.toml` に starship.toml を追加**

```toml
[".config/starship.toml"]
type = "file"
url = "https://raw.githubusercontent.com/radiol/dotfiles/main/dot_config/starship.toml"
refreshPeriod = "168h"
```

先頭のコメントの書き方は既存のエントリに合わせる。

- [ ] **Step 5: テストが通ることを確認**

Run: `pwsh -NoProfile -File scripts/test-powershell-profile.ps1` と `mise run lint`
Expected: すべて `ok`, lint 成功

- [ ] **Step 6: 手で確認**

`chezmoi apply` の後、WezTerm で新しい pwsh を開き、プロンプトが starship、入力中に履歴の予測が灰色で出て → で確定、Ctrl+R で fzf の履歴検索、Tab で carapace の補完メニュー、`cd` 後に `z <一部>` で移動できることを確かめる (人が行う。実装者は結果をユーザーに依頼する)

- [ ] **Step 7: Commit**

```bash
git add dot_config/powershell/profile.ps1 .chezmoiexternal.toml scripts/test-powershell-profile.ps1
git commit -m "feat: add PowerShell profile with starship, zoxide, carapace, PSReadLine and PSFzf"
```

### Task 3: インストールと CI のチェック

**Files:**
- Modify: `run_onchange_before_setup.ps1`
- Modify: `.github/workflows/windows.yml` (apply ジョブの `Verify dotfiles`)
- Modify: `README.md`

**Interfaces:**
- Consumes: Task 1 の読み込み行、Task 2 の `~/.config/powershell/profile.ps1` と `~/.config/starship.toml`

- [ ] **Step 1: CI のチェックを追加 (先に書くことで、setup を変えるまで CI が落ちる状態にする)**

`Verify dotfiles` に:
  - 配置ファイルのループに `.config\powershell\profile.ps1` と `.config\starship.toml` を追加
  - コマンドのループに `starship`, `zoxide`, `carapace` を追加
  - `Check "module PSFzf" { $null -ne (Get-Module -ListAvailable PSFzf) }` (pwsh で実行されるので 7 から見えることの確認になる)
  - `Check "`$PROFILE loads profile"`: `Join-Path ([Environment]::GetFolderPath("MyDocuments")) "PowerShell\Microsoft.PowerShell_profile.ps1"` が Task 1 の読み込み行を含む
  - `Check "profile loads without errors"`: `pwsh -NoLogo -NonInteractive -Command 'exit $Error.Count'` (`-NoProfile` を付けない) の exit code が 0

- [ ] **Step 2: `run_onchange_before_setup.ps1` を変更**

  - `$WingetApps` の `"junegunn.fzf"` の後に `"Starship.Starship"`, `"ajeetdsouza.zoxide"`, `"rsteube.Carapace"` を、それぞれ短いコメント付きで追加 (ID は大文字小文字も完全一致)
  - PSWindowsUpdate のブロックの後に、`if (-not (Get-Module -ListAvailable PSFzf)) { Install-Module PSFzf -Scope AllUsers -Force }`。NuGet と PSGallery の信頼設定は PSWindowsUpdate のブロックにあるので、そのブロックが飛ばされた場合でも動くよう、Install-PackageProvider と Set-PSRepository を共通の前処理に出す
  - コメントに「pwsh 7 からも見える AllUsers に入れる (CurrentUser だと OneDrive のドキュメントに入る)」

- [ ] **Step 3: 確認**

Run: `mise run lint` と、5.1 で `[System.Management.Automation.Language.Parser]::ParseFile` による構文チェック (CI の lint ジョブと同じ)
Expected: エラーなし

- [ ] **Step 4: README を更新**

構成の表に `dot_config/powershell/profile.ps1` (starship / zoxide / carapace / PSReadLine / PSFzf。zsh と同じキー割り当て) と `run_onchange_after_powershell-profile.ps1` (`$PROFILE` から読み込む 1 行を書く。OneDrive でドキュメントが移っていても動く) を追加。`.chezmoiexternal.toml` の行に `~/.config/starship.toml` を追加。「開発」に `mise run test` を追加

- [ ] **Step 5: Commit**

```bash
git add run_onchange_before_setup.ps1 .github/workflows/windows.yml README.md
git commit -m "feat: install starship, zoxide, carapace and PSFzf"
```

- [ ] **Step 6: ユーザーの確認を取ってから push し、CI (lint と apply) が通ることを確認**

Run: `git push -u origin feature/powershell-shell-env` の後 `gh run watch`
Expected: lint, apply ともに成功
