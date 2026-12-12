@echo off
rem Opens the Tela Desktop window configured for this bundle (models, cache and output stay inside the bundle).
setlocal
set "ROOT=%~dp0"
set "ROOT=%ROOT:~0,-1%"
if not exist "%ROOT%\TelaDesktop\TelaDesktop.exe" (
  echo TelaDesktop.exe not found under "%ROOT%\TelaDesktop".
  pause
  exit /b 1
)
set "TELA_DATA_DIR=%ROOT%\TelaDesktop\data"
set "TELA_ENGINE_DIR=%ROOT%\bin"
set "TELA_MODELS=%ROOT%\models"
set "TELA_CACHE=%ROOT%\cache"
set "TELA_SPILL_DIR=%ROOT%\cache\spill"
set "TELA_OUTPUT_DIR=%ROOT%\output"
set "COMFYUI_MODELS=off"
set "PATH=%ROOT%\TelaDesktop;%ROOT%\ffmpeg;%PATH%"
powershell -NoProfile -ExecutionPolicy Bypass -File "%ROOT%\TelaDesktop\portable-setup.ps1" -Root "%ROOT%"
if errorlevel 1 (
  echo Could not prepare the settings file. See the message above.
  pause
  exit /b 1
)
start "" "%ROOT%\TelaDesktop\TelaDesktop.exe"
endlocal
