# Wisp configuration

[Wisp](https://github.com/SumirSeth/wisp) es un launcher + dock para Windows 11 que **reemplaza la taskbar**: la oculta y dibuja su propio dock (apps, tray, estado, reloj) que sigue al monitor donde está el mouse.

## Instalación del programa

No hay paquete en Winget todavía (`SumirSeth.Wisp` no existe en el índice). Instalación manual:

1. Descargar el release del [repo](https://github.com/SumirSeth/wisp/releases/latest). Desde la **0.9.0** es un
   `.exe` portable único; hasta la 0.8.0 era `wisp-vX-x86_64-windows.zip`.
2. Si vino zippeado, extraer en `%LOCALAPPDATA%\Programs\Wisp`; si es el `.exe` suelto, copiarlo como
   `%LOCALAPPDATA%\Programs\Wisp\wisp.exe`.
3. Ejecutar `wisp.exe` (abre Settings y registra el autostart + el shortcut).

También lo instala `scripts/Install-ManualApps.ps1` (`tipo: "exe"` en `configs/manual-installs/apps.json`), buscando
`wisp*.exe` en la bandeja de instaladores. **Si Wisp está corriendo la copia falla**: cerralo y volvé a correr la etapa.

> **Nunca** dejar Wisp corriendo desde `Downloads`: el backup de startup guarda la ruta del `.exe`, y en otra PC esa ruta no existe.

Wisp no está firmado, así que SmartScreen va a avisar la primera vez (Más información → Ejecutar de todas formas).

## Qué exporta/importa

- `config.toml` — toda la configuración (dock, launcher, apariencia, búsqueda).
- `dock-pins.toml` — las apps pineadas al dock, con su orden (archivo aparte, **no** está en `config.toml`).
- `surfaces/*.toml` — paneles propios del launcher, si los tenés.
- `_install.txt` — versión y ruta del `.exe` desde donde se exportó (solo diagnóstico).

Se exporta a `private-configs/wisp/` y se restaura a `%APPDATA%\wisp\`.

## Flujo en una PC nueva

1. Instalar Wisp en `%LOCALAPPDATA%\Programs\Wisp` y abrirlo una vez (crea `%APPDATA%\wisp\config.toml`).
2. Menú → **Import config backups** (o `configs\wisp\import.ps1 -RepositoryRoot <repo>`).
3. El import para Wisp, escribe `config.toml`, y lo vuelve a arrancar.

No necesita admin.

## Ajustes que importan en este setup

| Ajuste                   | Valor               | Por qué                                                                                                                                                                                                                 |
| ------------------------ | ------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `dock_screen`            | `"pointer"`         | El dock aparece en el monitor que tocás con el mouse (y el launcher abre ahí).                                                                                                                                          |
| `hide_taskbar`           | `true`              | Es lo que reemplaza a los mods de taskbar.                                                                                                                                                                              |
| `hotkey`                 | `"Alt+Space"`       | **Conflicto**: es el shortcut por defecto de PowerToys Run. Si activás Run, cambiá uno de los dos.                                                                                                                      |
| `dock_status_group`      | incluye `bluetooth` | Conectar/desconectar los manos libres desde el dock, sin depender del toast de Windows.                                                                                                                                 |
| `file_search_everything` | `true`              | **Necesita Everything instalado y corriendo** (`voidtools.Everything`, ya en `apps/winget-apps.txt`). Sin él, Wisp cae al índice de Windows: más lento y sin cubrir todos los discos. Costo real medido: ~12 MB de RAM. |

Comandos útiles del launcher: `bt` (dispositivos Bluetooth pareados), `wifi off`, `vol 40`, `night light`, `dark mode`, `now` (estado + audio).

## Autostart

Wisp se registra solo con la clave `HKCU\...\Run` llamada `Wisp`. Eso ya lo captura `configs/startup`, así que no hace falta duplicarlo a mano.

## Cómo pinear apps al dock

1. Abrí la app (tiene que estar en el dock para poder pinearla: Wisp no tiene catálogo de apps).
2. Clic derecho sobre su icono en el dock → **Pin to dock**.
3. Para reordenar, arrastrá el icono entre los pines; soltarlo entre las apps corrientes lo despinea.

Los pines se guardan en `%APPDATA%\wisp\dock-pins.toml` y **no** en `config.toml`, así que el export los
respaldá aparte (`dock-pins.toml`). Sin ese archivo, un restore deja el dock sin pines.

```toml
[[pin]]
id = "C:\\Windows\\notepad.exe"
name = "Notepad"
path = "C:\\Windows\\notepad.exe"
```

No hay cajón de apps ni carpetas en el dock: lo más parecido es pinear las de uso diario y usar el launcher
(bandeja vacía = apps recientes) o el menú Start (`Win`) para el resto.

## Atajos propios en el launcher (`change-monitor`, `hub-restart`)

Wisp no tiene un campo de "comandos" propio: indexa el menú Inicio (`shell:AppsFolder`), así que un comando se
agrega con un acceso directo en `%APPDATA%\Microsoft\Windows\Start Menu\Programs\*.lnk` que apunte a un `.cmd`
de la raíz del repo. En el launcher se busca por el nombre del `.lnk` y se puede pinear al dock.

| Atajo            | Apunta a             | Icono                     | Qué hace                                                  |
| ---------------- | -------------------- | ------------------------- | --------------------------------------------------------- |
| `change-monitor` | `Change-Monitor.cmd` | `assets/icons/change.ico` | cambia el monitor principal (`Toggle-PrimaryDisplay.ps1`) |
| `hub-restart`    | `Hub-Restart.cmd`    | `assets/icons/hub.ico`    | reintenta la conexión USB del celular para PhoneBox       |

El icono sale del `IconLocation` del `.lnk` (Wisp no tiene iconos propios para comandos ni pines). Los dos `.ico`
son propios: los PNG aportados por el dueño, convertidos a `.ico` multi-tamaño (ver `assets/icons/README.md`).
Wisp cachea los iconos al arrancar: después de cambiarlos, reiniciarlo (o *Rescan apps* desde el tray).

También hay un acceso para **LibreHardwareMonitor**: `%APPDATA%\Microsoft\Windows\Start Menu\Programs\LibreHardwareMonitor.lnk`
→ `%LOCALAPPDATA%\Programs\LibreHardwareMonitor\LibreHardwareMonitor.exe` (o la copia de `WinGet\Packages` si no
existe la de `Programs`), con el flag **Ejecutar como administrador** (bit `0x2000` de LinkFlags). El zip portable
de Winget no trae acceso: sin el `.lnk` Wisp no lo ve, y sin elevación LHM no lee los sensores. Lo crea
`scripts/Install-LhmShortcut.ps1` (también lo llama `Finalize.ps1`; `-Remove` lo borra, `-DryRun` sólo muestra).
Si no aparece en el launcher después de crearlo, *Rescan apps* o reiniciar Wisp: Wisp cachea la lista de apps.

Los `.lnk` guardan la ruta **absoluta** del repo (y la del `.ico`): en otra máquina hay que recrearlos (plantilla;
cambiar nombre, `.cmd` e icono):

```powershell
$ws = New-Object -ComObject WScript.Shell
$sc = $ws.CreateShortcut("$env:APPDATA\Microsoft\Windows\Start Menu\Programs\change-monitor.lnk")
$sc.TargetPath = (Join-Path (Get-Location) 'Change-Monitor.cmd')
$sc.WorkingDirectory = (Get-Location).Path
$sc.IconLocation = (Join-Path (Get-Location) 'assets\icons\change.ico')
$sc.WindowStyle = 7
$sc.Save()
```

El detalle de `hub-restart` (y su tarea programada opcional) está en `configs/phonebox/README.md`.

## Paneles propios (`surfaces/`)

Wisp permite agregar pantallas propias al launcher: son archivos `.toml` en `%APPDATA%\wisp\surfaces\` y se abren
escribiendo sus `keywords` en el launcher (aparecen como un resultado más; se entra con `Enter`).
No son widgets de escritorio ni botones del dock.

Los bloques disponibles (`kind`) son sólo estos ocho: `clock`, `battery`, `wifi`, `devices`, `volume`,
`outputs`, `apps` (volumen por aplicación) y `media`. No se pueden inventar bloques nuevos.

Este repo respalda `surfaces/*.toml` con `Export-Wisp.ps1`. Panel incluido: `audio.toml` (salidas +
dispositivos Bluetooth + volumen por app + media en una sola pantalla, se abre con `auris` / `sonido`).

> Wisp lee los paneles al arrancar: después de crear o editar uno hay que reiniciarlo para que aparezca.

## Gotchas (cosas que no existen o funcionan distinto)

| Situación                                                   | Solución                                                                                                                                                                                                                                                                         |
| ----------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **No hay botón de Windows/Start en el dock** (solo la lupa) | Es por diseño: las secciones son `launcher`, `apps`, `tray`, `status`, `sound`, `battery`, `wifi`, `bluetooth`, `clock`, y `launcher` es el botón de búsqueda. Para el menú Win+X usá `Win+R` → `devmgmt.msc`, o clic derecho en el chevron `⌄` del dock → **Show the taskbar**. |
| Querés una herramienta de Windows fija en el dock           | Creá un acceso directo al `.msc` en `%APPDATA%\Microsoft\Windows\Start Menu\Programs`; Wisp lo indexa desde `shell:AppsFolder` y se puede pinear (clic derecho → Run as administrator).                                                                                          |
| `Win+X` no aparece                                          | Lo dibuja Explorer anclado a la taskbar, que Wisp oculta. Preferí `Win+R`.                                                                                                                                                                                                       |
| `Alt+Space` no abre Wisp                                    | Choca con PowerToys Run (mismo shortcut por defecto). Cambiá uno de los dos.                                                                                                                                                                                                     |

## Advertencias

- Si Wisp se cierra o crashea, la taskbar de Windows vuelve (con todo el tray). Es la red de seguridad.
- Wisp se actualiza solo (`check_for_updates`); el proyecto es joven y se mueve rápido, así que un cambio de esquema en `config.toml` puede requerir re-exportar.
