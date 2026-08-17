# Waifu Terminal - uninstall / rollback
# Restores WT settings + PS profile backups created by the setup scripts,
# removes slot profiles and generated files. Does NOT uninstall components
# (see notes at the bottom for manual component removal).
$ErrorActionPreference = 'Continue'

$wtCandidates = @(
    (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'),
    (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\settings.json')
)
$wt = $null
foreach ($p in $wtCandidates) { if (Test-Path $p) { $wt = $p; break } }

if ($wt) {
    $backup = "$wt.waifu-backup.json"
    if (Test-Path $backup) {
        Copy-Item $backup $wt -Force
        Write-Output "WT settings restored from backup"
    } else {
        # no backup: surgically remove waifu additions
        $j = Get-Content $wt -Raw | ConvertFrom-Json
        $slotGuidFile = Join-Path $PSScriptRoot 'wallpaper-slots.json'
        $guids = @()
        if (Test-Path $slotGuidFile) { $guids = Get-Content $slotGuidFile -Raw | ConvertFrom-Json }
        $j.profiles.list = @($j.profiles.list | Where-Object { $guids -notcontains $_.guid })
        if ($j.theme -eq 'waifu-mocha') { $j.theme = 'dark' }
        $out = $j | ConvertTo-Json -Depth 100
        [IO.File]::WriteAllText("$wt.tmp", $out, (New-Object System.Text.UTF8Encoding $false))
        Move-Item "$wt.tmp" $wt -Force
        Write-Output "WT settings cleaned (no backup found)"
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
Write-Output 'generated slot images + cache removed'

Write-Output @'

Manual component removal (optional):
  winget uninstall JanDeDobbeleer.OhMyPosh
  winget uninstall Fastfetch-cli.Fastfetch ; or delete %LOCALAPPDATA%\Programs\fastfetch
  winget uninstall ajeetdsouza.zoxide     ; or delete %LOCALAPPDATA%\Programs\zoxide
  PowerShell 7: delete %LOCALAPPDATA%\Programs\PowerShell (or winget uninstall Microsoft.PowerShell)
  Font: Settings > Personalization > Fonts > uninstall "CaskaydiaCove NF"
  Module: delete Documents\PowerShell\Modules\Terminal-Icons
  pi theme: delete ~/.pi/agent/themes/catppuccin-mocha.json
'@
