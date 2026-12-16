# Iconos de los atajos de Wisp

`change.ico` y `monitor-restart.ico` son los iconos de los accesos del menú Inicio que usa el launcher de Wisp
(`Change.lnk` y `Monitor-restart.lnk`, ver `configs/wisp/README.md`).

| Archivo               | Atajo             | Fuente (PNG 512×512) | Qué representa                                 |
| --------------------- | ----------------- | -------------------- | ---------------------------------------------- |
| `change.ico`          | `Change`          | `src/exchange.png`   | monitor con dos flechas (cambio de pantalla)   |
| `monitor-restart.ico` | `Monitor-restart` | `src/reboot.png`     | teléfono con flechas circulares (reconectar)   |

Detalles de construcción:

- Los PNG de `src/` son la fuente (los bajó el dueño, 2026-12-16): 512×512 con fondo transparente. Si se
  reemplazan, hay que regenerar los `.ico`.
- Cada `.ico` trae 16, 24, 32, 48, 64 y 128 como DIB de 32 bits y 256 como PNG.
- Generación sin dependencias externas (PowerShell 5.1): se escala el PNG por cada tamaño con WPF
  (`BitmapImage` → `DrawingVisual` → `RenderTargetBitmap`) y el ICO se arma a mano (ICONDIR + entradas
  DIB/PNG).
- Hubo una primera versión con glifos de Material Design Icons (Apache 2.0) sobre un tile de color; quedó en el
  historial de git cuando el dueño trajo estos PNG.
- El `.lnk` guarda la ruta **absoluta** de estos archivos: en otra máquina hay que recrear el acceso (el snippet
  está en `configs/wisp/README.md` y `configs/phonebox/README.md`).
