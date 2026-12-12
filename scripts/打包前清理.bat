@echo off
rem Prepares this bundle for sharing: clears per-machine runtime state, keeps job records and outputs.
rem Close the Tela Desktop window before running this.
setlocal
set "ROOT=%~dp0"
set "ROOT=%ROOT:~0,-1%"
powershell -NoProfile -ExecutionPolicy Bypass -File "%ROOT%\tools\clean-for-share.ps1" -Root "%ROOT%"
echo.
pause
