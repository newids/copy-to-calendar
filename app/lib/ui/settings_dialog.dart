import 'package:c2c_app/l10n/app_localizations.dart';
import 'package:c2c_app/settings.dart';
import 'package:c2c_app/src/rust/api/extract.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 분석 서버 설정 (PRD 5.6).
class SettingsDialog extends ConsumerStatefulWidget {
  const SettingsDialog({super.key});

  @override
  ConsumerState<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends ConsumerState<SettingsDialog> {
  late LlmKind _kind;
  late final TextEditingController _baseUrl;
  late final TextEditingController _model;

  @override
  void initState() {
    super.initState();
    final config = ref.read(llmConfigProvider);
    _kind = config.kind;
    _baseUrl = TextEditingController(text: config.baseUrl);
    _model = TextEditingController(text: config.model);
  }

  @override
  void dispose() {
    _baseUrl.dispose();
    _model.dispose();
    super.dispose();
  }

  void _selectKind(LlmKind? kind) {
    if (kind == null || kind == _kind) return;
    setState(() => _kind = kind);
    _baseUrl.text = defaultBaseUrl(kind);
  }

  Future<void> _save() async {
    await ref
        .read(llmConfigProvider.notifier)
        .save(kind: _kind, baseUrl: _baseUrl.text, model: _model.text);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.settings),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          DropdownButtonFormField<LlmKind>(
            initialValue: _kind,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.serverKind),
            items: [
              for (final kind in LlmKind.values)
                DropdownMenuItem(
                  value: kind,
                  child: Text(switch (kind) {
                    LlmKind.ollama => l10n.serverOllama,
                    LlmKind.openAiCompat => l10n.serverOpenAiCompat,
                    LlmKind.cloud => l10n.serverCloud,
                  }),
                ),
            ],
            onChanged: _selectKind,
          ),
          TextField(
            controller: _baseUrl,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(labelText: l10n.serverUrl),
          ),
          if (_kind != LlmKind.cloud)
            TextField(
              controller: _model,
              autocorrect: false,
              decoration: InputDecoration(labelText: l10n.serverModel),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(l10n.save)),
      ],
    );
  }
}
