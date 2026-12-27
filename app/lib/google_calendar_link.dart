import 'package:c2c_calendar/c2c_calendar.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

/// 일정을 채운 Google Calendar 작성 화면을 브라우저로 연다 (ADR 0008).
/// 저장은 사용자가 그 화면에서 한다. 기존 일정은 읽을 수 없다.
class GoogleCalendarLink implements CalendarBackend {
  const GoogleCalendarLink();

  @override
  bool get savesDirectly => false;

  @override
  Future<List<StoredEvent>?> findEvents(
    CalendarEvent event, {
    required bool requestAccess,
  }) async => null;

  @override
  Future<void> createEvent(CalendarEvent event) async {
    final isOpened = await UrlLauncherPlatform.instance.launchUrl(
      googleCalendarUrl(event).toString(),
      const LaunchOptions(mode: PreferredLaunchMode.externalApplication),
    );
    if (!isOpened) {
      throw const CalendarException(CalendarFailureKind.saveFailed);
    }
  }

  @override
  Future<void> updateEvent(StoredEvent target, CalendarEvent event) =>
      throw UnsupportedError('기존 일정을 읽지 않으므로 업데이트할 대상이 없다');
}

Uri googleCalendarUrl(CalendarEvent event) {
  final recurrence = event.recurrence;
  return Uri.https('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': event.title,
    'dates': event.isAllDay
        // Google은 종일 일정의 종료를 다음 날(미포함)로 받는다
        ? '${_compact(event.start)}/${_compact(_nextDay(event.end))}'
        : '${_compact(event.start)}00/${_compact(event.end)}00',
    'ctz': event.timeZone,
    'location': ?event.location,
    if (recurrence != null) 'recur': _rule(recurrence),
  });
}

/// `2026-10-29T19:00` → `20261029T1900`
String _compact(String value) => value.replaceAll(RegExp('[-:]'), '');

String _nextDay(String date) {
  final day = DateTime.parse(date);
  return DateTime.utc(
    day.year,
    day.month,
    day.day + 1,
  ).toIso8601String().substring(0, 10);
}

const _weekdays = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];

String _rule(CalendarRecurrence recurrence) {
  final count = recurrence.count;
  return [
    'RRULE:FREQ=${recurrence.frequency.name.toUpperCase()}',
    if (recurrence.interval > 1) 'INTERVAL=${recurrence.interval}',
    if (recurrence.weekdays.isNotEmpty)
      'BYDAY=${recurrence.weekdays.map((d) => _weekdays[d - 1]).join(',')}',
    if (count != null) 'COUNT=$count',
  ].join(';');
}
