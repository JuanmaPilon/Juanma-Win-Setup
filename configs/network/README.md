# Network configuration

Ajustes que no son preferencias de Windows sino **estabilidad del driver de red**. Hoy cubre un solo caso, el que
rompía la conexión de esta PC.

## El problema (Realtek Gaming 2.5GbE)

| Síntoma | Dato |
| --- | --- |
| La velocidad por cable cae a **0 Kbps** de forma aleatoria | el link sigue "Up", pero no pasa un solo paquete |
| Sólo vuelve reiniciando la PC | o deshabilitando/habilitando el adaptador |
| Cable descartado | el problema sigue con otro cable |

**Causa:** las funciones de ahorro de energía del PHY (*Green Ethernet* y *Energy Efficient Ethernet*) bajan el link a
un estado del que el chip no vuelve, más el *interrupt moderation* (batching de interrupciones) que en este modelo
termina en un **tx hang**. Con el driver genérico que baja por Windows Update se dispara más seguido.

**Diagnóstico rápido:** cuando caiga a 0 Kbps, deshabilitá y volvé a habilitar el adaptador en el Administrador de
dispositivos. Si vuelve sin reiniciar la PC, es driver/energía y no hardware.

## Lo que aplica este módulo

`configs/network/import.ps1` busca el adaptador por descripción (`Realtek.*2\.5GbE`, configurable con
`-AdapterPattern`) y apaga estas opciones:

| Opción (nombre en el driver) | Keyword | Por qué |
| --- | --- | --- |
| Green Ethernet | `EnableGreenEthernet` | baja la potencia del PHY y el link no siempre despierta |
| Energy-Efficient Ethernet | `*EEE` | ídem (viene con `Advanced EEE` como segundo valor) |
| Advanced EEE | `AdvancedEEE` | el otro valor de la misma familia; sin apagarlo queda medio activo |
| Interrupt Moderation | `*InterruptModeration` | el batching se cuelga (tx hang) en este chipset |
| Power Saving Mode | `PowerSavingMode` | ahorro propio del driver, separado del de Windows |

Y además escribe `PnPCapabilities=24` en la clave de clase del adaptador, que es lo mismo que destildar
**"Permitir que el equipo apague este dispositivo para ahorrar energía"** en Administración de energía.

Notas de implementación:

- Es **idempotente**: lee el valor actual y sólo escribe lo que difiere; si ya está todo apagado, no toca nada.
- **Necesita administrador** (sin elevación, escribir la propiedad devuelve `Access is denied`). Si no está elevado,
  avisa y sale sin fallar; en `-DryRun` alcanza con leer.
- Si el driver no expone alguno de los keywords, lo **saltea con warning** en vez de inventarlo (no todos los chipsets
  los tienen, y cambian de nombre entre versiones del driver).
- Al final hace **un solo reset del adaptador** para que los cambios tomen efecto (la conexión se corta unos
  segundos). `-SkipRestart` lo evita y deja todo pendiente hasta el próximo reinicio.
- `Get-NetAdapterPowerManagement` **no funciona en este chip** (responde *"A device attached to the system is not
  functioning"*), por eso el ahorro de energía se toca por la clave de clase y no por el cmdlet.

```powershell
# ver qué haría, sin tocar nada
.\configs\network\import.ps1 -RepositoryRoot . -DryRun

# aplicarlo (desde una consola elevada)
.\configs\network\import.ps1 -RepositoryRoot . -Verbose
```

## Estado observado (2026-12-13)

Los tres ajustes que se habían cambiado a mano (Green Ethernet, EEE, Interrupt Moderation) ya estaban en `Disabled`
y `PnPCapabilities` ya era `24`; lo único que seguía **encendido** era `PowerSavingMode`, que es justamente lo que el
módulo apaga cuando se corre elevado.

## Pendiente / manual (no se automatiza a propósito)

- **Driver específico de Realtek.** En la web oficial, elegir el paquete **"Win10/Win11 Auto Installation Program
  (NDIS) - Not Support Power Saving"** para el chip. Es el que no vuelve a prender el ahorro de energía después de un
  Windows Update. Instalarlo es un `.exe` con UI: no entra en el pipeline.
- **Reset de la pila de red** (sólo si quedó algo raro después de una caída):
  `netsh winsock reset`, `netsh int ip reset`, `ipconfig /flushdns` y reiniciar. Es destructivo para configuraciones
  de red personalizadas, así que no está automatizado.
- Si alguna vez aparece otra placa con el mismo problema, se agrega su patrón a `import.ps1` (o se generaliza la
  lista de adaptadores si hacen falta dos).

## Export

`scripts/Export-Network.ps1` guarda un snapshot de todas las placas físicas (estado, link, versión de driver,
`PnPCapabilities` y **todas** las propiedades avanzadas) en `private-configs/network/adapters.json`. Sirve para
comparar una PC contra la de referencia después de una instalación limpia.

Ese archivo va a `private-configs/` porque incluye el inventario de hardware, no configuración portable.
