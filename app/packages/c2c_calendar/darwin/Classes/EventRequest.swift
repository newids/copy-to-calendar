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

  init?(arguments: Any?) {
    guard
      let map = arguments as? [String: Any],
      let title = map["title"] as? String,
      !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      let isAllDay = map["allDay"] as? Bool,
      let timeZoneName = map["timeZone"] as? String,
      let timeZone = TimeZone(identifier: timeZoneName),
      let startText = map["start"] as? String,
      let endText = map["end"] as? String
    else { return nil }

    // 종일 일정은 시간대가 없는 날짜라서 기기 시간대의 자정으로 만든다
    let parser = Self.parser(
      format: isAllDay ? "yyyy-MM-dd" : "yyyy-MM-dd'T'HH:mm",
      timeZone: isAllDay ? .current : timeZone)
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
    event.title = title
    event.isAllDay = isAllDay
    event.timeZone = isAllDay ? nil : timeZone
    event.startDate = start
    event.endDate = end
    event.location = location
    if let recurrence { event.addRecurrenceRule(recurrence) }
    return event
  }

  private static func parser(format: String, timeZone: TimeZone) -> DateFormatter {
    let parser = DateFormatter()
    parser.calendar = Calendar(identifier: .gregorian)
    parser.locale = Locale(identifier: "en_US_POSIX")
    parser.timeZone = timeZone
    parser.dateFormat = format
    parser.isLenient = false
    return parser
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
