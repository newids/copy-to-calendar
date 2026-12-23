import 'package:c2c_calendar/c2c_calendar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _event = CalendarEvent(
  title: '스탠드업',
  start: '2026-10-26T09:00',
  end: '2026-10-26T09:30',
  isAllDay: false,
  timeZone: 'Asia/Seoul',
  recurrence: CalendarRecurrence(
    frequency: CalendarFrequency.weekly,
    weekdays: [1],
  ),
);

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = MethodChannel('c2c_calendar');
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('sends the confirmed event to the platform', () async {
    MethodCall? received;
    messenger.setMockMethodCallHandler(channel, (call) async {
      received = call;
      return null;
    });
    await const AppleCalendar().createEvent(_event);
    expect(received?.method, 'createEvent');
    expect(received?.arguments, {
      'title': '스탠드업',
      'start': '2026-10-26T09:00',
      'end': '2026-10-26T09:30',
      'allDay': false,
      'timeZone': 'Asia/Seoul',
      'location': null,
      'recurrence': {
        'frequency': 'weekly',
        'interval': 1,
        'weekdays': [1],
        'count': null,
      },
    });
  });

  test('maps platform error codes to failure kinds', () async {
    const expected = {
      'access_denied': CalendarFailureKind.accessDenied,
      'no_calendar': CalendarFailureKind.noCalendar,
      'invalid_event': CalendarFailureKind.invalidEvent,
      'event_not_found': CalendarFailureKind.eventNotFound,
      'save_failed': CalendarFailureKind.saveFailed,
    };
    for (final MapEntry(key: code, value: kind) in expected.entries) {
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw PlatformException(code: code),
      );
      await expectLater(
        const AppleCalendar().createEvent(_event),
        throwsA(isA<CalendarException>().having((e) => e.kind, 'kind', kind)),
      );
    }
  });

  test('reads nearby events and keeps "no access" apart from "none"', () async {
    MethodCall? received;
    Object? response = [
      {
        'id': 'A',
        'startMs': 1792972800000,
        'title': '회의',
        'start': '2026-10-26T09:00',
        'end': '2026-10-26T10:00',
        'allDay': false,
        'isRecurring': true,
        'isEditable': false,
        'calendarName': '대한민국 공휴일',
        'isBirthdayCalendar': false,
      },
    ];
    messenger.setMockMethodCallHandler(channel, (call) async {
      received = call;
      return response;
    });
    const calendar = AppleCalendar();
    final found = await calendar.findEvents(_event, requestAccess: true);
    expect(received?.method, 'findEvents');
    expect(received?.arguments, containsPair('requestAccess', true));
    expect(received?.arguments, containsPair('start', '2026-10-26T09:00'));
    expect(found?.single.key, ('A', 1792972800000));
    expect(found?.single.title, '회의');
    expect(found?.single.isRecurring, isTrue);
    expect(found?.single.isEditable, isFalse);
    expect(found?.single.calendarName, '대한민국 공휴일');

    response = <Object?>[];
    expect(await calendar.findEvents(_event, requestAccess: false), isEmpty);
    response = null;
    expect(await calendar.findEvents(_event, requestAccess: false), isNull);
  });

  test('update names the exact occurrence to change', () async {
    MethodCall? received;
    messenger.setMockMethodCallHandler(channel, (call) async {
      received = call;
      return null;
    });
    const target = StoredEvent(
      id: 'A',
      startMs: 1792972800000,
      title: '회의',
      start: '2026-10-26T09:00',
      end: '2026-10-26T10:00',
      isAllDay: false,
      isRecurring: false,
      isEditable: true,
      calendarName: '개인',
      isBirthdayCalendar: false,
    );
    await const AppleCalendar().updateEvent(target, _event);
    expect(received?.method, 'updateEvent');
    expect(received?.arguments, containsPair('title', '스탠드업'));
    expect(
      received?.arguments,
      containsPair('target', {'id': 'A', 'startMs': 1792972800000}),
    );
  });
}
