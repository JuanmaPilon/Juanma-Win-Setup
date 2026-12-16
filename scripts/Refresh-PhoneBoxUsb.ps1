[CmdletBinding()]
param(
    # Matches the hardware id of the phone. Default: the Redmi 13C PhoneBox uses here.
    [string]$DevicePattern = 'VID_2717',
    # Give Windows time to finish enumerating USB after logon before touching the device.
    [int]$WaitSeconds = 20,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

$scriptDirectory = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$repoRoot = Split-Path -Parent $scriptDirectory
Import-Module (Join-Path $repoRoot 'modules/SetupHelpers.psm1') -Force

Write-SetupStep 'PhoneBox: re-enumerando el telefono por USB'

function Test-Elevated {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# pnputil /restart-device needs elevation. On a logon scheduled task that means /RL HIGHEST.
if (-not $DryRun -and -not (Test-Elevated)) {
    Write-SetupWarning 'Este script necesita una sesion de administrador (pnputil /restart-device). Se omite.'
    Write-SetupWarning 'Desde una consola elevada: .\scripts\Refresh-PhoneBoxUsb.ps1   (o programalo con /RL HIGHEST)'
    return
}

if ($WaitSeconds -gt 0 -and -not $DryRun) {
    Write-SetupInfo "Esperando $WaitSeconds s a que Windows termine de enumerar el USB..."
    Start-Sleep -Seconds $WaitSeconds
}

$devices = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
    Where-Object { $_.InstanceId -match $DevicePattern })

if ($devices.Count -eq 0) {
    Write-SetupWarning "No hay ningun dispositivo USB presente que matchee '$DevicePattern'."
    return
}

# Restarting the device node is the software version of unplugging and plugging the cable:
# it forces Windows (and adb) to enumerate it again, which is what fixes the connection after
# a reboot where the phone was already attached.
$restarted = 0
foreach ($device in $devices) {
    if ($DryRun) {
        Write-SetupInfo "[dry run] reiniciaria el dispositivo: $($device.FriendlyName) ($($device.InstanceId))"
        $restarted++
        continue
    }

    Write-SetupInfo "Reiniciando $($device.FriendlyName) - $($device.InstanceId)"
    $output = & pnputil.exe /restart-device $device.InstanceId 2>&1
    if ($LASTEXITCODE -eq 0) {
        Write-SetupSuccess 'Dispositivo reiniciado.'
        $restarted++
    }
    else {
        Write-SetupWarning "pnputil devolvio $LASTEXITCODE : $($output -join ' ')"
    }
}

if ($DryRun) {
    Write-SetupInfo "Resumen: $restarted dispositivo(s) a reiniciar."
    return
}

# Tell what adb sees now. adb is installed by PhoneBox's own setup (Google.PlatformTools)
# or found on PATH in other machines.
if ($restarted -gt 0) {
    Start-Sleep -Seconds 5
    $adb = (Get-Command adb.exe -ErrorAction SilentlyContinue | Select-Object -First 1)
    if ($adb) {
        $devicesNow = @(& $adb.Source devices 2>&1 | Select-Object -Skip 1 | Where-Object { "$_".Trim() })
        if ($devicesNow.Count -gt 0) {
            Write-SetupSuccess "adb ve: $($devicesNow -join ' | ')"
        }
        else {
            Write-SetupWarning 'adb todavia no ve el telefono (puede necesitar unos segundos mas o aceptar el cartel en el celular).'
        }
    }
    else {
        Write-SetupInfo 'adb no esta en el PATH: se omite la verificacion.'
    }
}

Write-SetupInfo 'Si el agente ya estaba corriendo, PhoneBox deberia reconectar en unos segundos.'
