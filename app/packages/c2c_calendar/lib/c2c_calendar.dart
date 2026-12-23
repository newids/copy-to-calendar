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

enum CalendarFailureKind { accessDenied, noCalendar, invalidEvent, saveFailed }

class CalendarException implements Exception {
  const CalendarException(this.kind, [this.detail]);

  final CalendarFailureKind kind;
  final String? detail;

  @override
  String toString() => 'CalendarException(${kind.name}, $detail)';
}

/// Apple Calendar 등록. iOS·macOS에서만 동작한다.
class AppleCalendar {
  const AppleCalendar();

  static const _channel = MethodChannel('c2c_calendar');

  /// 기본 캘린더에 저장한다. 권한이 없으면 먼저 요청한다.
  /// 사용자가 확인한 뒤에만 부른다. 실패하면 [CalendarException]을 던진다.
  Future<void> createEvent(CalendarEvent event) async {
    try {
      await _channel.invokeMethod<void>('createEvent', event._toMap());
    } on PlatformException catch (e) {
      throw CalendarException(switch (e.code) {
        'access_denied' => CalendarFailureKind.accessDenied,
        'no_calendar' => CalendarFailureKind.noCalendar,
        'invalid_event' => CalendarFailureKind.invalidEvent,
        _ => CalendarFailureKind.saveFailed,
      }, e.message);
    }
  }
}
