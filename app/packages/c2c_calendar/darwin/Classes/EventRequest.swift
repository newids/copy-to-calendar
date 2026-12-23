import EventKit
import Foundation

/// Dart가 보낸 등록 요청. 형식이 틀리면 만들어지지 않는다.
struct EventRequest {
  let title: String
  let start: Date
  let end: Date
  let isAllDay: Bool
  let timeZone: TimeZone
  let location: String?
  let recurrence: EKRecurrenceRule?

  /// 조회는 제목 없이도 되지만 저장에는 제목이 있어야 한다.
  var hasTitle: Bool { !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

  init?(arguments: Any?) {
    guard
      let map = arguments as? [String: Any],
      let title = map["title"] as? String,
      let isAllDay = map["allDay"] as? Bool,
      let timeZoneName = map["timeZone"] as? String,
      let timeZone = TimeZone(identifier: timeZoneName),
      let startText = map["start"] as? String,
      let endText = map["end"] as? String
    else { return nil }

    let parser = Self.formatter(isAllDay: isAllDay, timeZone: timeZone)
    guard
      let start = parser.date(from: startText),
      let end = parser.date(from: endText),
      start <= end
    else { return nil }

    var recurrence: EKRecurrenceRule?
    if let rule = map["recurrence"] as? [String: Any] {
      guard let parsed = Self.recurrenceRule(rule) else { return nil }
      recurrence = parsed
    }

    self.title = title
    self.start = start
    self.end = end
    self.isAllDay = isAllDay
    self.timeZone = timeZone
    self.location = map["location"] as? String
    self.recurrence = recurrence
  }

  func makeEvent(in store: EKEventStore, calendar: EKCalendar) -> EKEvent {
    let event = EKEvent(eventStore: store)
    event.calendar = calendar
    event.location = location
    apply(to: event)
    return event
  }

  /// 기존 일정에 덮어쓴다. 카드에 없는 장소는 기존 값을 남긴다. 이미 반복하는 일정의 규칙은
  /// 바꾸지 않는다 — 회차가 새로 생기거나 사라질 수 있다 (ADR 0007).
  func apply(to event: EKEvent) {
    event.title = title
    event.isAllDay = isAllDay
    event.timeZone = isAllDay ? nil : timeZone
    event.startDate = start
    event.endDate = end
    if let location { event.location = location }
    if let recurrence, !event.hasRecurrenceRules { event.recurrenceRules = [recurrence] }
  }

  /// Dart와 주고받는 날짜 표기. 종일 일정은 시간대가 없는 날짜라서 기기 시간대의 자정으로 다룬다.
  static func formatter(isAllDay: Bool, timeZone: TimeZone) -> DateFormatter {
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = isAllDay ? .current : timeZone
    formatter.dateFormat = isAllDay ? "yyyy-MM-dd" : "yyyy-MM-dd'T'HH:mm"
    formatter.isLenient = false
    return formatter
  }

  private static func recurrenceRule(_ map: [String: Any]) -> EKRecurrenceRule? {
    let frequencies: [String: EKRecurrenceFrequency] = [
      "daily": .daily, "weekly": .weekly, "monthly": .monthly, "yearly": .yearly,
    ]
    guard
      let name = map["frequency"] as? String,
      let frequency = frequencies[name],
      let interval = map["interval"] as? Int, interval > 0,
      let isoWeekdays = map["weekdays"] as? [Int],
      isoWeekdays.allSatisfy({ (1...7).contains($0) })
    else { return nil }

    // ISO는 월요일이 1, EventKit은 일요일이 1이다
    let days = isoWeekdays.compactMap { EKWeekday(rawValue: $0 % 7 + 1) }
      .map { EKRecurrenceDayOfWeek($0) }
    var end: EKRecurrenceEnd?
    if let count = map["count"] as? Int {
      guard count > 0 else { return nil }
      end = EKRecurrenceEnd(occurrenceCount: count)
    }
    return EKRecurrenceRule(
      recurrenceWith: frequency, interval: interval,
      daysOfTheWeek: days.isEmpty ? nil : days,
      daysOfTheMonth: nil, monthsOfTheYear: nil, weeksOfTheYear: nil,
      daysOfTheYear: nil, setPositions: nil, end: end)
  }
}
