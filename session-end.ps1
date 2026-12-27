# Claude Code SessionEnd 훅: 세션이 실제로 끝날 때 end.cmd 확인 창을 띄운다. 직접 삭제하지는 않는다.
$reason = ''
try { $reason = ([Console]::In.ReadToEnd() | ConvertFrom-Json).reason } catch {}
if ($reason -in 'clear', 'resume') { exit 0 }
Start-Process -FilePath (Join-Path $PSScriptRoot 'end.cmd') -ArgumentList '-FromHook' -WorkingDirectory $env:USERPROFILE