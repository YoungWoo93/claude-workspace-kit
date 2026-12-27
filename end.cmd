@echo off
cd /d "%USERPROFILE%"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0_cleanup.ps1" %*
pause
