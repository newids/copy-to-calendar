import 'package:c2c_calendar/c2c_calendar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

const _register = '캘린더에 등록';
const _registered = '기본 캘린더에 등록했습니다';
const _duplicate = '이미 있는 일정입니다';
const _conflict = '겹치는 일정이 있습니다';
const _update = '업데이트';
const _createNew = '새로 등록';

FakeCalendar _calendarWith(List<StoredEvent> nearby) =>
    FakeCalendar()..nearby = nearby;

Future<void> _tap(WidgetTester t, String label) async {
  await t.ensureVisible(find.text(label));
  await t.pumpAndSettle();
  await t.tap(find.text(label));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('shows conflicts without asking for permission', (t) async {
    final calendar = _calendarWith([
      storedEvent(title: '회식', start: '2026-10-29T18:00'),
    ]);
    await pumpCards(t, [draftCard()], calendar: calendar);
    expect(find.text(_conflict), findsOneWidget);
    expect(
      find.text('회식 · 2026년 10월 29일 (목) 오후 6:00 ~ 오후 9:00'),
      findsOneWidget,
    );
    expect(calendar.accessRequests, [false]);
    expect(calendar.created, isEmpty);
  });

  testWidgets('a conflict already shown does not block registration', (
    t,
  ) async {
    final calendar = _calendarWith([storedEvent(title: '회식')]);
    await pumpCards(t, [draftCard()], calendar: calendar);
    await _tap(t, _register);
    expect(calendar.created, hasLength(1));
    expect(find.text(_registered), findsOneWidget);
  });

  testWidgets('lists three conflicts and counts the rest', (t) async {
    await pumpCards(
      t,
      [draftCard()],
      calendar: _calendarWith([
        for (var i = 1; i <= 5; i++) storedEvent(id: '$i', title: '회의 $i'),
      ]),
    );
    expect(find.textContaining('회의 3 ·'), findsOneWidget);
    expect(find.textContaining('회의 4 ·'), findsNothing);
    expect(find.text('외 2건'), findsOneWidget);
  });

  testWidgets('duplicate offers update, register anew and cancel', (t) async {
    final calendar = _calendarWith([storedEvent()]);
    await pumpCards(t, [draftCard()], calendar: calendar);
    expect(find.text(_duplicate), findsOneWidget);
    expect(find.text(_register), findsNothing);
    for (final label in [_update, _createNew, '취소']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(calendar.created, isEmpty);
    expect(calendar.updated, isEmpty);
  });

  testWidgets('update changes the existing event only', (t) async {
    final calendar = _calendarWith([storedEvent()]);
    await pumpCards(t, [draftCard()], calendar: calendar);
    await _tap(t, _update);
    final (target, event) = calendar.updated.single;
    expect(target.id, 'existing');
    expect(event.end, '2026-10-29T20:00');
    expect(calendar.created, isEmpty);
    expect(find.text('기존 일정을 업데이트했습니다'), findsOneWidget);
  });

  testWidgets('update keeps the existing length when no end was given', (
    t,
  ) async {
    final calendar = _calendarWith([storedEvent()]);
    await pumpCards(t, [draftCard(isEndDefault: true)], calendar: calendar);
    expect(
      find.textContaining('업데이트 후: 2026년 10월 29일 (목) 오후 7:00 ~ 오후 9:00'),
      findsOneWidget,
    );
    await _tap(t, _update);
    expect(calendar.updated.single.$2.end, '2026-10-29T21:00');
    // 카드에도 실제로 저장한 시간이 남는다
    expect(find.text('2026년 10월 29일 (목) 오후 7:00 ~ 오후 9:00'), findsOneWidget);
  });

  testWidgets('register anew uses the end on the card', (t) async {
    final calendar = _calendarWith([storedEvent()]);
    await pumpCards(t, [draftCard(isEndDefault: true)], calendar: calendar);
    await _tap(t, _createNew);
    expect(calendar.created.single.end, '2026-10-29T20:00');
  });

  testWidgets('a length changed after analysis is shown before writing', (
    t,
  ) async {
    final calendar = _calendarWith([storedEvent()]);
    await pumpCards(t, [draftCard(isEndDefault: true)], calendar: calendar);
    calendar.nearby = [storedEvent(end: '2026-10-29T22:00')];
    await _tap(t, _update);
    expect(calendar.updated, isEmpty);
    expect(find.textContaining('오후 7:00 ~ 오후 10:00'), findsWidgets);
    await _tap(t, _update);
    expect(calendar.updated.single.$2.end, '2026-10-29T22:00');
  });

  testWidgets('says nothing about length when the message has an end', (
    t,
  ) async {
    await pumpCards(t, [draftCard()], calendar: _calendarWith([storedEvent()]));
    expect(find.textContaining('기존 일정의 길이'), findsNothing);
  });

  testWidgets('register anew creates a second event', (t) async {
    final calendar = _calendarWith([storedEvent()]);
    await pumpCards(t, [draftCard()], calendar: calendar);
    await _tap(t, _createNew);
    expect(calendar.created, hasLength(1));
    expect(calendar.updated, isEmpty);
    expect(find.text(_registered), findsOneWidget);
  });

  testWidgets('cancel writes nothing and can be undone', (t) async {
    final calendar = _calendarWith([storedEvent()]);
    await pumpCards(t, [draftCard()], calendar: calendar);
    await _tap(t, '취소');
    expect(find.text('등록하지 않았습니다'), findsOneWidget);
    expect(find.text(_update), findsNothing);
    expect(calendar.created, isEmpty);
    await _tap(t, '다시 보기');
    expect(find.text(_update), findsOneWidget);
  });

  testWidgets('read-only events cannot be updated', (t) async {
    await pumpCards(t, [
      draftCard(),
    ], calendar: _calendarWith([storedEvent(isEditable: false)]));
    expect(find.text(_update), findsNothing);
    expect(find.textContaining('읽기 전용 캘린더'), findsOneWidget);
    expect(find.text(_createNew), findsOneWidget);
  });

  testWidgets('says that only one occurrence of a series changes', (t) async {
    await pumpCards(t, [
      draftCard(),
    ], calendar: _calendarWith([storedEvent(isRecurring: true)]));
    expect(find.textContaining('이 회차만'), findsOneWidget);
  });

  testWidgets('prefers the editable copy in any lookup order', (t) async {
    final readOnly = storedEvent(id: 'a', isEditable: false);
    final editable = storedEvent(id: 'b');
    final calendar = _calendarWith([readOnly, editable]);
    await pumpCards(t, [draftCard()], calendar: calendar);
    calendar.nearby = [editable, readOnly];
    await _tap(t, _update);
    expect(calendar.updated.single.$1.id, 'b');
  });

  testWidgets('editing the title re-evaluates the duplicate', (t) async {
    await pumpCards(t, [
      draftCard(title: null),
    ], calendar: _calendarWith([storedEvent()]));
    expect(find.text(_conflict), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, '제목'), '저녁 약속');
    await t.pumpAndSettle();
    expect(find.text(_duplicate), findsOneWidget);
    expect(find.text(_conflict), findsNothing);
  });

  testWidgets('a duplicate found after granting access stops the write', (
    t,
  ) async {
    final calendar = FakeCalendar()..nearbyOnceAllowed = [storedEvent()];
    await pumpCards(t, [draftCard()], calendar: calendar);
    expect(find.text(_duplicate), findsNothing);
    await _tap(t, _register);
    expect(calendar.accessRequests, [false, true]);
    expect(calendar.created, isEmpty);
    expect(find.text(_duplicate), findsOneWidget);
    await _tap(t, _createNew);
    expect(calendar.created, hasLength(1));
  });

  testWidgets('a conflict added after analysis is shown before writing', (
    t,
  ) async {
    final calendar = _calendarWith(const []);
    await pumpCards(t, [draftCard()], calendar: calendar);
    calendar.nearby = [storedEvent(title: '회식')];
    await _tap(t, _register);
    expect(calendar.created, isEmpty);
    expect(find.text(_conflict), findsOneWidget);
    await _tap(t, _register);
    expect(calendar.created, hasLength(1));
  });

  testWidgets('update stops when the existing event is gone', (t) async {
    final calendar = _calendarWith([storedEvent()]);
    await pumpCards(t, [draftCard()], calendar: calendar);
    calendar.nearby = const [];
    await _tap(t, _update);
    expect(calendar.updated, isEmpty);
    expect(calendar.created, isEmpty);
    expect(find.textContaining('기존 일정을 찾지 못했습니다'), findsOneWidget);
    expect(find.text(_register), findsOneWidget);
  });

  testWidgets('other cards refresh after one is registered', (t) async {
    final calendar = _calendarWith(const []);
    await pumpCards(t, [
      draftCard(title: '하나'),
      draftCard(title: '둘'),
    ], calendar: calendar);
    calendar.nearby = [storedEvent(title: '하나')];
    await t.ensureVisible(find.text(_register).last);
    // 두 번째 카드는 새로 생긴 충돌을 먼저 보여 준다
    await t.tap(find.text(_register).last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text(_register).last);
    await t.tap(find.text(_register).last);
    await t.pumpAndSettle();
    expect(calendar.created.single.title, '둘');
    expect(find.text(_duplicate), findsOneWidget);
  });

  testWidgets('a failed lookup is reported and nothing is written', (t) async {
    final calendar = FakeCalendar()
      ..findError = const CalendarException(CalendarFailureKind.invalidEvent);
    await pumpCards(t, [draftCard()], calendar: calendar);
    await _tap(t, _register);
    expect(calendar.created, isEmpty);
    expect(find.textContaining('일정 내용이 올바르지 않아'), findsOneWidget);
  });

  testWidgets('add-only permission still registers', (t) async {
    final calendar = FakeCalendar();
    await pumpCards(t, [draftCard()], calendar: calendar);
    await _tap(t, _register);
    expect(calendar.created, hasLength(1));
  });
}
