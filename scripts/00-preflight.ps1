# Waifu Terminal - preflight checks (safe to re-run)
# Detects: Windows version, Windows Terminal, PowerShell, encoding, network, existing components
$ErrorActionPreference = 'Continue'
Write-Output '=== Waifu Terminal Preflight (Indigo Night) ==='

# 1. Windows version
$os = [System.Environment]::OSVersion.Version
Write-Output ("Windows: {0} (need 10+)" -f $os)
if ($os.Major -lt 10) { Write-Output 'WARN: Windows 10+ required' }

# 2. Windows Terminal settings path (Store vs unpackaged)
$wtPaths = @(
    (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'),
    (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\settings.json'),
    (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json')
)
$wtSettings = $null
foreach ($p in $wtPaths) { if (Test-Path $p) { $wtSettings = $p; break } }
if ($wtSettings) {
    Write-Output ("WT settings: $wtSettings")
} else {
    Write-Output 'WARN: Windows Terminal not found. Install it first: winget install Microsoft.WindowsTerminal'
}

# 3. PowerShell 7
$pwshCandidates = @(
    (Join-Path $env:LOCALAPPDATA 'Programs\PowerShell\7\pwsh.exe'),
    'C:\Program Files\PowerShell\7\pwsh.exe'
)
$pwshPath = $null
foreach ($p in $pwshCandidates) { if (Test-Path $p) { $pwshPath = $p; break } }
if (-not $pwshPath) { $cmd = Get-Command pwsh -ErrorAction SilentlyContinue; if ($cmd) { $pwshPath = $cmd.Source } }
Write-Output ("PowerShell 7: " + $(if ($pwshPath) { $pwshPath } else { 'NOT INSTALLED (10-install.ps1 will install)' }))

# 4. Components on PATH
foreach ($tool in @('oh-my-posh', 'fastfetch', 'zoxide')) {
    $c = Get-Command $tool -ErrorAction SilentlyContinue
    Write-Output ("$tool : " + $(if ($c) { $c.Source } else { 'missing (installer will handle)' }))
}

# 5. Fonts
$fontReg = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts' -ErrorAction SilentlyContinue
$hasFont = $fontReg.PSObject.Properties | Where-Object { $_.Name -like 'CaskaydiaCove*' }
Write-Output ("CaskaydiaCove NF font: " + $(if ($hasFont) { 'installed' } else { 'missing (installer will install per-user)' }))

# 6. Network probes (GitHub direct, jsdelivr fallback)
foreach ($u in @('https://github.com', 'https://cdn.jsdelivr.net')) {
    try {
        $r = Invoke-WebRequest -Uri $u -Method Head -UseBasicParsing -TimeoutSec 10
        Write-Output ("net ${u}: OK")
    } catch { Write-Output ("net ${u}: BLOCKED/SLOW (scripts have fallbacks)") }
}

# 7. Documents folder (profile target; may be OneDrive-redirected)
$docs = [Environment]::GetFolderPath('MyDocuments')
Write-Output ("Documents: $docs")

# 8. Wallpaper source dir
$wp = Join-Path $env:USERPROFILE 'Pictures\terminal-wallpapers'
Write-Output ("wallpapers dir: $wp -> " + $(if (Test-Path $wp) { "{0} files" -f @(Get-ChildItem $wp -File -ErrorAction SilentlyContinue).Count } else { 'not created yet (samples seed on setup)' }))

$data = Join-Path $env:LOCALAPPDATA 'waifu-terminal'
Write-Output ("data dir: $data -> " + $(if (Test-Path $data) { 'present' } else { 'will be created' }))

$samples = Join-Path $PSScriptRoot '..\wallpapers\samples'
Write-Output ("bundled samples: " + $(if (Test-Path $samples) { "{0} files" -f @(Get-ChildItem $samples -File -ErrorAction SilentlyContinue).Count } else { 'missing' }))

Write-Output '=== preflight done ==='
