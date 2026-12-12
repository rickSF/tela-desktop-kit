@echo off
rem Re-apply the code page fix to bin\tela.exe after an accidental engine update.
setlocal
set "ROOT=%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%ROOT%tools\fix-engine.ps1"
echo.
pause
