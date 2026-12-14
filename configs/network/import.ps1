[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$RepositoryRoot,
    [switch]$DryRun,
    # El adaptador se busca por descripcion para que funcione en otra PC con el
    # mismo chip: el nombre de la conexion ("Ethernet") lo pone el usuario.
    [string]$AdapterPattern = 'Realtek.*2\.5GbE',
    # Los cambios de propiedades avanzadas piden un reset del adaptador para
    # tomar efecto; el reset corta la conexion unos segundos.
    [switch]$SkipRestart
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

Import-Module (Join-Path $RepositoryRoot 'modules/SetupHelpers.psm1') -Force

Write-SetupStep 'Red: estabilidad del adaptador Realtek 2.5GbE'

function Test-Elevated {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Escribir propiedades del driver o PnPCapabilities sin admin da "Access is denied",
# asi que se avisa y se sale limpio en vez de fallar a medias. En -DryRun alcanza
# con leer.
if (-not $DryRun -and -not (Test-Elevated)) {
    Write-SetupWarning 'Este modulo necesita una sesion de administrador: cambia propiedades del driver y el registro del adaptador.'
    Write-SetupWarning 'Queda pendiente. Relanza el setup elevado (el menu lo ofrece) o correlo a mano con -DryRun para ver que haria.'
    return
}

$adapter = Get-NetAdapter -Physical -ErrorAction SilentlyContinue |
    Where-Object { $_.InterfaceDescription -match $AdapterPattern } |
    Select-Object -First 1

if (-not $adapter) {
    Write-SetupWarning "No hay ningun adaptador que matchee '$AdapterPattern' en esta PC; se omite."
    return
}

Write-SetupInfo "Adaptador: $($adapter.Name) - $($adapter.InterfaceDescription)"
Write-SetupInfo "Estado   : $($adapter.Status), $($adapter.LinkSpeed)"

# Por que estos y no otros: el sintoma es el link quedandose en 0 Kbps hasta
# reiniciar. La causa son las funciones de ahorro de energia del PHY (Green
# Ethernet y EEE, que bajan el link a un estado del que no vuelve) y el batching
# de interrupciones, que se cuelga en este chipset (tx hang).
$settings = @(
    @{ Keyword = 'EnableGreenEthernet'; Display = 'Green Ethernet'; Value = 0 }
    @{ Keyword = '*EEE'; Display = 'Energy-Efficient Ethernet'; Value = 0 }
    @{ Keyword = 'AdvancedEEE'; Display = 'Advanced EEE'; Value = 0 }
    @{ Keyword = '*InterruptModeration'; Display = 'Interrupt Moderation'; Value = 0 }
    @{ Keyword = 'PowerSavingMode'; Display = 'Power Saving Mode'; Value = 0 }
)

$cambios = 0
$yaEstaba = 0
$omitidos = 0
$fallidos = 0

foreach ($setting in $settings) {
    $props = @(Get-NetAdapterAdvancedProperty -Name $adapter.Name -RegistryKeyword $setting.Keyword -ErrorAction SilentlyContinue)
    if ($props.Count -eq 0) {
        # No todos los drivers exponen todas las opciones: se salta, no se inventa.
        Write-SetupWarning "El driver no expone '$($setting.Display)' ($($setting.Keyword)); se omite."
        $omitidos++
        continue
    }

    # Los keywords multi-valor (*EEE trae EEE + Advanced EEE) vuelven como una fila
    # por cada sub-valor, asi que hay que revisarlos todos.
    $pendientes = @($props | Where-Object { "$($_.RegistryValue)" -ne "$($setting.Value)" })
    if ($pendientes.Count -eq 0) {
        Write-SetupInfo "$($setting.Display): ya estaba deshabilitado."
        $yaEstaba++
        continue
    }

    $actual = ($pendientes | ForEach-Object { "$($_.DisplayValue)" }) -join ' / '

    if ($DryRun) {
        Write-SetupInfo "[dry run] $($setting.Display): '$actual' -> 'Disabled'"
        $cambios++
        continue
    }

    try {
        # Primero por valor numerico (lo normal en Realtek). Si el keyword es
        # multi-valor, el driver rechaza el numero y hay que usar la etiqueta.
        try {
            Set-NetAdapterAdvancedProperty -Name $adapter.Name -RegistryKeyword $setting.Keyword `
                -RegistryValue $setting.Value -NoRestart -ErrorAction Stop
        }
        catch {
            Set-NetAdapterAdvancedProperty -Name $adapter.Name -RegistryKeyword $setting.Keyword `
                -DisplayValue 'Disabled' -NoRestart -ErrorAction Stop
        }

        $verificacion = @(Get-NetAdapterAdvancedProperty -Name $adapter.Name -RegistryKeyword $setting.Keyword -ErrorAction SilentlyContinue)
        $siguePendiente = @($verificacion | Where-Object { "$($_.RegistryValue)" -ne "$($setting.Value)" })
        if ($siguePendiente.Count -gt 0) {
            Write-SetupWarning "$($setting.Display): el driver acepto el cambio pero sigue en '$(( $siguePendiente | ForEach-Object { $_.DisplayValue }) -join ' / ')'."
            $fallidos++
            continue
        }

        Write-SetupSuccess "$($setting.Display): '$actual' -> 'Disabled'."
        $cambios++
    }
    catch {
        Write-SetupWarning "No se pudo cambiar '$($setting.Display)': $($_.Exception.Message)"
        $fallidos++
    }
}

# Windows tiene su propio switch encima del driver: "Permitir que el equipo apague
# este dispositivo para ahorrar energia". PnPCapabilities=24 (0x18) lo desactiva.
# El cmdlet Get/Set-NetAdapterPowerManagement no anda en este chip (responde
# "A device attached to the system is not functioning"), asi que se usa la clave
# de clase del adaptador, que es la misma que toca el Administrador de dispositivos.
$classRoot = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}'
$adapterKey = $null
foreach ($key in Get-ChildItem $classRoot -ErrorAction SilentlyContinue) {
    $props = Get-ItemProperty $key.PSPath -ErrorAction SilentlyContinue
    if ($null -eq $props) { continue }
    $desc = $props.PSObject.Properties['DriverDesc']
    if ($null -ne $desc -and "$($desc.Value)" -eq $adapter.InterfaceDescription) {
        $adapterKey = $props
        break
    }
}

if ($null -eq $adapterKey) {
    Write-SetupWarning 'No se encontro la clave de clase del adaptador: no se pudo revisar el ahorro de energia de Windows.'
}
else {
    $capabilities = $adapterKey.PSObject.Properties['PnPCapabilities']
    $capValue = if ($capabilities) { [int]$capabilities.Value } else { $null }

    if ($capValue -eq 24) {
        Write-SetupInfo 'Ahorro de energia de Windows: ya estaba deshabilitado (PnPCapabilities=24).'
        $yaEstaba++
    }
    elseif ($DryRun) {
        Write-SetupInfo "[dry run] PnPCapabilities: $(if ($null -eq $capValue) { '(sin valor)' } else { $capValue }) -> 24 (desactiva el ahorro de energia del adaptador)"
        $cambios++
    }
    else {
        try {
            New-ItemProperty -Path $adapterKey.PSPath -Name 'PnPCapabilities' -Value 24 -PropertyType DWord -Force -ErrorAction Stop | Out-Null
            Write-SetupSuccess 'Ahorro de energia de Windows deshabilitado (PnPCapabilities=24).'
            $cambios++
        }
        catch {
            Write-SetupWarning "No se pudo escribir PnPCapabilities: $($_.Exception.Message)"
            $fallidos++
        }
    }
}

if ($DryRun) {
    Write-SetupInfo "Resumen: $cambios cambio(s) pendiente(s), $yaEstaba ya estaban, $omitidos no aplican, $fallidos fallaron."
    Write-SetupWarning 'Dry run: no se modifico ninguna propiedad del adaptador.'
    return
}

if ($cambios -eq 0) {
    Write-SetupSuccess 'El adaptador ya estaba configurado: no hubo nada que cambiar.'
    return
}

# Las propiedades avanzadas quedan escritas pero el driver las lee al inicializar
# el link; sin un reset del adaptador no toman efecto.
if (-not $SkipRestart) {
    Write-SetupWarning "Reiniciando el adaptador para aplicar los cambios (la conexion se corta unos segundos)..."
    try {
        Restart-NetAdapter -Name $adapter.Name -ErrorAction Stop
    }
    catch {
        Write-SetupWarning "No se pudo reiniciar el adaptador: $($_.Exception.Message). Reinicialo a mano o reinicia la PC."
        return
    }

    # Restart-NetAdapter vuelve enseguida; el link tarda un poco en levantar.
    for ($i = 0; $i -lt 40; $i++) {
        $refrescado = Get-NetAdapter -Name $adapter.Name -ErrorAction SilentlyContinue
        if ($refrescado -and $refrescado.Status -eq 'Up') { break }
        Start-Sleep -Milliseconds 500
    }

    $final = Get-NetAdapter -Name $adapter.Name -ErrorAction SilentlyContinue
    if ($final) {
        Write-SetupSuccess "Adaptador de nuevo arriba: $($final.Status), $($final.LinkSpeed)."
    }
}
else {
    Write-SetupWarning 'Los cambios quedan pendientes hasta que se reinicie el adaptador o la PC (-SkipRestart).'
}

Write-SetupInfo "Resumen: $cambios cambio(s), $yaEstaba ya estaban, $omitidos no aplican, $fallidos fallaron."
