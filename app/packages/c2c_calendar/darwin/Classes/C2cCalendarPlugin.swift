import EventKit

#if os(iOS)
  import Flutter
#else
  import FlutterMacOS
#endif

/// 기존 일정을 읽고, 일정 하나를 저장하거나 업데이트한다. 쓰기는 사용자가 카드에서 버튼을 누른 뒤에만
/// 불린다 (CLAUDE.md 규칙 1).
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
    guard ["findEvents", "createEvent", "updateEvent"].contains(call.method) else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let request = EventRequest(arguments: call.arguments),
      request.hasTitle || call.method == "findEvents"
    else {
      result(FlutterError(code: "invalid_event", message: nil, details: nil))
      return
    }
    let arguments = call.arguments as? [String: Any]
    switch call.method {
    case "findEvents":
      guard arguments?["requestAccess"] as? Bool == true else {
        result(findEvents(around: request))
        return
      }
      // 거부해도 오류가 아니다. 읽을 수 없다는 뜻의 nil을 돌려준다
      requestAccess { [self] _, _ in
        DispatchQueue.main.async { result(self.findEvents(around: request)) }
      }
    case "updateEvent":
      guard let key = StoredEventKey(arguments: arguments?["target"]) else {
        result(FlutterError(code: "invalid_event", message: nil, details: nil))
        return
      }
      write(result) { store in try Self.update(key, with: request, in: store) }
    default:
      write(result) { store in try Self.create(request, in: store) }
    }
  }

  /// 전체 접근 권한이 없으면 `nil`.
  private func findEvents(around request: EventRequest) -> [[String: Any]]? {
    guard Self.canReadEvents else { return nil }
    return store.events(around: request).compactMap { $0.payload(timeZone: request.timeZone) }
  }

  private static var canReadEvents: Bool {
    let status = EKEventStore.authorizationStatus(for: .event)
    if #available(iOS 17.0, macOS 14.0, *) { return status == .fullAccess }
    return status == .authorized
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

  /// 권한을 확인하고 `operation`을 실행한다. 성공하면 `nil`, 실패하면 `FlutterError`를 보낸다.
  private func write(
    _ result: @escaping FlutterResult, operation: @escaping (EKEventStore) throws -> Void
  ) {
    requestAccess { [store] granted, accessError in
      DispatchQueue.main.async {
        guard granted else {
          result(
            FlutterError(
              code: "access_denied", message: accessError?.localizedDescription, details: nil))
          return
        }
        do {
          try operation(store)
          result(nil)
        } catch let failure as WriteFailure {
          result(FlutterError(code: failure.rawValue, message: nil, details: nil))
        } catch {
          result(
            FlutterError(code: "save_failed", message: error.localizedDescription, details: nil))
        }
      }
    }
  }

  private static func create(_ request: EventRequest, in store: EKEventStore) throws {
    guard let calendar = store.defaultCalendarForNewEvents else { throw WriteFailure.noCalendar }
    try store.save(request.makeEvent(in: store, calendar: calendar), span: .futureEvents)
  }

  /// 이미 반복하는 일정이면 그 회차만 바꾼다.
  private static func update(
    _ key: StoredEventKey, with request: EventRequest, in store: EKEventStore
  ) throws {
    guard let event = store.event(for: key) else { throw WriteFailure.eventNotFound }
    let span: EKSpan = event.hasRecurrenceRules ? .thisEvent : .futureEvents
    request.apply(to: event)
    do {
      try store.save(event, span: span)
    } catch {
      // 저장하지 못한 변경이 다음 조회에 섞이지 않게 되돌린다
      event.reset()
      throw error
    }
  }
}

/// 값은 Dart로 보내는 오류 코드다.
private enum WriteFailure: String, Error {
  case noCalendar = "no_calendar"
  case eventNotFound = "event_not_found"
}
