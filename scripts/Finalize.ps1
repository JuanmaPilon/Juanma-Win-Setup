[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$RepositoryRoot,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $RepositoryRoot 'modules/SetupHelpers.psm1') -Force

Write-SetupStep 'Finalizing setup'

# Fondos de pantalla por franja horaria: los wallpapers salen de Juanma-Images, que clono la etapa de repos.
$wallpapersRoot = Join-Path $env:USERPROFILE 'Juanma-Images\Images\Wallpapers'
if (Test-Path -LiteralPath $wallpapersRoot) {
    & (Join-Path $RepositoryRoot 'scripts/Install-WallpaperTask.ps1') -DryRun:$DryRun
    if (-not $DryRun) {
        & (Join-Path $RepositoryRoot 'scripts/Set-Wallpaper.ps1')
    }
}
else {
    Write-SetupWarning "No encontre $wallpapersRoot (falta clonar Juanma-Images): no se instala la rotacion de fondos."
}

Write-SetupSuccess 'Setup finalizado.'
