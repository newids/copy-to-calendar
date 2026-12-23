import 'package:c2c_app/src/rust/api/schedule.dart';
import 'package:c2c_calendar/c2c_calendar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef ScheduleMatcher = ScheduleMatches Function(
  ScheduleDraft draft,
  List<ScheduleSlot> existing,
  String timeZone,
);

/// 중복·충돌 규칙은 Rust 코어에 있다 (ADR 0007).
final scheduleMatcherProvider = Provider<ScheduleMatcher>(
  (ref) =>
      (draft, existing, timeZone) =>
          matchSchedule(draft: draft, existing: existing, timeZone: timeZone),
);

/// 등록할 일정을 기존 일정과 비교한 결과 (PRD 4.3·4.4).
class ScheduleCheck {
  const ScheduleCheck({
    this.duplicate,
    this.keptEnd,
    this.conflicts = const [],
  });

  factory ScheduleCheck.of(
    CalendarEvent event,
    List<StoredEvent> found,
    ScheduleMatcher match, {
    required bool isEndDefault,
  }) {
    // 조건이 같은 중복이 여럿이면 앞의 것이 뽑힌다. 조회 순서와 상관없이 수정할 수 있는 쪽이 먼저다
    final nearby = [...found]..sort(_byEditableThenKey);
    final matches = match(
      ScheduleDraft(
        title: event.title,
        start: event.start,
        end: event.end,
        allDay: event.isAllDay,
        isEndDefault: isEndDefault,
      ),
      [
        for (final stored in nearby)
          ScheduleSlot(
            title: stored.title,
            start: stored.start,
            end: stored.end,
            allDay: stored.isAllDay,
            calendarName: stored.calendarName,
            isBirthdayCalendar: stored.isBirthdayCalendar,
            isReadOnly: !stored.isEditable,
          ),
      ],
      event.timeZone,
    );
    final duplicate = matches.duplicate;
    return ScheduleCheck(
      duplicate: duplicate == null ? null : nearby[duplicate],
      keptEnd: matches.keptEnd,
      conflicts: [for (final index in matches.conflicts) nearby[index]],
    );
  }

  final StoredEvent? duplicate;

  /// [duplicate]를 업데이트할 때 쓸 종료. 문구에 종료가 없어 기존 길이를 유지할 때만 있다.
  final String? keptEnd;
  final List<StoredEvent> conflicts;

  /// [shown]에서 사용자가 보지 못한 중복이나 충돌, 달라진 종료가 있는지.
  bool hasNewsSince(ScheduleCheck shown) {
    final duplicate = this.duplicate;
    final shownConflicts = {for (final event in shown.conflicts) event.key};
    return (duplicate != null &&
            (duplicate.key != shown.duplicate?.key ||
                keptEnd != shown.keptEnd)) ||
        conflicts.any((event) => !shownConflicts.contains(event.key));
  }
}

int _byEditableThenKey(StoredEvent a, StoredEvent b) {
  if (a.isEditable != b.isEditable) return a.isEditable ? -1 : 1;
  final byStart = a.startMs.compareTo(b.startMs);
  return byStart != 0 ? byStart : a.id.compareTo(b.id);
}
