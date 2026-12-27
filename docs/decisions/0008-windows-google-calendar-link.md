# 0008. Windows는 Google Calendar 작성 화면을 연다

- 상태: 제안 (2026-12-28, JS 확인 전). Google Calendar API 연동 전까지의 임시 경로
- 관련: PRD 6·7절, ADR 0006·0007, CLAUDE.md 규칙 1
- 코드: `app/lib/google_calendar_link.dart`, `app/lib/registration.dart`, `app/packages/c2c_calendar/`

## 배경

Windows에는 EventKit이 없다. PRD는 Windows의 기본 캘린더를 Google Calendar API v3(OAuth)로 정했지만, OAuth 클라이언트 ID가 아직 없어 연동을 만들고 확인할 수 없다.

## 결정

- 카드의 버튼을 누르면 `calendar.google.com/calendar/render?action=TEMPLATE` 주소를 기본 브라우저로 연다. 제목, 시간, 시간대, 장소, 반복 규칙을 채운다
- 저장은 사용자가 Google Calendar 화면에서 한다. 앱은 저장 여부를 알 수 없으므로 "등록했습니다"라고 표시하지 않고, 이미 등록한 시간으로도 기록하지 않는다
- 버튼을 누르기 전에는 일정 내용을 Google로 보내지 않는다
- 등록할 곳은 `CalendarBackend` 인터페이스로 나눈다. API 연동을 만들면 같은 자리에 넣는다
- 브라우저는 `url_launcher_windows`로 연다. 다른 플랫폼에는 플러그인이 들어가지 않는다

## 대안

- `.ics` 파일을 만들어 기본 캘린더 앱으로 열기: PC마다 연결된 앱이 다르고, PRD의 Windows 기본값인 Google Calendar로 가지 않는다
- OAuth 연동을 먼저 만들기: 클라이언트 ID가 있어야 한다

## 제한

- 중복 감지, 충돌 경고, 업데이트를 할 수 없다. 기존 일정을 읽지 못한다
- 이 주소 형식은 Google이 문서로 보장하는 API가 아니다. 바뀌면 동작하지 않을 수 있다

## 미결

1. OAuth 클라이언트 ID 발급과 Google Calendar API 연동 (PRD 7절)
2. 트레이, 복사 더블 탭 (PRD 6절, HANDOFF 0-5)
3. 배포 채널과 코드 서명 (PRD 13절)
