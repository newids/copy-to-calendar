import 'package:c2c_app/settings.dart';
import 'package:c2c_app/src/rust/api/drafts.dart';
import 'package:c2c_app/src/rust/api/extract.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef Extractor = Future<DraftBuild> Function(
  String text,
  DateTime reference,
  LlmConfig config,
);

final extractorProvider = Provider<Extractor>((ref) => _extractWithRust);
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final extractionProvider =
    AsyncNotifierProvider<ExtractionNotifier, Extraction?>(
      ExtractionNotifier.new,
    );

/// 분석 한 번의 결과. [reference]는 "오늘"로 쓴 시각이다.
class Extraction {
  const Extraction({required this.reference, required this.build});

  final DateTime reference;
  final DraftBuild build;
}

class ExtractionNotifier extends AsyncNotifier<Extraction?> {
  @override
  Future<Extraction?> build() async => null;

  Future<void> analyze(String text) async {
    if (state.isLoading) return;
    state = const AsyncLoading();
    final extract = ref.read(extractorProvider);
    final config = ref.read(llmConfigProvider);
    final reference = ref.read(clockProvider)();
    state = await AsyncValue.guard(
      () async => Extraction(
        reference: reference,
        build: await extract(text, reference, config),
      ),
    );
  }
}

Future<DraftBuild> _extractWithRust(
  String text,
  DateTime reference,
  LlmConfig config,
) => extractDrafts(
  text: text,
  reference: reference.toIso8601String().split('.').first,
  timeZone: localTimeZone(),
  config: config,
);
