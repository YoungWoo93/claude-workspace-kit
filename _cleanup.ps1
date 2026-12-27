# 공용 PC 작업 종료: 저장 확인 후 개인 정보 삭제
#   -DiscardWork : 푸시하지 않은 작업이 있어도 삭제
#   -TestMode    : 격리된 가짜 프로필에서 시험할 때만 사용
#   -FromHook    : 종료 훅이 띄운 경우. 안내 문구만 추가로 표시
param([switch]$DiscardWork, [switch]$FromHook, [switch]$TestMode)
$ErrorActionPreference = 'Stop'

$root   = Join-Path $PSScriptRoot '.session'
$projects = Join-Path $PSScriptRoot 'projects'
$marker = Join-Path $root 'session.json'
Set-Location $env:USERPROFILE

if (-not (Test-Path $marker)) { Write-Host "세션 정보가 없습니다: $marker"; exit 1 }
$session = Get-Content $marker -Raw -Encoding UTF8 | ConvertFrom-Json

# 1. Claude 가 켜져 있으면 지운 파일을 다시 만들므로 중단
function Assert-ClaudeClosed {
    if (-not $TestMode -and (Get-Process claude -ErrorAction SilentlyContinue)) {
        Write-Host 'Claude 가 아직 실행 중입니다. 모든 Claude 창을 /exit 로 종료한 뒤 다시 실행하세요.' -ForegroundColor Yellow
        exit 1
    }
}
if ($FromHook) { Write-Host 'Claude 세션이 끝났습니다. 계속 작업하려면 이 창을 닫으세요. 아무것도 삭제되지 않습니다.' }
Assert-ClaudeClosed

# 2. GitHub 에 올라가지 않은 작업 확인
. (Join-Path $PSScriptRoot '_env.ps1')

# 저장소에 연결된 worktree 목록. 경로의 한글이 깨지지 않도록 UTF-8 로 읽음
function Get-Worktree([string]$Path) {
    $old = [Console]::OutputEncoding
    try {
        [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
        $lines = @(git -C $Path worktree list --porcelain)
        if ($LASTEXITCODE -ne 0) { throw 'git worktree list 실패' }
    } finally { [Console]::OutputEncoding = $old }
    $item = $null
    foreach ($line in $lines) {
        if ($line -like 'worktree *') {
            if ($item) { $item }
            $item = [pscustomobject]@{ Path = $line.Substring(9).Replace('/', '\'); Bare = $false; Prunable = $false }
        }
        elseif ($line -eq 'bare') { $item.Bare = $true }
        elseif ($line -like 'prunable*') { $item.Prunable = $true }
    }
    if ($item) { $item }
}

# 작업 폴더 하나를 검사해 문제를 문자열로 반환
function Get-FolderProblem([string]$Path, [string]$Label, [bool]$ShowIgnored) {
    $dirty = @(git -C $Path status --porcelain)
    if ($LASTEXITCODE -ne 0) { "${Label}: git 상태를 확인할 수 없음"; return }
    if ($dirty.Count) { "${Label}: 커밋하지 않은 변경 $($dirty.Count)개" }
    $ahead = @(git -C $Path log --branches HEAD --not --remotes --oneline)
    if ($LASTEXITCODE -ne 0) { "${Label}: 커밋 상태를 확인할 수 없음" }
    elseif ($ahead.Count) { "${Label}: 푸시하지 않은 커밋 $($ahead.Count)개" }
    if ($ShowIgnored) {
        $ignored = @(git -C $Path status --porcelain --ignored | Where-Object { $_ -like '!!*' })
        if ($ignored.Count) {
            Write-Host "${Label}: 아래 항목은 GitHub 에 없으며 함께 삭제됩니다."
            $ignored | ForEach-Object { Write-Host "  $($_.Substring(3))" }
        }
    }
}

function Get-Problem([bool]$ShowIgnored) {
    $seen = @{}
    $folders = @(Get-ChildItem $projects -Force)
    # 키트 자체를 고쳤을 수 있으므로 함께 검사 (ZIP 으로 받은 키트는 .git 이 없어 제외)
    if (Test-Path -LiteralPath (Join-Path $PSScriptRoot '.git')) { $folders += Get-Item -LiteralPath $PSScriptRoot -Force }
    foreach ($d in $folders) {
        if (-not (Test-Path -LiteralPath (Join-Path $d.FullName '.git'))) { "$($d.Name): Git 저장소가 아니어서 GitHub 에 없음"; continue }
        if (-not $seen[$d.FullName]) {
            $seen[$d.FullName] = $true
            # 키트의 제외 파일(.session, projects)은 아래 삭제 목록에 따로 표시됨
            Get-FolderProblem $d.FullName $d.Name ($ShowIgnored -and $d.FullName -ne $PSScriptRoot)
        }
        $stash = @(git -C $d.FullName stash list)
        if ($stash.Count) { "$($d.Name): stash $($stash.Count)개" }
        try { $trees = @(Get-Worktree $d.FullName) } catch { "$($d.Name): worktree 목록을 확인할 수 없음"; continue }
        foreach ($w in $trees) {
            if ($w.Bare -or $w.Prunable -or $seen[$w.Path]) { continue }
            $seen[$w.Path] = $true
            $label = "$($d.Name) worktree $($w.Path)"
            if (Test-Path -LiteralPath $w.Path) { Get-FolderProblem $w.Path $label $ShowIgnored }
            else { "${label}: 폴더를 확인할 수 없음" }
        }
    }
}

function Assert-Saved([bool]$ShowIgnored) {
    $problems = @(Get-Problem $ShowIgnored)
    if (-not $problems.Count) { return }
    Write-Host '저장되지 않은 작업이 있습니다:' -ForegroundColor Yellow
    $problems | ForEach-Object { Write-Host "  $_" }
    if (-not $DiscardWork) { Write-Host '커밋과 푸시를 마친 뒤 다시 실행하세요. 아무것도 삭제하지 않았습니다.'; exit 1 }
}
Assert-Saved $true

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

# 창을 띄워 둔 사이에 다시 작업했을 수 있으므로 삭제 직전에 한 번 더 확인
Assert-ClaudeClosed
Assert-Saved $false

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
