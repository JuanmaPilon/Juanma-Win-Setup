@echo off
rem Reinicia la conexion USB del celular para PhoneBox (re-enumera el dispositivo).
rem Dispara la tarea programada "PhoneBox USB refresh", que ya corre elevada:
rem asi no hace falta UAC. La tarea la registra Install-PhoneBoxUsbTask.ps1.
schtasks /Run /TN "PhoneBox USB refresh" >nul 2>&1
