@echo off
rem internal, called by go.cmd. usage: _open-session.cmd [project]
setlocal
set "S=%~dp0.session"
set "P=%~1"
if not defined P if exist "%S%\project.txt" set /p P=<"%S%\project.txt"
if not defined P (echo Run go.cmd first. & pause & exit /b 1)
if not exist "%~dp0projects\%P%\" (echo Project not found: %P% & pause & exit /b 1)
set "PATH=%S%\tools\git\cmd;%S%\tools\gh\bin;%USERPROFILE%\.local\bin;%PATH%"
set "GH_CONFIG_DIR=%S%\gh"
set "GIT_CONFIG_GLOBAL=%S%\gitconfig"
set "GIT_TERMINAL_PROMPT=0"
set "GCM_INTERACTIVE=never"
cd /d "%~dp0projects\%P%"
rem Not logged in yet: keep the default browser closed. Press c to copy the login URL.
call claude auth status >nul 2>&1
if errorlevel 1 (
    set "BROWSER=%~dp0_no-browser.cmd"
    echo Claude login: press c to copy the URL, then paste it into an incognito window.
    pause
)
claude --settings "%S%\claude-settings.json"