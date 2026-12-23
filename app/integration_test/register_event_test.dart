// 문구 → Rust 코어(HTTP 어댑터) → 카드 → EventKit 저장을 실제 앱에서 확인한다.
// LLM만 앱 안의 목 Ollama 서버로 대신한다. 실행 방법은 docs/ios-build.md 11절.
import 'dart:convert';
import 'dart:io';

import 'package:c2c_app/extraction.dart';
import 'package:c2c_app/settings.dart';
import 'package:c2c_app/src/rust/frb_generated.dart';
import 'package:c2c_app/ui/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _extraction = {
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
      'title': 'C2C 스탠드업',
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
      'title': 'C2C 워크숍',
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

    await t.enterText(find.widgetWithText(TextField, '제목').first, 'C2C 저녁 약속');
    await t.pump();
    for (var registered = 1; registered <= 3; registered++) {
      final button = find.text('캘린더에 등록').first;
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      await t.tap(button);
      await _pumpUntil(t, find.text('기본 캘린더에 등록했습니다'), count: registered);
    }
  });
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
