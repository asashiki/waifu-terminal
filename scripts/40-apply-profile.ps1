# Waifu Terminal - PowerShell 7 profile (idempotent marker block)
# Oh My Posh (indigo-night), Terminal-Icons, PSReadLine, zoxide, silent wallpaper, quiet fastfetch.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_lib.ps1')

$docs = [Environment]::GetFolderPath('MyDocuments')
if (-not $docs) { $docs = Join-Path $env:USERPROFILE 'Documents' }
$profileDir = Join-Path $docs 'PowerShell'
$profilePath = Join-Path $profileDir 'Microsoft.PowerShell_profile.ps1'
New-Item -ItemType Directory -Force -Path $profileDir | Out-Null

$backup = "$profilePath.waifu-backup.ps1"
if ((Test-Path $profilePath) -and -not (Test-Path $backup)) {
    Copy-Item $profilePath $backup
    Write-Output "backup: $backup"
}

$ompDir = Join-Path $env:USERPROFILE '.config\oh-my-posh'
New-Item -ItemType Directory -Force -Path $ompDir | Out-Null
Copy-Item (Join-Path $script:WaifuConfigDir 'indigo-night.omp.json') (Join-Path $ompDir 'indigo-night.omp.json') -Force
$legacy = Join-Path $ompDir 'mocha-plus.omp.json'
if (Test-Path $legacy) { Remove-Item $legacy -Force -ErrorAction SilentlyContinue }

$ffDir = Join-Path $env:USERPROFILE '.config\fastfetch'
New-Item -ItemType Directory -Force -Path $ffDir | Out-Null
Copy-Item (Join-Path $script:WaifuConfigDir 'fastfetch-config.jsonc') (Join-Path $ffDir 'config.jsonc') -Force
Write-Output 'theme configs copied to ~/.config'

$wpScript = Join-Path $PSScriptRoot '50-random-wallpaper.ps1'

$block = @"
# ==== waifu-terminal BEGIN ====
`$ompInk = Join-Path `$env:USERPROFILE '.config\oh-my-posh\indigo-night.omp.json'
if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    if (Test-Path `$ompInk) {
        oh-my-posh init pwsh --config `$ompInk | Invoke-Expression
    } else {
        oh-my-posh init pwsh | Invoke-Expression
    }
}

if (Get-Module -ListAvailable -Name Terminal-Icons) {
    Import-Module Terminal-Icons
}

if (`$host.Name -eq 'ConsoleHost' -and -not [Console]::IsOutputRedirected) {
    Set-PSReadLineOption -PredictionSource History -PredictionViewStyle InlineView -EditMode Windows -HistoryNoDuplicates
    Set-PSReadLineOption -Colors @{
        Command          = '#8FA4C4'
        Parameter        = '#C4A574'
        Operator         = '#6BA8A4'
        Variable         = '#A090B8'
        String           = '#7A9E8A'
        Number           = '#C4A574'
        Comment          = '#5C6B7A'
        Keyword          = '#A090B8'
        Error            = '#C45C6A'
        Selection        = "`e[48;2;42;58;84m"
        InlinePrediction = "`e[38;2;92;107;122m"
    }
}

if (Get-Command zoxide -ErrorAction SilentlyContinue) {
    Invoke-Expression (& { (zoxide init powershell | Out-String) })
}

function waifu {
    param([ValidateSet('reroll','status')][string]`$Action = 'reroll')
    `$wp = '$wpScript'
    `$last = Join-Path `$env:LOCALAPPDATA 'waifu-terminal\state\last'
    if (`$Action -eq 'status') {
        if (Test-Path `$last) { Get-Content `$last -Raw } else { 'no wallpaper yet' }
        return
    }
    if (Test-Path `$wp) { & `$wp }
}

if (`$env:WT_SESSION) {
    `$wp = '$wpScript'
    if (Test-Path `$wp) { & `$wp | Out-Null }
}

if ((`$env:TERM_PROGRAM -eq 'WindowsTerminal' -or `$env:WT_SESSION) -and [Environment]::UserInteractive -and -not `$env:WAIFU_FF) {
    `$env:WAIFU_FF = '1'
    if (Get-Command fastfetch -ErrorAction SilentlyContinue) { fastfetch }
}
# ==== waifu-terminal END ====
"@

$content = ''
if (Test-Path $profilePath) { $content = Get-Content $profilePath -Raw }
$pattern = '(?s)# ==== waifu-terminal BEGIN ====.*?# ==== waifu-terminal END ====(\r?\n)?'
$content = $content -replace $pattern, ''
$content = $content.TrimEnd() + "`r`n`r`n" + $block + "`r`n"
[IO.File]::WriteAllText($profilePath, $content, (New-Object System.Text.UTF8Encoding $false))
Write-Output "profile updated: $profilePath"

$seeded = Seed-WaifuWallpapers
Write-Output "wallpapers ready: $seeded file(s) in $script:WaifuWallpaperDir"
