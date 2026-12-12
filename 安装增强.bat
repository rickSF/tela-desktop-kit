@echo off
rem Installs the tela-desktop-kit overlay into the bundle folder that contains this file.
setlocal
set "ROOT=%~dp0"
set "ROOT=%ROOT:~0,-1%"
powershell -NoProfile -ExecutionPolicy Bypass -File "%ROOT%\scripts\apply-kit.ps1" -Root "%ROOT%"
echo.
pause
