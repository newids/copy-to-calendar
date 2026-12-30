# 릴리스에서 받아 설치하기

작성일 2026-12-27 (Windows 추가 2026-12-28). 관련 PRD 절: 6(플랫폼별 UX), 8.4(저장소·배포). 직접 빌드하는 방법은 `docs/ios-build.md`.

GitHub 릴리스 페이지에서 설치 파일을 받는다. 릴리스 워크플로(`.github/workflows/release.yml`)가 앱을 빌드해 첨부한다.

| 파일 | 대상 | 상태 |
| --- | --- | --- |
| `C2C-<버전>-macos.zip` | macOS 12 이상 (Apple 실리콘·Intel) | 받아서 설치할 수 있다. Apple 공증을 받지 않아 첫 실행 때 한 번 허용해야 한다 |
| `C2C-<버전>-windows-x64.zip` | Windows 11 (64비트) | 받아서 압축을 풀면 실행된다. 코드 서명이 없어 첫 실행 때 SmartScreen 경고가 뜬다 |
| `C2C-<버전>-ios-unsigned.ipa` | iOS 15 이상 | 서명이 없어 그대로는 설치할 수 없다. 3절 참고 |

Android용 파일은 없다. `app/`에 Android 프로젝트가 없다.

## 1. macOS

1. `C2C-<버전>-macos.zip`을 받아 압축을 풀고 `c2c_app.app`을 응용 프로그램 폴더로 옮긴다
2. 앱을 연다. "악성 코드가 없음을 확인할 수 없습니다"라는 경고가 뜨면 "완료"를 눌러 닫는다. "휴지통으로 이동"은 누르지 않는다
3. 시스템 설정 → 개인정보 보호 및 보안을 열고 아래로 내려 "그래도 열기"를 누른 뒤, 암호나 Touch ID로 확인한다. 이 버튼은 2번을 한 뒤 약 1시간 동안만 보인다. 없으면 2번부터 다시 한다

처음 한 번만 하면 된다. 새 버전을 받으면 다시 해야 한다. Control 키를 누른 채 여는 방법은 macOS 15부터 되지 않는다.

3번 대신 터미널에서 격리 표시를 지워도 된다. 이 앱에만 적용되고 다른 앱의 보안 설정은 바뀌지 않는다.

```bash
xattr -dr com.apple.quarantine /Applications/c2c_app.app
```

허용하기 전에 받은 파일이 릴리스의 파일과 같은지 확인할 수 있다. 아래 값이 릴리스 페이지의 파일 옆에 나오는 sha256 값과 같아야 한다.

```bash
shasum -a 256 ~/Downloads/C2C-<버전>-macos.zip
```

경고가 뜨는 이유는 앱이 Developer ID로 서명·공증되지 않았기 때문이다. 5절의 준비가 끝나면 경고 없이 열리게 만들 수 있다.

## 2. Windows 11

1. `C2C-<버전>-windows-x64.zip`을 받아 원하는 폴더에 압축을 푼다. zip 안에서 바로 실행하면 열리지 않는다
2. `C2C` 폴더의 `c2c_app.exe`를 실행한다. 같은 폴더의 DLL과 `data` 폴더가 있어야 하므로 exe만 따로 옮기지 않는다
3. "Windows의 PC 보호" 창이 뜨면 "추가 정보" → "실행"을 누른다. 코드 서명이 없어서 뜨는 경고다

지우려면 폴더를 삭제한다.

일정은 앱이 직접 등록하지 않는다. 카드에서 "Google Calendar에서 열기"를 누르면 내용이 채워진 작성 화면이 브라우저에 열리고, 거기서 저장을 눌러야 등록된다. 기존 일정을 읽지 못하므로 중복·충돌 알림은 없다. 이유는 ADR 0008.

트레이 아이콘과 복사 더블 탭은 아직 없다. 앱을 열고 문구를 붙여 넣어야 한다.

## 3. 아이폰

`ios-unsigned.ipa`는 서명하지 않은 빌드라 아이폰에 바로 넣을 수 없다. iOS는 서명된 앱만 설치한다. 지금 가능한 방법은 둘이다.

- **맥북에서 직접 빌드해 설치**: `docs/ios-build.md` 5.1절. Xcode에서 자기 Apple ID로 서명한다. 무료 계정이면 7일마다 다시 설치해야 한다
- **`.ipa`를 자기 Apple ID로 다시 서명해 설치**: 서명 도구가 따로 필요하다. 이 저장소에서 확인한 도구는 없다

링크 하나로 아이폰에 설치하려면 TestFlight가 필요하고, Apple Developer Program 가입이 먼저다 (5절).

## 4. 설치 후 설정

앱은 문구를 분석할 LLM 서버가 있어야 동작한다. 파싱 프록시는 아직 배포하지 않았으므로 로컬 LLM 서버를 쓴다.

1. 앱의 "분석 서버" 설정을 연다
2. 종류(Ollama 또는 OpenAI 호환 서버), 주소, 모델 이름을 넣고 저장한다. 아이폰에서는 `localhost` 대신 서버가 도는 컴퓨터의 주소를 넣는다
3. 문구를 붙여 넣고 분석한 뒤, 카드에서 확인한 일정을 등록한다. iOS·macOS는 첫 등록 때 캘린더 권한을 묻는다

## 5. 서명된 배포에 필요한 것

아래는 JS가 준비해야 한다. 값은 저장소 Secrets에 넣고 코드·커밋에는 넣지 않는다 (CLAUDE.md 작업 방식).

- [ ] Apple Developer Program 가입
- [ ] 번들 ID 확정. 지금은 템플릿 기본값 `com.example.c2cApp`이다
- [ ] macOS: Developer ID Application 인증서와 공증용 App Store Connect API 키
- [ ] iOS: 배포 인증서, 프로비저닝 프로파일, App Store Connect의 앱 등록 (TestFlight 업로드용)
- [ ] Windows: 코드 서명 인증서, 또는 Microsoft Store 배포 (PRD 13절 미결)

준비되면 빌드 워크플로에 서명·공증·TestFlight 업로드 단계를 추가한다.

## 6. 새 버전 올리기

1. `Cargo.toml`의 `[workspace.package]` 버전과 `app/pubspec.yaml`의 버전을 같은 값으로 올린다
2. `docs/releases/v<버전>.md`에 릴리스 노트를 쓴다. 없으면 GitHub가 커밋 목록으로 만든다
3. `main`에 머지한 뒤 Actions → Release → Run workflow에 `v<버전>`을 넣어 실행한다
