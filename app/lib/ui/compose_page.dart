import 'package:c2c_app/extraction.dart';
import 'package:c2c_app/l10n/app_localizations.dart';
import 'package:c2c_app/settings.dart';
import 'package:c2c_app/src/rust/api/extract.dart';
import 'package:c2c_app/ui/draft_card_view.dart';
import 'package:c2c_app/ui/settings_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// 문구를 붙여 넣고 분석 결과를 카드로 확인하는 화면 (PRD 4.1·4.3).
class ComposePage extends ConsumerStatefulWidget {
  const ComposePage({super.key});

  @override
  ConsumerState<ComposePage> createState() => _ComposePageState();
}

class _ComposePageState extends ConsumerState<ComposePage> {
  final _message = TextEditingController();

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  void _openSettings() {
    showDialog<void>(context: context, builder: (_) => const SettingsDialog());
  }

  void _analyze() {
    FocusScope.of(context).unfocus();
    ref.read(extractionProvider.notifier).analyze(_message.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(llmConfigProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          IconButton(
            onPressed: _openSettings,
            tooltip: l10n.settings,
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: SafeArea(
        // 화면 밖 카드의 등록 상태가 사라지지 않도록 ListView를 쓰지 않는다
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              TextField(
                controller: _message,
                minLines: 3,
                maxLines: 8,
                decoration: InputDecoration(
                  labelText: l10n.messageLabel,
                  hintText: l10n.messageHint,
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (config.baseUrl.isNotEmpty)
                Text(
                  l10n.sendsTo(config.baseUrl),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ValueListenableBuilder(
                valueListenable: _message,
                builder: (context, message, _) {
                  final isLoading = ref.watch(extractionProvider).isLoading;
                  final canAnalyze =
                      !isLoading && message.text.trim().isNotEmpty;
                  return FilledButton(
                    onPressed: canAnalyze ? _analyze : null,
                    child: Text(isLoading ? l10n.analyzing : l10n.analyze),
                  );
                },
              ),
              const _ExtractionView(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExtractionView extends ConsumerWidget {
  const _ExtractionView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return switch (ref.watch(extractionProvider)) {
      AsyncLoading() => const Center(child: CircularProgressIndicator()),
      AsyncError(:final error) => _FailureText(error: error),
      AsyncData(value: null) => const SizedBox.shrink(),
      AsyncData(value: final Extraction extraction) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(
            l10n.referenceDate(
              DateFormat.yMMMEd(l10n.localeName).format(extraction.reference),
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (extraction.build.cards.isEmpty && extraction.build.errors.isEmpty)
            Text(l10n.noEvents),
          for (final error in extraction.build.errors)
            Text(l10n.buildError(error)),
          for (final card in extraction.build.cards)
            DraftCardView(key: ObjectKey(card), card: card),
        ],
      ),
    };
  }
}

class _FailureText extends StatelessWidget {
  const _FailureText({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (message, detail) = switch (error) {
      ExtractFailure(:final kind, :final detail) => (
        switch (kind) {
          ExtractFailureKind.invalidSettings => l10n.failureInvalidSettings,
          ExtractFailureKind.invalidRequest => l10n.failureInvalidRequest,
          ExtractFailureKind.transport => l10n.failureTransport,
          ExtractFailureKind.timeout => l10n.failureTimeout,
          ExtractFailureKind.rateLimited => l10n.failureRateLimited,
          ExtractFailureKind.invalidOutput => l10n.failureInvalidOutput,
        },
        detail,
      ),
      _ => (l10n.failureUnknown, '$error'),
    };
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(message, style: TextStyle(color: theme.colorScheme.error)),
        Text(detail, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
