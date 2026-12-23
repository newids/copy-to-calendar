import 'package:c2c_app/l10n/app_localizations.dart';
import 'package:c2c_app/src/rust/api/drafts.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// [start]와 [end]는 `DraftCard`의 날짜 표기다.
String formatRange({
  required String start,
  required String end,
  required bool isAllDay,
  required AppLocalizations l10n,
}) {
  final startAt = DateTime.parse(start);
  final endAt = DateTime.parse(end);
  final day = DateFormat.yMMMEd(l10n.localeName);
  final time = DateFormat.jm(l10n.localeName);
  final isSameDay = DateUtils.isSameDay(startAt, endAt);
  if (isAllDay) {
    final range = isSameDay
        ? day.format(startAt)
        : '${day.format(startAt)} ~ ${day.format(endAt)}';
    return '$range ${l10n.allDay}';
  }
  final endLabel = isSameDay
      ? time.format(endAt)
      : '${day.format(endAt)} ${time.format(endAt)}';
  return '${day.format(startAt)} ${time.format(startAt)} ~ $endLabel';
}

/// 예: "매주 월, 수 · 총 5회"
String formatRecurrence(CardRecurrence recurrence, AppLocalizations l10n) {
  final interval = recurrence.interval;
  final every = switch (recurrence.frequency) {
    CardFrequency.daily => l10n.recurrenceDaily(interval),
    CardFrequency.weekly => l10n.recurrenceWeekly(interval),
    CardFrequency.monthly => l10n.recurrenceMonthly(interval),
    CardFrequency.yearly => l10n.recurrenceYearly(interval),
  };
  // STANDALONESHORTWEEKDAYS는 일요일부터 시작한다
  final names = DateFormat.E(l10n.localeName)
      .dateSymbols
      .STANDALONESHORTWEEKDAYS;
  final days = recurrence.weekdays.map((d) => names[d % 7]).join(', ');
  final count = recurrence.count;
  return [
    days.isEmpty ? every : '$every $days',
    if (count != null) l10n.recurrenceCount(count),
  ].join(' · ');
}
