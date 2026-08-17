# Waifu Terminal - wallpaper slot profiles (idempotent)
# Creates N PowerShell profiles, each with an independent background-image slot, so every new
# tab keeps its own wallpaper. New tabs rotate to the next slot (defaultProfile rotation).
#
# WT physical limit: backgroundImage is per-profile; all tabs of the SAME profile share one image.
# N slots = N simultaneously independent tab wallpapers.
#
# CRITICAL RULES:
#  - unfocusedAppearance.backgroundImage must be kept in sync with the profile backgroundImage
#    (otherwise focus/blur falls back to defaults and the image flickers to another picture)
#  - write settings.json ATOMICALLY
param(
    [string]$WtSettingsPath,
    [int]$SlotCount = 8
)

$ErrorActionPreference = 'Stop'
if (-not $WtSettingsPath) {
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'),
        (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\settings.json')
    )
    foreach ($p in $candidates) { if (Test-Path $p) { $WtSettingsPath = $p; break } }
}
if (-not $WtSettingsPath) { throw 'Windows Terminal settings.json not found' }

# stable GUIDs: slot 1 uses the well-known PowerShell 7 dynamic-profile GUID so they merge
$guids = @(
    '{574e775e-4f2a-5b96-ac1e-a2962a402336}',
    '{5f8a2c31-9e47-4b6a-a3d8-72c1f0e5b912}',
    '{8c3e7d15-2a49-4f9b-b6e4-19d8c7a3f526}',
    '{e7b9f4a2-6c18-4d3e-9a52-70f6b8d1c493}',
    '{3d6a8e0f-7b25-4c9d-84a1-5e9c2f7b6d38}',
    '{9f4c1b7e-5a83-4e6f-b2d9-38a5e1c9f740}',
    '{6b0d9c3a-1f56-4a8e-97c4-24e8b5f2a617}',
    '{c2e5f8a9-8d31-4b7c-a0f6-65b3d9e7c128}'
)
if ($SlotCount -gt $guids.Count) { $SlotCount = $guids.Count }
$guids = $guids[0..($SlotCount - 1)]

# locate pwsh for the profiles' commandline
$pwshExe = Join-Path $env:LOCALAPPDATA 'Programs\PowerShell\7\pwsh.exe'
if (-not (Test-Path $pwshExe)) { $pwshExe = 'C:\Program Files\PowerShell\7\pwsh.exe' }
if (-not (Test-Path $pwshExe)) { $pwshExe = 'pwsh.exe' }  # rely on PATH

$setupDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$manifest = Join-Path $setupDir 'wallpaper-slots.json'
[IO.File]::WriteAllText($manifest, (ConvertTo-Json $guids), (New-Object System.Text.UTF8Encoding $false))

$json = Get-Content $WtSettingsPath -Raw -Encoding UTF8 | ConvertFrom-Json

$others = @($json.profiles.list | Where-Object { $guids -notcontains $_.guid })
$newList = @($others)
for ($i = 0; $i -lt $guids.Count; $i++) {
    $n = $i + 1
    $name = if ($n -eq 1) { 'PowerShell' } else { "PowerShell $n" }
    $slotA = Join-Path $env:USERPROFILE ("Pictures\wt-slot-$n-a.png")
    $entry = [pscustomobject][ordered]@{
        guid              = $guids[$i]
        name              = $name
        commandline       = $pwshExe
        startingDirectory = '%USERPROFILE%'
        icon              = 'ms-appx:///ProfileIcons/pwsh.png'
        hidden            = $false
        backgroundImage   = $slotA
        unfocusedAppearance = [pscustomobject][ordered]@{
            opacity         = 65
            useAcrylic      = $true
            backgroundImage = $slotA
        }
    }
    # keep existing randomized image if the profile already exists (idempotent, no resets)
    $existing = @($json.profiles.list | Where-Object { $_.guid -eq $guids[$i] })[0]
    if ($existing -and $existing.backgroundImage) {
        $entry.backgroundImage = $existing.backgroundImage
        $entry.unfocusedAppearance.backgroundImage = $existing.backgroundImage
    }
    $newList += $entry
}
$json.profiles.list = $newList
$json.defaultProfile = $guids[0]

# ATOMIC write
$out = $json | ConvertTo-Json -Depth 100
$tmpFile = "$WtSettingsPath.tmp"
[IO.File]::WriteAllText($tmpFile, $out, (New-Object System.Text.UTF8Encoding $false))
Move-Item -LiteralPath $tmpFile -Destination $WtSettingsPath -Force
Write-Output "registered $SlotCount wallpaper slot profiles; defaultProfile -> slot 1"
