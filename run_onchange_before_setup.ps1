# Windows の初期設定。chezmoi apply から実行される（新しい PC では Windows PowerShell 5.1、
# PowerShell 7 を入れた後は pwsh。どちらでも動くように書く）。
# chezmoi はこのファイルの中身が変わると再実行する。下の設定を変えれば次の chezmoi apply で反映される。

# ============================================================
# 設定
# ============================================================
# winget で入れるアプリ
$WingetApps = @(
  "Microsoft.PowerShell"   # PowerShell 7（WezTerm の既定シェル）
  "Git.Git"
  "GitHub.cli"
  "dandavison.delta"       # git の pager
  "Mozilla.Firefox.ja"
  "Bitwarden.Bitwarden"    # exe 版 (nullsoft) を入れる. 下のループを参照
  "Anthropic.Claude"       # Claude デスクトップアプリ
  "Anthropic.ClaudeCode"   # Claude Code（winget 版は自動更新されない）
  "OpenAI.Codex"           # Codex CLI
  "Tailscale.Tailscale"
  "wez.wezterm"
  # Neovim（LazyVim）と必要なツール
  "Neovim.Neovim"
  "JesseDuffield.lazygit"
  "tree-sitter.tree-sitter-cli"
  "BrechtSanders.WinLibs.POSIX.UCRT"  # treesitter のパーサーをビルドする gcc
  "BurntSushi.ripgrep.MSVC"
  "sharkdp.fd"
  "sharkdp.bat"         # cat の色付き版. fzf のプレビューにも使う
  "eza-community.eza"   # ls の代わり. PowerShell の la, ll, lt, llt
  "junegunn.fzf"
  "Starship.Starship"   # プロンプト (~/.config/starship.toml)
  "ajeetdsouza.zoxide"  # cd を z にする
  "rsteube.Carapace"    # コマンドの補完
  "x-motemen.ghq"       # リポジトリの管理. PowerShell の Ctrl+] で移動
  "sxyazi.yazi"         # ファイルマネージャー. PowerShell の y で起動し, 終了時の場所に移動する
  "OpenJS.NodeJS.LTS"                 # Copilot と、Mason で入れる LSP の一部に必要
  "topgrade-rs.topgrade"
  "Google.JapaneseIME"
  "AutoHotkey.AutoHotkey"  # 無変換/変換で IME を切り替える (~/.config/autohotkey/ime.ahk)
  "twpayne.chezmoi"
)

# 削除するプリインストールアプリ（Store・Photos・Edge は残す）
$RemoveAppx = @(
  "Microsoft.BingNews", "Microsoft.BingWeather", "Microsoft.BingSearch",
  "Microsoft.GetHelp", "Microsoft.Getstarted", "Microsoft.MicrosoftOfficeHub",
  "Microsoft.MicrosoftSolitaireCollection", "Microsoft.People",
  "Microsoft.WindowsFeedbackHub", "Microsoft.ZuneMusic", "Microsoft.ZuneVideo",
  "Microsoft.Todos", "Microsoft.PowerAutomateDesktop", "Microsoft.OutlookForWindows",
  "Microsoft.Windows.DevHome", "Microsoft.549981C3F5F10", "Microsoft.Copilot",
  "MicrosoftTeams", "MSTeams", "Clipchamp.Clipchamp", "Microsoft.YourPhone",
  "Microsoft.XboxApp", "Microsoft.GamingApp", "Microsoft.Xbox.TCUI",
  "Microsoft.XboxGamingOverlay", "Microsoft.XboxGameOverlay",
  "Microsoft.XboxSpeechToTextOverlay"
)

# Microsoft 365: 個人/ファミリー=O365HomePremRetail, Business=O365BusinessRetail,
#                企業(E3など)=O365ProPlusRetail, 入れない=None
$OfficeProduct = "O365HomePremRetail"

# ハードウェアのキーボード配列: None(変更しない) / US / JIS
$Layout = "None"

# Caps Lock を Ctrl にする
$CapsToCtrl = $true

# WSL に入れるディストリビューション（wsl.exe --list --online の NAME）。WSL を入れないなら None
$WslDistro = "Ubuntu"

# ============================================================

$ErrorActionPreference = "Continue"

# pwsh から chezmoi 経由で Windows PowerShell 5.1 が起動されると, PSModulePath に PowerShell 7 の
# モジュールの場所が残り, 5.1 で PowerShell 7 版の PowerShellGet などが読まれて失敗する.
# 5.1 では, 5.1 のモジュールの場所 (WindowsPowerShell を含むもの) だけにする
if ($PSVersionTable.PSEdition -ne "Core") {
  $env:PSModulePath = ($env:PSModulePath -split ";" | Where-Object { $_ -match "WindowsPowerShell" }) -join ";"
}

# 管理者でなければ、管理者の Windows PowerShell で自分を実行し直す
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
  # 昇格して起動し直したのに管理者でない場合は、再度起動せずに終了する (無限ループ防止)
  if ($args -contains "-Elevated") {
    Write-Error "管理者権限を取得できませんでした"
    exit 1
  }
  $p = Start-Process powershell.exe -Verb RunAs -Wait -PassThru `
    -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$PSCommandPath`"", "-Elevated")
  exit $p.ExitCode
}

# 出力をログに残す (管理者のウィンドウは別に開くので, 後から見返せるようにする)
$setupLog = Join-Path $HOME ".local\state\dotfiles\setup.log"
New-Item -ItemType Directory -Force (Split-Path $setupLog) | Out-Null
Start-Transcript -Path $setupLog -Force | Out-Null

function Set-Reg($Path, $Name, $Value, $Type = "DWord", $Hint = "") {
  if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
  # 既に同じ値なら書かない (UCPD に書き込みを止められるキーでも警告を出さずに済む)
  $current = (Get-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue).$Name
  if ($null -ne $current -and "$current" -eq "$Value") { return }
  try { Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type $Type -Force -ErrorAction Stop }
  catch { Write-Warning "書き込めませんでした: $Path\$Name ($($_.Exception.Message)) $Hint" }
}

# ============================================================
# 0. XDG の置き場所（mac/linux の .zshenv と同じ構成。キャッシュだけ AppData）
# ============================================================
$XDG = @{
  XDG_CONFIG_HOME = "$env:USERPROFILE\.config"
  XDG_DATA_HOME   = "$env:USERPROFILE\.local\share"
  XDG_STATE_HOME  = "$env:USERPROFILE\.local\state"
  XDG_CACHE_HOME  = "$env:LOCALAPPDATA\cache"
}
foreach ($k in $XDG.Keys) {
  New-Item -ItemType Directory -Path $XDG[$k] -Force | Out-Null
  [Environment]::SetEnvironmentVariable($k, $XDG[$k], "User")
}

# tree-sitter CLI は既定で MSVC（cl.exe）を使うので、WinLibs の gcc を使わせる
[Environment]::SetEnvironmentVariable("CC", "gcc", "User")

# yazi はファイルの種類を file コマンドで調べる. Git for Windows に付いてくる file.exe を使わせる
[Environment]::SetEnvironmentVariable("YAZI_FILE_ONE", "$env:ProgramFiles\Git\usr\bin\file.exe", "User")

# ============================================================
# 1. アプリ（winget）
# ============================================================
# どのアプリを入れているかを表示する (Write-Host はセットアップのログにも残る)
$i = 0
foreach ($id in $WingetApps) {
  $i++
  Write-Host ("[{0}/{1}] {2}" -f $i, $WingetApps.Count, $id) -ForegroundColor Cyan
  $extra = @()
  # Firefox はデスクトップにショートカットを作らせない
  if ($id -like "Mozilla.Firefox*") { $extra = @("--override", "/S /DesktopShortcut=false") }
  # Codex は本体が codex-x86_64-pc-windows-msvc.exe なので、codex という名前のリンクが要る。
  # ユーザー単位だとリンクを作れない (開発者モードが無い) ことがあり、管理者からの再インストールも
  # 拒否されるので、マシン全体に入れて C:\Program Files\WinGet\Links にリンクを作らせる
  if ($id -eq "OpenAI.Codex") { $extra = @("--scope", "machine") }
  # Bitwarden は既定だと msix 版が入り, ブラウザ拡張の生体認証と連携できない.
  # ホームページと同じ exe 版 (nullsoft) を指定する
  if ($id -eq "Bitwarden.Bitwarden") { $extra = @("--installer-type", "nullsoft") }
  winget install --id $id -e -s winget --silent --no-upgrade --accept-package-agreements --accept-source-agreements @extra
  # zip を展開するだけの portable パッケージ (fd, zoxide など) は, 管理者からユーザー単位に
  # 入れるのを winget が拒否する (0x8A15007D). その場合はマシン全体に入れ直す
  if ($LASTEXITCODE -eq -1978335107) {
    winget install --id $id -e -s winget --silent --no-upgrade --accept-package-agreements --accept-source-agreements --scope machine
  }
  # winget の出力はログに残らないので, 失敗したものは警告にする (既に入っている 0x8A150061 は除く)
  if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne -1978335135) {
    Write-Warning ("winget install {0} に失敗しました (0x{1:X8})" -f $id, $LASTEXITCODE)
  }
}

# Microsoft 365（Office 展開ツールで日本語版を入れる）
$officeInstalled = Test-Path "C:\Program Files\Microsoft Office\root\Office16\WINWORD.EXE"
if ($OfficeProduct -ne "None" -and -not $officeInstalled) {
  Write-Host "Microsoft 365 ($OfficeProduct)" -ForegroundColor Cyan
  winget install --id Microsoft.OfficeDeploymentTool -e -s winget --silent --no-upgrade --accept-package-agreements --accept-source-agreements
  $odt = "C:\Program Files\OfficeDeploymentTool\setup.exe"
  if (Test-Path $odt) {
    $xml = Join-Path $env:TEMP "office.xml"
    @"
<Configuration>
  <Add OfficeClientEdition="64" Channel="Current">
    <Product ID="$OfficeProduct">
      <Language ID="ja-jp" />
      <ExcludeApp ID="Groove" />
      <ExcludeApp ID="Lync" />
      <ExcludeApp ID="Bing" />
    </Product>
  </Add>
  <Updates Enabled="TRUE" />
  <Display Level="None" AcceptEULA="TRUE" />
</Configuration>
"@ | Set-Content -Path $xml -Encoding UTF8
    Start-Process $odt -ArgumentList "/configure `"$xml`"" -Wait
  } else {
    Write-Warning "Office 展開ツールが見つかりません。Office は https://www.office.com から手動で入れてください"
  }
}

# PSGallery のモジュールは AllUsers で入れる
# (CurrentUser だと OneDrive 同期中のドキュメントフォルダに入る. AllUsers なら pwsh 7 からも見える)
$psModules = @(
  "PSFzf"  # fzf で履歴検索など (~/.config/powershell/profile.ps1)
) | Where-Object { -not (Get-Module -ListAvailable $_) }
if ($psModules) {
  # このスクリプトは -ExecutionPolicy Bypass で動くので, LocalMachine を変えると
  # "Process の設定で上書きされた" というエラーが出る. 設定自体は変わるので無視する
  if ((Get-ExecutionPolicy -Scope LocalMachine) -ne "RemoteSigned") {
    try { Set-ExecutionPolicy RemoteSigned -Scope LocalMachine -Force -ErrorAction Stop }
    catch [Security.SecurityException] { Write-Verbose "LocalMachine の実行ポリシーは RemoteSigned になった" }
  }
  Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force | Out-Null
  Set-PSRepository -Name PSGallery -InstallationPolicy Trusted
  foreach ($m in $psModules) {
    Write-Host "PowerShell module $m" -ForegroundColor Cyan
    Install-Module $m -Scope AllUsers -Force
  }
}

# UDEV Gothic（WezTerm のフォント。ユーザー単位でインストール）
$fontDir = "$env:LOCALAPPDATA\Microsoft\Windows\Fonts"
if (-not (Test-Path "$fontDir\UDEVGothic35NF-Regular.ttf")) {
  $rel = Invoke-RestMethod "https://api.github.com/repos/yuru7/udev-gothic/releases/latest"
  $asset = $rel.assets | Where-Object { $_.name -like "UDEVGothic_NF*.zip" } | Select-Object -First 1
  if ($asset) {
    $zip = Join-Path $env:TEMP $asset.name
    $out = Join-Path $env:TEMP "udev-gothic"
    Invoke-WebRequest $asset.browser_download_url -OutFile $zip
    # Expand-Archive は使わない. pwsh から chezmoi 経由で起動されると PSModulePath に
    # PowerShell 7 のモジュールが残り, 5.1 では PowerShell 7 版の Expand-Archive が読まれて失敗する
    Remove-Item $out -Recurse -Force -ErrorAction SilentlyContinue
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, $out)
    New-Item -ItemType Directory -Path $fontDir -Force | Out-Null
    $fontReg = "HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts"
    Get-ChildItem $out -Recurse -Filter *.ttf | ForEach-Object {
      Copy-Item $_.FullName $fontDir -Force
      Set-ItemProperty $fontReg "$($_.BaseName) (TrueType)" "$fontDir\$($_.Name)"
    }
    Remove-Item $zip, $out -Recurse -Force
  }
}

# ============================================================
# 2. Microsoft IME を入力方式の一覧から外す
#    （OS の一部なので本体は削除できない。日本語入力が他に無い場合は外さない）
# ============================================================
$MsImeTip = "0411:{03B5835F-F03C-411B-9CE2-AA23E1171E36}{A76C93D9-5523-4E90-AAFA-4DB112F9AC76}"
$list = Get-WinUserLanguageList
$ja = $list | Where-Object { $_.LanguageTag -like "ja*" } | Select-Object -First 1
if ($ja -and ($ja.InputMethodTips -contains $MsImeTip)) {
  $others = @($ja.InputMethodTips | Where-Object { $_ -ne $MsImeTip })
  if ($others.Count -gt 0) {
    $ja.InputMethodTips.Remove($MsImeTip) | Out-Null
    Set-WinUserLanguageList $list -Force
    Set-WinDefaultInputMethodOverride -InputTip $others[0]
    Write-Host "Microsoft IME を一覧から外しました"
  } else {
    Write-Warning "Microsoft IME 以外の日本語入力が見つからないため、外していません。サインインし直してから chezmoi apply を再実行してください"
  }
}

# ============================================================
# 3. 不要なプリインストールアプリの削除
# ============================================================
foreach ($name in $RemoveAppx) {
  Get-AppxPackage -AllUsers -Name $name | Remove-AppxPackage -AllUsers -ErrorAction SilentlyContinue
  Get-AppxProvisionedPackage -Online | Where-Object DisplayName -eq $name |
    Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Out-Null
}

# ============================================================
# 4. 広告・おすすめ・催促の停止（OneDrive 同期は残す）
# ============================================================
$CDM = "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"
foreach ($n in "SilentInstalledAppsEnabled", "SystemPaneSuggestionsEnabled", "SoftLandingEnabled",
  "RotatingLockScreenOverlayEnabled", "SubscribedContent-310093Enabled",
  "SubscribedContent-338387Enabled", "SubscribedContent-338388Enabled",
  "SubscribedContent-338389Enabled", "SubscribedContent-353694Enabled",
  "SubscribedContent-353696Enabled") { Set-Reg $CDM $n 0 }

# 「デバイスのセットアップを完了しましょう」（バックアップの催促もここ）
Set-Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement" "ScoobeSystemSettingEnabled" 0

$Adv = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
Set-Reg $Adv "Start_IrisRecommendations" 0      # スタートのおすすめ
Set-Reg $Adv "Start_AccountNotifications" 0     # スタートのアカウント通知
Set-Reg $Adv "ShowSyncProviderNotifications" 0  # エクスプローラーの広告
# ウィジェット. Windows の UCPD (ユーザーの選択を保護するドライバー) が PowerShell や reg.exe からの
# 書き込みを止めることがあるので, その場合は設定画面で手動でオフにする.
# ポリシー (Dsh の AllowNewsAndInterests) も同じく止められるので設定しない
Set-Reg $Adv "TaskbarDa" 0 -Hint "設定 > 個人用設定 > タスク バー でウィジェットをオフにしてください"

# 検索のハイライトと Web 検索
Set-Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings" "IsDynamicSearchBoxEnabled" 0
Set-Reg "HKCU:\Software\Policies\Microsoft\Windows\Explorer" "DisableSearchBoxSuggestions" 1

# 広告 ID・診断データ・フィードバック
Set-Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo" "Enabled" 0
Set-Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy" "TailoredExperiencesWithDiagnosticDataEnabled" 0
Set-Reg "HKCU:\Software\Microsoft\Siuf\Rules" "NumberOfSIUFInPeriod" 0
Set-Reg "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection" "AllowTelemetry" 1

# Edge が更新のたびにデスクトップにショートカットを作るのを止める
Set-Reg "HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate" "CreateDesktopShortcutDefault" 0

# ============================================================
# 5. キーボード
# ============================================================
if ($Layout -ne "None") {
  $p = "HKLM:\SYSTEM\CurrentControlSet\Services\i8042prt\Parameters"
  if ($Layout -eq "US") {
    Set-Reg $p "LayerDriver JPN" "kbd101.dll" "String"
    Set-Reg $p "OverrideKeyboardIdentifier" "PCAT_101KEY" "String"
    Set-Reg $p "OverrideKeyboardSubtype" 0
  } else {
    Set-Reg $p "LayerDriver JPN" "kbd106.dll" "String"
    Set-Reg $p "OverrideKeyboardIdentifier" "PCAT_106KEY" "String"
    Set-Reg $p "OverrideKeyboardSubtype" 2
  }
}
$ScancodeKey = "HKLM:\SYSTEM\CurrentControlSet\Control\Keyboard Layout"
if ($CapsToCtrl) {
  $map = [byte[]](0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0x1D, 0, 0x3A, 0, 0, 0, 0, 0)   # Caps Lock → Ctrl
  Set-Reg $ScancodeKey "Scancode Map" $map "Binary"
} else {
  Remove-ItemProperty $ScancodeKey "Scancode Map" -ErrorAction SilentlyContinue
}

# 無変換 -> IME オフ, 変換 -> IME オン (AutoHotkey) をサインイン時に起動する.
# Google 日本語入力では, 直接入力のときの無変換がアプリに渡ってしまい,
# ターミナルでは NUL 文字 (PowerShell では "@") になるため, キーごと横取りする.
# ime.ahk は chezmoi がこのスクリプトの後で配置するので, 初回は再起動後から動く.
$ahkExe = @(
  "$env:ProgramFiles\AutoHotkey\v2\AutoHotkey64.exe"
  "$env:LOCALAPPDATA\Programs\AutoHotkey\v2\AutoHotkey64.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($ahkExe) {
  $ahkFile = "$env:USERPROFILE\.config\autohotkey\ime.ahk"
  Set-Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" "ime-ahk" "`"$ahkExe`" `"$ahkFile`"" "String"
} else {
  Write-Warning "AutoHotkey64.exe が見つからないため、ime.ahk の自動起動を登録していません"
}

# ============================================================
# 6. WSL（本体が無ければ一緒に入る。初回は再起動が要る）
#    ユーザー名とパスワードは、初めて起動したときに聞かれる
# ============================================================
if ($WslDistro -ne "None") {
  $env:WSL_UTF8 = "1"  # wsl.exe の出力を UTF-16 ではなく UTF-8 にする
  $registered = @(wsl.exe --list --quiet 2>$null | ForEach-Object { $_.Trim() })
  if ($registered -notcontains $WslDistro) {
    Write-Host "WSL $WslDistro" -ForegroundColor Cyan
    wsl.exe --install $WslDistro --no-launch
    if ($LASTEXITCODE -ne 0) {
      Write-Warning "WSL の $WslDistro を入れられませんでした。再起動してから wsl.exe --install $WslDistro を実行してください"
    }
  }
}

# ============================================================
# 7. インストーラーが作ったデスクトップのショートカットを消す
# ============================================================
foreach ($d in @([Environment]::GetFolderPath("Desktop"), "$env:PUBLIC\Desktop")) {
  Get-ChildItem -Path $d -Filter *.lnk -ErrorAction SilentlyContinue | Remove-Item -Force
}

Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
Write-Host "`nWindows の初期設定が終わりました。キーボードと WSL の変更は再起動後に反映されます。"
Write-Host "ログ: $setupLog"
Stop-Transcript | Out-Null

# 管理者として別に開いたウィンドウは, 結果を読めるよう Enter を押すまで閉じない
if ($args -contains "-Elevated") {
  Read-Host "Enter で閉じる" | Out-Null
}
