# Waifu Terminal - optional: pi coding-agent theme (Catppuccin Mocha, tinted tool blocks)
# Only applied if ~/.pi/agent exists (pi installed). Hot-reloads on theme file edit.
$ErrorActionPreference = 'Stop'
$setupDir = Split-Path -Parent $MyInvocation.MyCommand.Path

$piAgent = Join-Path $env:USERPROFILE '.pi\agent'
if (-not (Test-Path $piAgent)) {
    Write-Output 'pi not detected (~/.pi/agent missing) - skipping theme'
    return
}
$themesDir = Join-Path $piAgent 'themes'
New-Item -ItemType Directory -Force -Path $themesDir | Out-Null
Copy-Item (Join-Path $setupDir '..\config\pi-theme.json') (Join-Path $themesDir 'catppuccin-mocha.json') -Force

$settingsPath = Join-Path $piAgent 'settings.json'
if (Test-Path $settingsPath) {
    $j = Get-Content $settingsPath -Raw | ConvertFrom-Json
    $j.theme = 'catppuccin-mocha'
    $out = $j | ConvertTo-Json -Depth 100
    [IO.File]::WriteAllText($settingsPath, $out, (New-Object System.Text.UTF8Encoding $false))
    Write-Output 'pi theme set to catppuccin-mocha (restart pi sessions to apply)'
} else {
    Write-Output "pi settings.json not found at $settingsPath - theme file copied, set theme manually"
}
