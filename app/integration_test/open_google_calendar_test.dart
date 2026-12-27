// Windows에서 문구 → Rust 코어(HTTP 어댑터) → 카드 → Google Calendar 주소를 실제 앱으로 확인한다.
// LLM은 앱 안의 목 Ollama 서버로 대신하고, 브라우저는 열지 않고 주소만 받는다.
import 'dart:convert';
import 'dart:io';

import 'package:c2c_app/extraction.dart';
import 'package:c2c_app/settings.dart';
import 'package:c2c_app/src/rust/api/extract.dart';
import 'package:c2c_app/src/rust/frb_generated.dart';
import 'package:c2c_app/ui/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

const _extraction = {
  'events': [
    {
      'title': '저녁 약속',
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
  ],
};

class _RecordingLauncher extends UrlLauncherPlatform {
  final opened = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return true;
  }
}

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

  testWidgets('opens the confirmed draft in Google Calendar', (t) async {
    await RustLib.init();
    final server = await _serveOllama();
    addTearDown(server.close);
    final launcher = _RecordingLauncher();
    UrlLauncherPlatform.instance = launcher;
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

    final button = find.text('Google Calendar에서 열기');
    final deadline = DateTime.now().add(const Duration(seconds: 40));
    while (button.evaluate().isEmpty) {
      if (DateTime.now().isAfter(deadline)) {
        final texts = find.byType(Text).evaluate();
        fail('시간 초과: ${texts.map((e) => (e.widget as Text).data).toList()}');
      }
      await t.pump(const Duration(milliseconds: 100));
    }
    // 버튼을 누르기 전에는 아무것도 열지 않는다
    expect(launcher.opened, isEmpty);

    await t.ensureVisible(button);
    await t.pumpAndSettle();
    await t.tap(button);
    await t.pumpAndSettle();
    final query = Uri.parse(launcher.opened.single).queryParameters;
    expect(query['text'], '저녁 약속');
    expect(query['dates'], '20261029T190000/20261029T200000');
    expect(query['location'], '강남역 2번 출구');
    expect(query['ctz'], localTimeZone());
    expect(query['ctz'], contains('/'), reason: 'IANA 이름이어야 한다');
  });
}
