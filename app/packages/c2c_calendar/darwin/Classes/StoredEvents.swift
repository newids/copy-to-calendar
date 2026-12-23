import EventKit
import Foundation

/// 캘린더에 있는 일정 하나. 반복 일정은 회차마다 `identifier`가 같아서 시작 시각까지 봐야 구별된다.
struct StoredEventKey {
  let identifier: String
  let startMilliseconds: Int64

  init?(arguments: Any?) {
    guard
      let map = arguments as? [String: Any],
      let identifier = map["id"] as? String,
      let startMilliseconds = (map["startMs"] as? NSNumber)?.int64Value
    else { return nil }
    self.identifier = identifier
    self.startMilliseconds = startMilliseconds
  }

  func matches(_ event: EKEvent) -> Bool {
    event.eventIdentifier == identifier && event.startDate.milliseconds == startMilliseconds
  }
}

extension EKEventStore {
  /// 후보를 넉넉히 읽는 여유. 중복·충돌 기준은 `c2c-core`가 정한다.
  private static let searchMargin: TimeInterval = 60 * 60

  /// 요청한 시간 근처의 일정. 취소된 일정은 뺀다.
  func events(around request: EventRequest) -> [EKEvent] {
    // 종일 요청의 끝은 마지막 날 0시라서 그날 전체를 더한다
    let end =
      request.isAllDay
      ? Calendar.current.date(byAdding: .day, value: 1, to: request.end) ?? request.end
      : request.end
    let from = request.start.addingTimeInterval(-Self.searchMargin)
    let to = end.addingTimeInterval(Self.searchMargin)
    // 업데이트는 기존 일정의 길이를 유지할 수 있어, 비슷한 때 시작하는 일정이 끝날 때까지 읽는다
    let latestEnd = events(from: from, to: to)
      .filter { abs($0.startDate.timeIntervalSince(request.start)) <= Self.searchMargin }
      .compactMap { $0.endDate?.addingTimeInterval(Self.searchMargin) }
      .max()
    return events(from: from, to: max(to, latestEnd ?? to))
      .filter { $0.status != .canceled }
  }

  func event(for key: StoredEventKey) -> EKEvent? {
    let start = Date(timeIntervalSince1970: TimeInterval(key.startMilliseconds) / 1000)
    return events(from: start.addingTimeInterval(-1), to: start.addingTimeInterval(1))
      .first(where: key.matches)
  }

  private func events(from start: Date, to end: Date) -> [EKEvent] {
    events(matching: predicateForEvents(withStart: start, end: end, calendars: nil))
  }
}

extension EKEvent {
  /// Dart로 보내는 값. 시각은 `timeZone` 기준 로컬 표기다. 식별자가 없는 일정은 `nil`.
  func payload(timeZone: TimeZone) -> [String: Any]? {
    guard let identifier = eventIdentifier else { return nil }
    let formatter = EventRequest.formatter(isAllDay: isAllDay, timeZone: timeZone)
    // 종일 일정의 끝이 다음 날 0시로 저장된 경우에도 마지막 날이 나오게 한다
    let lastMoment = isAllDay ? max(startDate, endDate.addingTimeInterval(-1)) : endDate
    return [
      "id": identifier,
      "startMs": startDate.milliseconds,
      "title": title ?? "",
      "start": formatter.string(from: startDate),
      "end": formatter.string(from: max(startDate, lastMoment ?? startDate)),
      "allDay": isAllDay,
      "isRecurring": hasRecurrenceRules,
      "isEditable": calendar.allowsContentModifications,
      "calendarName": calendar.title,
      "isBirthdayCalendar": calendar.type == .birthday,
    ]
  }
}

extension Date {
  fileprivate var milliseconds: Int64 { Int64((timeIntervalSince1970 * 1000).rounded()) }
}
