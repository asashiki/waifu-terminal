# Compose every wallpaper into the cache so the first new tabs do not hitch.
$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot '_lib.ps1')

if (-not (Ensure-WaifuCompose)) { throw 'WaifuCompose failed to compile (System.Drawing missing?)' }

Seed-WaifuWallpapers | Out-Null
$layout = Get-WaifuLayout
$palette = Get-WaifuPalette
$imgs = Get-WaifuImageFiles
if ($imgs.Count -eq 0) {
    Write-Output 'no wallpapers to prewarm'
    return
}

$ok = 0
foreach ($f in $imgs) {
    $keyStr = 'prewarm'
    $wp = Join-Path $PSScriptRoot '50-random-wallpaper.ps1'
    # Call the same compose path by dot-sourcing helpers already in 50 via a tiny inline copy:
    $ink = $palette.ink.TrimStart('#')
    $r = [Convert]::ToInt32($ink.Substring(0, 2), 16)
    $g = [Convert]::ToInt32($ink.Substring(2, 2), 16)
    $b = [Convert]::ToInt32($ink.Substring(4, 2), 16)
    $md5 = [System.Security.Cryptography.MD5]::Create()
    $blob = 'v{0}|{1}|{2}|{3}|{4}x{5}|{6}|{7}|{8}|{9}|{10}|{11}|{12}' -f @(
        $layout.version, $f.FullName, $f.Length, $f.LastWriteTimeUtc.Ticks,
        [int]$layout.canvasWidth, [int]$layout.canvasHeight,
        $layout.charHeightFrac, $layout.maxWidthFrac,
        $layout.fadeStartFrac, $layout.fadeEndFrac,
        $layout.marginRight, $layout.marginBottom, $palette.ink
    )
    $hash = (([BitConverter]::ToString($md5.ComputeHash([Text.Encoding]::UTF8.GetBytes($blob)))).Replace('-', '').Substring(0, 16))
    $md5.Dispose()
    $data = Get-WaifuDataDir
    $cached = Join-Path $data "cache\$hash.png"
    $palFile = Join-Path $data "cache\$hash.pal"
    if ((Test-Path $cached) -and (Test-Path $palFile)) {
        Write-Output "cached  $($f.Name)"
        $ok++
        continue
    }
    $line = [WaifuCompose]::Render(
        $f.FullName, $cached,
        [int]$layout.canvasWidth, [int]$layout.canvasHeight,
        [double]$layout.charHeightFrac, [double]$layout.maxWidthFrac,
        [double]$layout.fadeStartFrac, [double]$layout.fadeEndFrac,
        [int]$layout.marginRight, [int]$layout.marginBottom,
        $r, $g, $b
    )
    if ($line -and (Test-Path $cached)) {
        Set-Content -Path $palFile -Value $line -NoNewline -Encoding ASCII
        Write-Output "composed $($f.Name)  $line"
        $ok++
    } else {
        Write-Output "FAILED   $($f.Name)"
    }
}
Write-Output "prewarm $ok / $($imgs.Count)"

# Prime each slot so the first tabs already have pictures.
$manifest = Join-Path $PSScriptRoot 'wallpaper-slots.json'
$wp = Join-Path $PSScriptRoot '50-random-wallpaper.ps1'
if ((Test-Path $manifest) -and (Test-Path $wp)) {
    $guids = Get-Content $manifest -Raw | ConvertFrom-Json
    $i = 0
    foreach ($g in $guids) {
        $env:WT_PROFILE_ID = $g
        & $wp
        $i++
    }
    Write-Output "primed $i slot(s)"
}
