import 'dart:async';

import 'package:c2c_app/src/rust/api/drafts.dart';
import 'package:c2c_calendar/c2c_calendar.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

const _register = '캘린더에 등록';
const _registered = '기본 캘린더에 등록했습니다';

CardRecurrence _weekly({int interval = 1, int? count}) => CardRecurrence(
  frequency: CardFrequency.weekly,
  interval: interval,
  weekdays: Int32List.fromList([1, 7]),
  count: count,
);

Future<void> _tapRegister(WidgetTester t) async {
  await t.ensureVisible(find.text(_register));
  await t.tap(find.text(_register));
  await t.pump();
}

void main() {
  testWidgets('shows everything that will be registered', (t) async {
    await pumpCards(t, [
      draftCard(
        location: '강남역 2번 출구',
        recurrence: _weekly(interval: 2, count: 5),
        ambiguousFields: ['start'],
      ),
    ]);
    expect(find.text('저녁 약속'), findsOneWidget);
    expect(find.text('2026년 10월 29일 (목) 오후 7:00 ~ 오후 8:00'), findsOneWidget);
    expect(find.text('강남역 2번 출구'), findsOneWidget);
    expect(find.text('2주마다 월, 일 · 총 5회'), findsOneWidget);
    expect(find.text('날짜와 시간을 확인해 주세요'), findsOneWidget);
  });

  testWidgets('shows both days for a multi-day all-day draft', (t) async {
    await pumpCards(t, [
      draftCard(start: '2026-10-20', end: '2026-10-21', allDay: true),
    ]);
    expect(
      find.text('2026년 10월 20일 (화) ~ 2026년 10월 21일 (수) 종일'),
      findsOneWidget,
    );
    expect(find.text('날짜와 시간을 확인해 주세요'), findsNothing);
  });

  testWidgets('shows the error next to the drafts that succeeded', (t) async {
    await pumpCards(t, [draftCard()], errors: ['형식 오류']);
    expect(find.text('일정을 만들지 못했습니다: 형식 오류'), findsOneWidget);
    expect(find.text('저녁 약속'), findsOneWidget);
  });

  testWidgets('says that an unsupported rule registers once', (t) async {
    await pumpCards(t, [draftCard(isRecurrenceUnsupported: true)]);
    expect(find.textContaining('한 번만 등록됩니다'), findsOneWidget);
  });

  testWidgets('writes nothing until the user confirms, then once', (t) async {
    final pending = Completer<void>();
    final calendar = FakeCalendar(() => pending.future);
    await pumpCards(t, [draftCard(recurrence: _weekly())], calendar: calendar);
    expect(calendar.created, isEmpty);

    await _tapRegister(t);
    await t.tap(find.text('등록 중'));
    pending.complete();
    await t.pumpAndSettle();

    expect(find.text(_registered), findsOneWidget);
    expect(find.text(_register), findsNothing);
    final event = calendar.created.single;
    expect(event.title, '저녁 약속');
    expect(event.start, '2026-10-29T19:00');
    expect(event.end, '2026-10-29T20:00');
    expect(event.timeZone, 'Asia/Seoul');
    expect(event.recurrence?.frequency, CalendarFrequency.weekly);
    expect(event.recurrence?.weekdays, [1, 7]);
  });

  testWidgets('requires a title when the message has none', (t) async {
    final calendar = FakeCalendar();
    await pumpCards(t, [draftCard(title: null)], calendar: calendar);
    expect(find.text('제목을 입력하면 등록할 수 있습니다.'), findsOneWidget);
    await _tapRegister(t);
    expect(calendar.created, isEmpty);

    await t.enterText(find.widgetWithText(TextField, '제목'), ' 저녁 식사 ');
    await t.pump();
    await _tapRegister(t);
    await t.pumpAndSettle();
    expect(calendar.created.single.title, '저녁 식사');
  });

  testWidgets('explains a denied permission and allows a retry', (t) async {
    final calendar = FakeCalendar(
      () async =>
          throw const CalendarException(CalendarFailureKind.accessDenied),
    );
    await pumpCards(t, [draftCard()], calendar: calendar);
    await _tapRegister(t);
    await t.pumpAndSettle();
    expect(find.textContaining('캘린더 권한이 없습니다'), findsOneWidget);
    expect(find.text(_registered), findsNothing);
    await _tapRegister(t);
    expect(calendar.created, hasLength(2));
  });

  testWidgets('warns when the same time was registered before', (t) async {
    await pumpApp(
      t,
      extractor: (_, _, _) async =>
          DraftBuild(cards: [draftCard()], errors: const []),
    );
    await analyze(t);
    expect(find.textContaining('이미 등록한 일정'), findsNothing);
    await _tapRegister(t);
    await t.pumpAndSettle();
    await analyze(t);
    expect(find.text('이 시간에 이미 등록한 일정이 있습니다.'), findsOneWidget);
    expect(find.text(_register), findsOneWidget);
  });

  testWidgets('cards are registered independently', (t) async {
    final calendar = FakeCalendar();
    await pumpCards(t, [
      draftCard(title: '하나'),
      draftCard(title: '둘'),
    ], calendar: calendar);
    await t.ensureVisible(find.text(_register).last);
    await t.tap(find.text(_register).last);
    await t.pumpAndSettle();
    expect(calendar.created.single.title, '둘');
    expect(find.text(_register), findsOneWidget);
  });
}
