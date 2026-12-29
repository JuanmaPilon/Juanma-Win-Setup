# AGENTS.md

Guía para cualquier agente (Copilot, Claude Code, Codex, Cursor, etc.) que trabaje en este repo.
Este archivo es la **fuente de verdad**. `.github/copilot-instructions.md` sólo apunta acá.

---

## Qué es este repo

Infraestructura-como-código para **Windows 11** (incluye LTSC IoT). El objetivo es reinstalar Windows
desde cero y dejar la PC **virtualmente idéntica** a una máquina de referencia, sin trabajo manual.
Es un repo **público**: sólo código, scripts y documentación.

Flujo esperado en una máquina nueva:

1. Instalar Winget.
2. Instalar apps desde `apps/winget-apps.txt` y desinstalar lo deprecado de `apps/winget-remove.txt`.
3. Importar los backups de configuración desde `private-configs/` (copiados a mano desde la máquina de referencia).

## Reglas que no se negocian

1. **`private-configs/` nunca se commitea.** Contiene datos personales. Está en `.gitignore` y ahí se queda.
2. **Nunca hardcodear `C:\Users\<usuario>`.** Usar `$env:USERPROFILE`, `%APPDATA%`, `%LOCALAPPDATA%`,
   `%ProgramData%`. Cada máquina puede tener un nombre de usuario distinto y todo tiene que seguir funcionando.
3. **Idempotente.** Correr cualquier script dos veces no debe romper nada ni duplicar estado.
4. **Un script = una responsabilidad.** No mezclar etapas.
5. **Nunca commitear** instaladores, claves de licencia, seriales, tokens ni capturas con datos personales.
6. **No inventar rutas ni IDs de paquetes.** Verificar con `winget search <nombre>` antes de agregar un ID.
7. **No usar hacks de registro** si existe una API soportada o un setting documentado.

## Convenciones de PowerShell

- `Set-StrictMode -Version Latest` en todos los scripts.
- Exportadores: `$ErrorActionPreference = 'Stop'` (si falla el export, tiene que fallar fuerte).
- Importadores: `$ErrorActionPreference = 'Continue'` (warning + seguir, nunca abortar el setup completo).
- **Todo mensaje de consola va por `modules/SetupHelpers.psm1`**: `Write-SetupStep`, `Write-SetupInfo`,
  `Write-SetupSuccess`, `Write-SetupWarning`, `Write-SetupError`, `Write-SetupBanner`, `Write-SetupRule`,
  `Write-SetupMenuItem`, `Write-SetupProgress`, `Clear-SetupProgress`.
  Los importadores **deben** importar el módulo con `-Force` o los helpers no existen.
- Resolver rutas desde `$PSScriptRoot`, nunca desde el directorio actual.
- Todo importador acepta `-RepositoryRoot` y `-DryRun`, y hace backup de lo que pisa (`*.bak-<timestamp>`).

## Flujo de trabajo con Git

Este es un **repo personal**: el dueño maneja las ramas y trabaja directo sobre `main`.

- **Commitear y pushear directo a `main`.** No crear ramas de feature, no abrir PRs, no hacer forks.
  Las "buenas prácticas" de PR + review no aplican acá; no las propongas.
- Los avisos del remoto al pushear (`Bypassed rule violations for refs/heads/main`: _Commits must have
  verified signatures_, _Changes must be made through a pull request_, _Cannot change this locked branch_)
  son **esperados**: hay branch protection configurada en GitHub y el push pasa por ser el dueño.
  No hay nada que arreglar — **no** cambies la configuración del repo ni abras un PR para "cumplir".
- Mensajes de commit en imperativo y con scope, como los que ya usa el repo:
  `feat(wisp):`, `fix(repos):`, `docs(audio):`, `chore:`. Un commit por cambio coherente.
  Si el "por qué" no es obvio, agregar un segundo `-m` con el cuerpo.
- Nunca `git push --force` ni reescribir historia ya pusheada, salvo pedido explícito del dueño.
- Validar antes de commitear: ver la receta de validación más abajo.

## Mapa del repo

| Ruta                        | Qué hay                                                                                     |
| --------------------------- | ------------------------------------------------------------------------------------------- |
| `Menu.cmd`                  | Launcher recomendado → `scripts/Menu.ps1`                                                   |
| `Setup.ps1`                 | Pipeline completo: Apps → Manual → Cleanup → Repos → Import-Configs → Finalize              |
| `apps/winget-apps.txt`      | IDs de Winget a instalar, uno por línea, `#` para comentarios                               |
| `apps/winget-remove.txt`    | Denylist de paquetes deprecados: `PackageId \| DisplayNamePattern \| ExtraSilentArgs`       |
| `repos/personal-repos.txt`  | URLs de repos privados a clonar en el perfil del usuario (sólo URLs, nunca credenciales)    |
| `configs/<mod>/`            | `import.ps1` + `README.md` de cada módulo (público: sólo esos dos archivos)                 |
| `scripts/`                  | `Export-*.ps1`, `Install-*.ps1`, `Import-*.ps1`, `Remove-*.ps1`, `Update-*.ps1`, `Menu.ps1` |
| `modules/SetupHelpers.psm1` | Helpers compartidos de consola y Winget                                                     |
| `registry/`                 | `.reg` agrupados para cambios excepcionales (vacío por ahora)                               |
| `docs/`                     | Notas de decisiones y cosas ya probadas                                                     |
| `private-configs/`          | Backups reales. **GIT-IGNORED**                                                             |

Módulos de configuración: `powertoys`, `windows-ui`, `startup`, `terminal`, `wisp`, `phonebox`, `lhm`, `network`, `git`,
`manual-installs` (manifiesto `apps.json` + docs).

El backup de recuperación es **copiar la carpeta `private-configs/` completa** a un medio externo (USB,
nube, otra PC). No existe script de empaquetado a propósito: nunca dejarla dentro del repo.

El cleanup de apps deprecadas mata los procesos de la app, prueba `winget uninstall --silent` y cae al
uninstaller propio con su switch silencioso (MSI `/qn`, NSIS `/S`, Inno `/VERYSILENT`, Squirrel, familia
Firefox `helper.exe -ms`). `-AllowInteractiveFallback` es el último recurso, opt-in.

**Repos personales.** `repos/personal-repos.txt` lista repos privados (una URL por línea, `#` para
comentarios; `owner/repo` se expande a `https://github.com/owner/repo`). `scripts/Clone-PersonalRepos.ps1`
los clona en `$env:USERPROFILE` usando el último segmento de la URL como nombre de carpeta. Es idempotente
(`git clone` si no existe, `git pull --ff-only` si existe), tolerante (warning + sigue) y soporta `-DryRun`.
Una carpeta con el mismo nombre pero sin `.git` adentro **no se toca**: pisarla puede borrar datos del usuario.
Las credenciales las resuelve **Git Credential Manager** (`credential.helper=manager`, activo a nivel system
con Git for Windows): nunca hay tokens en el repo. El script corre con `GIT_TERMINAL_PROMPT=0` para que un
clone sin credenciales falle rápido en vez de colgar el setup.

## Puntos de entrada y comandos

```powershell
# menú interactivo (vía recomendada, incluye detección de admin y elevación)
.\Menu.cmd

# pipeline completo; soporta -DryRun, -SkipApps, -SkipManual, -SkipCleanup, -SkipRepos, -SkipConfigs, -SkipFinalize
.\Setup.ps1 -DryRun
```

Etapas sueltas:

| Etapa                   | Script                                                                                       | `-DryRun`       |
| ----------------------- | -------------------------------------------------------------------------------------------- | --------------- |
| Instalar Winget         | `scripts/Install-Winget.ps1`                                                                 | —               |
| Instalar apps           | `scripts/Install-Apps.ps1 -RepositoryRoot .`                                                 | sí              |
| Apps manuales           | `scripts/Install-ManualApps.ps1 -RepositoryRoot .` (lee `configs/manual-installs/apps.json`) | sí              |
| Desinstalar deprecados  | `scripts/Remove-DeprecatedApps.ps1 -RepositoryRoot .`                                        | sí              |
| Clonar repos personales | `scripts/Clone-PersonalRepos.ps1 -RepositoryRoot .` (idempotente: clone o pull)              | sí              |
| Importar configs        | `scripts/Import-Configs.ps1 -RepositoryRoot .` (propaga `-DryRun` a todos los importers)     | sí              |
| Actualizar todo         | `scripts/Update-Apps.ps1 -RepositoryRoot .`                                                  | sí (sólo lista) |
| Exportar todo           | opción 5 del menú, o `scripts/Export-<Modulo>.ps1`                                           | —               |
| Finalize                | `scripts/Finalize.ps1 -RepositoryRoot .`                                                     | sí              |

### Apps manuales y la bandeja de instaladores

`scripts/Install-ManualApps.ps1` lee `configs/manual-installs/apps.json` (público, sin binarios) y busca cada
instalador con la lista `patrones` (globs) de la entrada, en este orden:

1. `private-configs/manual-installs/<carpeta>/` — la copia curada, la que va al backup.
2. La raíz del `-SourceRoot` — la **bandeja plana**, para lo recién bajado, sin ordenar ni renombrar.

Gana el archivo más nuevo por fecha, así que actualizar una app es sólo dejar el `.exe` nuevo en la bandeja.
El default de `-SourceRoot` es `private-configs/manual-installs`; para usar `Downloads/installers` como bandeja:

```powershell
.\scripts\Install-ManualApps.ps1 -RepositoryRoot . -SourceRoot "$env:USERPROFILE\Downloads\installers" -DryRun
```

Tipos soportados: `installer` (ejecuta con `silentArgs`, acepta exit `0` y `3010`), `zip` (extrae en `destino`
aplanando la carpeta interna), `exe` (copia un binario portable sobre `destino`; **no** reinicia la app, así que
si estaba abierta hay que cerrarla y volver a correr la etapa) y `script` (corre un `.ps1` del fabricante con `args`,
por ejemplo el `setup.ps1` de PhoneBox con `-Yes -NoPhone`; se ejecuta la copia curada, nunca un `irm | iex`).
Una entrada `script` con `"noAdmin": true` se salta con warning si la sesión está elevada, porque el instalador
instala en el perfil del usuario. La búsqueda **nunca** debe romper con StrictMode:
las claves de desinstalación sin `DisplayName` devuelven `$null`, y leer una propiedad de `$null` tira excepción.


### Cambiar el monitor principal (modo trabajo / juego)

`Change-Monitor.cmd` → `scripts/Toggle-PrimaryDisplay.ps1`, que usa **MultiMonitorTool** (NirSoft, portable,
en `%LOCALAPPDATA%\Programs\MultiMonitorTool`). Sirve para tener el Start, los toasts y los flyouts en el
monitor que estás mirando sin dejar de usar el otro para juegos: Windows **siempre** los abre en el primario
y no hay setting que lo cambie.

- `-DryRun` imprime el comando `/SetMonitors` que aplicaría, sin tocar nada.
- Verifica el resultado leyendo la posición de cada monitor **desde el driver** y avisa si quedaron superpuestos.
- **Por qué no se hace con la API de Windows:** `ChangeDisplaySettingsEx` + `CDS_SET_PRIMARY` reposiciona el
  monitor pero nunca le cede la primacía, y el lote con `CDS_NORESET` (la única vía documentada) devuelve
  `DISP_CHANGE_BADFLAGS` (-4) en Windows 11. La herramienta usa `SetDisplayConfig`, que es la API moderna.
- **Bug conocido de Windows 11 24H2:** el propio readme de MultiMonitorTool avisa que _"every action you try
  fails completely"_. Síntoma: `/SetPrimary`, `/SetNextPrimary` y `/SetMonitors` devuelven `0` sin cambiar nada.
  Se destraba cambiando algo en Configuración → Pantalla, o desenchufando y reenchufando un monitor, y
  volviendo a intentar.

`/SetNextPrimary` es la forma más corta de un toggle (rota el primario al siguiente monitor), útil si
`/SetMonitors` resulta frágil en alguna configuración.

El atajo se llama **`change-monitor`** y vive en `%APPDATA%\Microsoft\Windows\Start Menu\Programs\change-monitor.lnk`
porque Wisp sólo puede pinear apps de `shell:AppsFolder`. Ese `.lnk` tiene la ruta absoluta del repo, así que en otra
máquina hay que recrearlo (icono `assets\icons\change.ico`, un monitor con dos flechas; los iconos de
los atajos propios salen del `IconLocation` del `.lnk` porque Wisp no permite asignarlos, y los `.ico`
los arma el repo desde los PNG de `assets/icons/src/`: ver `assets/icons/README.md`):

```powershell
$ws = New-Object -ComObject WScript.Shell
$sc = $ws.CreateShortcut("$env:APPDATA\Microsoft\Windows\Start Menu\Programs\change-monitor.lnk")
$sc.TargetPath = (Join-Path (Get-Location) 'Change-Monitor.cmd')
$sc.WorkingDirectory = (Get-Location).Path
$sc.IconLocation = (Join-Path (Get-Location) 'assets\icons\change.ico')
$sc.WindowStyle = 7
$sc.Save()
```

En el launcher de Wisp aparece buscando `change` (o `monitor`), y se puede pinear al dock.

### Fondos de pantalla por franja horaria (día / noche)

`scripts/Set-Wallpaper.ps1` aplica un wallpaper al azar según la hora: de día (por defecto **09:00–19:00**)
usa `Images\Wallpapers\Light Mode` y el resto `Dark Mode`, de `%USERPROFILE%\Juanma-Images` (lo clona
`Clone-PersonalRepos.ps1`). Evita repetir el que ya está puesto, acepta `.jpg/.jpeg/.png/.bmp`, deja
`WallpaperStyle=10` (Rellenar) y aplica con `SystemParametersInfo(SPI_SETDESKWALLPAPER)`.
`-Band day|night` fuerza la franja y `-DryRun` no toca nada.

`scripts/Install-WallpaperTask.ps1` registra la tarea programada **`Wallpaper rotation`** (no necesita admin):
corre al iniciar sesión y cada `-IntervalHours` (default 2), con las franjas `-DayStart 09:00 -NightStart 19:00`.
La acción usa `conhost.exe --headless powershell.exe ...` para **no abrir ninguna ventana**: con
`powershell.exe -WindowStyle Hidden` (lo que usaba la tarea de PhoneBox) la consola igual parpadea un instante.
`-Remove` la borra. Log de cada corrida: `%LOCALAPPDATA%\Win-Setup\wallpaper.log`.

Está enganchado en `scripts/Finalize.ps1` (última etapa del setup): registra la tarea y aplica el fondo de la
franja actual; si no está `Juanma-Images`, avisa y sigue. `SystemParametersInfo` pone el mismo archivo en todos
los monitores (distinto por monitor requeriría `IDesktopWallpaper`).

## Cómo validar un cambio (obligatorio antes de dar por terminado)

```powershell
# 1. Sintaxis (no ejecuta nada)
foreach ($f in @('.\Setup.ps1', '.\scripts\Menu.ps1', '.\configs\wisp\import.ps1')) {
    $e = $null
    $null = [System.Management.Automation.Language.Parser]::ParseFile((Resolve-Path $f), [ref]$null, [ref]$e)
    if ($e.Count) { $e | ForEach-Object { "$f L$($_.Extent.StartLineNumber): $($_.Message)" } } else { "OK $f" }
}

# 2. Importers en seco
.\configs\wisp\import.ps1 -RepositoryRoot . -DryRun

# 3. Pipeline en seco (no instala ni escribe nada)
.\Setup.ps1 -DryRun -SkipApps -SkipCleanup -SkipFinalize
```

Además: si tocaste un exportador, **corrélo de verdad** y confirmá que los archivos aparecen en
`private-configs/<mod>`. Si tocaste un importador, probá un caso borde (ruta con espacios, comando sin
comillas, usuario distinto).

## Cómo agregar un módulo de configuración

1. `scripts/Export-<Modulo>.ps1` → escribe en `private-configs/<modulo>` (default), regenerando el árbol limpio.
2. `configs/<modulo>/import.ps1` → `param([Parameter(Mandatory)][string]$RepositoryRoot, [switch]$DryRun)`,
   prefiere `private-configs/` y cae a `configs/` como fallback público.
3. `configs/<modulo>/README.md` → qué cubre, cómo se usa, gotchas.
4. Enganchar el export en la opción "Export everything" de `scripts/Menu.ps1`.
5. Agregar la protección en `.gitignore` (ignorar todo el módulo y permitir sólo `import.ps1` y `README.md`).
6. Actualizar `README.md` y este archivo.
7. Validar con la receta de arriba.

## Permisos de administrador

Necesitan elevación: cualquier cosa de nivel máquina (`HKLM`, `%ProgramData%`, servicios). Hoy el único módulo que la
necesita de forma real es `configs/network` (propiedades avanzadas del driver de red y `PnPCapabilities`); sin elevación
escribir devuelve `Access is denied`. El menú detecta si la sesión es admin y ofrece relanzarse elevado. Si un
script descubre que le falta elevación, tiene que **decirlo fuerte y salir limpio** (no fallar a medias): es lo que
hace `configs/network/import.ps1`, que sale sin tocar nada pero permite `-DryRun` sin admin porque sólo lee.

## Trampas ya resueltas (no reintroducir)

- **Variables de entorno sin filtrar** rompen `TEMP`/`TMP` en el destino y dejan inutilizables los instaladores
  basados en Squirrel/Electron. Denylist obligatoria (`TEMP`, `TMP`, `USERPROFILE`, `APPDATA`, `LOCALAPPDATA`, …)
  y normalización de rutas del perfil a tokens portables.
- **Parser de startup**: cortar el comando en el primer espacio rompe rutas sin comillas con espacios.
  Usar regex sobre la ruta con extensión (`.exe|.bat|.cmd|.lnk|.msc|.com`). Además, filtrar entradas _stale_
  (ejecutable inexistente) al exportar: si en el backup ves una entrada muerta, volvé a correr el export.
- **Importadores que no frenan la app dueña del archivo** escriben y después la app pisa todo al cerrarse.
  Patrón: parar → escribir → volver a arrancar (Wisp).
- **PowerToys**: `backup_restore_settings.json` en `%LOCALAPPDATA%\PowerToys` y el `.ptb` en
  `Documents/PowerToys/Backup` son necesarios para Command Palette y atajos. La visibilidad de íconos de
  bandeja depende de Windows (`HKCU\Control Panel\NotifyIconSettings`), no de PowerToys.
- **`-DryRun` tiene que propagarse** de punta a punta. Un `Setup.ps1 -DryRun` que escribe de verdad es un bug.
- **Apps instaladas fuera de Winget** no aparecen en `winget list`: el cleanup no las ve. Si una app se
  instaló a mano, hay que sacarla a mano o documentarla en `configs/manual-installs/README.md`.

## Estado actual de las decisiones (2026-12)

- **Wisp es la taskbar**: es un dock + launcher (Rust, ~2 MB, sin admin) que oculta
  la taskbar de Windows. Config en `%APPDATA%\wisp\config.toml` (un solo archivo), autostart vía
  `HKCU\...\Run` como `Wisp`. **No tiene paquete en Winget**: instalación manual en
  `%LOCALAPPDATA%\Programs\Wisp`. No tiene botón de Start en el dock (sólo el de búsqueda).
  Wisp se auto-actualiza y parsea su config al arrancar; los comandos propios (`change-monitor`, `hub-restart`) son
  accesos `.lnk` del menú Inicio a `.cmd` de la raíz (no hay campo de comandos en Wisp), ver `configs/wisp/README.md`.
- **FancyZones** cubre "abrir ventanas nuevas en el monitor activo" (`openWindowOnActiveMonitor = true`).
  No hace falta nada más para eso, y tener dos cosas compitiendo rompe el resultado.
- **SoundSwitch es el switcher (2026-11-26).** El primer intento se descartó porque al cambiar de dispositivo,
  sobre todo en juego, la PC parpadeaba y quedaba trabada. El registro de eventos no mostraba ni un `TDR`
  (4101) ni reinicios de `Audiosrv`, así que la causa era el **banner overlay**, no el audio. Con
  notificaciones en `Sound only` y sin triggers está en uso diario sin problemas desde el 2026-11-20.
  Decisiones y descartes en `docs/audio-bluetooth.md`.
- **Audio Bluetooth**: los auriculares exponen `Hands-Free` (mono, calidad de llamada) y A2DP (estéreo).
  La solución de raíz es destildar "Manos libres Telephony" en las propiedades del dispositivo.
- **PhoneBox reemplaza al panel del celular (2026-12-13).** Agente local en `%LOCALAPPDATA%\PhoneBox\app` que sirve
  el panel en `127.0.0.1:8765` y empuja el APK al teléfono por **adb** (lo instala su propio setup, por eso
  `Google.PlatformTools` no está en `apps/winget-apps.txt`). No hay paquete en Winget ni entrada de desinstalación
  (se instala por `setup.ps1`), así que el cleanup no lo ve: vive en `configs/manual-installs` como `tipo: "script"`.
  Corre como el usuario y **no** acepta sesión elevada. La config (`config.json`, `usb-phones.json`, `lan-cert.pfx`)
  tiene claves de integraciones y se respalda en `configs/phonebox`.
- **PhoneBox USB al boot y comando `hub-restart` (2026-12-16).** Tras reiniciar Windows, adb no completa el
  handshake con el Redmi 13C (`unauthorized` o vacío); lo que lo destraba es **reiniciar el server de adb**
  (`kill-server` / `start-server`), no `pnputil /restart-device`. `scripts/Refresh-PhoneBoxUsb.ps1` hace el
  reintento (log en `%LOCALAPPDATA%\PhoneBox\usb-refresh.log`; sin admin sólo reinicia el server de adb) y
  `scripts/Install-PhoneBoxUsbTask.ps1` registra/borra la tarea `PhoneBox USB refresh` (al iniciar sesión,
  `/RL HIGHEST`). **La tarea está desregistrada**: se sacó cuando se emparejó el teléfono por Wi-Fi; el atajo
  `hub-restart` (`Hub-Restart.cmd`) corre el script directo si la tarea no existe. El par por Wi-Fi no queda
  recordado por defecto (`wifiAdb.autoConnect=false`, `phones: []`). Detalle en `configs/phonebox/README.md`.
- **Panel de PhoneBox personalizado y Discord (2026-12-17).** El `config.json` privado tiene 29 páginas: `home`, la
  página **Discord** (2ª) y **17 `test-*`** para seguir eligiendo combinaciones (se borran cuando el dueño elija; ya
  se sacaron `test-sonido2`, `test-micro` y `test-dev`). Sin página ni widgets de IA (`quotas`, `quotaring`,
  `sessions`; DeepSeek todavía sin soporte) y `display.idleReturnSec = 0` (no vuelve solo al home).
  - **Home**: `clock` 4×2 (`status`, `weather`, `align: center`), `media` 4×3, `calendar` 4×4, `quote` 4×3, y a la
    derecha `gauge` cpu/cputemp/gpu/gputemp/ram (2×2) + `stat` net (2×2).
  - **Discord** (página `discord`): un `discord-bar` 12×6 con `control: true`, `autoHide: false` y
    `backgroundMode: theme` → `Mic off · Sound · Screen · Leave` + chips de miembros; fuera de un canal muestra el
    placeholder "Not in a voice channel". `discord.chat = false` (sin pestaña Chat). El botón `Screen` necesita un
    widget `discord` con `control: true` en alguna página (es el de `Test Varios`). `screenShare` y `allowControl`
    siguen activos.
  - **Regla** `discord-call`: `mic-in-use` (match `Discord`) → `goto` página `discord`, `whileActive: false`. Ojo:
    muteado en Discord el mic no está en uso y no dispara. No hay trigger de Discord en las reglas.
  - El layout `focus` del widget `discord` es el único con **Soundboard** (pestaña) y botones redondos grandes; sus
    proporciones (48/52, discos de 50 px) y los chips de miembros son fijos en el CSS del panel.
  - **LibreHardwareMonitor (2026-12-28)**: está en `apps/winget-apps.txt`
    (`LibreHardwareMonitor.LibreHardwareMonitor`, portable + dependencia `namazso.PawnIO`; última release v0.9.6).
    Es lo único que da `cputemp`/`cpupower`/`hotspot` a PhoneBox: hay que correrlo **elevado** con
    *Options → Remote Web Server → Run* (puerto 8085 = `libreHardwareMonitorPort`). Si no está, el gauge de
    CPU temp queda en `—` y `/api/info` dice `"lhm": "unavailable"`. Como es portable no trae acceso en el menú
    Inicio (Wisp no lo ve): `scripts/Install-LhmShortcut.ps1` crea el `.lnk` en Start Menu con *Ejecutar como
    administrador* (lo llama `Finalize.ps1`; `-Remove` lo borra). Su config (`LibreHardwareMonitor.config`, ~1 MB)
    vive al lado del exe, no en `%APPDATA%`: la respalda `scripts/Export-Lhm.ps1` (`private-configs/lhm`) y la
    restaura `configs/lhm/import.ps1` (cierra LHM antes, porque escribe la config al salir; ver `configs/lhm/README.md`).
  - Inventario de widgets probados: `docs/phonebox-widgets.md`; cómo se edita el config y setup de Discord:
    `configs/phonebox/README.md`.
- **Chipset AMD y DeepSeek Harness son manuales (2026-12-13).** El chipset B550 no está en Winget y DeepSeek Harness
  (developer preview, ~297 MB) sólo se publica en GitHub; el paquete de Winget con ese nombre es un wrapper de
  terceros. Los instaladores quedan en `private-configs/manual-installs/{amd-chipset,deepseek-harness}`.
- **Red Realtek 2.5GbE: el link se caía a 0 Kbps (2026-12-13).** `configs/network/import.ps1` apaga Green Ethernet,
  EEE, Advanced EEE, Interrupt Moderation y PowerSavingMode, y deja `PnPCapabilities=24`. El link quedaba en `Up`
  pero sin pasar paquetes hasta reiniciar; la prueba que lo confirma es deshabilitar/habilitar el adaptador y ver
  que vuelve sin reiniciar la PC. `Get-NetAdapterPowerManagement` no funciona en este chip: el ahorro de energía se
  toca por la clave de clase. El driver recomendado (paquete NDIS "Not Support Power Saving") se instala a mano.

## Pendientes conocidos

- Export/import del perfil de Firefox (`Export-Firefox.ps1` + `configs/firefox/import.ps1`).
- Startup a nivel máquina (`HKLM\...\Run` + carpeta Startup común), requiere admin.
- Validar si el toggle de "Manos libres Telephony" alcanza como solución completa de audio.
- `configs/git/README.md` falta (existe el `import.ps1`).
- Validación end-to-end en una segunda máquina después de cada cambio grande.
- Validar el bootstrap de repos en una máquina **limpia**: el flujo ya existe (`repos/personal-repos.txt`),
  pero todavía no se corrió en un Windows recién instalado, donde Git Credential Manager pide auth la
  primera vez. Nunca hardcodear la ruta del usuario.
- Probar el emparejamiento Wi-Fi de PhoneBox con teléfono recordado/`autoConnect` (`configs/phonebox/README.md`).
- Decidir qué páginas `test-*` de PhoneBox quedan como definitivas y borrar las demás (ver `docs/phonebox-widgets.md`).

## Dónde está el detalle

- `README.md` — visión general y quick start.
- `docs/README.md` — índice de notas de decisiones.
- `docs/audio-bluetooth.md` — audio/Bluetooth: qué se probó y por qué.
- `docs/phonebox-widgets.md` — widgets de PhoneBox probados y qué necesita cada uno.
- `configs/<mod>/README.md` — cada módulo, con sus gotchas.
- `configs/manual-installs/README.md` — apps sin paquete en Winget.
