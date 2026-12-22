# PowerShell 7 の設定 (mac/linux の zsh と同じ操作感にする)
#   $PROFILE から読み込まれる (run_after_powershell-profile.ps1 が読み込み行を書く)
#   ツールは入っているものだけ有効にする

# 対話的に使っているときだけ, キー割り当てや色を設定する
# (pwsh -Command や CI のように出力がリダイレクトされているときは飛ばす)
$interactive = ($Host.Name -eq "ConsoleHost") -and -not [Console]::IsOutputRedirected

# ---------------------------------------------------------
# fzf (radiol/dotfiles の dot_config/zsh/defe/fzf.zsh と同じ)
#   プレビュー (? キー) は bat があれば色付きで, 無ければ type で表示する
# ---------------------------------------------------------
$preview = "type {}"
if (Get-Command bat -ErrorAction Ignore) { $preview = "bat --color=always --style=numbers {}" }
$env:FZF_DEFAULT_OPTS = @(
  "--layout=reverse"
  "--info=inline"
  "--height=80%"
  "--multi"
  "--preview='$preview'"
  "--preview-window=':hidden'"
  "--color='hl:148,hl+:154,pointer:032,marker:010,bg+:237,gutter:008'"
  "--prompt='∼ '"
  "--pointer='▶'"
  "--marker='✓'"
  "--bind '?:toggle-preview'"
  "--bind 'ctrl-a:select-all'"
  "--bind 'ctrl-e:execute(nvim {+})'"
  "--bind 'ctrl-v:execute(code {+})'"
  "--bind 'ctrl-y:execute-silent(echo {+} | clip)'"
) -join "`n"
Remove-Variable preview

if (Get-Command fd -ErrorAction Ignore) {
  $env:FZF_DEFAULT_COMMAND = "fd --hidden --follow --exclude .git --exclude node_modules"
  $env:FZF_ALT_C_COMMAND = "$env:FZF_DEFAULT_COMMAND --type d"
}

# ---------------------------------------------------------
# eza: zsh の abbr (la, ll, lt, llt) と同じ一覧表示
#   ls 自体は置き換えない (PowerShell の ls はオブジェクトを返し, パイプで使うため)
#   ls を置き換えないので, 非対話のときも定義してよい
# ---------------------------------------------------------
if (Get-Command eza -ErrorAction Ignore) {
  function Invoke-Eza {
    eza -F --group-directories-first --icons --git --time-style relative @args
  }
  function la { Invoke-Eza -a @args }
  function ll { Invoke-Eza -alh @args }
  function lt { Invoke-Eza -a -T -L 3 -I ".git" @args }
  function llt { Invoke-Eza -alh -T -L 3 -I ".git" @args }
}

# ---------------------------------------------------------
# yazi: y で起動し, q で終了するとその場所に移動する (Q なら移動しない)
#   (radiol/dotfiles の dot_config/zsh/custom_command/yazi-cd.zsh と同じ)
# ---------------------------------------------------------
if (Get-Command yazi -ErrorAction Ignore) {
  function y {
    $tmp = (New-TemporaryFile).FullName
    try {
      yazi @args --cwd-file="$tmp"
      $cwd = Get-Content -LiteralPath $tmp -Encoding UTF8
      if ($cwd -and $cwd -ne $PWD.Path -and (Test-Path -LiteralPath $cwd -PathType Container)) {
        Set-Location -LiteralPath (Resolve-Path -LiteralPath $cwd).Path
      }
    } finally {
      Remove-Item -LiteralPath $tmp -ErrorAction Ignore
    }
  }
}

# ---------------------------------------------------------
# PSReadLine: 履歴からの予測 (zsh-autosuggestions) と色付け (fast-syntax-highlighting)
#   EditMode を変えるとキー割り当てが初期化されるので, 他のキー割り当てより先に設定する
# ---------------------------------------------------------
if ($interactive -and (Get-Module PSReadLine)) {
  $e = [char]27
  # Catppuccin Frappe
  $frappe = @{
    Text     = "$e[38;2;198;208;245m"
    Red      = "$e[38;2;231;130;132m"
    Green    = "$e[38;2;166;209;137m"
    Yellow   = "$e[38;2;229;200;144m"
    Blue     = "$e[38;2;140;170;238m"
    Mauve    = "$e[38;2;202;158;230m"
    Pink     = "$e[38;2;244;184;228m"
    Peach    = "$e[38;2;239;159;118m"
    Teal     = "$e[38;2;129;200;190m"
    Sky      = "$e[38;2;153;209;219m"
    Lavender = "$e[38;2;186;187;241m"
    Overlay0 = "$e[38;2;115;121;148m"
    Surface0 = "$e[48;2;65;69;89m"
  }
  Set-PSReadLineOption -EditMode Emacs
  Set-PSReadLineOption -PredictionSource History -PredictionViewStyle InlineView
  Set-PSReadLineOption -Colors @{
    Command                = $frappe.Blue
    Comment                = $frappe.Overlay0
    ContinuationPrompt     = $frappe.Teal
    Default                = $frappe.Text
    Emphasis               = $frappe.Red
    Error                  = $frappe.Red
    InlinePrediction       = $frappe.Overlay0
    Keyword                = $frappe.Mauve
    ListPrediction         = $frappe.Mauve
    ListPredictionSelected = $frappe.Surface0
    Member                 = $frappe.Lavender
    Number                 = $frappe.Peach
    Operator               = $frappe.Sky
    Parameter              = $frappe.Pink
    Selection              = $frappe.Surface0
    String                 = $frappe.Green
    Type                   = $frappe.Yellow
    Variable               = $frappe.Lavender
  }
  # 補完の候補をメニューで選ぶ (zsh の補完メニューと同じ)
  Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
  Remove-Variable e, frappe
}

# ---------------------------------------------------------
# abbreviation: zsh-abbr と同じく, コマンドの位置に書いた略語を Space か Enter で展開する
#   (radiol/dotfiles の dot_config/zsh/private_abbreviations から Windows で使うものを移した)
#   引数の位置 (echo gs など) や文字列の中では展開しない
#   展開を判定する関数は, テストできるよう非対話のときも定義する
# ---------------------------------------------------------
$Abbreviations = [ordered]@{
  # chezmoi
  abe   = "chezmoi edit ~/.config/powershell/profile.ps1"
  cup   = "chezmoi update -v"
  ca    = "chezmoi apply -v"
  ce    = "chezmoi edit"
  ccd   = "cd (chezmoi source-path)"
  cga   = "chezmoi git -- add -A"
  cgd   = "chezmoi git diff -v HEAD"
  cgc   = "chezmoi git -- commit"
  cgp   = "chezmoi git -- push origin main"
  cpush = "chezmoi git -- add -A && chezmoi git -- commit -v && chezmoi git -- push origin main"
  # git (gc, gcm, gp は PowerShell の組み込みエイリアスより優先して展開する)
  ga    = "git add"
  gaa   = "git add --all"
  gb    = "git branch"
  gc    = "git commit -v"
  gco   = "git switch (git branch --format='%(refname:short)' | fzf --no-multi)"
  gcm   = "git checkout main"
  gd    = "git diff"
  gf    = "git fetch"
  gp    = "git push"
  gpl   = "git pull"
  gpo   = "git pull origin"
  gpom  = "git pull origin main"
  gpu   = "git pull upstream"
  gpum  = "git pull upstream main"
  gs    = "git status"
  # lazygit, Neovim, WezTerm
  lg    = "lazygit"
  v     = "nvim"
  wc    = "wezterm connect"
}

# カーソルの直前の語がコマンドの位置にある略語なら, 置き換える範囲と展開後の文字列を返す
function Get-AbbreviationExpansion([string]$Line, [int]$Cursor) {
  # 語の途中 (gs|tatus のように後ろに文字が続く) では展開しない
  if ($Cursor -lt $Line.Length -and -not [char]::IsWhiteSpace($Line[$Cursor])) { return }
  $tokens = $null
  [void][Management.Automation.Language.Parser]::ParseInput($Line.Substring(0, $Cursor), [ref]$tokens, [ref]$null)
  $token = $tokens | Where-Object { $_.Extent.EndOffset -eq $Cursor -and $_.Kind -ne "EndOfInput" } |
    Select-Object -Last 1
  if (-not $token -or -not ($token.TokenFlags -band [Management.Automation.Language.TokenFlags]::CommandName)) { return }
  if (-not $Abbreviations.Contains($token.Text)) { return }
  [pscustomobject]@{
    Start       = $token.Extent.StartOffset
    Length      = $token.Extent.EndOffset - $token.Extent.StartOffset
    Replacement = $Abbreviations[$token.Text]
  }
}

if ($interactive -and (Get-Module PSReadLine)) {
  # $AtEnd: Enter のときは行の最後の語を見る (カーソルが行の途中にあっても実行するのは行全体なので)
  function Invoke-AbbreviationExpansion([switch]$AtEnd) {
    $line = $null
    $cursor = $null
    [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)
    if ($AtEnd) { $line = $line.TrimEnd(); $cursor = $line.Length }
    $expansion = Get-AbbreviationExpansion $line $cursor
    if ($expansion) {
      [Microsoft.PowerShell.PSConsoleReadLine]::Replace($expansion.Start, $expansion.Length, $expansion.Replacement)
    }
  }
  Set-PSReadLineKeyHandler -Key Spacebar -BriefDescription ExpandAbbreviation -ScriptBlock {
    Invoke-AbbreviationExpansion
    [Microsoft.PowerShell.PSConsoleReadLine]::Insert(" ")
  }
  Set-PSReadLineKeyHandler -Key Enter -BriefDescription ExpandAbbreviationAndAcceptLine -ScriptBlock {
    Invoke-AbbreviationExpansion -AtEnd
    [Microsoft.PowerShell.PSConsoleReadLine]::AcceptLine()
  }
}

# ---------------------------------------------------------
# starship, zoxide, carapace は対話的なときだけ読み込む
#   pwsh -File や -Command でも profile は読まれるので, スクリプトの cd が z に
#   置き換わって別の場所に移動しないようにする (zsh でも .zshrc でだけ読み込む)
# ---------------------------------------------------------
# starship
if ($interactive -and (Get-Command starship -ErrorAction Ignore)) {
  . ([scriptblock]::Create((& starship init powershell | Out-String)))
}

# zoxide: cd を z にする. Ctrl+Z で zi (候補から選んで移動)
if ($interactive -and (Get-Command zoxide -ErrorAction Ignore)) {
  . ([scriptblock]::Create((& zoxide init powershell | Out-String)))
  Set-Alias -Name cd -Value z -Option AllScope -Scope Global -Force
  if (Get-Module PSReadLine) {
    # zsh と同じく, 入力行には書かずに zi を直接呼ぶ (履歴や予測に残さない)
    Set-PSReadLineKeyHandler -Chord Ctrl+z -ScriptBlock {
      zi
      [Microsoft.PowerShell.PSConsoleReadLine]::InvokePrompt()
    }
  }
}

# carapace: コマンドの補完
if ($interactive -and (Get-Command carapace -ErrorAction Ignore)) {
  . ([scriptblock]::Create((& carapace _carapace powershell | Out-String)))
}

# ---------------------------------------------------------
# PSFzf: Ctrl+T ファイル, Ctrl+R 履歴, Alt+C ディレクトリ移動
#   Get-Module -ListAvailable はモジュールの置き場所をすべて探して遅いので, 読み込んでみて確かめる
# ---------------------------------------------------------
if ($interactive -and (Get-Module PSReadLine) -and (Get-Command fzf -ErrorAction Ignore)) {
  Import-Module PSFzf -ErrorAction Ignore
}
if (Get-Module PSFzf) {
  # ファイルとディレクトリの一覧は, 上で設定した FZF_DEFAULT_COMMAND と FZF_ALT_C_COMMAND (fd) を使う
  Set-PsFzfOption -PSReadlineChordProvider "Ctrl+t" -PSReadlineChordReverseHistory "Ctrl+r" `
    -PSReadlineChordSetLocation "Alt+c"
}

# ---------------------------------------------------------
# ghq: Ctrl+] で ghq のリポジトリを fzf で選んで移動する
#   (radiol/dotfiles の dot_config/zsh/custom_command/fzf_ghq.zsh と同じ)
# ---------------------------------------------------------
if ($interactive -and (Get-Module PSReadLine) -and (Get-Command ghq -ErrorAction Ignore) -and
  (Get-Command fzf -ErrorAction Ignore)) {
  Set-PSReadLineKeyHandler -Chord "Ctrl+]" -ScriptBlock {
    # & { } で包み, 変数がグローバルに残らないようにする
    & {
      $repo = ghq list --full-path | fzf --no-multi --height=50% --preview "dir /b {}"
      if ($repo) { Set-Location $repo }
    }
    # コンソールのコードページ (932 など) のままだと starship のアイコンが ? になるので,
    # starship の Enable-TransientPrompt と同じく UTF-8 にしてからプロンプトを描き直す
    $previousOutputEncoding = [Console]::OutputEncoding
    try {
      [Console]::OutputEncoding = [Text.Encoding]::UTF8
      [Microsoft.PowerShell.PSConsoleReadLine]::InvokePrompt()
    } finally {
      [Console]::OutputEncoding = $previousOutputEncoding
    }
  }
}

Remove-Variable interactive
