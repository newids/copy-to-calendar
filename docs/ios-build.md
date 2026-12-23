# 아이폰용 앱 빌드·설치 방법

작성일 2026-12-22. 관련 PRD 절: 6(플랫폼별 UX), 7(캘린더 연동), 8.2(시스템 구성), 8.4(저장소·배포), 11(로드맵).

## 0. 현재 상태

**2026-12-23 기준 본 앱은 iOS·macOS로 빌드된다.** 문구를 넣으면 LLM 서버로 분석하고, 카드에서 확인한 일정을 기본 캘린더에 등록한다. Share Extension은 아직 없다. 결정과 미결은 ADR 0005·0006.

`app/`에서 실행한다.

```bash
flutter build macos --release
flutter build ios --simulator --debug
flutter build ios --release --no-codesign   # 서명 전이라 아이폰에 설치할 수 없다
```

브리지(`app/rust/src/api/`)를 고치면 `flutter_rust_bridge_codegen generate`(2.13.0) 뒤에 `cargo fmt --all`을 실행한다.

이 문서는 두 부분으로 나뉜다.

- 1~2절: 지금 바로 할 수 있는 준비 (맥북 도구 설치, core의 iOS 타깃 컴파일 확인)
- 3~7절: 0-4 세션에서 프로젝트가 생긴 뒤의 빌드·설치 절차. 확정 스택(CLAUDE.md)에 따라 적은 **예정 절차**이고, 실제 경로·명령은 0-4 결과에 맞춰 고친다

정해지지 않은 값은 `[__]`로 두었다. 9절에 모아 두었다.

| 구성 요소 | 상태 |
| --- | --- |
| `core/` Rust 크레이트 | 있음. iOS 타깃 컴파일 확인 (2.2절) |
| `flutter_rust_bridge` 브리지 (`app/rust`) | 있음 |
| 확장용 XCFramework 인터페이스 | 없음 |
| `app/` Flutter 프로젝트 | 있음. iOS·macOS 빌드 확인 |
| `ios/` Share Extension 타깃 | 없음 |
| EventKit 브리지 (`app/packages/c2c_calendar`) | 있음. 전체 접근 권한 |
| 번들 ID, App Group ID, 최소 iOS 버전 | 미정 |

## 1. 준비물

| 항목 | 내용 |
| --- | --- |
| Mac | 맥북 M2 Pro. iOS 빌드는 Xcode가 있는 Mac에서만 된다. 클라우드 세션에서는 빌드할 수 없다 |
| Xcode | App Store에서 설치. 버전 `[__]` (0-4에서 Flutter와 맞는 버전으로 고정) |
| Apple ID | 무료 계정으로도 내 아이폰에 설치할 수 있다. TestFlight 배포에는 Apple Developer Program(유료) 가입이 필요하다 |
| 아이폰 | USB 케이블로 Mac에 연결. iOS 버전 `[__]` 이상 (최소 지원 버전 미정) |
| Flutter SDK | 버전 `[__]` (0-4에서 고정) |
| Rust | 1.85 이상 (`Cargo.toml`의 `rust-version`) |

## 2. 지금 할 수 있는 준비

### 2.1 도구 설치 (맥북)

Xcode를 설치한 뒤 명령줄 도구를 지정하고 라이선스에 동의한다.

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
```

```bash
sudo xcodebuild -license accept
```

Rust와 iOS 타깃을 설치한다. `aarch64-apple-ios`는 실기기용, `aarch64-apple-ios-sim`은 Apple 실리콘 Mac의 시뮬레이터용이다.

```bash
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
```

```bash
rustup target add aarch64-apple-ios aarch64-apple-ios-sim
```

Flutter SDK는 공식 설치 안내를 따라 설치하고, 아래 명령으로 빠진 항목을 확인한다. Xcode 항목에 문제가 없어야 한다. CocoaPods가 없다고 나오면 안내대로 설치한다.

```bash
flutter doctor
```

### 2.2 core의 iOS 타깃 컴파일 확인

저장소 루트에서 실행한다. 링크는 하지 않고 컴파일만 검사하므로 Xcode 없이도 된다.

```bash
cargo check -p c2c-core --target aarch64-apple-ios
```

```bash
cargo check -p c2c-core --target aarch64-apple-ios-sim
```

2026-12-22에 클라우드 세션(리눅스, rustc 1.97.0)에서 `main` 기준으로 두 타깃 모두 통과했다. PR 4(어댑터)가 머지되면 HTTP 의존성(`ureq`)이 추가되므로 그때 다시 확인한다.

### 2.3 아이폰 설정

1. 아이폰을 Mac에 연결하고 "이 컴퓨터를 신뢰하겠습니까?"에서 신뢰를 누른다
2. 설정 → 개인정보 보호 및 보안 → 개발자 모드를 켠다. 재시동을 요구한다. 이 항목은 Xcode에 기기를 한 번 연결한 뒤에 나타난다 (iOS 16 이상)
3. Xcode → Settings → Accounts에 Apple ID를 추가한다

## 3. 프로젝트 구조 (예정)

0-4 세션에서 정해지는 내용이다. 아래는 PRD 6절·8.2절이 요구하는 구성이다.

- **본 앱**: Flutter. `app/`에서 `flutter create`로 만들면 Xcode 프로젝트는 `app/ios/Runner.xcworkspace`에 생긴다. Rust 코어는 `flutter_rust_bridge`로 연결한다
- **Share Extension**: SwiftUI 카드 1장. Flutter 엔진을 넣지 않고, `c2c-core`를 XCFramework로 빌드해 링크한다. 본 앱을 깨우지 않는다
- **두 타깃의 공유**: Google 토큰은 App Group 키체인으로 공유한다. EventKit 권한은 본 앱 온보딩에서 미리 받는다

저장소 최상위 `ios/` 폴더와 Flutter가 만드는 `app/ios/`의 관계(확장 소스를 어디에 두고 어느 Xcode 프로젝트에 타깃으로 넣을지)는 미정이다. 확장은 본 앱 번들 안에 들어가야 하므로 본 앱과 같은 Xcode 프로젝트의 타깃이어야 한다.

## 4. 빌드 절차 (예정)

### 4.1 Rust 코어를 XCFramework로 빌드

선행 조건이 두 가지 있고, 둘 다 아직 없다.

- `core/Cargo.toml`에 `crate-type = ["lib", "staticlib"]` 추가
- Swift에서 부를 수 있는 인터페이스와 헤더. 생성 방식(UniFFI, cbindgen 등)은 `[__]` (0-4에서 결정, HANDOFF 2절의 "FFI 경계")

준비되면 타깃별로 정적 라이브러리를 만든다.

```bash
cargo build -p c2c-core --release --target aarch64-apple-ios
```

```bash
cargo build -p c2c-core --release --target aarch64-apple-ios-sim
```

두 라이브러리를 XCFramework 하나로 묶는다. 헤더 경로와 출력 경로는 0-4에서 정한다.

```bash
xcodebuild -create-xcframework \
  -library target/aarch64-apple-ios/release/libc2c_core.a -headers [__] \
  -library target/aarch64-apple-ios-sim/release/libc2c_core.a -headers [__] \
  -output [__]/C2CCore.xcframework
```

이 과정은 스크립트 하나로 묶어 저장소에 두고, CI에서도 같은 스크립트를 쓴다 (PRD 8.4 "XCFramework 빌드").

### 4.2 Flutter 본 앱

`app/`에서 의존성을 받고 브리지 코드를 생성한다. 브리지 생성 명령은 `flutter_rust_bridge` 버전에 따라 다르므로 0-4에서 고정한 버전의 문서를 따른다.

```bash
cd app && flutter pub get
```

```bash
cd app && flutter_rust_bridge_codegen generate
```

freezed·Riverpod 코드 생성을 쓰면 아래도 실행한다.

```bash
cd app && dart run build_runner build --delete-conflicting-outputs
```

### 4.3 서명 설정 (최초 1회)

`app/ios/Runner.xcworkspace`를 Xcode로 연다. `.xcodeproj`가 아니라 `.xcworkspace`를 열어야 CocoaPods 의존성이 함께 잡힌다.

1. Runner 타깃 → Signing & Capabilities → "Automatically manage signing"을 켜고 Team을 고른다
2. Bundle Identifier를 `[__]`로 맞춘다
3. Share Extension 타깃도 같은 Team으로 서명한다. 확장의 번들 ID는 본 앱 번들 ID로 시작해야 한다 (`[__].share` 형태)
4. 두 타깃 모두에 App Groups(`group.[__]`)와 Keychain Sharing을 추가한다
5. `Info.plist`에 캘린더 권한 문구를 넣는다. 전체 접근(`NSCalendarsFullAccessUsageDescription`, iOS 17 이상)과 이전 버전용 `NSCalendarsUsageDescription` 두 가지다 (ADR 0006)

비밀값은 Xcode 프로젝트나 커밋에 넣지 않는다 (CLAUDE.md 작업 방식). Google OAuth는 클라이언트 ID만 설정에 두고 `.env.example`의 `GOOGLE_OAUTH_CLIENT_ID` 항목을 따른다.

## 5. 아이폰에 설치

### 5.1 개발 중: USB로 직접 설치

연결된 기기를 확인한다.

```bash
flutter devices
```

기기를 지정해 실행한다. 빌드, 설치, 실행까지 한 번에 한다.

```bash
cd app && flutter run -d <기기 ID>
```

디버거 없이 쓸 빌드는 릴리스 모드로 설치한다. 디버그 빌드는 Mac에서 떼면 홈 화면에서 실행되지 않는다.

```bash
cd app && flutter run --release -d <기기 ID>
```

Xcode에서 하려면 상단에서 Runner 스킴과 내 아이폰을 고르고 실행(⌘R)한다. Share Extension을 디버깅할 때는 확장 스킴을 고르고, 실행할 호스트 앱으로 메시지나 메모 앱을 지정한다.

첫 실행 때 "신뢰하지 않는 개발자"로 막히면 아이폰에서 설정 → 일반 → VPN 및 기기 관리 → 개발자 앱에서 신뢰를 누른다.

무료 Apple ID로 서명한 앱은 7일 뒤 만료되어 다시 설치해야 한다. 유료 개발자 계정은 1년이다.

### 5.2 베타: TestFlight

4단계(PRD 11절)부터 쓴다. Apple Developer Program 가입과 App Store Connect의 앱 등록이 먼저 필요하다.

배포용 아카이브를 만든다. 결과물은 `app/build/ios/ipa/`에 생긴다.

```bash
cd app && flutter build ipa
```

올리는 방법은 둘 중 하나다.

- Mac의 Transporter 앱에 `.ipa`를 끌어다 놓는다
- Xcode → Product → Archive → Distribute App → App Store Connect

처리가 끝나면 App Store Connect → TestFlight에서 테스터를 추가한다. 내부 테스터는 바로 설치할 수 있고, 외부 테스터는 베타 심사를 거친다. 테스터는 아이폰에 TestFlight 앱을 설치하고 초대를 수락한다.

PRD 8.4는 스토어 배포 자동화에 Fastlane을 쓴다고 적고 있다. 설정은 아직 없다.

## 6. 설치 후 확인 항목

실기기 확인은 JS가 하고 결과를 PR 코멘트로 남긴다 (CLAUDE.md, HANDOFF 5절).

- [ ] 본 앱이 실행되고 온보딩에서 캘린더 권한 요청이 뜬다
- [ ] 메시지 앱에서 텍스트 선택 → 공유 → 공유 시트에 C2C가 나온다
- [ ] 공유 확장이 본 앱을 띄우지 않고 검토 카드를 보여 준다
- [ ] 카드에서 확인을 눌러야만 캘린더에 등록된다 (CLAUDE.md 절대 규칙 1)
- [ ] 등록한 일정이 Apple 캘린더 앱에 보인다
- [ ] 확장 안에서 권한 프롬프트가 뜨지 않는다 (권한은 본 앱에서 미리 받음)
- [ ] 긴 메시지를 공유해도 확장이 메모리 한도로 종료되지 않는다 (PRD 12절 리스크)
- [ ] "복사 → 등록"이 5초 이내 (PRD 11절 3단계 게이트)

## 7. 자주 나는 문제

| 증상 | 확인할 것 |
| --- | --- |
| `flutter devices`에 아이폰이 안 보임 | 케이블, "이 컴퓨터 신뢰", 개발자 모드, Xcode의 Devices and Simulators 창에서 기기 준비 완료 여부 |
| 서명 오류 (No profiles, No signing certificate) | Runner와 확장 타깃 모두 Team 선택 여부, 번들 ID가 다른 계정에서 이미 쓰이는지 |
| 확장 타깃에서 Rust 심벌을 못 찾음 | XCFramework가 확장 타깃의 Frameworks and Libraries에 들어 있는지, 실기기·시뮬레이터 슬라이스가 맞는지 |
| 시뮬레이터에서만 링크 오류 | `aarch64-apple-ios-sim` 슬라이스가 XCFramework에 들어 있는지 |
| 앱이 며칠 뒤 실행되지 않음 | 무료 계정 서명 만료. 다시 설치 |
| 공유 시트에 앱이 안 나옴 | 확장의 `Info.plist` 활성화 규칙(`NSExtensionActivationRule`)이 텍스트를 받게 되어 있는지 |

## 8. 클라우드 세션과 로컬의 역할

- 클라우드 세션: `core/` 구현·테스트, iOS 타깃 `cargo check`, 이 문서 갱신
- 맥북: 3~6절 전부. Xcode, 서명, 실기기가 필요하다

## 9. 미정 항목

0-4 세션에서 정하고 이 문서의 `[__]`를 채운다.

- [ ] Xcode·Flutter·`flutter_rust_bridge` 버전
- [ ] 최소 iOS 버전
- [ ] 번들 ID, 확장 번들 ID, App Group ID
- [ ] core의 Swift용 FFI 생성 방식과 헤더·XCFramework 출력 경로
- [ ] 최상위 `ios/`와 `app/ios/`의 관계, 확장 타깃을 두는 위치
- [x] 캘린더 권한 범위: 전체 접근 (2026-12-23 결정, ADR 0006)
- [ ] Apple Developer Program 가입 시점
- [ ] 스택 최종 확정 (PRD 13절). Tauri로 바뀌면 4.2절과 5.1절의 Flutter 명령은 쓰지 않는다

## 10. 첫 빌드 주의

첫 빌드 전에 `rustup target add x86_64-apple-darwin x86_64-apple-ios`를 실행한다. 타깃이 없는 상태에서 iOS와 macOS를 동시에 빌드하면 cargokit이 타깃을 동시에 설치하다 rustup 등록이 꼬일 수 있다 (2026-12-23 발생).

## 11. 문구 → 캘린더 등록 확인

시뮬레이터에서 목 LLM으로 전체 경로를 확인한다. 시뮬레이터 캘린더에 `C2C`로 시작하는 일정 3건이 생긴다.

```bash
cd app && flutter test integration_test/register_event_test.dart -d <시뮬레이터 ID>
```

실제 모델로 쓰려면 앱 오른쪽 위 설정에서 서버를 정한다. 아이폰에서는 `localhost` 대신 LLM 서버가 있는 컴퓨터의 LAN 또는 Tailscale 주소를 넣는다.
