# Claude Code SessionEnd 훅: 마지막 Claude 세션이 끝났을 때만 end.cmd 확인 창을 띄운다. 직접 삭제하지는 않는다.
#   -Wait : 훅이 숨은 창으로 다시 실행한 경우. Claude 가 모두 꺼졌는지 기다려 확인함
param([switch]$Wait)

if (-not $Wait) {
    $reason = ''
    try { $reason = ([Console]::In.ReadToEnd() | ConvertFrom-Json).reason } catch {}
    if ($reason -in 'clear', 'resume') { exit 0 }
    Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -WorkingDirectory $env:USERPROFILE `
        -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Wait"
    exit 0
}

# 다른 세션이 남아 있으면 창을 띄우지 않고 끝낸다
for ($i = 0; $i -lt 20 -and (Get-Process claude -ErrorAction SilentlyContinue); $i++) { Start-Sleep 1 }
if (Get-Process claude -ErrorAction SilentlyContinue) { exit 0 }

# 여러 세션을 거의 동시에 닫아도 창은 하나만 띄운다
$mutex = New-Object Threading.Mutex($false, 'Local\claude-workspace-kit-end')
try { $mine = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $mine = $true }
if (-not $mine) { exit 0 }
# ZIP 으로 받은 end.cmd 는 보안 경고창이 뜬다. 숨은 창에서 바로 실행하면 경고창도 숨으므로,
# 보이는 PowerShell 을 거쳐 실행해 실행할지 말지를 사용자가 고르게 한다
$end = (Join-Path $PSScriptRoot 'end.cmd') -replace "'", "''"
Start-Process -FilePath 'powershell.exe' -WorkingDirectory $env:USERPROFILE `
    -ArgumentList "-NoProfile -Command `"Start-Process -FilePath '$end' -ArgumentList '-FromHook'`""
Start-Sleep 5
$mutex.ReleaseMutex()