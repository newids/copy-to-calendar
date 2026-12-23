import 'dart:async';

import 'package:c2c_app/src/rust/api/drafts.dart';
import 'package:c2c_app/src/rust/api/extract.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

const _empty = DraftBuild(cards: [], errors: []);

void main() {
  testWidgets('analyze is disabled until there is text', (t) async {
    var calls = 0;
    await pumpApp(
      t,
      extractor: (_, _, _) async {
        calls++;
        return _empty;
      },
    );
    await t.tap(find.text('분석'));
    await t.enterText(find.byType(EditableText).first, '  \n');
    await t.pump();
    await t.tap(find.text('분석'));
    await t.pump();
    expect(calls, 0);
  });

  testWidgets('sends the text, current time and saved settings', (t) async {
    late (String, DateTime, LlmConfig) sent;
    await pumpApp(
      t,
      extractor: (text, reference, config) async {
        sent = (text, reference, config);
        return _empty;
      },
    );
    expect(find.textContaining('http://localhost:11434'), findsOneWidget);
    await analyze(t);
    expect(sent.$1, '원문');
    expect(sent.$2, DateTime(2026, 10, 19, 9));
    expect(sent.$3.model, 'test-model');
    expect(find.text('기준일: 2026년 10월 19일 (월)'), findsOneWidget);
    expect(find.textContaining('일정을 찾지 못했어요'), findsOneWidget);
  });

  testWidgets('blocks a second request while analyzing', (t) async {
    final pending = Completer<DraftBuild>();
    var calls = 0;
    await pumpApp(
      t,
      extractor: (_, _, _) {
        calls++;
        return pending.future;
      },
    );
    await t.enterText(find.byType(EditableText).first, '원문');
    await t.pump();
    await t.tap(find.text('분석'));
    await t.pump();
    await t.tap(find.text('분석 중'));
    await t.pump();
    expect(calls, 1);
    pending.complete(_empty);
    await t.pumpAndSettle();
    expect(find.text('분석'), findsOneWidget);
  });

  testWidgets('explains each failure and allows a retry', (t) async {
    const messages = {
      ExtractFailureKind.invalidSettings: '분석 서버 설정을 확인해 주세요.',
      ExtractFailureKind.transport: '분석 서버에 연결하지 못했습니다. 주소와 서버 상태를 확인해 주세요.',
      ExtractFailureKind.timeout: '분석 서버가 제시간에 응답하지 않았습니다.',
      ExtractFailureKind.invalidOutput:
          '모델의 답을 일정으로 읽지 못했습니다. 다시 분석하거나 다른 모델을 써 보세요.',
    };
    var kind = ExtractFailureKind.transport;
    await pumpApp(
      t,
      extractor: (_, _, _) async =>
          throw ExtractFailure(kind: kind, detail: 'HTTP 500'),
    );
    for (final MapEntry(key: next, value: message) in messages.entries) {
      kind = next;
      await analyze(t);
      expect(find.text(message), findsOneWidget);
      expect(find.text('HTTP 500'), findsOneWidget);
    }
  });

  testWidgets('saved server settings are used for the next request', (t) async {
    late LlmConfig used;
    await pumpApp(
      t,
      extractor: (_, _, config) async {
        used = config;
        return _empty;
      },
    );
    await t.tap(find.byTooltip('분석 서버'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ollama'));
    await t.pumpAndSettle();
    await t.tap(find.text('LM Studio 등 OpenAI 호환 서버').last);
    await t.pumpAndSettle();
    expect(find.text('http://localhost:1234/v1'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, '모델 이름'), ' qwen ');
    await t.tap(find.text('저장'));
    await t.pumpAndSettle();
    await analyze(t);
    expect(used.kind, LlmKind.openAiCompat);
    expect(used.baseUrl, 'http://localhost:1234/v1');
    expect(used.model, 'qwen');
    expect(used.deviceId, hasLength(32));
  });
}
