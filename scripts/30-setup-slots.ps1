# Waifu Terminal - wallpaper slot profiles (idempotent)
# N clone profiles, each with its own backgroundImage, rotated via defaultProfile.
# Slots 2+ are hidden so the new-tab dropdown stays a single PowerShell entry.
#
# RULES:
#  - unfocusedAppearance.backgroundImage stays in sync with the profile image
#  - write settings.json ATOMICALLY
#  - this script owns profiles.list mutations for slot GUIDs
param(
    [string]$WtSettingsPath,
    [int]$SlotCount = 0
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_lib.ps1')

$WtSettingsPath = Get-WtSettingsPath $WtSettingsPath
if (-not $WtSettingsPath) { throw 'Windows Terminal settings.json not found' }

$guids = Get-WaifuSlotGuidList -Count $SlotCount
$layout = Get-WaifuLayout
Get-WaifuDataDir | Out-Null
Seed-WaifuWallpapers | Out-Null

$pwshExe = Join-Path $env:LOCALAPPDATA 'Programs\PowerShell\7\pwsh.exe'
if (-not (Test-Path $pwshExe)) { $pwshExe = 'C:\Program Files\PowerShell\7\pwsh.exe' }
if (-not (Test-Path $pwshExe)) { $pwshExe = 'pwsh.exe' }

$manifest = Join-Path $PSScriptRoot 'wallpaper-slots.json'
[IO.File]::WriteAllText($manifest, (ConvertTo-Json $guids), (New-Object System.Text.UTF8Encoding $false))
[IO.File]::WriteAllText((Join-Path (Get-WaifuDataDir) 'wallpaper-slots.json'), (ConvertTo-Json $guids), (New-Object System.Text.UTF8Encoding $false))

$json = Get-Content $WtSettingsPath -Raw -Encoding UTF8 | ConvertFrom-Json
$others = @($json.profiles.list | Where-Object { $guids -notcontains $_.guid })
$newList = @($others)
for ($i = 0; $i -lt $guids.Count; $i++) {
    $n = $i + 1
    $name = if ($n -eq 1) { 'PowerShell' } else { "PowerShell $n" }
    $slotA = Get-WaifuSlotPath $n 'a'
    $entry = [pscustomobject][ordered]@{
        guid                = $guids[$i]
        name                = $name
        commandline         = $pwshExe
        startingDirectory   = '%USERPROFILE%'
        icon                = 'ms-appx:///ProfileIcons/pwsh.png'
        hidden              = [bool]($n -ne 1)
        backgroundImage     = $slotA
        unfocusedAppearance = [pscustomobject][ordered]@{
            opacity         = [int]$layout.unfocusedOpacity
            useAcrylic      = $true
            backgroundImage = $slotA
        }
    }
    $existing = @($json.profiles.list | Where-Object { $_.guid -eq $guids[$i] })[0]
    if ($existing -and $existing.backgroundImage) {
        $entry.backgroundImage = $existing.backgroundImage
        $entry.unfocusedAppearance.backgroundImage = $existing.backgroundImage
    }
    $newList += $entry
}
$json.profiles.list = $newList
$json.defaultProfile = $guids[0]

Write-WtSettingsAtomic $json $WtSettingsPath
Write-Output "registered $($guids.Count) wallpaper slot profiles; slots 2+ hidden; defaultProfile -> slot 1"
