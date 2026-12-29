[CmdletBinding()]
param(
    [string]$OutputRoot = 'private-configs/lhm',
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

# LibreHardwareMonitor es portable: su config vive al lado del exe (no en %APPDATA%).
# Dos ubicaciones posibles: la copia manual en Programs y la que deja Winget en WinGet\Packages.
function Find-LhmDirectory {
    $programs = Join-Path $env:LOCALAPPDATA 'Programs\LibreHardwareMonitor'
    if (Test-Path -LiteralPath (Join-Path $programs 'LibreHardwareMonitor.exe')) { return $programs }
    $wingetRoot = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'
    if (Test-Path -LiteralPath $wingetRoot) {
        $matched = Get-ChildItem -LiteralPath $wingetRoot -Directory -Filter 'LibreHardwareMonitor*' -ErrorAction SilentlyContinue |
            Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'LibreHardwareMonitor.exe') } |
            Select-Object -First 1
        if ($matched) { return $matched.FullName }
    }
    return $null
}

if ([string]::IsNullOrWhiteSpace($SourceRoot)) {
    $SourceRoot = Find-LhmDirectory
}

if (-not $SourceRoot) {
    Write-Host 'LibreHardwareMonitor not found (not in Programs nor WinGet\Packages). Install it first: winget install LibreHardwareMonitor.LibreHardwareMonitor' -ForegroundColor Yellow
    return
}

$configName = 'LibreHardwareMonitor.config'
$configPath = Join-Path $SourceRoot $configName
if (-not (Test-Path -LiteralPath $configPath)) {
    Write-Host "LibreHardwareMonitor settings not found: $configPath (open LHM once so it writes its settings file)." -ForegroundColor Yellow
    return
}

# Regenerate a clean mirror every time so removed settings don't linger in the backup.
if (Test-Path $resolvedOutputRoot) {
    Remove-Item -Path $resolvedOutputRoot -Recurse -Force
}
New-Item -ItemType Directory -Path $resolvedOutputRoot -Force | Out-Null

Copy-Item -LiteralPath $configPath -Destination (Join-Path $resolvedOutputRoot $configName) -Force
Write-Host "Exported LibreHardwareMonitor settings: $configName" -ForegroundColor Green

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

$exePath = Join-Path $SourceRoot 'LibreHardwareMonitor.exe'
$version = 'unknown'
if (Test-Path -LiteralPath $exePath) {
    $info = (Get-Item -LiteralPath $exePath).VersionInfo
    if ($info.ProductVersion) {
        $version = ([string]$info.ProductVersion) -split '\+', 2 | Select-Object -First 1
    }
    elseif ($info.FileVersion) {
        $version = [string]$info.FileVersion
    }
}

$metaLines = @(
    "version=$version"
    "exe=$(if (Test-Path -LiteralPath $exePath) { ConvertTo-PortablePath -Path $exePath } else { 'not-found' })"
    'expected=%LOCALAPPDATA%\Programs\LibreHardwareMonitor\LibreHardwareMonitor.exe'
    'source=https://github.com/LibreHardwareMonitor/LibreHardwareMonitor'
)
Set-Content -Path (Join-Path $resolvedOutputRoot '_install.txt') -Value $metaLines -Encoding UTF8

Write-Host "LibreHardwareMonitor configuration exported to $resolvedOutputRoot (version $version)" -ForegroundColor Green
