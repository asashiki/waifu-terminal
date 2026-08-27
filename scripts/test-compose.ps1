# Visual + structural check for WaifuCompose. Not part of the install path.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_lib.ps1')

if (-not (Ensure-WaifuCompose)) { throw 'Add-Type WaifuCompose failed' }

$layout = Get-WaifuLayout
$palette = Get-WaifuPalette
$ink = $palette.ink.TrimStart('#')
$r = [Convert]::ToInt32($ink.Substring(0, 2), 16)
$g = [Convert]::ToInt32($ink.Substring(2, 2), 16)
$b = [Convert]::ToInt32($ink.Substring(4, 2), 16)

$sampleDir = Join-Path $script:WaifuRepoRoot 'wallpapers\samples'
$outDir = Join-Path (Get-WaifuDataDir) 'test'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

$files = Get-ChildItem -LiteralPath $sampleDir -File
if ($files.Count -eq 0) { throw 'no samples' }

Add-Type -AssemblyName System.Drawing
$report = @()
foreach ($f in $files) {
    $dst = Join-Path $outDir ($f.BaseName + '.png')
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $line = [WaifuCompose]::Render(
        $f.FullName, $dst,
        [int]$layout.canvasWidth, [int]$layout.canvasHeight,
        [double]$layout.charHeightFrac, [double]$layout.maxWidthFrac,
        [double]$layout.fadeStartFrac, [double]$layout.fadeEndFrac,
        [int]$layout.marginRight, [int]$layout.marginBottom,
        $r, $g, $b
    )
    $sw.Stop()
    if (-not (Test-Path $dst)) { throw "compose failed: $($f.Name)" }

    $bmp = [System.Drawing.Bitmap]::FromFile($dst)
    try {
        $leftClear = 0
        $leftTotal = 0
        $rightLive = 0
        $w = $bmp.Width; $h = $bmp.Height
        for ($y = 0; $y -lt $h; $y += 8) {
            for ($x = 0; $x -lt [int]($w * 0.40); $x += 8) {
                $leftTotal++
                if ($bmp.GetPixel($x, $y).A -lt 8) { $leftClear++ }
            }
            for ($x = [int]($w * 0.72); $x -lt $w; $x += 8) {
                if ($bmp.GetPixel($x, $y).A -gt 32) { $rightLive++ }
            }
        }
        $leftPct = [math]::Round(100.0 * $leftClear / [math]::Max(1, $leftTotal), 1)
        $okLeft = $leftPct -ge 95
        $okRight = $rightLive -ge 20
        $report += [pscustomobject]@{
            file = $f.Name
            ms = $sw.ElapsedMilliseconds
            palette = $line
            leftClearPct = $leftPct
            rightLive = $rightLive
            size = '{0}x{1}' -f $w, $h
            pass = ($okLeft -and $okRight -and $line)
        }
    } finally { $bmp.Dispose() }
}

$report | Format-Table -AutoSize | Out-String | Write-Output
$fail = @($report | Where-Object { -not $_.pass })
if ($fail.Count -gt 0) { throw "$($fail.Count) compose check(s) failed" }
Write-Output "ALL PASS  outputs: $outDir"
