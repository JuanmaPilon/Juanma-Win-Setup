[CmdletBinding()]
param(
    [string]$OutputRoot = 'private-configs/network',
    # Por defecto se exportan todas las placas fisicas; con -Pattern solo las que
    # matcheen la descripcion (ej. 'Realtek.*2\.5GbE').
    [string]$Pattern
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

$adapters = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Sort-Object InterfaceIndex)
if ($Pattern) {
    $adapters = @($adapters | Where-Object { $_.InterfaceDescription -match $Pattern })
}

if ($adapters.Count -eq 0) {
    Write-Host 'No network adapters matched; nothing exported.' -ForegroundColor Yellow
    return
}

# Regenerate a clean mirror every time so a removed adapter doesn't linger.
if (Test-Path $resolvedOutputRoot) {
    Remove-Item -Path $resolvedOutputRoot -Recurse -Force
}
New-Item -ItemType Directory -Path $resolvedOutputRoot -Force | Out-Null

# La clave de clase de la tarjeta guarda PnPCapabilities, que es el switch de
# "permitir que Windows apague este dispositivo" del Administrador de dispositivos.
$classRoot = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}'

function Get-PnpCapabilities {
    param([Parameter(Mandatory = $true)][string]$DriverDesc)

    foreach ($key in Get-ChildItem $classRoot -ErrorAction SilentlyContinue) {
        $props = Get-ItemProperty $key.PSPath -ErrorAction SilentlyContinue
        if ($null -eq $props) { continue }
        $desc = $props.PSObject.Properties['DriverDesc']
        if ($null -ne $desc -and "$($desc.Value)" -eq $DriverDesc) {
            $cap = $props.PSObject.Properties['PnPCapabilities']
            if ($cap) { return [int]$cap.Value }
            return $null
        }
    }

    return $null
}

$result = foreach ($adapter in $adapters) {
    $advanced = @()
    foreach ($property in @(Get-NetAdapterAdvancedProperty -Name $adapter.Name -ErrorAction SilentlyContinue | Sort-Object RegistryKeyword)) {
        $advanced += [pscustomobject]@{
            keyword      = $property.RegistryKeyword
            displayName  = $property.DisplayName
            displayValue = $property.DisplayValue
            registryValue = "$($property.RegistryValue)"
        }
    }

    [pscustomobject]@{
        name            = $adapter.Name
        description     = $adapter.InterfaceDescription
        status          = "$($adapter.Status)"
        linkSpeed       = "$($adapter.LinkSpeed)"
        driverVersion   = "$($adapter.DriverVersion)"
        driverProvider  = "$($adapter.DriverProvider)"
        pnpCapabilities = Get-PnpCapabilities -DriverDesc $adapter.InterfaceDescription
        advancedProperties = $advanced
    }
}

$payload = [pscustomobject]@{
    exportedAt = (Get-Date).ToString('s')
    machine    = $env:COMPUTERNAME
    adapters   = @($result)
}

$jsonPath = Join-Path $resolvedOutputRoot 'adapters.json'
$payload | ConvertTo-Json -Depth 6 | Set-Content -Path $jsonPath -Encoding UTF8

Write-Host "Exported $($adapters.Count) network adapter(s) to $jsonPath" -ForegroundColor Green
foreach ($adapter in @($result)) {
    Write-Host ("  {0,-12} {1,-44} {2}" -f $adapter.name, $adapter.description, $adapter.linkSpeed) -ForegroundColor Green
}
