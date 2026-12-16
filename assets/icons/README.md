# Iconos de los atajos de Wisp

`change.ico` y `monitor-restart.ico` son los iconos de los accesos del menú Inicio que usa el launcher de Wisp
(`Change.lnk` y `Monitor-restart.lnk`, ver `configs/wisp/README.md`). No son iconos de apps: son glifos de
[Material Design Icons](https://pictogrammers.com/library/mdi/) (Pictogrammers, **Apache 2.0**) pintados de blanco
sobre un tile cuadrado con gradiente.

| Archivo               | Atajo             | Glifo (MDI)             | Tile (gradiente)       |
| --------------------- | ----------------- | ----------------------- | ---------------------- |
| `change.ico`          | `Change`          | `mdi:monitor-multiple`  | `#5AA4FF` → `#1D5FD0`  |
| `monitor-restart.ico` | `Monitor-restart` | `mdi:phone-sync`        | `#34D3B3` → `#0F8F7A`  |

Detalles de construcción:

- Canvas 256×256, tile con esquinas redondeadas (radio 54), glifo centrado al 52 % del tamaño.
- Cada `.ico` trae 16, 24, 32, 48, 64 y 128 como DIB de 32 bits y 256 como PNG.
- Se generan sin dependencias externas: el glifo sale del JSON de
  [Iconify](https://iconify.design/) (`https://api.iconify.design/mdi.json?icons=...`), se convierte con
  `System.Windows.Media.Geometry::Parse` y se renderiza con `RenderTargetBitmap` (WPF); el ICO se arma a mano
  (ICONDIR + entradas DIB/PNG) desde PowerShell 5.1.
- El `.lnk` guarda la ruta **absoluta** de estos archivos: en otra máquina hay que recrear el acceso (el snippet
  está en `configs/wisp/README.md` y `configs/phonebox/README.md`).
