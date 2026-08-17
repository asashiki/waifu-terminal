# Waifu Terminal - PowerShell 7 profile (idempotent marker block)
# Sets up: Oh My Posh (mocha-plus theme), Terminal-Icons, PSReadLine prediction+colors,
#          zoxide, fastfetch-once-per-tab, random wallpaper per tab.
# The block between BEGIN/END markers is removed and re-added on every run (no duplicates).
$ErrorActionPreference = 'Stop'

$setupDir = Split-Path -Parent $MyInvocation.MyCommand.Path

# PS7 profile location (handles OneDrive-redirected Documents)
$docs = [Environment]::GetFolderPath('MyDocuments')
if (-not $docs) { $docs = Join-Path $env:USERPROFILE 'Documents' }
$profileDir = Join-Path $docs 'PowerShell'
$profilePath = Join-Path $profileDir 'Microsoft.PowerShell_profile.ps1'
New-Item -ItemType Directory -Force -Path $profileDir | Out-Null

# backup once
$backup = "$profilePath.waifu-backup.ps1"
if ((Test-Path $profilePath) -and -not (Test-Path $backup)) {
    Copy-Item $profilePath $backup
    Write-Output "backup: $backup"
}

# copy theme configs to a stable location
$ompDir = Join-Path $env:USERPROFILE '.config\oh-my-posh'
New-Item -ItemType Directory -Force -Path $ompDir | Out-Null
Copy-Item (Join-Path $setupDir '..\config\mocha-plus.omp.json') $ompDir -Force
$ffDir = Join-Path $env:USERPROFILE '.config\fastfetch'
New-Item -ItemType Directory -Force -Path $ffDir | Out-Null
Copy-Item (Join-Path $setupDir '..\config\fastfetch-config.jsonc') (Join-Path $ffDir 'config.jsonc') -Force
Write-Output 'theme configs copied to ~/.config'

$wpScript = Join-Path $setupDir '50-random-wallpaper.ps1'

$block = @"
# ==== waifu-terminal BEGIN ====
# --- Oh My Posh: mocha-plus (fallback chain) ---
`$ompPlus = Join-Path `$env:USERPROFILE '.config\oh-my-posh\mocha-plus.omp.json'
if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    if (Test-Path `$ompPlus) {
        oh-my-posh init pwsh --config `$ompPlus | Invoke-Expression
    } else {
        oh-my-posh init pwsh | Invoke-Expression
    }
}

# --- Terminal-Icons ---
if (Get-Module -ListAvailable -Name Terminal-Icons) {
    Import-Module Terminal-Icons
}

# --- PSReadLine: history prediction + Catppuccin Mocha syntax colors ---
if (`$host.Name -eq 'ConsoleHost' -and -not [Console]::IsOutputRedirected) {
    Set-PSReadLineOption -PredictionSource History -PredictionViewStyle ListView -EditMode Windows -HistoryNoDuplicates
    Set-PSReadLineOption -Colors @{
        Command          = '#89B4FA'
        Parameter        = '#F9E2AF'
        Operator         = '#94E2D5'
        Variable         = '#F5C2E7'
        String           = '#A6E3A1'
        Number           = '#FAB387'
        Comment          = '#6C7086'
        Keyword          = '#CBA6F7'
        Error            = '#F38BA8'
        Selection        = "`e[48;2;88;91;112m"
        InlinePrediction = "`e[38;2;108;112;134m"
    }
}

# --- zoxide: z command ---
if (Get-Command zoxide -ErrorAction SilentlyContinue) {
    Invoke-Expression (& { (zoxide init powershell | Out-String) })
}

# --- random anime wallpaper per new tab (independent per slot profile) ---
if (`$env:WT_SESSION) {
    `$wp = '$wpScript'
    if (Test-Path `$wp) { & `$wp }
}

# --- fastfetch: once per new WT window/tab ---
if ((`$env:TERM_PROGRAM -eq 'WindowsTerminal' -or `$env:WT_SESSION) -and [Environment]::UserInteractive -and -not `$env:WAIFU_FF) {
    `$env:WAIFU_FF = '1'
    if (Get-Command fastfetch -ErrorAction SilentlyContinue) { fastfetch }
}
# ==== waifu-terminal END ====
"@

# remove old block (regex without ^$ anchors - CRLF safety), then append fresh
$content = ''
if (Test-Path $profilePath) { $content = Get-Content $profilePath -Raw }
$pattern = '(?s)# ==== waifu-terminal BEGIN ====.*?# ==== waifu-terminal END ====(\r?\n)?'
$content = $content -replace $pattern, ''
$content = $content.TrimEnd() + "`r`n`r`n" + $block + "`r`n"
[IO.File]::WriteAllText($profilePath, $content, (New-Object System.Text.UTF8Encoding $false))
Write-Output "profile updated: $profilePath"
