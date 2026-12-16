@echo off
REM Toggles the primary display (work mode <-> game mode).
REM Target for the dock shortcut. Runs headless; the visible feedback is the screens swapping.
start "" /b "%SystemRoot%\System32\conhost.exe" --headless "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0scripts\Toggle-PrimaryDisplay.ps1"
