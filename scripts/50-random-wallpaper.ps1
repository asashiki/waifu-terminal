# Waifu Terminal - random wallpaper engine (runs on every new tab via PS profile)
# Pick from a shuffle bag -> compose onto a transparent canvas (text column kept clear)
# -> a/b path flip so WT reloads -> rotate defaultProfile to the next slot.
#
# RULES:
#  - WT reloads a background only when the path VALUE changes (a.png / b.png)
#  - keep unfocusedAppearance.backgroundImage in sync or focus flips the picture
#  - ATOMIC settings write under a mutex
#  - never throw into the profile (startup must stay silent)
param(
    [switch]$VerboseLog
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_lib.ps1')

function Get-WaifuCacheKey {
    param($File, $Layout)
    $ink = (Get-WaifuPalette).ink
    $keyStr = 'v{0}|{1}|{2}|{3}|{4}x{5}|{6}|{7}|{8}|{9}|{10}|{11}|{12}' -f @(
        $Layout.version,
        $File.FullName,
        $File.Length,
        $File.LastWriteTimeUtc.Ticks,
        [int]$Layout.canvasWidth,
        [int]$Layout.canvasHeight,
        $Layout.charHeightFrac,
        $Layout.maxWidthFrac,
        $Layout.fadeStartFrac,
        $Layout.fadeEndFrac,
        $Layout.marginRight,
        $Layout.marginBottom,
        $ink
    )
    $md5 = [System.Security.Cryptography.MD5]::Create()
    try {
        $hashBytes = $md5.ComputeHash([Text.Encoding]::UTF8.GetBytes($keyStr))
        return (([BitConverter]::ToString($hashBytes)).Replace('-', '').Substring(0, 16))
    } finally { $md5.Dispose() }
}

function Invoke-WaifuCompose {
    param([string]$Src, [string]$Dst, $Layout, $Palette)
    if (-not (Ensure-WaifuCompose)) { return $null }
    $ink = $Palette.ink.TrimStart('#')
    $r = [Convert]::ToInt32($ink.Substring(0, 2), 16)
    $g = [Convert]::ToInt32($ink.Substring(2, 2), 16)
    $b = [Convert]::ToInt32($ink.Substring(4, 2), 16)
    $dir = Split-Path $Dst -Parent
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    return [WaifuCompose]::Render(
        $Src, $Dst,
        [int]$Layout.canvasWidth, [int]$Layout.canvasHeight,
        [double]$Layout.charHeightFrac, [double]$Layout.maxWidthFrac,
        [double]$Layout.fadeStartFrac, [double]$Layout.fadeEndFrac,
        [int]$Layout.marginRight, [int]$Layout.marginBottom,
        $r, $g, $b
    )
}

function Get-PreparedWallpaper {
    param($File, $Layout, $Palette)
    $data = Get-WaifuDataDir
    $key = Get-WaifuCacheKey $File $Layout
    $cached = Join-Path $data "cache\$key.png"
    $palFile = Join-Path $data "cache\$key.pal"
    if ((Test-Path $cached) -and (Test-Path $palFile)) {
        return @{ Path = $cached; Palette = (Get-Content $palFile -Raw).Trim() }
    }
    $line = Invoke-WaifuCompose -Src $File.FullName -Dst $cached -Layout $Layout -Palette $Palette
    if (-not $line -or -not (Test-Path $cached)) { return $null }
    Set-Content -Path $palFile -Value $line -NoNewline -Encoding ASCII
    return @{ Path = $cached; Palette = $line }
}

function Get-ShufflePick {
    param($Files, [string]$StateDir, [string[]]$AvoidNames)
    $names = @($Files | ForEach-Object { $_.Name })
    $bagFile = Join-Path $StateDir 'bag.txt'
    $bag = @()
    if (Test-Path $bagFile) {
        $bag = @(Get-Content $bagFile | Where-Object { $_ -and ($names -contains $_) })
    }
    if ($bag.Count -eq 0) {
        if ($names.Count -eq 1) { $bag = @($names[0]) }
        else { $bag = @($names | Get-Random -Count $names.Count) }
    }
    $pickName = $null
    foreach ($n in $bag) {
        if ($AvoidNames -notcontains $n) { $pickName = $n; break }
    }
    if (-not $pickName) { $pickName = $bag[0] }
    $bag = @($bag | Where-Object { $_ -ne $pickName })
    if ($bag.Count -eq 0) {
        $rest = @($names | Where-Object { $_ -ne $pickName })
        if ($rest.Count -gt 0) { $bag = @($rest | Get-Random -Count $rest.Count) }
    }
    Set-Content -Path $bagFile -Value ($bag -join "`n") -Encoding ASCII
    return ($Files | Where-Object { $_.Name -eq $pickName } | Select-Object -First 1)
}

function Write-WaifuLog([string]$Msg) {
    if ($VerboseLog -or $env:WAIFU_DEBUG) { Write-Output $Msg }
}

try {
    if (-not $env:WT_PROFILE_ID -and -not $VerboseLog) { return }
    $wallpaperDir = $script:WaifuWallpaperDir
    if (-not (Test-Path $wallpaperDir)) { Seed-WaifuWallpapers | Out-Null }
    if (-not (Test-Path $wallpaperDir)) { return }

    $manifestPath = Join-Path $PSScriptRoot 'wallpaper-slots.json'
    if (-not (Test-Path $manifestPath)) { $manifestPath = Join-Path (Get-WaifuDataDir) 'wallpaper-slots.json' }
    if (-not (Test-Path $manifestPath)) { return }

    $wtSettings = Get-WtSettingsPath
    if (-not $wtSettings) { return }

    if (-not (Ensure-WaifuCompose)) { return }

    $layout = Get-WaifuLayout
    $palette = Get-WaifuPalette
    $data = Get-WaifuDataDir
    $stateDir = Join-Path $data 'state'

    $slotGuids = Get-Content $manifestPath -Raw | ConvertFrom-Json
    $myIdx = 0
    if ($env:WT_PROFILE_ID) {
        $myIdx = [array]::IndexOf([string[]]$slotGuids, $env:WT_PROFILE_ID)
        if ($myIdx -lt 0) { return }
    }

    $imgs = Get-WaifuImageFiles $wallpaperDir
    if ($imgs.Count -eq 0) {
        Seed-WaifuWallpapers | Out-Null
        $imgs = Get-WaifuImageFiles $wallpaperDir
    }
    if ($imgs.Count -eq 0) { return }

    $liveFile = Join-Path $stateDir 'live.json'
    $liveMap = $null
    if (Test-Path $liveFile) {
        try { $liveMap = Get-Content $liveFile -Raw | ConvertFrom-Json } catch { $liveMap = $null }
    }
    $avoid = @()
    if ($liveMap) {
        $liveMap.PSObject.Properties | ForEach-Object {
            if ($_.Name -ne $env:WT_PROFILE_ID -and $_.Value) { $avoid += $_.Value }
        }
    }

    $pick = Get-ShufflePick -Files $imgs -StateDir $stateDir -AvoidNames $avoid
    if (-not $pick) { return }

    $prepared = Get-PreparedWallpaper -File $pick -Layout $layout -Palette $palette
    if (-not $prepared) { return }

    $mutex = New-Object System.Threading.Mutex($false, 'Global\waifu-wallpaper')
    $acquired = $false
    try {
        $acquired = $mutex.WaitOne(2000)
        if (-not $acquired) { return }

        $json = Get-Content $wtSettings -Raw -Encoding UTF8 | ConvertFrom-Json
        $me = $null
        if ($env:WT_PROFILE_ID) {
            $me = @($json.profiles.list | Where-Object { $_.guid -eq $env:WT_PROFILE_ID })[0]
        }
        if ($me -eq $null) { return }

        $current = $me.backgroundImage
        $n = $myIdx + 1
        $slotA = Get-WaifuSlotPath $n 'a'
        $slotB = Get-WaifuSlotPath $n 'b'
        $target = if ($current -like '*-b.png') { $slotA } else { $slotB }
        Copy-Item -LiteralPath $prepared.Path -Destination $target -Force
        $me.backgroundImage = $target
        if ($me.unfocusedAppearance) {
            $me.unfocusedAppearance.backgroundImage = $target
            if ($layout.unfocusedOpacity) { Set-WaifuProp $me.unfocusedAppearance 'opacity' ([int]$layout.unfocusedOpacity) }
        } else {
            $ua = [pscustomobject][ordered]@{
                opacity         = [int]$layout.unfocusedOpacity
                useAcrylic      = $true
                backgroundImage = $target
            }
            $me | Add-Member -NotePropertyName unfocusedAppearance -NotePropertyValue $ua -Force
        }

        $parsed = ConvertFrom-WaifuPaletteLine $prepared.Palette
        if ($parsed['cursor']) { Set-WaifuProp $me 'cursorColor' $parsed['cursor'] }
        if ($parsed['selection']) { Set-WaifuProp $me 'selectionBackground' $parsed['selection'] }

        $nextIdx = ($myIdx + 1) % ([string[]]$slotGuids).Count
        $json.defaultProfile = $slotGuids[$nextIdx]
        Set-Content -Path (Join-Path $stateDir 'rotation') -Value $nextIdx -NoNewline -Encoding ASCII

        Write-WtSettingsAtomic $json $wtSettings

        if (-not $liveMap) { $liveMap = [pscustomobject]@{} }
        Set-WaifuProp $liveMap $env:WT_PROFILE_ID $pick.Name
        $liveOut = $liveMap | ConvertTo-Json -Depth 5
        [IO.File]::WriteAllText($liveFile, $liveOut, (New-Object System.Text.UTF8Encoding $false))
        Set-Content -Path (Join-Path $stateDir 'last') -Value $pick.Name -NoNewline -Encoding ASCII
        Write-WaifuLog "wallpaper: $($pick.Name)"
    } finally {
        if ($acquired) { $mutex.ReleaseMutex() | Out-Null }
        $mutex.Dispose()
    }
} catch {
    Write-WaifuLog "wallpaper error: $($_.Exception.Message)"
}
