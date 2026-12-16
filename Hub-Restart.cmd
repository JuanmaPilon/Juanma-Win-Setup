@echo off
rem hub-restart: reintenta la conexion USB del celular para PhoneBox.
rem Lo llama el atajo "hub-restart" (launcher de Wisp / menu Inicio).
rem Si la tarea programada "PhoneBox USB refresh" existe, la dispara: corre elevada y oculta.
rem Si no existe (no se registro), corre el script directo y oculto; sin admin alcanza para
rem reiniciar el server de adb, que es lo que destraba el boot.
schtasks /Query /TN "PhoneBox USB refresh" >nul 2>&1
if not errorlevel 1 (
    schtasks /Run /TN "PhoneBox USB refresh" >nul 2>&1
    exit /b 0
)
start "" /b "%SystemRoot%\System32\conhost.exe" --headless "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0scripts\Refresh-PhoneBoxUsb.ps1" -WaitSeconds 0 -Attempts 2 -RetrySeconds 5
exit /b 0
