# 002-09 macOS MenuBar Tools

## 프로젝트 개요
SwiftBar 기반 macOS 메뉴바 플러그인 모음. "Claude Code로 맥북 장인 되기" 시리즈(005)의 결과물 보관소.

## 기술 스택
- bash / SwiftBar (xbar 호환 플러그인 포맷)
- 알림: terminal-notifier (`/opt/homebrew/bin/terminal-notifier`), 폴백 osascript

## 운영 위치
- 편집(원본): 이 폴더 (Google Drive)
- 실행(운영): `~/.swiftbar-plugins/` ← SwiftBar 플러그인 폴더
- 동기화: `./sync.sh` 실행 시 이 폴더의 *.sh → `~/.swiftbar-plugins/`로 복사

## 플러그인 목록
- `hydrate.1m.sh` — 물/스트레칭 리마인더. 메뉴바에 다음 알림까지 남은 분 표시, 클릭 시 리셋/10분 스누즈/일시정지. 기본 주기 30분(`HYDRATE_INTERVAL` 초 단위로 변경). 상태 파일 `~/.hydrate-reminder/`.

## 핵심 규칙
- SwiftBar 출력 포맷: 첫 줄 = 메뉴바 표시, `---` 아래 = 드롭다운. 파라미터는 `| key=value`.
- 클릭 액션은 `shell="$SELF" param1=<액션> refresh=true`로 자기 자신을 재호출.
- 파일명 `.1m.` = 1분마다 새로고침. 카운트다운은 `~/.hydrate-reminder/next`에 다음 알림 epoch 저장으로 구현.

## 하지 말 것
- 이모지 사용 금지(전역 정책). 아이콘은 SF Symbol(`sfimage=`)로.
- launchd로 띄우지 말 것 — SwiftBar는 GUI 앱이라 사용자 세션에서 직접 실행됨. (launchd는 Google Drive 접근 이슈 별개)
