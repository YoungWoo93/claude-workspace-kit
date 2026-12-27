# claude-workspace-kit

공용 Windows PC에서 Claude Code와 GitHub 작업 환경을 만들고, 끝나면 개인 정보를 지우는 도구입니다.

## 빠른 시작

ZIP을 받아 압축을 푼 뒤 `go.cmd`를 실행합니다. 인자 없이 실행하면 이 키트 저장소(`YoungWoo93/claude-workspace-kit`)로 환경 준비와 작업 세션이 이어서 실행되고, 종료 훅이 적용됩니다.

- 다른 저장소: `go.cmd 아이디/저장소`
- 새 비공개 저장소: `go.cmd -new 이름`
- GitHub 로그인 코드와 Claude 로그인 주소는 시크릿 창에서 입력합니다.
- GitHub 로그인 때는 주소가 클립보드에 복사됩니다. 시크릿 창에 붙여넣고 터미널에서 Enter를 누르면 코드가 복사됩니다. GitHub 로그인에서는 일반 브라우저 창이 열리지 않습니다.
- Claude Code가 설치되어 있어야 합니다.
- 직접 실행하는 파일은 `go.cmd`(시작)와 `end.cmd`(종료)뿐입니다. `_`로 시작하는 파일은 내부용입니다.

## Claude에게 준비를 맡기기

이 방법으로 연 준비용 세션에는 종료 훅이 없습니다. 중간에 그만두면 `end.cmd`를 직접 실행하세요.

1. 이 페이지에서 **Code → Download ZIP**으로 받아 사용자 폴더에 압축을 풉니다. Git은 없어도 됩니다.
2. 압축을 푼 폴더의 PowerShell에서 `$env:BROWSER="$PWD\_no-browser.cmd"; claude`를 실행하고 시크릿 창으로 로그인합니다.
   - 이렇게 실행하면 일반 브라우저 창이 열리지 않습니다. 열렸다면 로그인하지 말고 닫습니다.
   - 터미널에서 `c`를 눌러 로그인 주소를 복사하고, 시크릿 창에 붙여넣어 로그인합니다. 이메일 링크로 로그인한다면 메일도 같은 시크릿 창에서 엽니다.
   - 브라우저에 코드가 나오면 터미널의 `Paste code here if prompted`에 붙여넣습니다. Claude 대화에는 붙여넣지 마세요.
   - `Login successful`이 나오면 시크릿 창을 모두 닫습니다.
3. "`아이디/저장소` 작업 준비해줘" 또는 "새 프로젝트 `이름`으로 만들어줘"라고 요청합니다.
4. Claude가 알려주는 코드를 시크릿 창의 https://github.com/login/device 에 입력합니다. 코드는 클립보드에도 복사됩니다.
5. Claude를 `/exit`로 종료하고 PowerShell에 붙여넣어 실행합니다. `go.cmd 아이디/저장소` 명령이 전체 경로로 복사되어 있습니다.

프로젝트가 여러 개면 `go.cmd 아이디/저장소`로 골라 엽니다. GitHub 비밀번호나 토큰은 대화에 붙여넣지 마세요.

## 종료

1. Claude에게 "작업 종료"라고 말해 진행 상황을 기록하고 푸시합니다.
2. 모든 Claude 창을 `/exit`로 종료합니다.
3. 자동으로 뜨는 확인 창에서 계정과 목록을 확인한 뒤 `DELETE`를 입력합니다. 계속 작업하려면 창을 그냥 닫으면 됩니다. 여러 세션을 열었다면 마지막 세션을 닫을 때만 뜹니다. 마지막 세션을 `go.cmd`로 열지 않았거나 Claude 데스크톱 앱이 켜져 있으면 뜨지 않으니, 앱을 끄고 `end.cmd`를 직접 실행하세요.
4. 브라우저에서 GitHub와 claude.ai를 로그아웃하고, 키트 폴더를 삭제합니다.

`projects\` 안의 저장소, 키트 저장소(Git으로 받은 경우), 각각에 연결된 git worktree에 푸시하지 않은 작업이 있으면 삭제하지 않고 멈춥니다.

`end.cmd`는 PC에 저장된 GitHub 토큰 파일을 지우지만 토큰 자체를 무효화하지는 않습니다. PC가 의심스럽다면 https://github.com/settings/applications 에서 **GitHub CLI**를 Revoke하세요. 다른 PC의 로그인도 함께 풀립니다.

## 삭제 범위

- `projects\`: 받은 코드 전체
- `.session\`: GitHub 토큰, git 설정, 휴대용 도구
- `%USERPROFILE%\.claude`, `.claude.json`: 이 Windows 계정의 Claude 로그인, 대화 기록, 메모리 전체
- Claude 스크래치패드, 임시 파일, 캐시
- 세션 시작 후 추가된 GitHub 자격 증명과 PowerShell 명령 기록

시작 전부터 있던 자격 증명은 건드리지 않습니다. 디스크를 덮어써 복구를 막는 기능은 없습니다. 공용 PC에 남은 키트는 다른 사람이 바꿨을 수 있으니, 매번 새로 받으세요.