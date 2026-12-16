# PhoneBox configuration

[PhoneBox](https://github.com/ersinkoc/phonebox) (paquete `net.oxog.phonebox.deskpanel`) es un agente que corre en la PC
y sirve un panel web en `http://127.0.0.1:8765`: el celular lo abre como dashboard y, por **adb**, puede despertar el
teléfono, instalar/actualizar la app y caer a USB cuando el Wi-Fi se corta. También expone widgets de CPU/GPU/RAM,
media, sesiones de agentes de IA y accesos a Steam, Jellyfin, Home Assistant, impresoras 3D, etc.

## Dónde vive cada cosa

| Ruta                                    | Qué es                                                                 |
| --------------------------------------- | ---------------------------------------------------------------------- |
| `%LOCALAPPDATA%\PhoneBox\app`           | el agente (`PhoneBoxAgent.exe`, ~179 MB). Lo instala su `setup.ps1`    |
| `%APPDATA%\PhoneBox\config.json`        | **toda** la configuración: páginas, widgets, integraciones, claves     |
| `%APPDATA%\PhoneBox\usb-phones.json`    | teléfonos autorizados por USB                                          |
| `%APPDATA%\PhoneBox\lan-cert.pfx`       | certificado para emparejar el celular por Wi-Fi                        |
| `%APPDATA%\PhoneBox\last-port`          | puerto de la última sesión (**estado**, no se restaura)                |
| `%LOCALAPPDATA%\PhoneBox\agent.log`     | log del agente                                                         |

Se exporta a `private-configs/phonebox/` y se restaura a `%APPDATA%\PhoneBox\`.

> **`config.json` tiene secretos.** Guarda claves de las integraciones (Discord, Slack, Claude, ollama, MQTT, mail…).
> Por eso el módulo está en `.gitignore` y el backup sólo vive en `private-configs/`, igual que el resto.

## Instalación del programa

No hay paquete en Winget. El camino oficial es su script:

```powershell
irm https://raw.githubusercontent.com/ersinkoc/phonebox/main/setup.ps1 | iex
```

Ese script baja el release de GitHub, **verifica el SHA-256** (y la procedencia del build si tenés `gh` logueado),
instala **adb** si falta (vía Winget `Google.PlatformTools` o el zip de Google), copia el agente a
`%LOCALAPPDATA%\PhoneBox\app`, crea el acceso del menú Inicio y, si decís que sí, el arranque con Windows y la app en
el celular conectado por USB.

Opciones útiles (todas documentadas arriba en el `.SYNOPSIS` del script):

| Switch          | Para qué                                                             |
| --------------- | -------------------------------------------------------------------- |
| `-Yes`          | responde todo con el default, sin preguntas (modo desatendido)        |
| `-NoPhone`      | no intenta instalar la app en un celular por USB                      |
| `-NoAutostart`  | no crea el acceso en la carpeta Startup                              |
| `-Version`      | instala una release puntual en vez de la última                       |
| `-Port`         | cambia el puerto local (1024-65535, sin los que los browsers bloquean) |
| `-DryRun`       | baja y verifica todo, no cambia nada                                  |

En este repo lo corre `scripts/Install-ManualApps.ps1` con `tipo: "script"` y `args: "-Yes -NoPhone"`, usando la copia
curada `private-configs/manual-installs/phonebox/setup.ps1` (no se baja un script al vuelo desde el setup). El celular
se empareja después desde la UI: **Settings → General → Install the phone app** (USB) o **Wi-Fi & Tailscale → Pair a
phone over Wi-Fi** (QR).

## Páginas y sensores

El panel se arma con `pages` en `config.json`: cada página es una grilla de **12 columnas** con widgets. El catálogo
completo (163 tipos) está en `%LOCALAPPDATA%\PhoneBox\app\widgets.json` y las 34 páginas prefabricadas en
`templates.json` (`home`, `status`, `music-visualizer`, `ambient`, `daily`, ...). Se pueden mezclar widgets de
distintos templates en una misma página.

Si se edita `config.json` a mano hay que **parar el agente primero** (`Get-Process PhoneBoxAgent | Stop-Process`),
escribir y volver a arrancarlo: si sigue corriendo, guarda su copia en memoria al cerrarse y pisa los cambios.
`%APPDATA%\PhoneBox\config.json.bak-<timestamp>` es el backup que deja el import antes de tocar nada.

Las métricas de CPU/GPU que no vienen de `nvidia-smi` (temperatura de CPU, potencia, hot spot, clock, VRAM) las saca
de **LibreHardwareMonitor**, pegándole a su servidor web en el puerto de `libreHardwareMonitorPort` (8085). Si
`http://127.0.0.1:8765/api/info` devuelve `"sensors": {"lhm": "unavailable"}`, los widgets de temperatura quedan
vacíos aunque estén en la página. LHM tiene que estar corriendo **elevado** (usa PawnIO, que instala su propio
paquete) con *Options → Remote Web Server → Run*; el `listenerPort` queda guardado en su `.config`.

## Flujo en una PC nueva

1. Instalar PhoneBox (`scripts/Install-ManualApps.ps1`, o el one-liner de arriba) y abrirlo una vez para que cree
   `%APPDATA%\PhoneBox\config.json`.
2. Menú → **Import config backups** (o `configs\phonebox\import.ps1 -RepositoryRoot <repo>`).
3. El import para el agente, escribe los archivos y lo vuelve a arrancar.

No necesita admin, y de hecho **no se puede instalar elevado**: el agente corre como tu usuario y su `setup.ps1`
aborta si detecta una sesión de administrador. Por eso el manifiesto lo marca `"noAdmin": true`.

## Gotchas

- **No está firmado.** Smart App Control (Windows 11) y algunos antivirus bloquean `PhoneBoxAgent.exe`. Con Smart App
  Control en `On` el agente no arranca; el mismo `setup.ps1` lo avisa y pide no apagarlo (se puede activar de nuevo sin
  resetear Windows sólo en builds viejas). Si el agente "no arranca", mirá `%LOCALAPPDATA%\PhoneBox\agent.log` y
  Windows Security → App & browser control.
- **Puerto 8765.** Si otro programa lo ocupa, el setup lo detecta, dice quién lo tiene y ofrece uno libre. Cambiarlo
  afecta la URL del panel, los hooks de agentes de IA y el redirect de Spotify (el bridge del Copilot CLI no lo sigue:
  hay que setear `PHONEBOX_URL` a mano).
- **Se auto-actualiza** desde la UI (baja el zip del release y reinicia el agente solo). Correr el `setup.ps1` de nuevo
  funciona como reparación o para forzar versión; las settings de `%APPDATA%\PhoneBox` se conservan.
- **adb es la dependencia real** para USB. Sin adb, PhoneBox anda sólo por Wi-Fi. Viene de `Google.PlatformTools`, que
  el propio setup instala — por eso no está en `apps/winget-apps.txt`.
- **Un solo puerto, un solo agente.** Si alguna vez se instaló por Scoop (`scoop install phonebox`), el setup aborta:
  las dos copias se pelean por el puerto. Desinstalar la de Scoop primero.
- **Desinstalar:**
  `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/ersinkoc/phonebox/main/scripts/uninstall.ps1))) [-Purge] [-Apk]`
  (`-Purge` borra también las settings).
- **Nunca dejar el agente corriendo desde `Downloads`**: el acceso de Startup guarda la ruta del `.exe`, y en otra PC esa
  ruta no existe.

## USB al iniciar Windows (Redmi 13C)

En esta PC, tras reiniciar Windows el teléfono (Redmi 13C, `VID_2717&PID_FF08`) queda visible para Windows pero
`adb` no completa el handshake: `adb devices` aparece vacío o `unauthorized` y el log del agente dice
`no phone connected, waiting...`. Recién al reconectar el cable queda `device`. El trace de adb muestra:

```
AdbUsbConnection: read received unexpected header length 0
transport.cpp: ... IV4XQ8PR9TSSEAVK: connection terminated: read failed
```

### Qué lo destraba

Lo que resuelve el caso es **reiniciar el server de adb** (`adb kill-server` + `adb start-server`): el teléfono pasa
a `device` al instante. `pnputil /restart-device` (el equivalente a reconectar el cable) solo **no alcanzó** en la
prueba del boot.

- **USB selective suspend apagado** en el plan activo (Balanced y High performance). No alcanza por sí solo.
- **El teléfono puede quedar en `unauthorized`**: en el celular hay que aceptar *"¿Permitir depuración USB?"*
  marcando **"Siempre permitir desde esta computadora"**; si no se marca, pregunta de nuevo en cada conexión.
  Si el cartel reaparece igual después de marcarlo, la autorización no está persistiendo en el teléfono y conviene
  revisar `Ajustes > Opciones de desarrollador > Revocar autorizaciones de depuración USB` y volver a aceptar.
- **Wi-Fi no es redundancia automática por sí solo.** `config.json` trae `wifiAdb.autoConnect: false` y la lista de
  teléfonos recordados vacía hasta que se empareja marcando "recordar". Además Android apaga la depuración
  inalámbrica al reiniciar el teléfono: hay que volver a activarla (y re-emparejar si cambia el puerto). Cómo se
  consulta si PhoneBox tiene un teléfono Wi-Fi recordado:

  ```powershell
  (Invoke-RestMethod 'http://127.0.0.1:8765/api/info' -TimeoutSec 3).wifiAdb | ConvertTo-Json -Depth 4
  # autoConnect=false y phones=[]  -> no hay ningún teléfono Wi-Fi recordado
  ```

### Comando `monitor-restart` en el launcher de Wisp

`Monitor-Restart.cmd` (raíz del repo) reintenta la conexión sin pedir UAC: si la tarea programada
`PhoneBox USB refresh` existe la dispara (corre elevada y oculta); si no existe, corre
`scripts/Refresh-PhoneBoxUsb.ps1` directo y oculto (`-WaitSeconds 0 -Attempts 2 -RetrySeconds 5`). Sin admin el
script igual reinicia el server de adb (el paso de `pnputil` avisa que necesita elevación y se saltea). Todo queda
en `%LOCALAPPDATA%\PhoneBox\usb-refresh.log`. Si adb ya ve el teléfono, no toca nada.

Para que aparezca en el launcher de Wisp (que indexa `shell:AppsFolder`) hay que crear el acceso en el menú Inicio;
el `.lnk` tiene la ruta absoluta del repo, así que en otra máquina hay que recrearlo:

```powershell
$ws = New-Object -ComObject WScript.Shell
$sc = $ws.CreateShortcut("$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Monitor-restart.lnk")
$sc.TargetPath = (Join-Path (Get-Location) 'Monitor-Restart.cmd')
$sc.WorkingDirectory = (Get-Location).Path
$sc.IconLocation = (Join-Path (Get-Location) 'assets\icons\monitor-restart.ico')
$sc.WindowStyle = 7
$sc.Save()
```

En Wisp se busca `monitor` y se puede pinear al dock.

### Tarea programada (opcional, hoy desregistrada)

`scripts/Refresh-PhoneBoxUsb.ps1` es el reintento completo: espera a que Windows enumere el USB, chequea adb,
reinicia el server y, si no alcanza, hace `pnputil /restart-device` y vuelve a reintentar
(`-WaitSeconds 20 -Attempts 5 -RetrySeconds 20`). `scripts/Install-PhoneBoxUsbTask.ps1` registra la tarea que lo
corre al iniciar sesión (`PhoneBox USB refresh`, `/RL HIGHEST`). Se corre una vez desde una consola elevada:

```powershell
.\scripts\Install-PhoneBoxUsbTask.ps1            # registra la tarea
.\scripts\Install-PhoneBoxUsbTask.ps1 -DryRun    # muestra qué haría
.\scripts\Install-PhoneBoxUsbTask.ps1 -Remove    # la borra (necesita consola elevada)
```

**Estado (2026-12-16): la tarea está desregistrada.** Se registró para el boot por USB, pero al emparejar el
teléfono por Wi-Fi el dueño pidió sacarla; ahora la conexión se reintenta a mano con `monitor-restart` cuando hace
falta. Los scripts quedan en el repo por si vuelve a hacer falta el arranque automático.

No hay opción en PhoneBox para esto: el agente solo espera a que adb le informe el teléfono.
