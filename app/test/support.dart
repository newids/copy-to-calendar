import 'package:c2c_app/extraction.dart';
import 'package:c2c_app/registration.dart';
import 'package:c2c_app/schedule_check.dart';
import 'package:c2c_app/settings.dart';
import 'package:c2c_app/src/rust/api/drafts.dart';
import 'package:c2c_app/src/rust/api/schedule.dart';
import 'package:c2c_app/ui/app.dart';
import 'package:c2c_calendar/c2c_calendar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

DraftCard draftCard({
  String? title = '저녁 약속',
  String start = '2026-10-29T19:00',
  String end = '2026-10-29T20:00',
  bool allDay = false,
  bool isEndDefault = false,
  String? location,
  CardRecurrence? recurrence,
  bool isRecurrenceUnsupported = false,
  List<String> ambiguousFields = const [],
}) => DraftCard(
  title: title,
  start: start,
  end: end,
  allDay: allDay,
  isEndDefault: isEndDefault,
  timeZone: 'Asia/Seoul',
  location: location,
  recurrence: recurrence,
  isRecurrenceUnsupported: isRecurrenceUnsupported,
  ambiguousFields: ambiguousFields,
);

StoredEvent storedEvent({
  String id = 'existing',
  String title = '저녁 약속',
  String start = '2026-10-29T19:00',
  String end = '2026-10-29T21:00',
  bool isRecurring = false,
  bool isEditable = true,
}) => StoredEvent(
  id: id,
  startMs: 0,
  title: title,
  start: start,
  end: end,
  isAllDay: false,
  isRecurring: isRecurring,
  isEditable: isEditable,
  calendarName: '개인',
  isBirthdayCalendar: false,
);

/// 쓰기 요청을 기록하고, [respond]로 성공·실패를 정한다.
class FakeCalendar implements CalendarBackend {
  FakeCalendar([this.respond, this.savesDirectly = true]);

  @override
  final bool savesDirectly;

  final Future<void> Function()? respond;
  final created = <CalendarEvent>[];
  final updated = <(StoredEvent, CalendarEvent)>[];
  final accessRequests = <bool>[];

  /// 조회 결과. `null`이면 읽기 권한이 없는 상태다.
  List<StoredEvent>? nearby;

  /// 사용자가 권한 창에서 허용하면 보이는 일정.
  List<StoredEvent>? nearbyOnceAllowed;
  Exception? findError;

  @override
  Future<List<StoredEvent>?> findEvents(
    CalendarEvent event, {
    required bool requestAccess,
  }) async {
    accessRequests.add(requestAccess);
    final error = findError;
    if (error != null) throw error;
    if (requestAccess) nearby ??= nearbyOnceAllowed;
    return nearby;
  }

  @override
  Future<void> createEvent(CalendarEvent event) async {
    created.add(event);
    await respond?.call();
  }

  @override
  Future<void> updateEvent(StoredEvent target, CalendarEvent event) async {
    updated.add((target, event));
    await respond?.call();
  }
}

/// 위젯 테스트에서는 Rust를 부르지 않는다. 제목이 같으면 중복, 나머지는 충돌로 보고,
/// 유지할 종료는 기존 종료를 그대로 쓴다.
/// 실제 규칙은 `core/tests/schedule.rs`에서 확인한다.
ScheduleMatches matchByTitle(
  ScheduleDraft draft,
  List<ScheduleSlot> existing,
  String timeZone,
) {
  final duplicate = existing.indexWhere((e) => e.title == draft.title);
  return ScheduleMatches(
    duplicate: duplicate < 0 ? null : duplicate,
    keptEnd: duplicate < 0 || !draft.isEndDefault
        ? null
        : existing[duplicate].end,
    conflicts: Int32List.fromList([
      for (var i = 0; i < existing.length; i++)
        if (i != duplicate) i,
    ]),
  );
}

Future<void> pumpApp(
  WidgetTester tester, {
  required Extractor extractor,
  FakeCalendar? calendar,
}) async {
  SharedPreferences.setMockInitialValues({'llm.model': 'test-model'});
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencesProvider.overrideWithValue(preferences),
        extractorProvider.overrideWithValue(extractor),
        clockProvider.overrideWithValue(() => DateTime(2026, 10, 19, 9)),
        calendarProvider.overrideWithValue(calendar ?? FakeCalendar()),
        scheduleMatcherProvider.overrideWithValue(matchByTitle),
      ],
      child: const C2cApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// 문구를 넣고 분석해 카드 목록을 띄운다.
Future<void> pumpCards(
  WidgetTester tester,
  List<DraftCard> cards, {
  List<String> errors = const [],
  FakeCalendar? calendar,
}) async {
  await pumpApp(
    tester,
    calendar: calendar,
    extractor: (_, _, _) async => DraftBuild(cards: cards, errors: errors),
  );
  await analyze(tester);
}

Future<void> analyze(WidgetTester tester) async {
  await tester.enterText(find.byType(EditableText).first, '원문');
  await tester.pump();
  await tester.tap(find.text('분석'));
  await tester.pumpAndSettle();
}
