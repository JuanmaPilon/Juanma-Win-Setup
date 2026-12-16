[CmdletBinding()]
param(
    # Matches the hardware id of the phone. Default: the Redmi 13C PhoneBox uses here.
    [string]$DevicePattern = 'VID_2717',
    # Give Windows time to finish enumerating USB after logon before touching the device.
    [int]$WaitSeconds = 20,
    # If adb still does not see the phone, restart the USB device again and re-check.
    [int]$Attempts = 5,
    [int]$RetrySeconds = 20,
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

# Restarting the adb server works without admin; pnputil /restart-device does not. A non-elevated
# run (for example the "Monitor-restart" Wisp shortcut) still tries the cheap fix first.
$elevated = Test-Elevated
if (-not $DryRun -and -not $elevated) {
    Write-SetupWarning 'Sin sesion de administrador: solo puedo reiniciar el server de adb (no pnputil /restart-device).'
}

$logPath = Join-Path $env:LOCALAPPDATA 'PhoneBox\usb-refresh.log'

# The task runs hidden, so everything also goes to a log next to PhoneBox's own.
function Write-RefreshLog {
    param([string]$Message)
    try {
        $logDirectory = Split-Path -Parent $logPath
        if (-not (Test-Path -LiteralPath $logDirectory)) {
            New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null
        }
        Add-Content -LiteralPath $logPath -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  $Message" -Encoding UTF8
    }
    catch { }
}

function Find-Adb {
    $command = Get-Command adb.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) { return $command.Source }

    # PhoneBox's own setup installs adb with winget; it is not on PATH.
    $wingetRoot = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'
    if (Test-Path -LiteralPath $wingetRoot) {
        $candidate = Get-ChildItem -LiteralPath $wingetRoot -Directory -Filter 'Google.PlatformTools*' -ErrorAction SilentlyContinue |
            ForEach-Object { Join-Path $_.FullName 'platform-tools\adb.exe' } |
            Where-Object { Test-Path -LiteralPath $_ } |
            Select-Object -First 1
        if ($candidate) { return $candidate }
    }

    return $null
}

# 'device' means adb can talk to the phone; 'unauthorized' or an empty list mean it cannot.
function Test-AdbReady {
    param([string]$AdbPath)
    if (-not $AdbPath) { return $false }

    $lines = @(& $AdbPath devices 2>&1 | Select-Object -Skip 1 | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
    foreach ($line in $lines) {
        if ($line -match '\sdevice$') { return $true }
    }
    return $false
}

function Get-AdbSummary {
    param([string]$AdbPath)
    if (-not $AdbPath) { return 'adb no encontrado' }
    $lines = @(& $AdbPath devices 2>&1 | Select-Object -Skip 1 | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
    if ($lines.Count -eq 0) { return 'adb vacio' }
    return ($lines -join ' ; ')
}

$adb = Find-Adb
Write-RefreshLog "inicio (patron $DevicePattern, $Attempts intento(s), espera inicial ${WaitSeconds}s, adb=$(if ($adb) { $adb } else { 'no encontrado' }))"

# Restarting the device node is the software version of unplugging and plugging the cable:
# it forces Windows (and adb) to enumerate it again, which is what fixes the connection after
# a reboot where the phone was already attached. The first restart is not always enough,
# so retry until adb reports the device as 'device'.
$ready = $false
for ($attempt = 1; $attempt -le $Attempts; $attempt++) {
    if ($attempt -eq 1) {
        if ($WaitSeconds -gt 0 -and -not $DryRun) {
            Write-SetupInfo "Esperando $WaitSeconds s a que Windows termine de enumerar el USB..."
            Start-Sleep -Seconds $WaitSeconds
        }
    }
    elseif ($RetrySeconds -gt 0) {
        Start-Sleep -Seconds $RetrySeconds
    }

    if (Test-AdbReady -AdbPath $adb) {
        Write-RefreshLog "intento ${attempt}: adb ya ve el telefono ($(Get-AdbSummary $adb))"
        Write-SetupSuccess "adb ya ve el telefono: $(Get-AdbSummary $adb)"
        $ready = $true
        break
    }

    # Cheap fix first: restart the adb server. After a boot the server PhoneBox started can
    # miss the phone (adb devices empty) while the phone is fine; killing and starting the
    # server makes adb enumerate the USB interfaces again, without touching the device.
    if ($adb -and -not $DryRun) {
        Write-RefreshLog "intento ${attempt}: reiniciando el server de adb"
        & $adb kill-server 2>&1 | Out-Null
        Start-Sleep -Seconds 1
        & $adb start-server 2>&1 | Out-Null
        Start-Sleep -Seconds 3
        if (Test-AdbReady -AdbPath $adb) {
            Write-RefreshLog "intento ${attempt}: conectado tras reiniciar el adb server ($(Get-AdbSummary $adb))"
            Write-SetupSuccess "adb ve el telefono: $(Get-AdbSummary $adb)"
            $ready = $true
            break
        }
    }

    if (-not $elevated) {
        Write-RefreshLog "intento ${attempt}: adb = $(Get-AdbSummary $adb); sin admin no puedo reiniciar el dispositivo"
        Write-SetupWarning "Intento ${attempt}/${Attempts}: adb todavia no ve el telefono. Para pnputil /restart-device hace falta una consola elevada (o reconectar el cable)."
        break
    }

    $devices = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
        Where-Object { $_.InstanceId -match $DevicePattern })
    if ($devices.Count -eq 0) {
        Write-RefreshLog "intento ${attempt}: no hay dispositivo presente que matchee '$DevicePattern'"
        Write-SetupWarning "Intento ${attempt}/${Attempts}: no hay ningun dispositivo USB presente que matchee '$DevicePattern'."
        continue
    }

    if ($DryRun) {
        foreach ($device in $devices) {
            Write-SetupInfo "[dry run] reiniciaria el adb server y el dispositivo: $($device.FriendlyName) ($($device.InstanceId))"
        }
        return
    }

    Write-RefreshLog "intento ${attempt}: adb = $(Get-AdbSummary $adb); reiniciando $($devices.Count) dispositivo(s)"
    Write-SetupInfo "Intento ${attempt}/${Attempts}: reiniciando $($devices.Count) dispositivo(s) USB"

    foreach ($device in $devices) {
        $output = & pnputil.exe /restart-device $device.InstanceId 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-RefreshLog "  pnputil ok: $($device.InstanceId)"
        }
        else {
            Write-RefreshLog "  pnputil fallo ($LASTEXITCODE): $($device.InstanceId) $($output -join ' ')"
        }
    }

    Start-Sleep -Seconds 8
    if ($adb) {
        & $adb kill-server 2>&1 | Out-Null
        Start-Sleep -Seconds 1
        & $adb start-server 2>&1 | Out-Null
        Start-Sleep -Seconds 3
    }
    if (Test-AdbReady -AdbPath $adb) {
        Write-RefreshLog "intento ${attempt}: conectado tras reiniciar ($(Get-AdbSummary $adb))"
        Write-SetupSuccess "adb ve el telefono: $(Get-AdbSummary $adb)"
        $ready = $true
        break
    }
}

if (-not $ready) {
    Write-RefreshLog "sin exito: $(Get-AdbSummary $adb)"
    Write-SetupWarning "No se pudo hacer que adb vea el telefono tras $Attempts intento(s). Log: $logPath"
}
