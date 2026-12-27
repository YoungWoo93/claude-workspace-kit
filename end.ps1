# 공용 PC 작업 종료: 저장 확인 후 개인 정보 삭제
#   -DiscardWork : 푸시하지 않은 작업이 있어도 삭제
#   -TestMode    : 격리된 가짜 프로필에서 시험할 때만 사용
#   -FromHook    : 종료 훅이 띄운 경우. Claude 가 완전히 꺼질 때까지 잠시 기다림
param([switch]$DiscardWork, [switch]$FromHook, [switch]$TestMode)
$ErrorActionPreference = 'Stop'

$root   = Join-Path $PSScriptRoot '.session'
$projects = Join-Path $PSScriptRoot 'projects'
$marker = Join-Path $root 'session.json'
Set-Location $env:USERPROFILE

if (-not (Test-Path $marker)) { Write-Host "세션 정보가 없습니다: $marker"; exit 1 }
$session = Get-Content $marker -Raw -Encoding UTF8 | ConvertFrom-Json

# 1. Claude 가 켜져 있으면 지운 파일을 다시 만들므로 중단
if ($FromHook) {
    Write-Host 'Claude 세션이 끝났습니다. 계속 작업하려면 이 창을 닫으세요. 아무것도 삭제되지 않습니다.'
    for ($i = 0; $i -lt 20 -and (Get-Process claude -ErrorAction SilentlyContinue); $i++) { Start-Sleep 1 }
}
if (-not $TestMode -and (Get-Process claude -ErrorAction SilentlyContinue)) {
    Write-Host 'Claude 가 아직 실행 중입니다. 모든 Claude 창을 /exit 로 종료한 뒤 다시 실행하세요.' -ForegroundColor Yellow
    exit 1
}

# 2. GitHub 에 올라가지 않은 작업 확인
. (Join-Path $PSScriptRoot 'env.ps1')
$problems = @()
foreach ($d in Get-ChildItem $projects -Force) {
    if (-not (Test-Path (Join-Path $d.FullName '.git'))) { $problems += "$($d.Name): Git 저장소가 아니어서 GitHub 에 없음"; continue }
    $p = $d.FullName
    $dirty = @(git -C $p status --porcelain)
    if ($LASTEXITCODE -ne 0) { $problems += "$($d.Name): git 상태를 확인할 수 없음"; continue }
    if ($dirty.Count) { $problems += "$($d.Name): 커밋하지 않은 변경 $($dirty.Count)개" }
    $ahead = @(git -C $p log --branches HEAD --not --remotes --oneline)
    if ($LASTEXITCODE -ne 0) { $problems += "$($d.Name): 커밋 상태를 확인할 수 없음" }
    elseif ($ahead.Count) { $problems += "$($d.Name): 푸시하지 않은 커밋 $($ahead.Count)개" }
    $stash = @(git -C $p stash list)
    if ($stash.Count) { $problems += "$($d.Name): stash $($stash.Count)개" }
    $ignored = @(git -C $p status --porcelain --ignored | Where-Object { $_ -like '!!*' })
    if ($ignored.Count) {
        Write-Host "$($d.Name): 아래 항목은 GitHub 에 없으며 함께 삭제됩니다."
        $ignored | ForEach-Object { Write-Host "  $($_.Substring(3))" }
    }
}
if ($problems.Count) {
    Write-Host '저장되지 않은 작업이 있습니다:' -ForegroundColor Yellow
    $problems | ForEach-Object { Write-Host "  $_" }
    if (-not $DiscardWork) { Write-Host '커밋과 푸시를 마친 뒤 다시 실행하세요. 아무것도 삭제하지 않았습니다.'; exit 1 }
}

# 3. 삭제 대상 표시 후 확인
$targets = @(
    $projects
    $root
    (Join-Path $PSScriptRoot '.claude\settings.local.json')
    (Join-Path $env:USERPROFILE '.claude')
    (Join-Path $env:USERPROFILE '.claude.json')
    (Join-Path $env:USERPROFILE '.claude.json.backup')
    (Join-Path $env:USERPROFILE '.cache\claude')
    (Join-Path $env:USERPROFILE '.local\state\claude')
    (Join-Path $env:LOCALAPPDATA 'claude-cli-nodejs')
    (Join-Path $env:LOCALAPPDATA 'Temp\claude')
) | Where-Object { Test-Path -LiteralPath $_ }
$newCreds = @(cmdkey /list | ForEach-Object { if ($_ -match '(LegacyGeneric:target=.+)$') { $Matches[1].Trim() } } |
    Where-Object { $_ -match 'github' -and $session.credentials -notcontains $_ })

$account = '(알 수 없음)'
try {
    $m = [regex]::Match([IO.File]::ReadAllText((Join-Path $env:USERPROFILE '.claude.json')), '"emailAddress"\s*:\s*"([^"]+)"')
    if ($m.Success) { $account = $m.Groups[1].Value }
} catch {}
Write-Host ''
Write-Host "세션 시작: $($session.started)"
Write-Host "Claude 계정: $account"
Write-Host '삭제할 항목:'
$targets  | ForEach-Object { Write-Host "  $_" }
$newCreds | ForEach-Object { Write-Host "  자격 증명: $_" }
Write-Host '이 Windows 계정의 Claude 기록 전체가 지워집니다. 위 Claude 계정이 본인인지 확인하세요.'
if ((Read-Host '삭제하려면 DELETE 입력') -cne 'DELETE') { Write-Host '취소했습니다.'; exit 1 }

# 4. 삭제
$claude = Get-Command claude -ErrorAction SilentlyContinue
if ($claude) { try { & $claude.Source auth logout } catch { Write-Host 'Claude 로그아웃 명령 실패, 파일 삭제는 계속합니다.' } }

foreach ($t in $targets) {
    if (Test-Path -LiteralPath $t -PathType Container) {
        # rd 는 정션(node_modules 등)의 바깥 원본을 따라가 지우지 않음
        cmd /c "rd /s /q `"\\?\$t`""
    } else { Remove-Item -LiteralPath $t -Force -ErrorAction Continue }
}
foreach ($c in $newCreds) { cmdkey "/delete:$c" | Out-Null }

# PowerShell 명령 기록은 이번 세션 이후 추가된 줄만 제거
$hist = Join-Path $env:APPDATA 'Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt'
if (Test-Path $hist) {
    $keep = @(Get-Content $hist -Encoding UTF8 | Select-Object -First ([int]$session.historyLines))
    [IO.File]::WriteAllLines($hist, [string[]]$keep)
}
if (-not $TestMode) { cmd /c 'echo off | clip' }

# 5. 결과 확인
$left = @($targets | Where-Object { Test-Path -LiteralPath $_ })
Write-Host ''
if ($left.Count) {
    Write-Host '지우지 못한 항목이 있습니다. 사용 중인 창을 닫고 직접 삭제하세요:' -ForegroundColor Red
    $left | ForEach-Object { Write-Host "  $_" }
    exit 1
}
Write-Host '삭제 완료. 남은 항목이 없습니다.' -ForegroundColor Green
Write-Host '브라우저에서 직접 할 일: GitHub 와 claude.ai 로그아웃, 시크릿 창 모두 닫기'
Write-Host '토큰까지 무효화하려면: https://github.com/settings/applications 에서 GitHub CLI 를 Revoke (다른 PC 의 로그인도 함께 풀림)'
Write-Host "마지막으로 키트 폴더를 직접 삭제하세요: $PSScriptRoot"
