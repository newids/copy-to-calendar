# 0005. Flutter 앱 뼈대와 Rust 브리지

- 상태: 제안 (2026-12-23, JS 확인 전)
- 관련: PRD 6·8절, HANDOFF 0-4
- 코드: `app/`, `app/rust/`

## 배경

앱 프로젝트가 없어 iOS·macOS 빌드를 할 수 없었다. 0-4 중 빌드에 필요한 부분만 먼저 만들었다.

## 결정

- 브리지 크레이트 `c2c_bridge`를 `app/rust`에 두고 워크스페이스에 넣는다. core는 Flutter를 모른다
- `flutter_rust_bridge` 2.13.0 고정, 통합 방식은 기본값인 cargokit
- 브리지는 일정별 실패를 카드와 함께 돌려준다 (ADR 0003 1절)
- 확인한 버전: Xcode 27.3, Flutter 3.50.3

## 대안

- core에 직접 브리지 매크로를 붙이기: core가 Flutter에 묶여 확장용 XCFramework에도 따라 들어간다
- native-assets 통합: 검토하지 않았다

## 미결

- 번들 ID. 지금은 자리표시자 `com.example.c2cApp`
- 최소 OS 버전. 지금은 Flutter 기본값(iOS 15.0, macOS 12.0)
- cargokit 플러그인이 Swift Package Manager를 지원하지 않는다. Flutter가 앞으로 오류가 된다고 경고한다
- Share Extension, 확장용 FFI, 메뉴바 상주. EventKit, LLM 연결, Riverpod은 ADR 0006
