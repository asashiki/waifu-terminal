# Shared helpers for waifu-terminal. ASCII-only (PS 5.1 on localized Windows).
# Dot-source from other scripts. $PSScriptRoot here is the scripts directory.

$script:WaifuScriptsDir = $PSScriptRoot
$script:WaifuRepoRoot = Split-Path $PSScriptRoot -Parent
$script:WaifuConfigDir = Join-Path $script:WaifuRepoRoot 'config'
$script:WaifuDataDir = Join-Path $env:LOCALAPPDATA 'waifu-terminal'
$script:WaifuWallpaperDir = Join-Path $env:USERPROFILE 'Pictures\terminal-wallpapers'
$script:WaifuComposeTypeLoaded = $false

# Slot 1 is the well-known PowerShell 7 dynamic-profile GUID so WT merges instead of duplicating.
$script:WaifuSlotGuids = @(
    '{574e775e-4f2a-5b96-ac1e-a2962a402336}',
    '{5f8a2c31-9e47-4b6a-a3d8-72c1f0e5b912}',
    '{8c3e7d15-2a49-4f9b-b6e4-19d8c7a3f526}',
    '{e7b9f4a2-6c18-4d3e-9a52-70f6b8d1c493}',
    '{3d6a8e0f-7b25-4c9d-84a1-5e9c2f7b6d38}',
    '{9f4c1b7e-5a83-4e6f-b2d9-38a5e1c9f740}',
    '{6b0d9c3a-1f56-4a8e-97c4-24e8b5f2a617}',
    '{c2e5f8a9-8d31-4b7c-a0f6-65b3d9e7c128}',
    '{a1d47e2b-3c90-4f18-9e55-12b8c4d6a370}',
    '{b8e3c1f4-6d27-4a91-82c0-47e9f1b5d682}',
    '{d4c9a7e1-0b54-4e26-91f3-68a2c5e7b149}',
    '{f1a6d3c8-7e40-4b15-a8d2-39c6e4f0a257}',
    '{0c7b2e94-5a18-4d63-b9e1-24f7c8a3d560}',
    '{2e9f4a71-8c36-4b02-97d5-51a0e6c8b473}',
    '{47d1c8e6-9f25-4a70-83b4-60e2d9a7c158}',
    '{59b6e2a4-1d83-4c47-90f6-72a8c1e4d369}'
)

function Get-WaifuDataDir {
    New-Item -ItemType Directory -Force -Path $script:WaifuDataDir | Out-Null
    New-Item -ItemType Directory -Force -Path (Join-Path $script:WaifuDataDir 'slots') | Out-Null
    New-Item -ItemType Directory -Force -Path (Join-Path $script:WaifuDataDir 'cache') | Out-Null
    New-Item -ItemType Directory -Force -Path (Join-Path $script:WaifuDataDir 'state') | Out-Null
    return $script:WaifuDataDir
}

function Get-WtSettingsPath {
    param([string]$Override)
    if ($Override -and (Test-Path $Override)) { return $Override }
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'),
        (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\settings.json'),
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json')
    )
    foreach ($p in $candidates) { if (Test-Path $p) { return $p } }
    return $null
}

function Get-WaifuJson {
    param([string]$Name)
    $path = Join-Path $script:WaifuConfigDir $Name
    if (-not (Test-Path $path)) { throw "missing config: $path" }
    return (Get-Content $path -Raw -Encoding UTF8 | ConvertFrom-Json)
}

function Get-WaifuPalette { Get-WaifuJson 'palette.json' }
function Get-WaifuLayout { Get-WaifuJson 'layout.json' }

function Get-WaifuSlotGuidList {
    param([int]$Count = 0)
    if ($Count -le 0) {
        try { $Count = [int](Get-WaifuLayout).slotCount } catch { $Count = 8 }
    }
    if ($Count -gt $script:WaifuSlotGuids.Count) { $Count = $script:WaifuSlotGuids.Count }
    if ($Count -lt 1) { $Count = 1 }
    return [string[]]$script:WaifuSlotGuids[0..($Count - 1)]
}

function Get-WaifuSlotPath {
    param([int]$Index1, [string]$Side)
    $data = Get-WaifuDataDir
    return (Join-Path $data ("slots\slot-$Index1-$Side.png"))
}

function Write-WtSettingsAtomic {
    param($Json, [string]$Path)
    $out = $Json | ConvertTo-Json -Depth 100
    $tmp = "$Path.tmp"
    [IO.File]::WriteAllText($tmp, $out, (New-Object System.Text.UTF8Encoding $false))
    Move-Item -LiteralPath $tmp -Destination $Path -Force
}

function Set-WaifuProp {
    param($Obj, [string]$Name, $Val)
    if ($Obj.PSObject.Properties[$Name]) { $Obj.$Name = $Val }
    else { $Obj | Add-Member -NotePropertyName $Name -NotePropertyValue $Val -Force }
}

function ConvertFrom-WaifuPaletteLine {
    param([string]$Line)
    $map = @{}
    if (-not $Line) { return $map }
    foreach ($part in ($Line -split ';')) {
        if ($part -match '^([a-z]+)=(#?[0-9A-Fa-f]{6})$') {
            $map[$matches[1]] = $matches[2]
        }
    }
    return $map
}

function Ensure-WaifuCompose {
    if (([System.Management.Automation.PSTypeName]'WaifuCompose').Type) { return $true }
    $cs = Join-Path $script:WaifuScriptsDir 'WaifuCompose.cs'
    if (-not (Test-Path $cs)) { return $false }
    $dll = Join-Path (Get-WaifuDataDir) 'WaifuCompose.dll'
    $csTime = (Get-Item -LiteralPath $cs).LastWriteTimeUtc
    if ((Test-Path $dll) -and ((Get-Item -LiteralPath $dll).LastWriteTimeUtc -ge $csTime)) {
        try { Add-Type -Path $dll; return $true } catch { }
    }
    $framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
    if (-not (Test-Path (Join-Path $framework 'csc.exe'))) {
        $framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319'
    }
    $csc = Join-Path $framework 'csc.exe'
    $drawing = Join-Path $framework 'System.Drawing.dll'
    if ((Test-Path $csc) -and (Test-Path $drawing)) {
        $csTmp = Join-Path $env:TEMP 'WaifuCompose.cs'
        $tmpDll = Join-Path $env:TEMP ('WaifuCompose-' + [guid]::NewGuid().ToString('n') + '.dll')
        Copy-Item -LiteralPath $cs -Destination $csTmp -Force
        $argLine = '/nologo /target:library /optimize+ /out:"{0}" /r:"{1}" "{2}"' -f $tmpDll, $drawing, $csTmp
        $p = Start-Process -FilePath $csc -ArgumentList $argLine -Wait -PassThru -NoNewWindow -RedirectStandardOutput (Join-Path $env:TEMP 'waifu-csc.out') -RedirectStandardError (Join-Path $env:TEMP 'waifu-csc.err')
        if ($p.ExitCode -eq 0 -and (Test-Path $tmpDll)) {
            Copy-Item -LiteralPath $tmpDll -Destination $dll -Force
            Remove-Item -LiteralPath $tmpDll -Force -ErrorAction SilentlyContinue
            try { Add-Type -Path $dll; return $true } catch { }
        }
    }
    try {
        Add-Type -Path $cs -ReferencedAssemblies @('System.Drawing')
        return $true
    } catch {
        try {
            Add-Type -Path $cs -ReferencedAssemblies @('System.Drawing.dll')
            return $true
        } catch {
            return $false
        }
    }
}

function Get-WaifuImageFiles {
    param([string]$Dir)
    if (-not $Dir) { $Dir = $script:WaifuWallpaperDir }
    if (-not (Test-Path $Dir)) { return @() }
    return @(Get-ChildItem -LiteralPath $Dir -File | Where-Object {
        $_.Extension -match '^\.(png|jpg|jpeg|bmp|gif|webp)$' -and $_.Name -notmatch '^\.'
    })
}

function Seed-WaifuWallpapers {
    $dest = $script:WaifuWallpaperDir
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    $existing = Get-WaifuImageFiles $dest
    if ($existing.Count -gt 0) { return $existing.Count }
    $samples = Join-Path $script:WaifuRepoRoot 'wallpapers\samples'
    if (Test-Path $samples) {
        Get-ChildItem -LiteralPath $samples -File | Where-Object {
            $_.Extension -match '^\.(png|jpg|jpeg)$'
        } | ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $dest $_.Name) -Force
        }
    }
    return @(Get-WaifuImageFiles $dest).Count
}
