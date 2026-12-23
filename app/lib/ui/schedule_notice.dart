import 'package:c2c_app/l10n/app_localizations.dart';
import 'package:c2c_app/ui/draft_format.dart';
import 'package:c2c_calendar/c2c_calendar.dart';
import 'package:material_ui/material_ui.dart';

const _maxListedConflicts = 3;

/// 겹치는 기존 일정을 알린다. 등록을 막지는 않는다 (PRD 4.3).
class ConflictNotice extends StatelessWidget {
  const ConflictNotice({super.key, required this.conflicts});

  final List<StoredEvent> conflicts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hiddenCount = conflicts.length - _maxListedConflicts;
    return _Notice(
      icon: Icons.event_busy_outlined,
      title: l10n.conflictTitle,
      children: [
        for (final event in conflicts.take(_maxListedConflicts))
          Text(_describe(event, l10n)),
        if (hiddenCount > 0) Text(l10n.conflictMore(hiddenCount)),
      ],
    );
  }
}

/// 이미 있는 일정을 업데이트할지, 새로 등록할지, 그만둘지 고른다 (PRD 4.4).
class DuplicateNotice extends StatelessWidget {
  const DuplicateNotice({
    super.key,
    required this.existing,
    required this.keptRange,
    required this.isBusy,
    required this.onUpdate,
    required this.onCreate,
    required this.onCancel,
  });

  final StoredEvent existing;

  /// 문구에 종료가 없어 기존 길이를 유지하면, 업데이트한 뒤의 시간.
  final String? keptRange;

  /// 저장하는 동안에는 버튼을 모두 끈다.
  final bool isBusy;
  final VoidCallback onUpdate;
  final VoidCallback onCreate;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hint = switch (existing) {
      StoredEvent(isEditable: false) => l10n.duplicateReadOnly,
      StoredEvent(isRecurring: true) => l10n.duplicateUpdateOccurrenceHint,
      _ => l10n.duplicateUpdateHint,
    };
    final keptRange = this.keptRange;
    final hintStyle = Theme.of(context).textTheme.bodySmall;
    return _Notice(
      icon: Icons.event_available_outlined,
      title: l10n.duplicateTitle,
      children: [
        Text(_describe(existing, l10n)),
        Text(hint, style: hintStyle),
        if (existing.isEditable && keptRange != null)
          Text(l10n.duplicateKeepsLength(keptRange), style: hintStyle),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (existing.isEditable)
              FilledButton(
                onPressed: isBusy ? null : onUpdate,
                child: Text(l10n.duplicateUpdate),
              ),
            OutlinedButton(
              onPressed: isBusy ? null : onCreate,
              child: Text(l10n.duplicateCreate),
            ),
            TextButton(
              onPressed: isBusy ? null : onCancel,
              child: Text(l10n.cancel),
            ),
          ],
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Icon(icon, size: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  ...children,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _describe(StoredEvent event, AppLocalizations l10n) {
  final title = event.title.trim();
  final range = formatRange(
    start: event.start,
    end: event.end,
    isAllDay: event.isAllDay,
    l10n: l10n,
  );
  return '${title.isEmpty ? l10n.untitledEvent : title} · $range';
}
