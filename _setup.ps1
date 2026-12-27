# 공용 PC 작업 환경 시작
#   기존 저장소:  .\_setup.ps1 -Repo https://github.com/OWNER/NAME
#   새 저장소:    .\_setup.ps1 -New NAME      (비공개로 생성)
#   도구만 설치:  .\_setup.ps1 -ToolsOnly
param(
    [string]$Repo,
    [string]$New,
    [switch]$ToolsOnly,
    [switch]$FromGo    # go.cmd 가 이어서 작업 세션을 여는 경우
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$root   = Join-Path $PSScriptRoot '.session'
$projects = Join-Path $PSScriptRoot 'projects'
$marker = Join-Path $root 'session.json'
$tools  = Join-Path $root 'tools'

function Assert-Exit([string]$What) {
    if ($LASTEXITCODE -ne 0) { throw "$What 실패 (exit $LASTEXITCODE)" }
}
# 클립보드를 못 쓰는 환경이어도 준비는 계속한다
function Copy-Text([string]$Text) {
    try { Set-Clipboard -Value $Text; return $true } catch { return $false }
}

if (-not $ToolsOnly -and -not ($Repo -xor $New)) { throw '-Repo 또는 -New 중 하나를 지정하세요.' }
$name = $null
if ($Repo) {
    if ($Repo -notmatch '^(?:https://github\.com/)?([\w.-]+)/([\w.-]+?)(?:\.git)?/?$') { throw "저장소 주소 형식이 잘못됐습니다: $Repo" }
    $Repo = "$($Matches[1])/$($Matches[2])"
    $name = $Matches[2]
}
if ($New) {
    if ($New -notmatch '^[\w.-]+$') { throw "저장소 이름 형식이 잘못됐습니다: $New" }
    $name = $New
}

# 1. 세션 폴더와 시작 시점 기록 (종료할 때 '이번에 생긴 것'만 구분하기 위함)
if (Test-Path $marker) {
    Write-Host "기존 세션을 이어서 사용합니다: $root"
} else {
    if (Test-Path $root) { throw "$root 폴더가 이미 있지만 이 도구가 만든 것이 아닙니다. 확인 후 다시 실행하세요." }
    New-Item -ItemType Directory $root | Out-Null
    $hist = Join-Path $env:APPDATA 'Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt'
    $histLines = 0
    if (Test-Path $hist) { $histLines = @(Get-Content $hist -Encoding UTF8).Count }
    $creds = @(cmdkey /list | ForEach-Object { if ($_ -match '(LegacyGeneric:target=.+)$') { $Matches[1].Trim() } })
    @{ started = (Get-Date).ToString('s'); historyLines = $histLines; credentials = $creds } |
        ConvertTo-Json | Out-File $marker -Encoding utf8
}
New-Item -ItemType Directory -Force $tools, $projects, (Join-Path $root 'gh') | Out-Null

# 2. 휴대용 Git / GitHub CLI (설치하지 않고 폴더에 풀기만 함, 해시 검증)
function Install-Tool([string]$RepoName, [string]$Pattern, [string]$Dest) {
    if (Test-Path $Dest) { return }
    $rel = Invoke-RestMethod "https://api.github.com/repos/$RepoName/releases/latest" -Headers @{ 'User-Agent' = 'workspace-kit' }
    $asset = $rel.assets | Where-Object { $_.name -match $Pattern } | Select-Object -First 1
    if (-not $asset) { throw "$RepoName 에서 설치 파일을 찾지 못했습니다." }
    if ($asset.digest -notmatch '^sha256:([0-9a-f]{64})$') { throw "$($asset.name) 의 SHA256 정보가 없습니다." }
    $want = $Matches[1]
    Write-Host "다운로드: $($asset.name)"
    $zip = "$Dest.zip"
    Invoke-WebRequest $asset.browser_download_url -OutFile $zip -UseBasicParsing
    if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $want) { Remove-Item $zip; throw "$($asset.name) 해시 불일치" }
    Expand-Archive $zip "$Dest.tmp" -Force
    Move-Item "$Dest.tmp" $Dest
    Remove-Item $zip
}
Install-Tool 'git-for-windows/git' '^MinGit-[\d.]+-64-bit\.zip$' (Join-Path $tools 'git')
Install-Tool 'cli/cli' '^gh_[\d.]+_windows_amd64\.zip$' (Join-Path $tools 'gh')

# 3. 토큰과 git 설정이 모두 .session 안에만 저장되도록 환경 지정
. (Join-Path $PSScriptRoot '_env.ps1')
# go.cmd 로 연 세션에만 적용되는 종료 훅
$hook = @{ type = 'command'; command = 'powershell.exe'; timeout = 15
    args = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PSScriptRoot '_on-session-end.ps1')) }
$json = @{ hooks = @{ SessionEnd = @(@{ hooks = @($hook) }) } } | ConvertTo-Json -Depth 8
[IO.File]::WriteAllText((Join-Path $root 'claude-settings.json'), $json)

git --version; Assert-Exit 'git'
gh --version | Select-Object -First 1
if ($ToolsOnly) { return }

# 4. GitHub 로그인 (브라우저 코드 방식: 비밀번호나 토큰을 입력하지 않음)
if (-not (Test-Path (Join-Path $root 'gh\hosts.yml'))) {
    Write-Host ''
    Write-Host '시크릿 창에서 https://github.com/login/device 를 열고 아래 코드를 입력하세요.'
    # Claude 가 실행하면 입력을 받을 수 없으므로 URL 단계는 건너뛰고 코드만 복사
    if (-not [Console]::IsInputRedirected -and (Copy-Text 'https://github.com/login/device')) {
        Write-Host '주소를 클립보드에 복사했습니다. 시크릿 창에 붙여넣은 뒤 여기서 Enter 를 누르면 코드가 복사됩니다.'
        $null = Read-Host
        Write-Host '코드를 붙여넣어 승인한 뒤 Enter 를 누르세요. 브라우저 창은 열리지 않습니다.'
    }
    # 공용 PC 의 일반 브라우저에 로그인하지 않도록, gh 가 여는 브라우저를 아무것도 안 하는 명령으로 바꾼다
    $oldBrowser = $env:GH_BROWSER
    $env:GH_BROWSER = 'cmd /c rem'
    gh auth login --hostname github.com --git-protocol https --web --clipboard --insecure-storage
    $env:GH_BROWSER = $oldBrowser
    Assert-Exit 'GitHub 로그인'
}
gh auth setup-git --hostname github.com; Assert-Exit 'git 인증 연결'
$me = gh api user | ConvertFrom-Json; Assert-Exit '계정 조회'
git config --global user.name $me.login
git config --global user.email "$($me.id)+$($me.login)@users.noreply.github.com"
git config --global init.defaultBranch main
Write-Host "GitHub 계정: $($me.login)"

# 5. 저장소 준비
function Add-Template([string]$Path) {
    Copy-Item (Join-Path $PSScriptRoot 'template\*') $Path -Recurse -Force
    git -C $Path add -A; Assert-Exit 'git add'
    git -C $Path commit -q -m 'Initial project setup'; Assert-Exit 'git commit'
}
function Test-Commit([string]$Path) { return [bool]@(git -C $Path for-each-ref --count=1 refs/heads refs/remotes).Count }

$project = Join-Path $projects $name
if ($New) {
    # 이전 실행이 중간에 실패했어도 이어서 진행할 수 있게 단계별로 확인
    if ((Test-Path $project) -and @(git -C $project remote).Count) { throw "이미 준비된 프로젝트입니다. -Repo $($me.login)/$New 를 사용하세요." }
    $existing = @(gh repo list --limit 1000 --json name --jq '.[].name'); Assert-Exit '저장소 목록 조회'
    if ($existing -contains $New) { throw "GitHub 에 $New 저장소가 이미 있습니다. -Repo $($me.login)/$New 를 사용하세요." }
    if (-not (Test-Path $project)) { git init -q $project; Assert-Exit 'git init' }
    if (-not (Test-Commit $project)) { Add-Template $project }
    gh repo create $New --private --source $project --remote origin --push; Assert-Exit '저장소 생성'
} else {
    if (-not (Test-Path $project)) { gh repo clone $Repo $project; Assert-Exit '저장소 복제' }
    elseif (Test-Commit $project) {
        Write-Host '이미 받은 저장소입니다. 최신 상태로 갱신합니다.'
        git -C $project pull --ff-only; Assert-Exit 'git pull'
    }
    if (-not (Test-Commit $project)) {
        Write-Host '빈 저장소입니다. 기본 파일을 넣습니다.'
        Add-Template $project
        git -C $project push -u origin HEAD; Assert-Exit 'git push'
    }
}
# 6. _open-session.cmd 가 기본으로 열 프로젝트 기록
$name | Out-File (Join-Path $root 'project.txt') -Encoding ascii

Write-Host ''
Write-Host "준비 완료: $project"
Write-Host "  작업 시작: 현재 Claude 를 /exit 로 종료한 뒤 $PSScriptRoot\go.cmd $($me.login)/$name 실행"
Write-Host "  작업 종료: Claude 를 종료한 뒤 $PSScriptRoot\end.cmd 실행"
if (-not $FromGo) {
    $go = Join-Path $PSScriptRoot 'go.cmd'
    # 경로에 공백이나 특수문자가 있으면 PowerShell 에서 실행되는 형태로 감싼다
    if ($go -match '[^\w.:\\-]') { $go = "& '$($go -replace "'", "''")'" }
    if (Copy-Text "$go $($me.login)/$name") {
        Write-Host '작업 시작 명령을 클립보드에 복사했습니다. /exit 후 PowerShell 에 붙여넣으세요.'
    }
}