# LibreHardwareMonitor configuration

[LibreHardwareMonitor](https://github.com/LibreHardwareMonitor/LibreHardwareMonitor) es un monitor de sensores
(temperaturas, voltajes, ventiladores, potencia). PhoneBox le pega a su **Remote Web Server** (puerto 8085,
`libreHardwareMonitorPort` en `config.json`) para todo lo que `nvidia-smi` no da: **temperatura de CPU**, potencia,
hot spot, clock, VRAM. Sin LHM corriendo, el gauge de CPU temp queda en `—` y `/api/info` devuelve
`"sensors": {"lhm": "unavailable"}`.

## Dónde vive cada cosa

| Ruta                                                        | Qué es                                                               |
| ----------------------------------------------------------- | -------------------------------------------------------------------- |
| `%LOCALAPPDATA%\Programs\LibreHardwareMonitor\`             | el portable, con `LibreHardwareMonitor.config` al lado del `.exe`    |
| `%LOCALAPPDATA%\Microsoft\WinGet\Packages\LibreHardwareMonitor...\` | la copia que instala Winget (mismo zip portable)              |
| Menú Inicio → `LibreHardwareMonitor.lnk`                    | atajo para Wisp, **Ejecutar como administrador**                     |

`LibreHardwareMonitor.config` es un `user.config` de .NET (~1 MB, incluye el historial de gráficos): guarda
`listenerPort`, `listenerIp`, `runWebServerMenuItem` (el switch del servidor web, queda en `true` cuando se activa
una vez desde el menú) y las preferencias de la ventana.

Se exporta `LibreHardwareMonitor.config` (+ `_install.txt`) a `private-configs/lhm/` y se restaura al lado del exe.

## Uso

```powershell
.\scripts\Export-Lhm.ps1                    # copia la config a private-configs/lhm
.\configs\lhm\import.ps1 -RepositoryRoot .  # la restaura (cierra LHM si está corriendo)
.\configs\lhm\import.ps1 -RepositoryRoot . -DryRun   # sólo muestra qué haría
```

El export lo llama también `scripts/Menu.ps1` (opción **Export everything**); el import se descubre solo desde
`scripts/Import-Configs.ps1`.

## Instalación

`LibreHardwareMonitor.LibreHardwareMonitor` está en `apps/winget-apps.txt` (portable zip de GitHub + dependencia
`namazso.PawnIO`). En esta PC también quedó una copia manual en `%LOCALAPPDATA%\Programs\LibreHardwareMonitor`;
el export/import y el atajo prefieren esa si existe, y si no la de `WinGet\Packages`.

## Gotchas

- **Tiene que correr elevado** (el `.exe` necesita su driver PawnIO para leer los sensores). El atajo del menú
  Inicio (`scripts/Install-LhmShortcut.ps1`, lo llama `Finalize.ps1`) trae el flag *Ejecutar como administrador*.
- **El servidor web no arranca solo**: en LHM, **Options → Remote Web Server → Run** (con eso queda guardado
  `runWebServerMenuItem = true` y las próximas veces ya arranca). Comprobarlo con `http://127.0.0.1:8085/data.json`.
- **LHM guarda su config al salir** (`SaveConfiguration()` corre en `CloseApplication` y al cambiar de driver, no
  al tocar una opción): después de tildar *Remote Web Server → Run* hay que **salir de LHM** (icono de bandeja →
  *Exit*) y volver a abrirlo para que `runWebServerMenuItem=true` quede escrito en el archivo y el servidor arranque
  solo la próxima vez. Recién ahí `Export-Lhm.ps1` captura el flag. Por lo mismo, para restaurar
  `LibreHardwareMonitor.config` hay que cerrarlo antes (si está elevado, el import avisa y hay que cerrarlo a mano).
- **Releases sin drama**: el proyecto commitea todos los días pero publica releases muy de a poco (v0.9.6 es la
  última). PhoneBox también lee **MSI Afterburner** mientras corre, pero mientras el web server de LHM responda
  se usa sólo LHM.
- **Wisp** no lo ve si no hay `.lnk` en el menú Inicio (indexa `shell:AppsFolder`); después de crearlo, *Rescan apps*
  o reiniciar Wisp.
