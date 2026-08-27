# Restore WT settings + PS profile backups, remove slot profiles and generated files.
$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot '_lib.ps1')

$wt = Get-WtSettingsPath
if ($wt) {
    $backup = "$wt.waifu-backup.json"
    if (Test-Path $backup) {
        Copy-Item $backup $wt -Force
        Write-Output 'WT settings restored from backup'
    } else {
        $j = Get-Content $wt -Raw | ConvertFrom-Json
        $slotGuidFile = Join-Path $PSScriptRoot 'wallpaper-slots.json'
        $guids = @()
        if (Test-Path $slotGuidFile) { $guids = Get-Content $slotGuidFile -Raw | ConvertFrom-Json }
        $j.profiles.list = @($j.profiles.list | Where-Object { $guids -notcontains $_.guid })
        if ($j.theme -eq 'waifu-indigo' -or $j.theme -eq 'waifu-mocha') { $j.theme = 'dark' }
        Write-WtSettingsAtomic $j $wt
        Write-Output 'WT settings cleaned (no backup found)'
    }
}

$docs = [Environment]::GetFolderPath('MyDocuments')
$prof = Join-Path $docs 'PowerShell\Microsoft.PowerShell_profile.ps1'
if (Test-Path $prof) {
    $backup = "$prof.waifu-backup.ps1"
    if (Test-Path $backup) {
        Copy-Item $backup $prof -Force
        Write-Output 'profile restored from backup'
    } else {
        $content = Get-Content $prof -Raw
        $pattern = '(?s)# ==== waifu-terminal BEGIN ====.*?# ==== waifu-terminal END ====(\r?\n)?'
        $content = $content -replace $pattern, ''
        [IO.File]::WriteAllText($prof, $content, (New-Object System.Text.UTF8Encoding $false))
        Write-Output 'waifu block removed from profile'
    }
}

Remove-Item (Join-Path $env:USERPROFILE 'Pictures\wt-slot-*.png') -Force -ErrorAction SilentlyContinue
Remove-Item (Join-Path $env:TEMP 'waifu-wallpaper-cache') -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item (Join-Path $env:LOCALAPPDATA 'waifu-terminal') -Recurse -Force -ErrorAction SilentlyContinue
Write-Output 'generated slot images + cache removed'

Write-Output @'

Manual component removal (optional):
  winget uninstall JanDeDobbeleer.OhMyPosh
  winget uninstall Fastfetch-cli.Fastfetch ; or delete %LOCALAPPDATA%\Programs\fastfetch
  winget uninstall ajeetdsouza.zoxide     ; or delete %LOCALAPPDATA%\Programs\zoxide
  PowerShell 7: delete %LOCALAPPDATA%\Programs\PowerShell (or winget uninstall Microsoft.PowerShell)
  Font: Settings > Personalization > Fonts > uninstall "CaskaydiaCove NF"
  Module: delete Documents\PowerShell\Modules\Terminal-Icons
  pi theme: delete ~/.pi/agent/themes/indigo-night.json
'@
