[CmdletBinding()]
param(
    # Seconds the refresh script waits before touching the device, so Windows finishes
    # enumerating USB after logon.
    [int]$WaitSeconds = 20,
    # Removes the scheduled task instead of creating it.
    [switch]$Remove,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

$scriptDirectory = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$repoRoot = Split-Path -Parent $scriptDirectory
Import-Module (Join-Path $repoRoot 'modules/SetupHelpers.psm1') -Force

$taskName = 'PhoneBox USB refresh'
$refreshScript = Join-Path $scriptDirectory 'Refresh-PhoneBoxUsb.ps1'

Write-SetupStep "Tarea programada: $taskName"

function Test-Elevated {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# A task with RunLevel Highest can only be registered from an elevated session.
if (-not $DryRun -and -not (Test-Elevated)) {
    Write-SetupWarning 'Este script necesita una sesion de administrador (tarea con privilegios mas altos). Se omite.'
    Write-SetupWarning 'Abrí una consola elevada y corré: .\scripts\Install-PhoneBoxUsbTask.ps1   (o agrega -DryRun para ver que haria)'
    return
}

if ($Remove) {
    $existing = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    if (-not $existing) {
        Write-SetupInfo "La tarea '$taskName' no existe: nada que borrar."
        return
    }
    if ($DryRun) {
        Write-SetupInfo "[dry run] borraria la tarea '$taskName'."
        return
    }
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
    Write-SetupSuccess "Tarea '$taskName' eliminada."
    return
}

if (-not (Test-Path -LiteralPath $refreshScript)) {
    Write-SetupError "No encontre $refreshScript; no se puede registrar la tarea."
    return
}

$currentUser = "$env:USERDOMAIN\$env:USERNAME"
$conhost = Join-Path $env:SystemRoot 'System32\conhost.exe'
$powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
# conhost --headless lanza powershell.exe sin crear ventana: la tarea no hace parpadear una consola
# (powershell.exe -WindowStyle Hidden igual muestra una fraccion de segundo).
$arguments = "--headless `"$powershell`" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$refreshScript`" -WaitSeconds $WaitSeconds"

if ($DryRun) {
    Write-SetupInfo "[dry run] registraria '$taskName' al iniciar sesion ($currentUser, privilegios mas altos):"
    Write-SetupInfo "  `"$conhost`" $arguments"
    return
}

$action = New-ScheduledTaskAction -Execute $conhost -Argument $arguments
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $currentUser
$principal = New-ScheduledTaskPrincipal -UserId $currentUser -LogonType Interactive -RunLevel Highest
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 5)

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal `
    -Settings $settings -Description 'Re-enumera el telefono por USB al iniciar sesion (PhoneBox).' -Force | Out-Null

Write-SetupSuccess "Tarea '$taskName' registrada: corre al iniciar sesion y reinicia el dispositivo USB."
Write-SetupInfo "Espera $WaitSeconds s antes de tocar el dispositivo; usa -WaitSeconds N para ajustarlo."
Write-SetupInfo "Probarla ahora:  schtasks /Run /TN `"$taskName`""
Write-SetupInfo "Quitarla:        .\scripts\Install-PhoneBoxUsbTask.ps1 -Remove"
