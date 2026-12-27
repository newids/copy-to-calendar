import 'package:flutter/services.dart';

enum CalendarFrequency { daily, weekly, monthly, yearly }

class CalendarRecurrence {
  const CalendarRecurrence({
    required this.frequency,
    this.interval = 1,
    this.weekdays = const [],
    this.count,
  });

  final CalendarFrequency frequency;
  final int interval;

  /// ISO 요일 번호. 1=월 … 7=일.
  final List<int> weekdays;
  final int? count;

  Map<String, Object?> _toMap() => {
    'frequency': frequency.name,
    'interval': interval,
    'weekdays': weekdays,
    'count': count,
  };
}

/// 사용자가 확인을 마친 일정.
class CalendarEvent {
  const CalendarEvent({
    required this.title,
    required this.start,
    required this.end,
    required this.isAllDay,
    required this.timeZone,
    this.location,
    this.recurrence,
  });

  final String title;

  /// 종일이면 `YYYY-MM-DD`, 아니면 [timeZone] 기준 `YYYY-MM-DDTHH:MM`.
  final String start;

  /// 종일이면 마지막 날(포함).
  final String end;
  final bool isAllDay;

  /// IANA 이름.
  final String timeZone;
  final String? location;
  final CalendarRecurrence? recurrence;

  Map<String, Object?> _toMap() => {
    'title': title,
    'start': start,
    'end': end,
    'allDay': isAllDay,
    'timeZone': timeZone,
    'location': location,
    'recurrence': recurrence?._toMap(),
  };
}

/// 캘린더에 이미 있는 일정. 시각 표기는 [CalendarEvent]와 같다.
class StoredEvent {
  const StoredEvent({
    required this.id,
    required this.startMs,
    required this.title,
    required this.start,
    required this.end,
    required this.isAllDay,
    required this.isRecurring,
    required this.isEditable,
    required this.calendarName,
    required this.isBirthdayCalendar,
  });

  factory StoredEvent._fromMap(Map<Object?, Object?> map) => StoredEvent(
    id: map['id']! as String,
    startMs: map['startMs']! as int,
    title: map['title']! as String,
    start: map['start']! as String,
    end: map['end']! as String,
    isAllDay: map['allDay']! as bool,
    isRecurring: map['isRecurring']! as bool,
    isEditable: map['isEditable']! as bool,
    calendarName: map['calendarName']! as String,
    isBirthdayCalendar: map['isBirthdayCalendar']! as bool,
  );

  final String id;

  /// 회차를 구별하는 시작 시각. 반복 일정은 회차마다 [id]가 같다.
  final int startMs;
  final String title;
  final String start;
  final String end;
  final bool isAllDay;

  final bool isRecurring;

  /// 구독 캘린더처럼 읽기만 되는 캘린더의 일정이면 `false`.
  final bool isEditable;

  final String calendarName;

  /// 연락처로 만들어지는 시스템 생일 캘린더.
  final bool isBirthdayCalendar;

  /// 같은 일정의 같은 회차인지 비교하는 값.
  (String, int) get key => (id, startMs);
}

enum CalendarFailureKind {
  accessDenied,
  noCalendar,
  invalidEvent,
  eventNotFound,
  saveFailed,
}

class CalendarException implements Exception {
  const CalendarException(this.kind, [this.detail]);

  final CalendarFailureKind kind;
  final String? detail;

  @override
  String toString() => 'CalendarException(${kind.name}, $detail)';
}

/// 일정을 등록할 곳. 쓰기는 사용자가 확인한 뒤에만 부르고, 실패하면 [CalendarException]을 던진다.
abstract interface class CalendarBackend {
  /// `false`면 [createEvent]가 저장하지 않고 작성 화면만 연다. 저장은 사용자가 거기서 한다.
  bool get savesDirectly;

  /// [event] 시간 근처의 기존 일정. 일정을 읽을 권한이 없으면 `null`.
  /// [requestAccess]가 `true`일 때만 권한 창을 띄운다.
  Future<List<StoredEvent>?> findEvents(
    CalendarEvent event, {
    required bool requestAccess,
  });

  Future<void> createEvent(CalendarEvent event);

  /// [target]을 [event]의 값으로 바꾼다. [event]에 없는 장소는 그대로 둔다.
  /// [target]이 반복 일정이면 규칙을 유지하고 그 회차만 바꾼다.
  Future<void> updateEvent(StoredEvent target, CalendarEvent event);
}

/// Apple Calendar 조회·등록. iOS·macOS에서만 동작한다.
class AppleCalendar implements CalendarBackend {
  const AppleCalendar();

  static const _channel = MethodChannel('c2c_calendar');

  @override
  bool get savesDirectly => true;

  @override
  Future<List<StoredEvent>?> findEvents(
    CalendarEvent event, {
    required bool requestAccess,
  }) => _guard(() async {
    final found = await _channel.invokeListMethod<Map<Object?, Object?>>(
      'findEvents',
      {...event._toMap(), 'requestAccess': requestAccess},
    );
    return found?.map(StoredEvent._fromMap).toList(growable: false);
  });

  /// 기본 캘린더에 저장한다. 권한이 없으면 먼저 요청한다.
  @override
  Future<void> createEvent(CalendarEvent event) =>
      _guard(() => _channel.invokeMethod<void>('createEvent', event._toMap()));

  @override
  Future<void> updateEvent(StoredEvent target, CalendarEvent event) => _guard(
    () => _channel.invokeMethod<void>('updateEvent', {
      ...event._toMap(),
      'target': {'id': target.id, 'startMs': target.startMs},
    }),
  );

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PlatformException catch (e) {
      throw CalendarException(switch (e.code) {
        'access_denied' => CalendarFailureKind.accessDenied,
        'no_calendar' => CalendarFailureKind.noCalendar,
        'invalid_event' => CalendarFailureKind.invalidEvent,
        'event_not_found' => CalendarFailureKind.eventNotFound,
        _ => CalendarFailureKind.saveFailed,
      }, e.message);
    }
  }
}
