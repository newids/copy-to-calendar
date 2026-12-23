// 문구 → Rust 코어(HTTP 어댑터) → 카드 → EventKit 저장을 실제 앱에서 확인한다.
// LLM만 앱 안의 목 Ollama 서버로 대신한다. 실행 방법은 docs/ios-build.md 11절.
import 'dart:convert';
import 'dart:io';

import 'package:c2c_app/extraction.dart';
import 'package:c2c_app/settings.dart';
import 'package:c2c_app/src/rust/api/extract.dart';
import 'package:c2c_app/src/rust/frb_generated.dart';
import 'package:c2c_app/ui/app.dart';
import 'package:c2c_calendar/c2c_calendar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 다시 실행해도 지난번에 등록한 일정과 중복되지 않게 제목에 붙인다.
final _run = DateTime.now().millisecondsSinceEpoch;
final _dinner = 'C2C 저녁 약속 $_run';
final _trip = 'C2C 출장 $_run';
final _late = 'C2C 심야 회의 $_run';

final _extraction = {
  'events': [
    {
      'title': null,
      'start': {
        'relative': {
          'week_offset': 1,
          'weekday': 4,
          'time_word': '저녁',
          'hour': 7,
        },
        'confidence': 0.9,
      },
      'location': '강남역 2번 출구',
    },
    {
      'title': 'C2C 스탠드업 $_run',
      'start': {
        'relative': {
          'week_offset': 1,
          'weekday': 1,
          'time_word': '오전',
          'hour': 9,
        },
        'confidence': 0.9,
      },
      'recurrence': 'FREQ=WEEKLY;BYDAY=MO;COUNT=4',
    },
    {
      'title': 'C2C 워크숍 $_run',
      'start': {
        'relative': {'month': 10, 'day': 24},
        'confidence': 0.9,
      },
      'end': {
        'relative': {'month': 10, 'day': 25},
        'confidence': 0.9,
      },
      'all_day': true,
    },
  ],
};

Future<HttpServer> _serveOllama() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    await request.drain<void>();
    request.response
      ..headers.contentType = ContentType.json
      ..write(
        jsonEncode({
          'message': {'content': jsonEncode(_extraction)},
        }),
      );
    await request.response.close();
  });
  return server;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('registers confirmed drafts in the calendar', (t) async {
    await RustLib.init();
    final server = await _serveOllama();
    addTearDown(server.close);
    SharedPreferences.setMockInitialValues({
      'llm.baseUrl': 'http://127.0.0.1:${server.port}',
      'llm.model': 'mock',
    });
    final preferences = await SharedPreferences.getInstance();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(preferences),
          clockProvider.overrideWithValue(() => DateTime(2026, 10, 19, 9)),
        ],
        child: const C2cApp(),
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byType(EditableText).first, '담주 목욜 저녁 7시 강남역');
    await t.pump();
    await t.tap(find.text('분석'));
    await _pumpUntil(t, find.text('캘린더에 등록'));

    await t.enterText(find.widgetWithText(TextField, '제목').first, _dinner);
    await t.pump();
    for (var registered = 1; registered <= 3; registered++) {
      final button = find.text('캘린더에 등록').first;
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      await t.tap(button);
      await _pumpUntil(t, find.text('기본 캘린더에 등록했습니다'), count: registered);
    }

    await _editCalendarDirectly();

    // 같은 문구를 다시 분석하면 방금 등록한 일정이 충돌과 중복으로 나온다
    await t.ensureVisible(find.text('분석'));
    await t.pumpAndSettle();
    await t.tap(find.text('분석'));
    await _pumpUntil(t, find.text('이미 있는 일정입니다'), count: 2);
    expect(find.text('겹치는 일정이 있습니다'), findsWidgets);
    expect(find.textContaining('$_trip ·'), findsOneWidget);
    expect(find.textContaining('$_dinner ·'), findsOneWidget);

    await t.enterText(find.widgetWithText(TextField, '제목').first, _dinner);
    await _pumpUntil(t, find.text('이미 있는 일정입니다'), count: 3);
    expect(find.textContaining('오후 7:00 ~ 오후 11:00'), findsWidgets);
    // 카드의 기본 종료(8시) 뒤지만 유지한 길이와 겹친다
    expect(find.textContaining('$_late ·'), findsOneWidget);
    // 키보드가 올라오는 중이면 버튼이 가려져 탭이 빗나간다
    FocusManager.instance.primaryFocus?.unfocus();
    await _waitForKeyboardToClose(t);
    for (var updated = 1; updated <= 3; updated++) {
      final button = find.text('업데이트').first;
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      await t.tap(button);
      await _pumpUntil(t, find.text('기존 일정을 업데이트했습니다'), count: updated);
    }

    // 문구에 종료가 없으므로 저녁 약속은 늘려 둔 4시간을 유지한다.
    // 업데이트는 일정을 늘리지 않는다. 반복 일정은 다음 회차도 하나씩만 있어야 한다
    const slots = [
      ('2026-10-29T19:00', '2026-10-29T23:00', false),
      ('2026-10-26T09:00', '2026-10-26T10:00', false),
      ('2026-11-16T09:00', '2026-11-16T10:00', false), // 마지막(4회차)
      ('2026-10-24', '2026-10-25', true),
    ];
    for (final (start, end, isAllDay) in slots) {
      final nearby = await const AppleCalendar().findEvents(
        CalendarEvent(
          title: '',
          start: start,
          end: end,
          isAllDay: isAllDay,
          timeZone: localTimeZone(),
        ),
        requestAccess: false,
      );
      final ours = nearby?.where(
        (event) =>
            event.title.endsWith('$_run') &&
            event.title != _trip &&
            event.title != _late,
      );
      expect(ours, hasLength(1), reason: start);
      expect((ours?.single.start, ours?.single.end), (start, end));
    }
  });
}

/// 사용자가 캘린더 앱에서 저녁 약속을 4시간으로 늘리고, 같은 날 종일 일정과 밤 회의를 넣은 상황.
Future<void> _editCalendarDirectly() async {
  const calendar = AppleCalendar();
  CalendarEvent event(String title, String start, String end) => CalendarEvent(
    title: title,
    start: start,
    end: end,
    isAllDay: !start.contains('T'),
    timeZone: localTimeZone(),
  );
  final dinner = event(_dinner, '2026-10-29T19:00', '2026-10-29T23:00');
  final nearby = await calendar.findEvents(dinner, requestAccess: false);
  final stored = nearby!.singleWhere((event) => event.title == _dinner);
  await calendar.updateEvent(stored, dinner);
  await calendar.createEvent(event(_trip, '2026-10-29', '2026-10-29'));
  await calendar.createEvent(
    event(_late, '2026-10-29T22:00', '2026-10-29T22:30'),
  );
}

Future<void> _waitForKeyboardToClose(WidgetTester t) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  // 닫기 요청이 플랫폼에 닿기 전에 0으로 읽히지 않게 먼저 잠시 기다린다
  await t.pump(const Duration(seconds: 1));
  while (t.view.viewInsets.bottom > 0) {
    if (DateTime.now().isAfter(deadline)) fail('키보드가 닫히지 않음');
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// 네이티브 응답을 기다린다. 권한 창이 뜨면 사람이 누를 시간을 준다.
Future<void> _pumpUntil(WidgetTester t, Finder finder, {int count = 1}) async {
  final deadline = DateTime.now().add(const Duration(seconds: 40));
  while (finder.evaluate().length < count) {
    if (DateTime.now().isAfter(deadline)) {
      final texts = find.byType(Text).evaluate();
      fail('시간 초과: ${texts.map((e) => (e.widget as Text).data).toList()}');
    }
    await t.pump(const Duration(milliseconds: 100));
  }
}
