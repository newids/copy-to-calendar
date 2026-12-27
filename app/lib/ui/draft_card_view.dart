import 'dart:async';

import 'package:c2c_app/l10n/app_localizations.dart';
import 'package:c2c_app/registration.dart';
import 'package:c2c_app/schedule_check.dart';
import 'package:c2c_app/src/rust/api/drafts.dart';
import 'package:c2c_app/ui/draft_format.dart';
import 'package:c2c_app/ui/schedule_notice.dart';
import 'package:c2c_calendar/c2c_calendar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

enum _Status { editing, saving, registered, opened, updated, dismissed }

/// 검토 카드. 등록·업데이트 버튼을 눌러야만 캘린더에 쓴다 (PRD 4.3·4.4, CLAUDE.md 규칙 1).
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

  /// 이 시간 근처의 기존 일정. 읽을 권한이 없거나 아직 읽지 않았으면 `null`.
  List<StoredEvent>? _nearby;
  ScheduleCheck _check = const ScheduleCheck();

  /// 기존 길이를 유지해 업데이트했으면 실제로 저장한 종료.
  String? _savedEnd;

  CalendarEvent get _event =>
      toCalendarEvent(widget.card, title: _title.text.trim());

  @override
  void initState() {
    super.initState();
    _title.addListener(_recheck);
    unawaited(_loadNearby());
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  /// 권한 창을 띄우지 않고 미리 확인한다.
  Future<void> _loadNearby() async {
    try {
      final nearby = await ref
          .read(calendarProvider)
          .findEvents(_event, requestAccess: false);
      if (!mounted || _status != _Status.editing) return;
      _applyNearby(nearby);
    } on Exception {
      // 등록을 누르면 다시 조회하고, 그때도 실패하면 오류를 보여 주고 저장하지 않는다
      return;
    }
  }

  void _applyNearby(List<StoredEvent>? nearby) {
    final check = _checkAgainst(nearby);
    setState(() {
      _nearby = nearby;
      _check = check;
    });
  }

  ScheduleCheck _checkAgainst(List<StoredEvent>? nearby) => nearby == null
      ? const ScheduleCheck()
      : ScheduleCheck.of(
          _event,
          nearby,
          ref.read(scheduleMatcherProvider),
          isEndDefault: widget.card.isEndDefault,
        );

  /// 제목이 바뀌면 중복 여부가 달라진다.
  void _recheck() {
    if (_nearby != null) _applyNearby(_nearby);
  }

  /// 기존 일정을 다시 확인하고 저장한다. 사용자가 아직 보지 못한 중복·충돌이 나오면 저장하지 않고
  /// 카드에 먼저 보여 준다. [replacing]이 있으면 새로 만들지 않고 그 일정을 바꾼다.
  Future<void> _save({StoredEvent? replacing}) async {
    setState(() {
      _status = _Status.saving;
      _error = null;
    });
    final calendar = ref.read(calendarProvider);
    final registeredTimes = ref.read(registeredTimesProvider.notifier);
    final event = _event;
    var status = _Status.editing;
    Object? error;
    try {
      final shown = _check;
      final nearby = await calendar.findEvents(event, requestAccess: true);
      if (!mounted) return;
      _applyNearby(nearby);
      if (replacing != null && _check.duplicate?.key != replacing.key) {
        throw const CalendarException(CalendarFailureKind.eventNotFound);
      }
      if (!_check.hasNewsSince(shown)) {
        if (replacing == null) {
          await calendar.createEvent(event);
          status = calendar.savesDirectly ? _Status.registered : _Status.opened;
        } else {
          final keptEnd = _check.keptEnd;
          await calendar.updateEvent(
            replacing,
            toCalendarEvent(widget.card, title: event.title, end: keptEnd),
          );
          _savedEnd = keptEnd;
          status = _Status.updated;
        }
        // 작성 화면만 열었으면 사용자가 저장했는지 알 수 없다
        if (calendar.savesDirectly) registeredTimes.add(widget.card);
      }
    } on Exception catch (e) {
      error = e;
    }
    if (!mounted) return;
    setState(() {
      _status = status;
      _error = error;
    });
  }

  void _setDismissed(bool isDismissed) => setState(() {
    _status = isDismissed ? _Status.dismissed : _Status.editing;
    _error = null;
  });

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
    // 다른 카드를 등록하면 이 카드와 겹칠 수 있다
    ref.listen(registeredTimesProvider, (_, _) => unawaited(_loadNearby()));
    final isOpen = _status == _Status.editing || _status == _Status.saving;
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
            _InfoRow(
              icon: Icons.schedule,
              text: formatRange(
                start: card.start,
                end: _savedEnd ?? card.end,
                isAllDay: card.allDay,
                l10n: l10n,
              ),
            ),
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
            if (hasRegisteredTime && _nearby == null && isOpen)
              _InfoRow(icon: Icons.info_outline, text: l10n.alreadyRegistered),
            if (isOpen && _nearby != null && recurrence != null)
              _InfoRow(icon: Icons.info_outline, text: l10n.conflictFirstOnly),
            if (isOpen && _check.conflicts.isNotEmpty)
              ConflictNotice(conflicts: _check.conflicts),
            if (error != null)
              Text(
                _errorMessage(error, l10n),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            _buildAction(l10n),
          ],
        ),
      ),
    );
  }

  Widget _buildAction(AppLocalizations l10n) {
    final duplicate = _check.duplicate;
    return switch (_status) {
      _Status.registered => _InfoRow(
        icon: Icons.check_circle_outline,
        text: l10n.registered,
      ),
      _Status.opened => Row(
        children: [
          Expanded(
            child: _InfoRow(
              icon: Icons.open_in_new,
              text: l10n.openedInGoogleCalendar,
            ),
          ),
          TextButton(
            onPressed: () => _setDismissed(false),
            child: Text(l10n.reopen),
          ),
        ],
      ),
      _Status.updated => _InfoRow(
        icon: Icons.check_circle_outline,
        text: l10n.updated,
      ),
      _Status.dismissed => Row(
        children: [
          Expanded(
            child: _InfoRow(icon: Icons.block, text: l10n.dismissed),
          ),
          TextButton(
            onPressed: () => _setDismissed(false),
            child: Text(l10n.reopen),
          ),
        ],
      ),
      _Status.editing ||
      _Status.saving when duplicate != null => DuplicateNotice(
        existing: duplicate,
        keptRange: switch (_check.keptEnd) {
          null => null,
          final end => formatRange(
            start: widget.card.start,
            end: end,
            isAllDay: widget.card.allDay,
            l10n: l10n,
          ),
        },
        isBusy: _status == _Status.saving,
        onUpdate: () => _save(replacing: duplicate),
        onCreate: _save,
        onCancel: () => _setDismissed(true),
      ),
      _Status.editing || _Status.saving => _RegisterButton(
        title: _title,
        label: ref.watch(calendarProvider).savesDirectly
            ? l10n.register
            : l10n.openInGoogleCalendar,
        isRegistering: _status == _Status.saving,
        onPressed: _save,
      ),
    };
  }
}

class _RegisterButton extends StatelessWidget {
  const _RegisterButton({
    required this.title,
    required this.label,
    required this.isRegistering,
    required this.onPressed,
  });

  final TextEditingController title;
  final String label;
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
              child: Text(isRegistering ? l10n.registering : label),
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
    CalendarFailureKind.eventNotFound => l10n.calendarEventNotFound,
    CalendarFailureKind.saveFailed => l10n.calendarSaveFailed,
  };
  final detail = error.detail;
  return detail == null ? message : '$message ($detail)';
}
