@echo off
rem 检查包内引擎版本。tela v0.5.20 及以上（本包为 v0.5.22）已由官方修复中文系统启动问题，无需再打补丁。
rem 只有被换成旧版引擎（< 0.5.20）时，脚本才会自动套用旧补丁。
setlocal
set "ROOT=%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%ROOT%tools\fix-engine.ps1"
echo.
pause