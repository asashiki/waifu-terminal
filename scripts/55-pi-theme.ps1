# Optional: apply Indigo Night to the pi coding agent if ~/.pi/agent exists.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_lib.ps1')

$piAgent = Join-Path $env:USERPROFILE '.pi\agent'
if (-not (Test-Path $piAgent)) {
    Write-Output 'pi not detected (~/.pi/agent missing) - skipping theme'
    return
}
$themesDir = Join-Path $piAgent 'themes'
New-Item -ItemType Directory -Force -Path $themesDir | Out-Null
Copy-Item (Join-Path $script:WaifuConfigDir 'pi-theme.json') (Join-Path $themesDir 'indigo-night.json') -Force
$legacy = Join-Path $themesDir 'catppuccin-mocha.json'
if (Test-Path $legacy) { Remove-Item $legacy -Force -ErrorAction SilentlyContinue }

$settingsPath = Join-Path $piAgent 'settings.json'
if (Test-Path $settingsPath) {
    $j = Get-Content $settingsPath -Raw | ConvertFrom-Json
    $j.theme = 'indigo-night'
    $out = $j | ConvertTo-Json -Depth 100
    [IO.File]::WriteAllText($settingsPath, $out, (New-Object System.Text.UTF8Encoding $false))
    Write-Output 'pi theme set to indigo-night (restart pi sessions to apply)'
} else {
    Write-Output "pi settings.json not found at $settingsPath - theme file copied, set theme manually"
}
