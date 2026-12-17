# PhoneBox: widgets probados (2026-12-16, ampliado 2026-12-17)

Inventario de lo que se probó en el panel entre el 2026-12-15 y el 2026-12-17 armando las páginas `test-*` de
`config.json`. Sirve para decidir qué poner en las páginas definitivas sin volver a probar todo.

- Catálogo: 164 tipos en `%LOCALAPPDATA%\PhoneBox\app\widgets.json`; plantillas: 34 en `templates.json`.
- Cada página es una grilla de **12 × 6**; cada widget publica `w/h` por defecto y `minW/minH`.
- Cómo se edita el config, backups y trampas de encoding: `configs/phonebox/README.md`.

## Funcionan sin configurar (probados en esta PC)

| Widget | Notas |
| --- | --- |
| `stat` (cpu, gpu, ram, net, gputemp, vram, swap…) | `h=1` pierde la sparkline; cpu/gpu/ram/net están en la home en 3×1 |
| `chart` | `metrics` es una lista: `cpu`, `gpu`, `ram`, `down`, `up`, `ping`, … |
| `gauge` | cpu, gpu, ram, gputemp, vram, swap |
| `meters` (RAM y discos), `gpu` (detalles NVIDIA), `processes`, `topprocs` | |
| `clock` (`status`/`weather`), `analog` (`numbers: true`), `wordclock`, `worldclock`, `progress` | `worldclock` trae zonas por defecto (se cambian en `zones`) |
| `media`, `volume`, `media-modes`, `media-seek`, `media-sources` | fuentes vistas: Spotify y Firefox (`308046B0AF4A39CB`) |
| `spectrum`, `audio-outputs`, `audio-meter` (niveles), `microphone`, `audio-inputs`, `audio-devices` | el type es `audio-meter` (no existe `audio-levels`) |
| `media-sleep` (timer de música), `audio-balance` (L/R), `audio-ducking`, `panic-mute` | |
| `mics-camera-off`, `push-to-talk` | botones de un toque |
| `brightness` | DDC/CI: anduvo en DISPLAY2; DISPLAY1 no lo expone |
| `desktops`, `power-plans`, `system-keys`, `media-remote`, `audio-mixer` | |
| `command`, `html` | `command` corre PowerShell cada N s y muestra la salida (probado con `Get-Date -Format "HH:mm:ss"` cada 30 s); `html` corre HTML/JS propio |
| `label`, `quote`, `sun`, `moon`, `air`, `weather`, `forecast` | `air`/`moon` usan la ubicación del clima |
| `hackernews`, `crypto`, `exchange` | |
| `onair`, `water-intake`, `pet`, `breathe` | |
| `stack` (Smart Stack: rota `{type, enabled}` cada `interval` s), `pagebuttons` | `pagebuttons` sin `ids` lista todas las páginas |
| `script-pad` | muestra los builtin (Mute, Screen Off, Lock) |
| `pomodoro`, `checklist`, `note`, `timer`, `counter`, `stopwatch`, `focushistory` | vienen de las páginas originales `focus` / `daily` |
| `steam-library` | portadas; las otras de Steam piden conectar |

## Funcionan pero piden activar algo (dónde)

| Widget | Hace falta |
| --- | --- |
| `media-queue`, `media-favorites`, `spotify-library` | conectar Spotify ("Connect Spotify in desktop settings") |
| `steam`, `steam-activity` | conectar Steam en Settings → General (API key + SteamID) |
| `computer-time` | activar "Computer time" en Settings → General |
| `lyrics` | activar "Look up lyrics on LRCLIB" |
| `feeds` | agregar feed en Settings → General |
| `websites` | activar "Website status" + lista de sitios |
| `stocks` | símbolos (sin config mostró "Rates unavailable"); `crypto` y `exchange` anduvieron solos |
| `clipboard` | "Remember what is copied" |
| `trackpad` | "Enable mouse control in widget settings" |
| `push` | `POST http://127.0.0.1:8765/api/push/<key>` |
| `inbox` | `POST http://127.0.0.1:8765/api/notify` |
| `batteries` | dispositivos con batería (Bluetooth) |
| `audio-profiles` | guardar un perfil en los ajustes de PC |
| `photos` | carpeta en Settings → General |
| `image` | URL en la opción `url` |
| `camera` | cámara RTSP en Settings → General → Cameras |
| `github` | CLI `gh` en el PATH (hoy falla con "cannot find gh") |
| `github-stars` | `repos` en las opciones (probado con `JuanmaPilon/Juanma-Win-Setup`) |
| `obs` y `obs-*` | activar OBS en Settings → General |
| `discord`, `discord-bar`, `discord-chat`, `discord-pings` | integración de Discord (ver `configs/phonebox/README.md`); `discord-controls` va por Control Deck |
| `alarm`, `chargecare`, `pcswitch`, `dictate` | sólo en la app del teléfono (`dictate` pide la versión nueva) |
| `nextup`, `agenda`, `calendar` | calendarios configurados (`nextup` mostró "No upcoming events") |
| `countdown` | fecha en `target` (mostró "Set a date as YYYY-MM-DD HH:MM") |
| Control Deck: `task-runner`, `dev-servers`, `workflow-runner`, `macro-pad`, `hotkeys`, `snippets`, `window-layouts`, `app-dock`, `services`, `radio`, `soundboard`, `playlists`, `plex-playlists`, `presentation`, `meeting-*`, `display-profiles`, `focus-profile`, `discord-controls` | "Assign controls in the computer's Control Deck settings" |
| `docker` | Docker instalado (acá dice "Docker not installed") |
| `rules` | reglas de automatización creadas en Settings |

## Discord: layouts y tamaños (2026-12-17)

- `discord` layout **`list`**: tarjeta con canal + fila de iconos chicos (mic, sound, push-to-talk, chat, leave,
  screen) + chips de miembros (+ lista de canales si `channels`, notificaciones si `notifications`).
- `discord` layout **`focus`**: es el único con **botones redondos grandes** (~50 px en 12×6) y el único con la
  pestaña **Soundboard**. Columnas fijas 48 % / 52 %; con `channels: false` se va el selector de server y la lista
  de canales, pero la pestaña `Channels` queda vacía; las pestañas aparecen si hay chat/screen share/soundboard.
- `discord-bar`: barra con el canal, chips de miembros y 4 botones (`Mic · Sound · Screen · Leave`);
  `callButtons: true` = sólo dos botones gigantes Mute/Deafen (sin canal ni miembros); `backgroundMode`
  `discord`/`theme`/`custom`; `autoHide` (default `true`) la esconde fuera de llamada y con `false` muestra
  "Not in a voice channel".
- **Nada de eso se puede agrandar ni achicar**: los tamaños salen del CSS del panel (medido: widget 12×6 = 772×333 px,
  columna izquierda 370 px, discos 50×50, chips 15 px + avatar 28). Los chips de miembros se achican solos con
  scroll, pero en 12×4 ya tapan el nombre del canal.
- `Screen` de la barra necesita un widget `discord` con `control: true` en alguna página (el `share` global depende de
  eso); el botón **Screen** del layout `focus` abre la pestaña de compartir (elegir app / Choose on PC).
- Reglas (`config.rules`): triggers disponibles = `session-waiting`, `session-busy`, `media-playing`,
  `process-running`, `app-in-front`, `mic-in-use`, `camera-in-use`, `calendar-event`, `calendar-soon`, `obs-live`,
  `cpu-above`, `cpu-temp-above`, `phone-battery-temp-above`, `phone-battery-below`, `phone-battery-above`,
  `quota-above`, `quota-below`, `quota-error`, `quota-stale`, `review-requested`, `ci-failed`, `battery-low`,
  `ping-high`, `website-down`, `trello-due`, `mail-unread`, `idle`, `time`, `push`, `always`. **No hay trigger de
  Discord**; acciones: `goto`, `notify`, `push`, `shortcut`, `night`.

## No sirven en Windows

| Widget | Motivo |
| --- | --- |
| `apps` ("All apps") | sólo macOS y Linux |
| `equalizer` | sólo Linux con PipeWire |

## IA (no se usan todavía)

`quotas`, `codexbar`, `quotaring`, `sessions`, `llama-swap`, `hermes-office`: PhoneBox todavía no soporta DeepSeek
(el dueño usa DeepSeek Harness; hay un PR abierto en el repo de PhoneBox). Se sacaron de las páginas; los bloques de
config quedan con sus defaults.

## Páginas `test-*` que generaron este inventario

Están en el `config.json` de `private-configs/phonebox` (primero `test-discord`, después las cuatro tandas). Cuando
el dueño elija la home y las páginas definitivas, se borran las que sobren.

- `test-discord` pasó a ser la página definitiva **`discord`** (2ª): un `discord-bar` 12×6 con `control: true`,
  `autoHide: false` y `backgroundMode: theme`.
- Se borraron `test-sonido2`, `test-micro` y `test-dev` (2026-12-17).
