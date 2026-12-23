import 'package:c2c_app/l10n/app_localizations.dart';
import 'package:c2c_app/registration.dart';
import 'package:c2c_app/src/rust/api/drafts.dart';
import 'package:c2c_app/ui/draft_format.dart';
import 'package:c2c_calendar/c2c_calendar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

enum _Status { editing, registering, registered }

/// 검토 카드. 등록 버튼을 눌러야만 캘린더에 쓴다 (PRD 4.3, CLAUDE.md 규칙 1).
class DraftCardView extends ConsumerStatefulWidget {
  const DraftCardView({super.key, required this.card});

  final DraftCard card;

  @override
  ConsumerState<DraftCardView> createState() => _DraftCardViewState();
}

class _DraftCardViewState extends ConsumerState<DraftCardView> {
  late final _title = TextEditingController(text: widget.card.title);
  _Status _status = _Status.editing;
  Object? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    setState(() {
      _status = _Status.registering;
      _error = null;
    });
    final registeredTimes = ref.read(registeredTimesProvider.notifier);
    Object? error;
    try {
      await ref
          .read(calendarProvider)
          .createEvent(toCalendarEvent(widget.card, title: _title.text.trim()));
      registeredTimes.add(widget.card);
    } on Exception catch (e) {
      error = e;
    }
    if (!mounted) return;
    setState(() {
      _status = error == null ? _Status.registered : _Status.editing;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final card = widget.card;
    final location = card.location;
    final recurrence = card.recurrence;
    final error = _error;
    final hasRegisteredTime = ref.watch(registeredTimesProvider).contains((
      card.start,
      card.end,
    ));
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            TextField(
              controller: _title,
              enabled: _status == _Status.editing,
              decoration: InputDecoration(labelText: l10n.titleLabel),
            ),
            _InfoRow(icon: Icons.schedule, text: formatRange(card, l10n)),
            if (recurrence != null)
              _InfoRow(
                icon: Icons.repeat,
                text: formatRecurrence(recurrence, l10n),
              ),
            if (location != null)
              _InfoRow(icon: Icons.place_outlined, text: location),
            if (card.ambiguousFields.isNotEmpty)
              _InfoRow(icon: Icons.help_outline, text: l10n.needsCheck),
            if (card.isRecurrenceUnsupported)
              _InfoRow(
                icon: Icons.info_outline,
                text: l10n.recurrenceUnsupported,
              ),
            if (hasRegisteredTime && _status != _Status.registered)
              _InfoRow(icon: Icons.info_outline, text: l10n.alreadyRegistered),
            if (error != null)
              Text(
                _errorMessage(error, l10n),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            if (_status == _Status.registered)
              _InfoRow(icon: Icons.check_circle_outline, text: l10n.registered)
            else
              _RegisterButton(
                title: _title,
                isRegistering: _status == _Status.registering,
                onPressed: _register,
              ),
          ],
        ),
      ),
    );
  }
}

class _RegisterButton extends StatelessWidget {
  const _RegisterButton({
    required this.title,
    required this.isRegistering,
    required this.onPressed,
  });

  final TextEditingController title;
  final bool isRegistering;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder(
      valueListenable: title,
      builder: (context, value, _) {
        final hasTitle = value.text.trim().isNotEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            if (!hasTitle) Text(l10n.titleRequired),
            FilledButton.tonal(
              onPressed: hasTitle && !isRegistering ? onPressed : null,
              child: Text(isRegistering ? l10n.registering : l10n.register),
            ),
          ],
        );
      },
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Icon(icon, size: 20),
        Expanded(child: Text(text)),
      ],
    );
  }
}

String _errorMessage(Object error, AppLocalizations l10n) {
  if (error is! CalendarException) return l10n.calendarSaveFailed;
  final message = switch (error.kind) {
    CalendarFailureKind.accessDenied => l10n.calendarAccessDenied,
    CalendarFailureKind.noCalendar => l10n.calendarNotFound,
    CalendarFailureKind.invalidEvent => l10n.calendarInvalidEvent,
    CalendarFailureKind.saveFailed => l10n.calendarSaveFailed,
  };
  final detail = error.detail;
  return detail == null ? message : '$message ($detail)';
}
