import 'dart:async' show unawaited;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/fusion_theme_extension.dart';
import '../../../core/theme/fusion_tokens_scope.dart';
import '../../data/notifications/milestone_scheduler.dart';
import '../state/notification_settings.dart';
import 'fusion_switch.dart';

/// Notifications sheet (December 2026): the generic daily
/// reminder, the master switch for the milestone notifications
/// of every timer, and the live permission check (the quiet-day
/// diagnostics recipe). Opened from the bell chip in the top bar,
/// on the Fusion sheet recipe of the backup sheet (backdrop blur
/// + scrim + surface card + Material, so no debug text
/// underline).
///
/// DRAFT, not live (user request): the switches and the time row
/// edit LOCAL dialog state; the shared [NotificationSettings] is
/// touched only by the Save button ([NotificationSettings.apply],
/// one single notification for the portrait listener). Cancel and
/// a tap on the scrim pop without committing anything.
Future<void> showNotificationsSheet(
  BuildContext context, {
  required NotificationSettings settings,
  required MilestoneScheduler scheduler,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.transparent,
    builder: (context) => _NotificationsSheetDialog(
      settings: settings,
      scheduler: scheduler,
    ),
  );
}

/// Full-screen scrim with the centered sheet on top. A tap on the
/// scrim closes (= discard), a tap on the sheet does not.
class _NotificationsSheetDialog extends StatefulWidget {
  const _NotificationsSheetDialog({
    required this.settings,
    required this.scheduler,
  });

  final NotificationSettings settings;
  final MilestoneScheduler scheduler;

  @override
  State<_NotificationsSheetDialog> createState() =>
      _NotificationsSheetDialogState();
}

/// Draft owner: every control writes here, nothing reaches the
/// scheduler or the SharedPreferences until _save.
class _NotificationsSheetDialogState
    extends State<_NotificationsSheetDialog> {
  late bool _timerEnabled;
  late bool _dailyEnabled;
  late int _dailyHour;
  late int _dailyMinute;

  @override
  void initState() {
    super.initState();
    _timerEnabled = widget.settings.timerEnabled;
    _dailyEnabled = widget.settings.dailyEnabled;
    _dailyHour = widget.settings.dailyHour;
    _dailyMinute = widget.settings.dailyMinute;
  }

  Future<void> _save() async {
    await widget.settings.apply(
      timerEnabled: _timerEnabled,
      dailyEnabled: _dailyEnabled,
      dailyHour: _dailyHour,
      dailyMinute: _dailyMinute,
    );
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final FusionThemeExtension ext = theme.extension<FusionThemeExtension>()!;
    final tokens = FusionTokensScope.of(context);

    final double blur =
        tokens.dimension('component.dialog.scrimBlur').toDouble();

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).pop(),
        child: SizedBox.expand(
          child: Container(
            color: ext.scrim,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 36),
            child: GestureDetector(
              // Claims the taps on the sheet so the scrim pop
              // above never fires from inside it.
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: _NotificationsSheet(
                scheduler: widget.scheduler,
                timerEnabled: _timerEnabled,
                dailyEnabled: _dailyEnabled,
                dailyHour: _dailyHour,
                dailyMinute: _dailyMinute,
                onTimerEnabled: (value) =>
                    setState(() => _timerEnabled = value),
                onDailyEnabled: (value) =>
                    setState(() => _dailyEnabled = value),
                onDailyTime: (hour, minute) => setState(() {
                  _dailyHour = hour;
                  _dailyMinute = minute;
                }),
                onCancel: () => Navigator.of(context).pop(),
                onSave: _save,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationsSheet extends StatelessWidget {
  const _NotificationsSheet({
    required this.scheduler,
    required this.timerEnabled,
    required this.dailyEnabled,
    required this.dailyHour,
    required this.dailyMinute,
    required this.onTimerEnabled,
    required this.onDailyEnabled,
    required this.onDailyTime,
    required this.onCancel,
    required this.onSave,
  });

  final MilestoneScheduler scheduler;

  /// Draft values: local to the dialog until Save.
  final bool timerEnabled;
  final bool dailyEnabled;
  final int dailyHour;
  final int dailyMinute;

  final ValueChanged<bool> onTimerEnabled;
  final ValueChanged<bool> onDailyEnabled;
  final void Function(int hour, int minute) onDailyTime;
  final VoidCallback onCancel;
  final Future<void> Function() onSave;

  static String _twoDigits(int n) => n < 10 ? '0$n' : '$n';

  /// 24 h format, the suite's data convention.
  String get _dailyTimeLabel =>
      '${_twoDigits(dailyHour)}:${_twoDigits(dailyMinute)}';

  Future<void> _pickTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: dailyHour, minute: dailyMinute),
    );
    if (picked != null) {
      onDailyTime(picked.hour, picked.minute);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final FusionThemeExtension ext = theme.extension<FusionThemeExtension>()!;
    final tokens = FusionTokensScope.of(context);
    final bool isDark = theme.brightness == Brightness.dark;

    final Color secondary = tokens.color(
      isDark
          ? 'semantic.dark.textSecondary'
          : 'semantic.light.textSecondary',
    );

    // Material so the texts inherit the theme's DefaultTextStyle:
    // a custom dialog without it gets the debug yellow underline.
    return Material(
      color: Colors.transparent,
      child: Container(
        width: 340,
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: isDark ? Border.all(color: ext.border) : null,
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: const Color(0xFF12161B).withValues(alpha: 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Notifications',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 14),
            _SettingRow(
              title: 'Notifications',
              subtitle: 'Milestone alerts for all your timers',
              secondary: secondary,
              child: FusionSwitch(
                value: timerEnabled,
                onChanged: onTimerEnabled,
              ),
            ),
            const SizedBox(height: 12),
            _SettingRow(
              title: 'Daily reminder',
              subtitle: 'One reminder a day at your set time',
              secondary: secondary,
              child: FusionSwitch(
                value: dailyEnabled,
                onChanged: onDailyEnabled,
              ),
            ),
            if (dailyEnabled) ...<Widget>[
              const SizedBox(height: 12),
              _TimeRow(
                label: 'Reminder time',
                value: _dailyTimeLabel,
                secondary: secondary,
                onTap: () => _pickTime(context),
              ),
            ],
            const SizedBox(height: 14),
            _PermissionSection(scheduler: scheduler),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: _DialogButton(
                    label: 'Cancel',
                    onTap: onCancel,
                  ),
                ),
                SizedBox(
                  width: tokens.dimension('component.dialog.actionGap'),
                ),
                Expanded(
                  child: _DialogButton(
                    label: 'Save',
                    primary: true,
                    onTap: onSave,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The permission check (quiet-day diagnostics recipe): one row
/// with the LIVE OS notification permission. Refreshed when the
/// section appears, when the app comes back to the foreground
/// (the user may have flipped the toggle in the system settings,
/// e.g. after a MIUI auto-revoke) and after the grant request
/// from here. "On" needs nothing; "Off" offers the in-app request
/// — and when the OS refuses to show its dialog anymore, the
/// hint points to the phone settings.
///
/// Independent of the draft: it reads the OS state, it is not an
/// app setting, so Cancel does not discard it.
class _PermissionSection extends StatefulWidget {
  const _PermissionSection({required this.scheduler});

  final MilestoneScheduler scheduler;

  @override
  State<_PermissionSection> createState() => _PermissionSectionState();
}

class _PermissionSectionState extends State<_PermissionSection>
    with WidgetsBindingObserver {
  /// Null while the first read is in flight: nothing is shown
  /// instead of a status that flashes.
  bool? _granted;
  bool _requesting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the system settings (or from the permission
    // dialog): the state may have changed.
    if (state == AppLifecycleState.resumed) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final bool granted = await widget.scheduler.areNotificationsEnabled();
    if (mounted) {
      setState(() => _granted = granted);
    }
  }

  Future<void> _request() async {
    if (_requesting) {
      return;
    }
    setState(() => _requesting = true);
    try {
      // The scheduler asks only when the permission is actually
      // missing, so this is the same call the toggles make.
      await widget.scheduler.requestPermissionIfNeeded();
    } finally {
      if (mounted) {
        setState(() => _requesting = false);
        unawaited(_refresh());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final FusionThemeExtension ext = theme.extension<FusionThemeExtension>()!;
    final tokens = FusionTokensScope.of(context);
    final bool isDark = theme.brightness == Brightness.dark;

    final bool? granted = _granted;
    if (granted == null) {
      return const SizedBox.shrink();
    }
    // A plain bool so the closures below capture a non-nullable
    // value (the promotion of a nullable local does not cross a
    // closure boundary).
    final bool isOn = granted;

    final Color secondary = tokens.color(
      isDark
          ? 'semantic.dark.textSecondary'
          : 'semantic.light.textSecondary',
    );
    final Color statusColor = isOn ? ext.success : ext.danger;

    return Container(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
      decoration: BoxDecoration(
        // Same separator as the quiet-day diagnostics rows.
        border: Border(
          top: BorderSide(
            color: ext.border.withValues(alpha: isDark ? 0.9 : 0.5),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Notification access',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isOn
                          ? 'The app can show notifications'
                          : 'Reminders and milestones will not show up',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: secondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                isOn ? 'On' : 'Off',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: statusColor,
                ),
              ),
            ],
          ),
          if (!isOn) ...<Widget>[
            const SizedBox(height: 8),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _requesting ? null : _request,
              child: Text(
                'Grant access',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'If no dialog shows up, enable notifications for '
              'Clean Streak in the phone settings.',
              style: TextStyle(
                fontSize: 11,
                height: 1.4,
                color: secondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The dialog action button (editor recipe): 52 px, primary =
/// colorScheme.primary, secondary = surfaceVariant with border.
class _DialogButton extends StatelessWidget {
  const _DialogButton({
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final FusionThemeExtension ext = theme.extension<FusionThemeExtension>()!;

    return SizedBox(
      // component.button.height
      height: 52,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor:
              primary ? theme.colorScheme.primary : ext.surfaceVariant,
          foregroundColor: primary
              ? theme.colorScheme.onPrimary
              : theme.colorScheme.onSurface,
          shape: RoundedRectangleBorder(
            // component.button.radius
            borderRadius: BorderRadius.circular(16),
            side: primary ? BorderSide.none : BorderSide(color: ext.border),
          ),
        ),
        child: Text(label),
      ),
    );
  }
}

/// One switch row: title + secondary subtitle on the left, the
/// switch on the right.
class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.title,
    required this.subtitle,
    required this.secondary,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Color secondary;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: secondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        child,
      ],
    );
  }
}

/// "Reminder time" row: the value is data, so JetBrains Mono,
/// suite rule.
class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.label,
    required this.value,
    required this.secondary,
    required this.onTap,
  });

  final String label;
  final String value;
  final Color secondary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              label,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                fontFamily: 'JetBrains Mono',
                color: secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
