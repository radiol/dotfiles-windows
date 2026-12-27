# マシン全体に入っている winget の portable パッケージ (codex, fzf など) を, 管理者で更新する.
# 管理者でない winget upgrade --all では, HKLM に書けずに失敗する (0x80070005 Access is denied).
# topgrade の pre_commands から実行する. 失敗すると topgrade 全体が止まるので, exit code は常に 0 にする.
param(
  # 昇格した自分に渡す, 更新するパッケージの ID (カンマ区切り)
  [string]$UpgradeIds,
  # テストで差し替える
  [string]$UninstallKey = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall"
)

# 昇格した側: 更新だけを行う. 結果は呼び出し元が確かめる
if ($UpgradeIds) {
  foreach ($id in $UpgradeIds -split ",") {
    Write-Host $id -ForegroundColor Cyan
    winget upgrade -e --id $id --scope machine --silent --accept-package-agreements --accept-source-agreements
  }
  exit 0
}

function Test-Upgradable($Id) {
  # 更新が無くても exit code は 0 なので, 表の区切り線があるかで見分ける (表示言語によらない)
  [bool](winget list -e --id $Id --scope machine --upgrade-available --accept-source-agreements --disable-interactivity |
      Where-Object { $_ -match "^-{5,}" })
}

$ids = @(Get-ChildItem $UninstallKey | Get-ItemProperty |
    Where-Object { $_.WinGetPackageIdentifier -and $_.WinGetInstallerType -eq "portable" } |
    ForEach-Object WinGetPackageIdentifier |
    Where-Object { Test-Upgradable $_ })
if (-not $ids) {
  Write-Host "マシン全体の portable パッケージに更新はありません"
  exit 0
}

Write-Host "管理者で更新します: $($ids -join ', ')"
try {
  Start-Process powershell.exe -Verb RunAs -Wait -ErrorAction Stop `
    -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$PSCommandPath`"", "-UpgradeIds", ($ids -join ","))
} catch {
  Write-Warning "管理者で実行できなかったので, 更新しませんでした: $($_.Exception.Message)"
  exit 0
}

foreach ($id in $ids) {
  if (Test-Upgradable $id) { Write-Warning "$id を更新できませんでした (起動中なら終了してから, もう一度実行してください)" }
}
exit 0
