import 'package:c2c_app/google_calendar_link.dart';
import 'package:c2c_app/src/rust/api/drafts.dart';
import 'package:c2c_calendar/c2c_calendar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// EventKit이 없는 Windows에서는 Google Calendar 작성 화면을 연다 (ADR 0008).
final calendarProvider = Provider<CalendarBackend>(
  (ref) => defaultTargetPlatform == TargetPlatform.windows
      ? const GoogleCalendarLink()
      : const AppleCalendar(),
);

/// 앱을 켠 뒤 등록한 일정의 시간. 다시 분석해도 중복 등록을 알릴 수 있게 카드 밖에 둔다.
final registeredTimesProvider =
    NotifierProvider<RegisteredTimesNotifier, Set<(String, String)>>(
      RegisteredTimesNotifier.new,
    );

class RegisteredTimesNotifier extends Notifier<Set<(String, String)>> {
  @override
  Set<(String, String)> build() => const {};

  void add(DraftCard card) => state = {...state, (card.start, card.end)};
}

/// 카드와 사용자가 확정한 제목으로 등록할 일정을 만든다. [end]가 있으면 카드의 종료 대신 쓴다.
CalendarEvent toCalendarEvent(
  DraftCard card, {
  required String title,
  String? end,
}) {
  final recurrence = card.recurrence;
  return CalendarEvent(
    title: title,
    start: card.start,
    end: end ?? card.end,
    isAllDay: card.allDay,
    timeZone: card.timeZone,
    location: card.location,
    recurrence: recurrence == null
        ? null
        : CalendarRecurrence(
            frequency: switch (recurrence.frequency) {
              CardFrequency.daily => CalendarFrequency.daily,
              CardFrequency.weekly => CalendarFrequency.weekly,
              CardFrequency.monthly => CalendarFrequency.monthly,
              CardFrequency.yearly => CalendarFrequency.yearly,
            },
            interval: recurrence.interval,
            weekdays: recurrence.weekdays.toList(),
            count: recurrence.count,
          ),
  );
}
