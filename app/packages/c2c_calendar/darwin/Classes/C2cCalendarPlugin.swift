import EventKit

#if os(iOS)
  import Flutter
#else
  import FlutterMacOS
#endif

/// 일정 하나를 기본 캘린더에 저장한다. 사용자가 카드에서 등록을 누른 뒤에만 불린다 (CLAUDE.md 규칙 1).
public class C2cCalendarPlugin: NSObject, FlutterPlugin {
  private let store = EKEventStore()

  public static func register(with registrar: FlutterPluginRegistrar) {
    #if os(iOS)
      let messenger = registrar.messenger()
    #else
      let messenger = registrar.messenger
    #endif
    let channel = FlutterMethodChannel(name: "c2c_calendar", binaryMessenger: messenger)
    registrar.addMethodCallDelegate(C2cCalendarPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "createEvent" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let request = EventRequest(arguments: call.arguments) else {
      result(FlutterError(code: "invalid_event", message: nil, details: nil))
      return
    }
    requestAccess { [store] granted, error in
      DispatchQueue.main.async {
        result(Self.save(request, in: store, granted: granted, accessError: error))
      }
    }
  }

  /// 중복·충돌 감지에 기존 일정이 필요해 전체 접근을 요청한다 (ADR 0006 3절).
  /// 사용자가 일정 추가만 허용했으면 저장은 그대로 된다.
  private func requestAccess(_ completion: @escaping (Bool, Error?) -> Void) {
    if #available(iOS 17.0, macOS 14.0, *) {
      store.requestFullAccessToEvents { granted, error in
        let canAddOnly = EKEventStore.authorizationStatus(for: .event) == .writeOnly
        completion(granted || canAddOnly, error)
      }
    } else {
      store.requestAccess(to: .event, completion: completion)
    }
  }

  /// 성공하면 `nil`, 실패하면 `FlutterError`.
  private static func save(
    _ request: EventRequest, in store: EKEventStore, granted: Bool, accessError: Error?
  ) -> FlutterError? {
    guard granted else {
      return FlutterError(
        code: "access_denied", message: accessError?.localizedDescription, details: nil)
    }
    guard let calendar = store.defaultCalendarForNewEvents else {
      return FlutterError(code: "no_calendar", message: nil, details: nil)
    }
    do {
      try store.save(request.makeEvent(in: store, calendar: calendar), span: .futureEvents)
      return nil
    } catch {
      return FlutterError(
        code: "save_failed", message: error.localizedDescription, details: nil)
    }
  }
}
