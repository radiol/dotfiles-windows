# PowerShell 7 の設定 (mac/linux の zsh と同じ操作感にする)
#   $PROFILE から読み込まれる (run_onchange_after_powershell-profile.ps1 が読み込み行を書く)
#   ツールは入っているものだけ有効にする

# 対話的に使っているときだけ, キー割り当てや色を設定する
# (pwsh -Command や CI のように出力がリダイレクトされているときは飛ばす)
$interactive = ($Host.Name -eq "ConsoleHost") -and -not [Console]::IsOutputRedirected

# ---------------------------------------------------------
# fzf (radiol/dotfiles の dot_config/zsh/defe/fzf.zsh と同じ)
# ---------------------------------------------------------
$env:FZF_DEFAULT_OPTS = @(
  "--layout=reverse"
  "--info=inline"
  "--height=80%"
  "--multi"
  "--preview='type {}'"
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

if (Get-Command fd -ErrorAction Ignore) {
  $env:FZF_DEFAULT_COMMAND = "fd --hidden --follow --exclude .git --exclude node_modules"
  $env:FZF_ALT_C_COMMAND = "$env:FZF_DEFAULT_COMMAND --type d"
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
# starship
# ---------------------------------------------------------
if (Get-Command starship -ErrorAction Ignore) {
  . ([scriptblock]::Create((& starship init powershell | Out-String)))
}

# ---------------------------------------------------------
# zoxide: cd を z にする. Ctrl+Z で zi (候補から選んで移動)
# ---------------------------------------------------------
if (Get-Command zoxide -ErrorAction Ignore) {
  . ([scriptblock]::Create((& zoxide init powershell | Out-String)))
  Set-Alias -Name cd -Value z -Option AllScope -Scope Global -Force
  if ($interactive -and (Get-Module PSReadLine)) {
    Set-PSReadLineKeyHandler -Chord Ctrl+z -ScriptBlock {
      [Microsoft.PowerShell.PSConsoleReadLine]::RevertLine()
      [Microsoft.PowerShell.PSConsoleReadLine]::Insert("zi")
      [Microsoft.PowerShell.PSConsoleReadLine]::AcceptLine()
    }
  }
}

# ---------------------------------------------------------
# carapace: コマンドの補完
# ---------------------------------------------------------
if (Get-Command carapace -ErrorAction Ignore) {
  . ([scriptblock]::Create((& carapace _carapace powershell | Out-String)))
}

# ---------------------------------------------------------
# PSFzf: Ctrl+T ファイル, Ctrl+R 履歴, Alt+C ディレクトリ移動
# ---------------------------------------------------------
if ($interactive -and (Get-Module PSReadLine) -and (Get-Command fzf -ErrorAction Ignore) -and
  (Get-Module -ListAvailable PSFzf)) {
  Import-Module PSFzf
  # fd があれば, zsh の FZF_ALT_C_COMMAND と同じく fd でファイルとディレクトリを探す
  Set-PsFzfOption -PSReadlineChordProvider "Ctrl+t" -PSReadlineChordReverseHistory "Ctrl+r" `
    -PSReadlineChordSetLocation "Alt+c" -EnableFd:([bool](Get-Command fd -ErrorAction Ignore))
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
    [Microsoft.PowerShell.PSConsoleReadLine]::InvokePrompt()
  }
}

Remove-Variable interactive
