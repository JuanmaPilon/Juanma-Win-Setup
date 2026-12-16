[CmdletBinding()]
param(
    # Cada cuantas horas se cambia el fondo.
    [int]$IntervalHours = 2,
    # Franja de dia; el resto es noche (se le pasan a Set-Wallpaper.ps1).
    [string]$DayStart = '09:00',
    [string]$NightStart = '19:00',
    # Opcional: carpeta con los wallpapers si no esta en el default de Set-Wallpaper.ps1.
    [string]$ImagesRoot,
    # Borra la tarea en vez de registrarla.
    [switch]$Remove,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

$scriptDirectory = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$repoRoot = Split-Path -Parent $scriptDirectory
Import-Module (Join-Path $repoRoot 'modules/SetupHelpers.psm1') -Force

$taskName = 'Wallpaper rotation'
$wallpaperScript = Join-Path $scriptDirectory 'Set-Wallpaper.ps1'
$conhost = Join-Path $env:SystemRoot 'System32\conhost.exe'
$powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

Write-SetupStep "Tarea programada: $taskName"

if ($IntervalHours -lt 1 -or $IntervalHours -gt 24) {
    Write-SetupError "IntervalHours tiene que estar entre 1 y 24 (recibi $IntervalHours)."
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

if (-not (Test-Path -LiteralPath $wallpaperScript)) {
    Write-SetupError "No encontre $wallpaperScript; no se puede registrar la tarea."
    return
}

$currentUser = "$env:USERDOMAIN\$env:USERNAME"

# conhost --headless lanza powershell.exe sin crear ventana: la tarea no hace parpadear
# ninguna consola (powershell.exe -WindowStyle Hidden igual muestra una fraccion de segundo).
$arguments = "--headless `"$powershell`" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$wallpaperScript`" -DayStart $DayStart -NightStart $NightStart"
if ($ImagesRoot) { $arguments += " -ImagesRoot `"$ImagesRoot`"" }

if ($DryRun) {
    Write-SetupInfo "[dry run] registraria '$taskName' ($currentUser, sin admin):"
    Write-SetupInfo "  - al iniciar sesion"
    Write-SetupInfo "  - cada $IntervalHours h (franjas: dia $DayStart-$NightStart)"
    Write-SetupInfo "  accion: `"$conhost`" $arguments"
    return
}

$action = New-ScheduledTaskAction -Execute $conhost -Argument $arguments
$logonTrigger = New-ScheduledTaskTrigger -AtLogOn -User $currentUser

# Trigger diario a medianoche con repeticion cada N horas (se rearma solo cada dia).
$dailyTrigger = New-ScheduledTaskTrigger -Daily -At '00:00'
$repetition = New-ScheduledTaskTrigger -Once -At '00:00' -RepetitionInterval (New-TimeSpan -Hours $IntervalHours) `
    -RepetitionDuration (New-TimeSpan -Days 1)
$dailyTrigger.Repetition = $repetition.Repetition

$principal = New-ScheduledTaskPrincipal -UserId $currentUser -LogonType Interactive
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 5)

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger @($logonTrigger, $dailyTrigger) -Principal $principal `
    -Settings $settings -Description "Rota el fondo de pantalla cada $IntervalHours h segun la franja horaria (dia $DayStart-$NightStart)." -Force | Out-Null

Write-SetupSuccess "Tarea '$taskName' registrada: corre al iniciar sesion y cada $IntervalHours h, sin ventana."
Write-SetupInfo "Franjas: dia $DayStart-$NightStart (Light Mode), noche el resto (Dark Mode)."
Write-SetupInfo "Probar ahora:   schtasks /Run /TN `"$taskName`""
Write-SetupInfo "Cambiar horas:  .\scripts\Install-WallpaperTask.ps1 -IntervalHours 2 -DayStart 09:00 -NightStart 19:00"
Write-SetupInfo "Quitarla:       .\scripts\Install-WallpaperTask.ps1 -Remove"
