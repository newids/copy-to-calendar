import 'package:c2c_app/google_calendar_link.dart';
import 'package:c2c_calendar/c2c_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

CalendarEvent _event({
  String title = '저녁 약속',
  String start = '2026-10-29T19:00',
  String end = '2026-10-29T20:00',
  bool isAllDay = false,
  String? location,
  CalendarRecurrence? recurrence,
}) => CalendarEvent(
  title: title,
  start: start,
  end: end,
  isAllDay: isAllDay,
  timeZone: 'Asia/Seoul',
  location: location,
  recurrence: recurrence,
);

void main() {
  test('timed event keeps local time and time zone', () {
    final url = googleCalendarUrl(_event(location: '강남역 2번 출구'));
    expect(url.host, 'calendar.google.com');
    expect(url.queryParameters, {
      'action': 'TEMPLATE',
      'text': '저녁 약속',
      'dates': '20261029T190000/20261029T200000',
      'ctz': 'Asia/Seoul',
      'location': '강남역 2번 출구',
    });
  });

  test('all-day end is exclusive, across a year boundary', () {
    final url = googleCalendarUrl(
      _event(start: '2026-12-30', end: '2026-12-31', isAllDay: true),
    );
    expect(url.queryParameters['dates'], '20261230/20270101');
  });

  test('special characters in the title survive encoding', () {
    const title = 'A&B 회의 = 1+1? #2 100%';
    final url = Uri.parse(googleCalendarUrl(_event(title: title)).toString());
    expect(url.queryParameters['text'], title);
    expect(url.hasFragment, isFalse);
  });

  test('recurrence becomes an RRULE', () {
    String? rule(CalendarRecurrence r) =>
        googleCalendarUrl(_event(recurrence: r)).queryParameters['recur'];
    expect(
      rule(
        const CalendarRecurrence(
          frequency: CalendarFrequency.weekly,
          interval: 2,
          weekdays: [1, 7],
          count: 4,
        ),
      ),
      'RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,SU;COUNT=4',
    );
    expect(
      rule(const CalendarRecurrence(frequency: CalendarFrequency.daily)),
      'RRULE:FREQ=DAILY',
    );
  });

  testWidgets('card opens the form without claiming it was registered', (
    t,
  ) async {
    final calendar = FakeCalendar(null, false);
    await pumpCards(t, [draftCard()], calendar: calendar);
    expect(calendar.created, isEmpty);
    expect(find.text('캘린더에 등록'), findsNothing);

    await t.tap(find.text('Google Calendar에서 열기'));
    await t.pumpAndSettle();
    expect(calendar.created, hasLength(1));
    expect(find.textContaining('저장을 눌러야 등록됩니다'), findsOneWidget);
    expect(find.text('기본 캘린더에 등록했습니다'), findsNothing);

    // 브라우저를 닫았으면 다시 열 수 있고, 이미 등록했다고 알리지 않는다
    await t.tap(find.text('다시 보기'));
    await t.pumpAndSettle();
    expect(find.text('이 시간에 이미 등록한 일정이 있습니다.'), findsNothing);
    await t.tap(find.text('Google Calendar에서 열기'));
    await t.pumpAndSettle();
    expect(calendar.created, hasLength(2));
  });
}
