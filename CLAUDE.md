# 공용 PC 작업 공통 규칙

이 폴더는 공용 PC에서 작업 환경을 만들고 정리하는 키트다. 사용자는 여러 공용 PC를 옮겨 다니며 개발한다. `projects/` 아래 저장소에서 연 세션에도 이 규칙이 적용된다.

## 키트 폴더에서 연 세션: 환경 준비

사용자가 저장소 작업 준비를 요청하면:

1. 키트 폴더의 `_setup.ps1`을 백그라운드로 실행한다.
   - 기존 저장소: `powershell -NoProfile -ExecutionPolicy Bypass -File _setup.ps1 -Repo OWNER/NAME`
   - 새 비공개 저장소: `powershell -NoProfile -ExecutionPolicy Bypass -File _setup.ps1 -New NAME`
2. 출력에 GitHub 로그인 코드가 나오면 바로 알려주고, 시크릿 창에서 https://github.com/login/device 에 입력하도록 안내한다. 코드는 클립보드에도 복사되므로 붙여넣으면 된다고 알린다.
3. 끝나면 이 세션을 `/exit`로 종료하고 키트 폴더의 `go.cmd OWNER/NAME`을 실행하도록 전체 경로로 안내한다. 이 명령은 `_setup.ps1`이 클립보드에 복사해 두므로 PowerShell에 붙여넣으면 된다. 개발은 이 세션에서 하지 않는다.

## 프로젝트에서 연 세션: 개발

- 시작할 때 `git pull --ff-only`로 최신 상태를 받는다.
- 의미 있는 단위마다 커밋하고 푸시한다. 로컬 파일은 작업이 끝나면 모두 삭제된다.
- 다음 PC에서도 필요한 결정과 규칙은 로컬 메모리가 아니라 프로젝트의 `CLAUDE.md`나 `PROGRESS.md`에 적는다.

## 작업 종료

사용자가 "작업 종료"라고 하면:

1. `PROGRESS.md`를 갱신하고 커밋, 푸시한 뒤 푸시가 됐는지 확인한다.
2. GitHub에 올라가지 않는 파일(`.env` 등)이 있으면 삭제된다고 알린다.
3. 모든 Claude 창을 `/exit`로 종료하면 `end.cmd` 확인 창이 자동으로 뜬다고 안내한다. 창이 안 뜨면 직접 실행하도록 `end.cmd`의 전체 경로도 알려주고 `Set-Clipboard`로 복사해 둔다. Claude가 대신 실행하지 않는다.

## 보안

- 비밀번호나 토큰을 대화에 붙여넣도록 요청하지 않는다. 로그인은 코드 입력 방식만 쓴다.
- `.session/`의 인증 파일을 읽거나 출력하지 않는다.
- 전역 git 인증 설정과 Windows 자격 증명 관리자를 바꾸지 않는다.
- 이 키트는 공개 저장소다. 개인 정보나 프로젝트 내용을 키트 파일에 적지 않는다.
