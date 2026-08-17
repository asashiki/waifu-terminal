# Waifu Terminal - random wallpaper engine (runs on every new tab via PS profile)
# Flow: detect own slot via WT_PROFILE_ID -> pick random image -> trim transparent edges ->
#       paste onto transparent 1030x643 canvas (character ~70% height, bottom-right) ->
#       alternate a/b slot files (value change forces WT image reload) ->
#       rotate defaultProfile to next slot (next tab gets an independent profile).
#
# CRITICAL RULES:
#  - WT only reloads the image when the backgroundImage VALUE changes -> a/b file alternation
#  - keep profile.unfocusedAppearance.backgroundImage in sync or focus flips the picture
#  - ATOMIC settings write; hold a global mutex so simultaneous tabs don't corrupt the file
#  - PS5.1: NEVER wrap ConvertFrom-Json arrays in @() (creates array-of-array); cast [string[]] instead
$ErrorActionPreference = 'Stop'

$setupDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$wallpaperDir = Join-Path $env:USERPROFILE 'Pictures\terminal-wallpapers'
$wtSettingsCandidates = @(
    (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'),
    (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\settings.json')
)
$manifestPath = Join-Path $setupDir 'wallpaper-slots.json'
$rotationFile = Join-Path $wallpaperDir '.rotation'
$cacheDir = Join-Path $env:TEMP 'waifu-wallpaper-cache'

function Get-TrimBounds([System.Drawing.Bitmap]$src) {
    $rect = New-Object System.Drawing.Rectangle(0, 0, $src.Width, $src.Height)
    $data = $src.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $bytes = New-Object byte[] ($data.Stride * $data.Height)
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $bytes, 0, $bytes.Length)
    $stride = $data.Stride
    $src.UnlockBits($data)
    $x0 = [int]::MaxValue; $x1 = -1; $y0 = [int]::MaxValue; $y1 = -1
    $step = 4
    for ($y = 0; $y -lt $src.Height; $y += $step) {
        $rowOff = $y * $stride
        for ($x = 0; $x -lt $src.Width; $x += $step) {
            if ($bytes[$rowOff + $x * 4 + 3] -gt 16) {
                if ($x -lt $x0) { $x0 = $x }
                if ($x -gt $x1) { $x1 = $x }
                if ($y -lt $y0) { $y0 = $y }
                if ($y -gt $y1) { $y1 = $y }
            }
        }
    }
    if ($x1 -lt 0) { return $null }
    return @($x0, $y0, $x1, $y1)
}

function Prepare-Image([string]$srcPath) {
    # returns cached canvas PNG: character trimmed, scaled to ~70% of a 1030x643 transparent canvas, bottom-right
    $f = Get-Item -LiteralPath $srcPath
    $keyStr = 'canvas1|{0}|{1}|{2}' -f $f.FullName, $f.Length, $f.LastWriteTimeUtc.Ticks
    $md5 = [System.Security.Cryptography.MD5]::Create()
    $hashBytes = $md5.ComputeHash([Text.Encoding]::UTF8.GetBytes($keyStr))
    $key = ([BitConverter]::ToString($hashBytes)).Replace('-', '').Substring(0, 16)
    $cached = Join-Path $cacheDir ($key + '.png')
    if (Test-Path $cached) { return $cached }

    $src = [System.Drawing.Bitmap]::FromFile($f.FullName)
    $bounds = Get-TrimBounds $src
    if ($bounds -eq $null) { $src.Dispose(); return $null }
    $x0 = [Math]::Max(0, $bounds[0] - 4); $y0 = [Math]::Max(0, $bounds[1] - 4)
    $x1 = [Math]::Min($src.Width - 1, $bounds[2] + 4); $y1 = [Math]::Min($src.Height - 1, $bounds[3] + 4)
    $w = $x1 - $x0 + 1; $h = $y1 - $y0 + 1

    # canvas 1030x643 fits common windows; character target height = 70% of canvas height.
    # uniform stretch fits the whole canvas to the window -> character scales with window size.
    $canvasW = 1030; $canvasH = 643
    $targetH = 450
    $scale = $targetH / $h
    if ($w * $scale -gt $canvasW) { $scale = $canvasW / $w }
    $tw = [int]($w * $scale); $th = [int]($h * $scale)

    $dst = New-Object System.Drawing.Bitmap($canvasW, $canvasH)
    $dst.SetResolution(96, 96)
    $g = [System.Drawing.Graphics]::FromImage($dst)
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $srcRect = New-Object System.Drawing.Rectangle($x0, $y0, $w, $h)
    $dstRect = New-Object System.Drawing.Rectangle(($canvasW - $tw), ($canvasH - $th), $tw, $th)
    $g.DrawImage($src, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
    $g.Dispose()
    $dst.Save($cached, [System.Drawing.Imaging.ImageFormat]::Png)
    $dst.Dispose()
    $src.Dispose()
    return $cached
}

try {
    if (-not $env:WT_PROFILE_ID) { return }
    if (-not (Test-Path $wallpaperDir)) { return }
    if (-not (Test-Path $manifestPath)) { return }
    Add-Type -AssemblyName System.Drawing
    New-Item -ItemType Directory -Force -Path $cacheDir | Out-Null

    $wtSettings = $null
    foreach ($p in $wtSettingsCandidates) { if (Test-Path $p) { $wtSettings = $p; break } }
    if (-not $wtSettings) { return }

    $slotGuids = Get-Content $manifestPath -Raw | ConvertFrom-Json
    $myIdx = [array]::IndexOf([string[]]$slotGuids, $env:WT_PROFILE_ID)
    if ($myIdx -lt 0) { return }

    $imgs = @(Get-ChildItem $wallpaperDir -File | Where-Object { $_.Extension -match '^\.(png|jpg|jpeg|bmp|gif)$' -and $_.Name -notmatch '^\.' })
    if ($imgs.Count -eq 0) { return }

    $lastFile = Join-Path $wallpaperDir '.last'
    $last = ''
    if (Test-Path $lastFile) { $last = (Get-Content $lastFile -Raw).Trim() }
    $pool = @($imgs | Where-Object { $_.Name -ne $last })
    if ($pool.Count -eq 0) { $pool = $imgs }
    $pick = Get-Random -InputObject $pool

    $prepared = Prepare-Image $pick.FullName
    if ($prepared -eq $null -or -not (Test-Path $prepared)) { return }

    $mutex = New-Object System.Threading.Mutex($false, 'Global\waifu-wallpaper')
    $acquired = $false
    try {
        $acquired = $mutex.WaitOne(5000)
        $json = Get-Content $wtSettings -Raw -Encoding UTF8 | ConvertFrom-Json
        $me = @($json.profiles.list | Where-Object { $_.guid -eq $env:WT_PROFILE_ID })[0]
        if ($me -eq $null) { return }

        $current = $me.backgroundImage
        $n = $myIdx + 1
        $slotA = Join-Path $env:USERPROFILE ("Pictures\wt-slot-$n-a.png")
        $slotB = Join-Path $env:USERPROFILE ("Pictures\wt-slot-$n-b.png")
        $target = if ($current -like '*-b.png') { $slotA } else { $slotB }
        Copy-Item $prepared $target -Force
        $me.backgroundImage = $target
        if ($me.unfocusedAppearance) {
            $me.unfocusedAppearance.backgroundImage = $target
        } else {
            $ua = [pscustomobject][ordered]@{ opacity = 65; useAcrylic = $true; backgroundImage = $target }
            $me | Add-Member -NotePropertyName unfocusedAppearance -NotePropertyValue $ua -Force
        }

        # rotate defaultProfile so the NEXT tab lands on a different slot profile
        $nextIdx = ($myIdx + 1) % $slotGuids.Count
        $json.defaultProfile = $slotGuids[$nextIdx]
        Set-Content -Path $rotationFile -Value $nextIdx -NoNewline -Encoding ASCII

        # ATOMIC write
        $out = $json | ConvertTo-Json -Depth 100
        $tmpFile = "$wtSettings.tmp"
        [IO.File]::WriteAllText($tmpFile, $out, (New-Object System.Text.UTF8Encoding $false))
        Move-Item -LiteralPath $tmpFile -Destination $wtSettings -Force

        Set-Content -Path $lastFile -Value $pick.Name -NoNewline -Encoding ASCII
        Write-Output "wallpaper: $($pick.Name)"
    } finally {
        if ($acquired) { $mutex.ReleaseMutex() | Out-Null }
        $mutex.Dispose()
    }
} catch {
    # never block shell startup on wallpaper errors
}
