# Waifu Terminal - Windows Terminal appearance (idempotent)
# Applies Indigo Night scheme, font, acrylic, padding, tab theme, bg defaults.
# Does NOT touch profiles.list (30-setup-slots.ps1 owns that).
#
# RULES:
#  - write settings.json ATOMICALLY (tmp + Move-Item)
#  - WT custom themes are an ARRAY of objects with a name field, not a map
#  - this script must not edit profiles.list
param([string]$WtSettingsPath)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_lib.ps1')

$WtSettingsPath = Get-WtSettingsPath $WtSettingsPath
if (-not $WtSettingsPath) { throw 'Windows Terminal settings.json not found. Is Windows Terminal installed?' }
Write-Output "target: $WtSettingsPath"

$backup = "$WtSettingsPath.waifu-backup.json"
if (-not (Test-Path $backup)) { Copy-Item $WtSettingsPath $backup; Write-Output "backup: $backup" }

$pal = Get-WaifuPalette
$layout = Get-WaifuLayout
$json = Get-Content $WtSettingsPath -Raw -Encoding UTF8 | ConvertFrom-Json

$scheme = [pscustomobject][ordered]@{
    name                = 'Indigo Night'
    background          = $pal.ink
    foreground          = $pal.cotton
    cursorColor         = $pal.cursor
    selectionBackground = $pal.selection
    black               = $pal.black
    red                 = $pal.red
    green               = $pal.green
    yellow              = $pal.yellow
    blue                = $pal.blue
    purple              = $pal.purple
    cyan                = $pal.cyan
    white               = $pal.white
    brightBlack         = $pal.brightBlack
    brightRed           = $pal.brightRed
    brightGreen         = $pal.brightGreen
    brightYellow        = $pal.brightYellow
    brightBlue          = $pal.brightBlue
    brightPurple        = $pal.brightPurple
    brightCyan          = $pal.brightCyan
    brightWhite         = $pal.brightWhite
}
$schemes = @()
if ($json.schemes) { $schemes = @($json.schemes | Where-Object { $_.name -ne 'Indigo Night' -and $_.name -ne 'Catppuccin Mocha' }) }
$json.schemes = @($schemes + $scheme)

$profiles = $json.profiles
if (-not $profiles.defaults) { Set-WaifuProp $profiles 'defaults' ([pscustomobject]@{}) }
$d = $profiles.defaults

$font = $d.font
if (-not $font) { Set-WaifuProp $d 'font' ([pscustomobject]@{}); $font = $d.font }
Set-WaifuProp $font 'face' $layout.fontFace
Set-WaifuProp $font 'size' ([int]$layout.fontSize)
Set-WaifuProp $font 'features' ([pscustomobject][ordered]@{ calt = 1; liga = 1 })

Set-WaifuProp $d 'colorScheme' 'Indigo Night'
Set-WaifuProp $d 'opacity' ([int]$layout.windowOpacity)
Set-WaifuProp $d 'useAcrylic' $true
Set-WaifuProp $d 'padding' $layout.padding
Set-WaifuProp $d 'intenseTextStyle' 'bold'
Set-WaifuProp $d 'cursorShape' 'bar'
Set-WaifuProp $d 'adjustIndistinguishableColors' 'always'

# Character alpha is baked into the PNG. Do not double-fade with a 0.4 image opacity.
Set-WaifuProp $d 'backgroundImage' (Get-WaifuSlotPath 1 'a')
Set-WaifuProp $d 'backgroundImageOpacity' ([double]$layout.imageOpacity)
Set-WaifuProp $d 'backgroundImageStretchMode' 'uniform'
Set-WaifuProp $d 'backgroundImageAlignment' 'bottomRight'

$unfocus = [pscustomobject][ordered]@{
    opacity    = [int]$layout.unfocusedOpacity
    useAcrylic = $true
}
Set-WaifuProp $d 'unfocusedAppearance' $unfocus

# Active tab matches the terminal so the window reads as one piece of glass.
$wtTheme = [pscustomobject][ordered]@{
    name   = 'waifu-indigo'
    tab    = [pscustomobject][ordered]@{
        background           = $pal.ink
        unfocusedBackground  = $pal.inkDeep
    }
    tabRow = [pscustomobject][ordered]@{
        background          = $pal.inkDeep
        unfocusedBackground = $pal.inkDeep
    }
    window = [pscustomobject][ordered]@{
        applicationTheme = 'dark'
    }
}
$keep = @()
if ($json.themes) { $keep = @($json.themes | Where-Object { $_.name -ne 'waifu-indigo' -and $_.name -ne 'waifu-mocha' }) }
$json.themes = @($keep + $wtTheme)
Set-WaifuProp $json 'theme' 'waifu-indigo'
Set-WaifuProp $json 'useAcrylicInTabRow' $true
Set-WaifuProp $json 'showTabsInTitlebar' $true

$json.defaultProfile = (Get-WaifuSlotGuidList)[0]

Write-WtSettingsAtomic $json $WtSettingsPath
Write-Output 'WT settings updated (Indigo Night / font / acrylic / padding / tab theme / bg defaults)'
