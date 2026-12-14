[CmdletBinding()]
param(
    [string]$OutputRoot = 'private-configs/phonebox',
    [string]$SourceRoot
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptDirectory = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$repoRoot = Split-Path -Parent $scriptDirectory

$resolvedOutputRoot = if ([System.IO.Path]::IsPathRooted($OutputRoot)) {
    [System.IO.Path]::GetFullPath($OutputRoot)
}
else {
    [System.IO.Path]::GetFullPath((Join-Path $repoRoot $OutputRoot))
}

if ([string]::IsNullOrWhiteSpace($SourceRoot)) {
    $SourceRoot = Join-Path $env:APPDATA 'PhoneBox'
}

if (-not (Test-Path $SourceRoot)) {
    Write-Host "PhoneBox settings folder not found: $SourceRoot (is PhoneBox installed and opened once?)" -ForegroundColor Yellow
    return
}

# Regenerate a clean mirror every time so removed settings don't linger in the backup.
if (Test-Path $resolvedOutputRoot) {
    Remove-Item -Path $resolvedOutputRoot -Recurse -Force
}
New-Item -ItemType Directory -Path $resolvedOutputRoot -Force | Out-Null

# Only settings travel. last-port and running-port are runtime state from the
# current session (which port the agent grabbed), never something to restore.
$settingFiles = @(
    @{ Name = 'config.json'; Required = $true; Description = 'all settings, pages, widgets and integration keys' },
    @{ Name = 'usb-phones.json'; Required = $false; Description = 'phones authorised over USB' },
    @{ Name = 'lan-cert.pfx'; Required = $false; Description = 'certificate for pairing a phone over Wi-Fi' }
)

$exported = 0
foreach ($file in $settingFiles) {
    $sourcePath = Join-Path $SourceRoot $file.Name
    if (-not (Test-Path $sourcePath)) {
        if ($file.Required) {
            Write-Host "PhoneBox $($file.Name) not found in $SourceRoot." -ForegroundColor Yellow
            return
        }
        Write-Host "No $($file.Name) yet ($($file.Description)); skipped." -ForegroundColor DarkGray
        continue
    }

    Copy-Item $sourcePath -Destination (Join-Path $resolvedOutputRoot $file.Name) -Force
    Write-Host "Exported PhoneBox settings: $($file.Name)" -ForegroundColor Green
    $exported++
}

if ($exported -eq 0) {
    Write-Host 'Nothing was exported: check that PhoneBox ran at least once.' -ForegroundColor Yellow
    return
}

# Record where the agent actually lives and which version produced this backup:
# PhoneBox has no Winget package, so a new machine has to install it separately.
function ConvertTo-PortablePath {
    param([Parameter(Mandatory = $true)][string]$Path)

    if ($env:USERPROFILE -and $Path.StartsWith($env:USERPROFILE, [System.StringComparison]::OrdinalIgnoreCase)) {
        return $Path.Replace($env:USERPROFILE, '%USERPROFILE%')
    }
    if ($env:LOCALAPPDATA -and $Path.StartsWith($env:LOCALAPPDATA, [System.StringComparison]::OrdinalIgnoreCase)) {
        return $Path.Replace($env:LOCALAPPDATA, '%LOCALAPPDATA%')
    }
    if ($env:ProgramFiles -and $Path.StartsWith($env:ProgramFiles, [System.StringComparison]::OrdinalIgnoreCase)) {
        return $Path.Replace($env:ProgramFiles, '%ProgramFiles%')
    }

    return $Path
}

$exePath = Join-Path $env:LOCALAPPDATA 'PhoneBox\app\PhoneBoxAgent.exe'
$version = 'unknown'
$commit = 'unknown'
if (Test-Path $exePath) {
    $info = (Get-Item $exePath).VersionInfo
    $productVersion = [string]$info.ProductVersion
    if ($productVersion) {
        $parts = $productVersion -split '\+', 2
        $version = $parts[0]
        if ($parts.Count -gt 1) { $commit = $parts[1] }
    }
    elseif ($info.FileVersion) {
        $version = $info.FileVersion
    }
}

$metaLines = @(
    "version=$version"
    "commit=$commit"
    "exe=$(if (Test-Path $exePath) { ConvertTo-PortablePath -Path $exePath } else { 'not-found' })"
    'expected=%LOCALAPPDATA%\PhoneBox\app\PhoneBoxAgent.exe'
    'source=https://github.com/ersinkoc/phonebox'
)
Set-Content -Path (Join-Path $resolvedOutputRoot '_install.txt') -Value $metaLines -Encoding UTF8

if (-not (Test-Path $exePath)) {
    Write-Host 'WARNING: the PhoneBox agent is not installed on this machine.' -ForegroundColor Yellow
    Write-Host '         Settings were exported, but a new machine needs the agent first (see configs/phonebox/README.md).' -ForegroundColor Yellow
}

Write-Host "PhoneBox settings exported to $resolvedOutputRoot (version $version)" -ForegroundColor Green
