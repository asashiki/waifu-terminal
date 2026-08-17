# Waifu Terminal - component installer (idempotent, multi-source fallbacks)
# Installs: PowerShell 7, Oh My Posh, Fastfetch, zoxide, CaskaydiaCove NF font, Terminal-Icons
# All per-user, no admin required.
$ErrorActionPreference = 'Continue'

function Add-UserPath([string]$dir) {
    $dir = $dir.TrimEnd('\')
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (-not $userPath) { $userPath = '' }
    if (($userPath -split ';') -notcontains $dir) {
        [Environment]::SetEnvironmentVariable('Path', ($userPath.TrimEnd(';') + ';' + $dir), 'User')
        Write-Output "  PATH += $dir"
    }
}

function Get-Url([string]$url, [string]$out, [int]$timeoutSec = 300) {
    # .NET client honors system TLS; retry loop for flaky links
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    for ($i = 1; $i -le 5; $i++) {
        try {
            $wc = New-Object System.Net.WebClient
            $wc.DownloadFile($url, $out)
            return $true
        } catch {
            Write-Output "  download attempt $i failed: $($_.Exception.Message)"
            Start-Sleep -Seconds (3 * $i)
        }
    }
    return $false
}

Write-Output '=== [1/6] PowerShell 7 ==='
$pwshPath = Join-Path $env:LOCALAPPDATA 'Programs\PowerShell\7\pwsh.exe'
if (-not (Test-Path $pwshPath)) {
    $cmd = Get-Command pwsh -ErrorAction SilentlyContinue
    if (-not $cmd) {
        Write-Output '  installing via winget...'
        winget install Microsoft.PowerShell --accept-source-agreements --accept-package-agreements --disable-interactivity
        # winget msix path is not the portable location; check standard machine path
        if (Test-Path 'C:\Program Files\PowerShell\7\pwsh.exe') { $pwshPath = 'C:\Program Files\PowerShell\7\pwsh.exe' }
        else {
            # fallback: portable zip from GitHub releases
            Write-Output '  winget failed or unavailable, trying portable zip from GitHub...'
            $zip = Join-Path $env:TEMP 'pwsh-portable.zip'
            $ok = Get-Url 'https://github.com/PowerShell/PowerShell/releases/download/v7.6.5/PowerShell-7.6.5-win-x64.zip' $zip
            if ($ok) {
                $dest = Join-Path $env:LOCALAPPDATA 'Programs\PowerShell\7'
                Expand-Archive -Path $zip -DestinationPath $dest -Force
                Add-UserPath $dest
                Remove-Item $zip -Force -ErrorAction SilentlyContinue
            } else { Write-Output '  ERROR: PowerShell 7 install failed; cannot continue meaningfully' }
        }
    } else { $pwshPath = $cmd.Source }
}
Write-Output "  pwsh: $pwshPath"

Write-Output '=== [2/6] Oh My Posh ==='
if (-not (Get-Command oh-my-posh -ErrorAction SilentlyContinue)) {
    winget install JanDeDobbeleer.OhMyPosh --accept-source-agreements --accept-package-agreements --disable-interactivity
} else { Write-Output '  already installed' }

Write-Output '=== [3/6] Fastfetch ==='
$ffDir = Join-Path $env:LOCALAPPDATA 'Programs\fastfetch'
if (-not (Test-Path (Join-Path $ffDir 'fastfetch.exe'))) {
    $done = $false
    try {
        winget install Fastfetch-cli.Fastfetch --accept-source-agreements --accept-package-agreements --disable-interactivity | Out-Null
        $done = $true
    } catch { }
    if (-not $done) {
        Write-Output '  winget failed, GitHub zip fallback...'
        $zip = Join-Path $env:TEMP 'fastfetch.zip'
        if (Get-Url 'https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-windows-amd64.zip' $zip) {
            $tmpDir = Join-Path $env:TEMP 'ff-extract'
            Expand-Archive -Path $zip -DestinationPath $tmpDir -Force
            New-Item -ItemType Directory -Force -Path $ffDir | Out-Null
            Copy-Item (Join-Path $tmpDir '*') $ffDir -Force -Recurse
            Add-UserPath $ffDir
            Remove-Item $zip, $tmpDir -Force -Recurse -ErrorAction SilentlyContinue
        }
    }
} else { Write-Output '  already installed' }

Write-Output '=== [4/6] zoxide ==='
$zxDir = Join-Path $env:LOCALAPPDATA 'Programs\zoxide'
if (-not (Test-Path (Join-Path $zxDir 'zoxide.exe'))) {
    $done = $false
    try {
        winget install ajeetdsouza.zoxide --accept-source-agreements --accept-package-agreements --disable-interactivity | Out-Null
        $done = $true
    } catch { }
    if (-not $done) {
        Write-Output '  winget failed, GitHub zip fallback...'
        $zip = Join-Path $env:TEMP 'zoxide.zip'
        # resolve latest version tag via API (rate-limited but usually fine)
        $tag = 'v0.10.0'
        try {
            $rel = Invoke-RestMethod 'https://api.github.com/repos/ajeetdsouza/zoxide/releases/latest' -TimeoutSec 15
            $tag = $rel.tag_name
        } catch { }
        $url = "https://github.com/ajeetdsouza/zoxide/releases/download/$tag/zoxide-$($tag.TrimStart('v'))-x86_64-pc-windows-msvc.zip"
        if (Get-Url $url $zip) {
            $tmpDir = Join-Path $env:TEMP 'zx-extract'
            Expand-Archive -Path $zip -DestinationPath $tmpDir -Force
            New-Item -ItemType Directory -Force -Path $zxDir | Out-Null
            Copy-Item (Join-Path $tmpDir 'zoxide.exe') $zxDir -Force
            Add-UserPath $zxDir
            Remove-Item $zip, $tmpDir -Force -Recurse -ErrorAction SilentlyContinue
        }
    }
} else { Write-Output '  already installed' }

Write-Output '=== [5/6] CaskaydiaCove NF font (per-user) ==='
$fontRegPath = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
$installed = (Get-ItemProperty $fontRegPath -ErrorAction SilentlyContinue).PSObject.Properties | Where-Object { $_.Name -like 'CaskaydiaCove NF*' }
if (-not $installed) {
    Add-Type -AssemblyName System.Drawing
    $fontDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    New-Item -ItemType Directory -Force -Path $fontDir | Out-Null
    if (-not (Test-Path $fontRegPath)) { New-Item -Path $fontRegPath -Force | Out-Null }
    $variants = @('Regular', 'Bold', 'Italic', 'BoldItalic')
    $allOk = $true
    foreach ($v in $variants) {
        $dest = Join-Path $fontDir "CaskaydiaCoveNerdFont-$v.ttf"
        if (Test-Path $dest) { continue }
        $ok = Get-Url "https://cdn.jsdelivr.net/gh/ryanoasis/nerd-fonts@v3.5.0/patched-fonts/CascadiaCode/CaskaydiaCoveNerdFont-$v.ttf" $dest 120
        if (-not $ok) {
            $ok = Get-Url "https://github.com/ryanoasis/nerd-fonts/raw/v3.5.0/patched-fonts/CascadiaCode/CaskaydiaCoveNerdFont-$v.ttf" $dest 120
        }
        if (-not $ok) { $allOk = $false; continue }
        $regName = switch ($v) {
            'Regular' { 'CaskaydiaCove NF (TrueType)' }
            'Bold' { 'CaskaydiaCove NF Bold (TrueType)' }
            'Italic' { 'CaskaydiaCove NF Italic (TrueType)' }
            'BoldItalic' { 'CaskaydiaCove NF Bold Italic (TrueType)' }
        }
        New-ItemProperty -Path $fontRegPath -Name $regName -Value $dest -PropertyType String -Force | Out-Null
    }
    if ($allOk) { Write-Output '  font installed per-user (family name: CaskaydiaCove NF)' }
    else { Write-Output '  WARN: some font variants failed; icons may not render' }
} else { Write-Output '  already installed' }

Write-Output '=== [6/6] Terminal-Icons module ==='
$docs = [Environment]::GetFolderPath('MyDocuments')
$modDir = Join-Path $docs 'PowerShell\Modules\Terminal-Icons'
if (-not (Test-Path (Join-Path $modDir '0.11.0\Terminal-Icons.psd1'))) {
    New-Item -ItemType Directory -Force -Path (Join-Path $modDir '0.11.0') | Out-Null
    $nupkg = Join-Path $env:TEMP 'terminal-icons.nupkg.zip'
    # PSGallery is Azure CDN, almost always reachable
    $ok = Get-Url 'https://www.powershellgallery.com/api/v2/package/Terminal-Icons/0.11.0' $nupkg 120
    if ($ok) {
        Expand-Archive -Path $nupkg -DestinationPath (Join-Path $modDir '0.11.0') -Force
        Remove-Item $nupkg -Force -ErrorAction SilentlyContinue
        Write-Output '  Terminal-Icons 0.11.0 installed'
    } else { Write-Output '  WARN: Terminal-Icons download failed (ls icons will be plain)' }
} else { Write-Output '  already installed' }

Write-Output '=== installer done ==='
Write-Output 'NOTE: if PATH was just updated, start a NEW terminal before running later scripts.'
