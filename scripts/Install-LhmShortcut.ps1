[CmdletBinding()]
param(
    # Borra el acceso directo en lugar de crearlo.
    [switch]$Remove,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

$scriptDirectory = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$repoRoot = Split-Path -Parent $scriptDirectory
Import-Module (Join-Path $repoRoot 'modules/SetupHelpers.psm1') -Force

# LibreHardwareMonitor es un zip portable (Winget: LibreHardwareMonitor.LibreHardwareMonitor) y no
# crea ningun acceso en el menu Inicio. Wisp solo indexa shell:AppsFolder, asi que sin este .lnk
# no aparece en el launcher ni se puede pinear al dock.
$linkPath = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\LibreHardwareMonitor.lnk'

Write-SetupStep 'Acceso directo de LibreHardwareMonitor'

if ($Remove) {
    if (-not (Test-Path -LiteralPath $linkPath)) {
        Write-SetupInfo 'El acceso directo no existe: nada que borrar.'
        return
    }
    if ($DryRun) {
        Write-SetupInfo "[dry run] borraria $linkPath"
        return
    }
    Remove-Item -LiteralPath $linkPath -Force
    Write-SetupSuccess 'Acceso directo eliminado.'
    return
}

# Dos ubicaciones posibles: la copia manual en Programs y la que deja Winget en WinGet\Packages.
# Si estan las dos, gana la de Programs (es la que el usuario viene usando y tiene su .config).
$candidates = @()
$programsExe = Join-Path $env:LOCALAPPDATA 'Programs\LibreHardwareMonitor\LibreHardwareMonitor.exe'
if (Test-Path -LiteralPath $programsExe) { $candidates += $programsExe }
$wingetRoot = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'
if (Test-Path -LiteralPath $wingetRoot) {
    $wingetExes = @(Get-ChildItem -LiteralPath $wingetRoot -Directory -Filter 'LibreHardwareMonitor*' -ErrorAction SilentlyContinue |
        ForEach-Object { Join-Path $_.FullName 'LibreHardwareMonitor.exe' } |
        Where-Object { Test-Path -LiteralPath $_ })
    $candidates += $wingetExes
}

$exe = $candidates | Select-Object -First 1
if (-not $exe) {
    Write-SetupWarning 'No encontre LibreHardwareMonitor.exe (ni en Programs ni en WinGet\Packages): instala LibreHardwareMonitor.LibreHardwareMonitor primero.'
    return
}

if ($DryRun) {
    Write-SetupInfo "[dry run] crearia $linkPath -> $exe (Ejecutar como administrador)"
    return
}

$ws = New-Object -ComObject WScript.Shell
$sc = $ws.CreateShortcut($linkPath)
$sc.TargetPath = $exe
$sc.WorkingDirectory = Split-Path -Parent $exe
$sc.IconLocation = "$exe,0"
$sc.Description = 'LibreHardwareMonitor (sensores de CPU para PhoneBox)'
$sc.Save()

# "Ejecutar como administrador": bit 0x2000 de LinkFlags en el ShellLinkHeader (offset 0x14 del .lnk).
# LHM necesita elevacion para leer los sensores (PawnIO); sin el flag abre sin permisos y no mide.
$bytes = [System.IO.File]::ReadAllBytes($linkPath)
$flags = [BitConverter]::ToUInt32($bytes, 0x14) -bor 0x2000
[BitConverter]::GetBytes($flags).CopyTo($bytes, 0x14)
[System.IO.File]::WriteAllBytes($linkPath, $bytes)

Write-SetupSuccess "Acceso directo creado: $linkPath"
Write-SetupInfo "Apunta a $exe"
Write-SetupInfo 'Wisp lo indexa desde shell:AppsFolder: si no aparece, Rescan apps en el tray o reiniciar Wisp.'
Write-SetupInfo 'Al abrirlo pide UAC; despues activar Options -> Remote Web Server -> Run (puerto 8085).'
