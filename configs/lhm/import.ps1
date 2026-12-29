[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$RepositoryRoot,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

Import-Module (Join-Path $RepositoryRoot 'modules/SetupHelpers.psm1') -Force

Write-SetupStep 'Preparando la importación de LibreHardwareMonitor'

$configName = 'LibreHardwareMonitor.config'
$privateSourceRoot = Join-Path $RepositoryRoot 'private-configs/lhm'
$publicSourceRoot = Join-Path $RepositoryRoot 'configs/lhm'
$sourceRoot = if (Test-Path $privateSourceRoot) { $privateSourceRoot } else { $publicSourceRoot }
$sourceRoot = [System.IO.Path]::GetFullPath($sourceRoot)

if (-not (Test-Path -LiteralPath $sourceRoot)) {
    Write-SetupWarning 'No se encontró la carpeta de configuración de LibreHardwareMonitor.'
    return
}

$sourceConfig = Join-Path $sourceRoot $configName
if (-not (Test-Path -LiteralPath $sourceConfig)) {
    Write-SetupWarning "$configName no está en $sourceRoot. Exportala primero desde la PC de origen (scripts/Export-Lhm.ps1)."
    return
}

# LHM es portable: la config va al lado del exe. Programs primero (es donde apunta el atajo),
# después la copia que deja Winget en WinGet\Packages.
$targetDir = $null
$programs = Join-Path $env:LOCALAPPDATA 'Programs\LibreHardwareMonitor'
if (Test-Path -LiteralPath (Join-Path $programs 'LibreHardwareMonitor.exe')) { $targetDir = $programs }
if (-not $targetDir) {
    $wingetRoot = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'
    if (Test-Path -LiteralPath $wingetRoot) {
        $matched = Get-ChildItem -LiteralPath $wingetRoot -Directory -Filter 'LibreHardwareMonitor*' -ErrorAction SilentlyContinue |
            Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'LibreHardwareMonitor.exe') } |
            Select-Object -First 1
        if ($matched) { $targetDir = $matched.FullName }
    }
}

if (-not $targetDir) {
    Write-SetupWarning 'No encuentro LibreHardwareMonitor instalado (ni en Programs ni en WinGet\Packages). Instalalo primero: winget install LibreHardwareMonitor.LibreHardwareMonitor'
    return
}

$targetConfig = Join-Path $targetDir $configName

if ($DryRun) {
    Write-SetupWarning 'Dry run mode enabled: no LibreHardwareMonitor files will be modified.'
    Write-SetupInfo "[DryRun] Importaría $configName -> $targetDir"
    Write-SetupInfo '[DryRun] Si LHM está corriendo, lo cerraría antes (escribe su config al salir).'
    return
}

# LHM guarda su config al salir: si sigue corriendo, pisa lo que copiamos.
$running = @(Get-Process -Name 'LibreHardwareMonitor' -ErrorAction SilentlyContinue)
if ($running.Count -gt 0) {
    try {
        $running | Stop-Process -Force -ErrorAction Stop
        Write-SetupInfo 'LibreHardwareMonitor estaba corriendo: se cerró para que no pise la config al salir.'
    }
    catch {
        Write-SetupWarning 'LibreHardwareMonitor está corriendo (probablemente elevado) y no se puede cerrar desde acá: cerralo a mano y volvé a correr el import.'
        return
    }
}

if (Test-Path -LiteralPath $targetConfig) {
    $backupPath = "$targetConfig.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    Copy-Item -LiteralPath $targetConfig -Destination $backupPath -Force
    Write-SetupInfo "Backup de la config anterior: $(Split-Path -Leaf $backupPath)"
}

Copy-Item -LiteralPath $sourceConfig -Destination $targetConfig -Force
Write-SetupSuccess "Config de LibreHardwareMonitor restaurada en $targetDir"
Write-SetupInfo 'Abrí LHM con el atajo del menú Inicio (pide administrador) y confirmá Options -> Remote Web Server -> Run (puerto 8085).'
