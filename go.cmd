@echo off
rem usage: go.cmd [OWNER/NAME]  or  go.cmd -new NAME
rem Without arguments (double-click) it opens the kit repository itself.
rem Runs _setup.ps1, then _open-session.cmd, so the session always has the cleanup hook.
setlocal
set "MODE=-Repo"
set "R=%~1"
if not defined R set "R=YoungWoo93/claude-workspace-kit"
if /i "%~1"=="-new" (
    set "MODE=-New"
    set "R=%~2"
)
if not defined R (echo No repository name given. & pause & exit /b 1)

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0_setup.ps1" %MODE% "%R%" -FromGo
if errorlevel 1 (echo Setup failed. & pause & exit /b 1)
call "%~dp0_open-session.cmd"
