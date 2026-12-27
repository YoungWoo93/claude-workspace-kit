# 휴대용 도구와 세션 전용 인증 설정을 현재 PowerShell 에 적용:  . .\_env.ps1
$s = Join-Path $PSScriptRoot '.session'
$env:PATH = "$s\tools\git\cmd;$s\tools\gh\bin;$env:PATH"
$env:GH_CONFIG_DIR = "$s\gh"
$env:GIT_CONFIG_GLOBAL = "$s\gitconfig"
$env:GIT_TERMINAL_PROMPT = '0'
$env:GCM_INTERACTIVE = 'never'