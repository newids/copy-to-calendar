import 'package:c2c_app/extraction.dart';
import 'package:c2c_app/registration.dart';
import 'package:c2c_app/settings.dart';
import 'package:c2c_app/src/rust/api/drafts.dart';
import 'package:c2c_app/ui/app.dart';
import 'package:c2c_calendar/c2c_calendar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

DraftCard draftCard({
  String? title = '저녁 약속',
  String start = '2026-10-29T19:00',
  String end = '2026-10-29T20:00',
  bool allDay = false,
  String? location,
  CardRecurrence? recurrence,
  bool isRecurrenceUnsupported = false,
  List<String> ambiguousFields = const [],
}) => DraftCard(
  title: title,
  start: start,
  end: end,
  allDay: allDay,
  timeZone: 'Asia/Seoul',
  location: location,
  recurrence: recurrence,
  isRecurrenceUnsupported: isRecurrenceUnsupported,
  ambiguousFields: ambiguousFields,
);

/// 등록 요청을 기록하고, [respond]로 성공·실패를 정한다.
class FakeCalendar implements AppleCalendar {
  FakeCalendar([this.respond]);

  final Future<void> Function()? respond;
  final created = <CalendarEvent>[];

  @override
  Future<void> createEvent(CalendarEvent event) async {
    created.add(event);
    await respond?.call();
  }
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
