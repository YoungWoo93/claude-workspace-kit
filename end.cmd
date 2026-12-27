@echo off
cd /d "%USERPROFILE%"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0end.ps1" %*
pause
