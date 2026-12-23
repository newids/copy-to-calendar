import 'dart:math';

import 'package:c2c_app/src/rust/api/extract.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `main`에서 읽은 값으로 덮어쓴다.
final preferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('preferencesProvider를 덮어써야 한다'),
);

final llmConfigProvider = NotifierProvider<LlmConfigNotifier, LlmConfig>(
  LlmConfigNotifier.new,
);

/// 종류별 기본 주소 (PRD 5.6). 프록시는 아직 배포하지 않아 비워 둔다.
String defaultBaseUrl(LlmKind kind) => switch (kind) {
  LlmKind.ollama => 'http://localhost:11434',
  LlmKind.openAiCompat => 'http://localhost:1234/v1',
  LlmKind.cloud => '',
};

/// 분석 서버 설정. 비밀값은 다루지 않는다.
class LlmConfigNotifier extends Notifier<LlmConfig> {
  static const _kindKey = 'llm.kind';
  static const _baseUrlKey = 'llm.baseUrl';
  static const _modelKey = 'llm.model';
  static const _deviceIdKey = 'llm.deviceId';

  @override
  LlmConfig build() {
    final preferences = ref.watch(preferencesProvider);
    final kind =
        LlmKind.values.asNameMap()[preferences.getString(_kindKey)] ??
        LlmKind.ollama;
    return LlmConfig(
      kind: kind,
      baseUrl: preferences.getString(_baseUrlKey) ?? defaultBaseUrl(kind),
      model: preferences.getString(_modelKey) ?? '',
      deviceId: preferences.getString(_deviceIdKey) ?? '',
    );
  }

  Future<void> save({
    required LlmKind kind,
    required String baseUrl,
    required String model,
  }) async {
    final preferences = ref.read(preferencesProvider);
    final next = LlmConfig(
      kind: kind,
      baseUrl: baseUrl.trim(),
      model: model.trim(),
      deviceId: state.deviceId.isEmpty ? _randomId() : state.deviceId,
    );
    await preferences.setString(_kindKey, next.kind.name);
    await preferences.setString(_baseUrlKey, next.baseUrl);
    await preferences.setString(_modelKey, next.model);
    await preferences.setString(_deviceIdKey, next.deviceId);
    state = next;
  }
}

/// 프록시 레이트 리밋용 익명 ID. 기기 정보에서 만들지 않는다 (PRD 9절).
String _randomId() {
  final random = Random.secure();
  return [
    for (var i = 0; i < 16; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}
