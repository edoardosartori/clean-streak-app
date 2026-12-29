import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../../core/feedback/fusion_dialog.dart';
import '../../../core/theme/fusion_motion.dart';
import '../../../core/theme/fusion_theme_extension.dart';
import '../../../core/theme/fusion_tokens_scope.dart';
import '../../domain/history_stats.dart';
import '../../models/streak_run.dart';
import '../../models/tracker.dart';

/// Fusion-styled list of every saved step of a timer (history
/// manage step): one row per closed run with its dates, its
/// length and a delete action. The CURRENT streak never appears
/// here: it is not a run (it is the live startAt).
///
/// Same visual recipe as FusionDialog (blurred scrim + surface
/// card, border in dark, soft shadow in light). Deletion only:
/// no editing (the relapse field in the tracker editor covers
/// the start of the current streak).
class HistoryListDialog {
  HistoryListDialog._();

  static Future<void> show(
    BuildContext context, {
    required Tracker tracker,
    required void Function(StreakRun run) onDeleteRun,
  }) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss history',
      barrierColor: Colors.transparent,
      transitionDuration: FusionMotion.normal,
      pageBuilder: (dialogContext, _, __) => _HistoryListView(
        tracker: tracker,
        onDeleteRun: onDeleteRun,
      ),
      transitionBuilder: _buildTransition,
    );
  }

  static Widget _buildTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> _,
    Widget child,
  ) {
    return FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween(begin: 0.96, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: FusionMotion.curve),
        ),
        child: child,
      ),
    );
  }
}

const List<String> _months = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Oct 5, 2026" — the range format of the saved-steps rows.
String _shortDate(DateTime at) =>
    '${_months[at.month - 1]} ${at.day}, ${at.year}';

class _HistoryListView extends StatefulWidget {
  const _HistoryListView({
    required this.tracker,
    required this.onDeleteRun,
  });

  final Tracker tracker;

  /// Deletes one closed run. The dialog asks for confirmation
  /// first (FusionDialog, destructive); the caller routes the
  /// run to the controller.
  final void Function(StreakRun run) onDeleteRun;

  @override
  State<_HistoryListView> createState() => _HistoryListViewState();
}

class _HistoryListViewState extends State<_HistoryListView> {
  /// The saved steps, newest first: the most recent one (the
  /// most likely to be a mistake) is right under the title.
  /// Local copy: the tracker passed at open time is a snapshot,
  /// so a deleted run is removed HERE immediately (the deletion
  /// itself travels to the controller through onDeleteRun).
  late final List<StreakRun> _runs;

  @override
  void initState() {
    super.initState();
    _runs = validRunsSorted(widget.tracker.history).reversed.toList();
  }

  Future<void> _confirmDelete(StreakRun run) async {
    final int days = run.wholeDays;
    final bool confirmed = await FusionDialog.confirm(
      context,
      title: 'Delete this step?',
      message: '${_shortDate(run.startedAt)} - '
          '${_shortDate(run.endedAt)} · '
          '$days ${days == 1 ? 'day' : 'days'} of clean history.\n'
          'This cannot be undone.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (confirmed && mounted) {
      setState(() {
        _runs.remove(run);
      });
      widget.onDeleteRun(run);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<FusionThemeExtension>()!;
    final tokens = FusionTokensScope.of(context);
    final bool isDark = theme.brightness == Brightness.dark;

    final Color secondary = tokens.color(
      isDark ? 'semantic.dark.textSecondary' : 'semantic.light.textSecondary',
    );

    final bool isCompact = MediaQuery.sizeOf(context).shortestSide <= 600;
    final double maxWidth = tokens.dimension(
      isCompact
          ? 'component.dialog.maxWidthCompact'
          : 'component.dialog.maxWidthRegular',
    );

    // The saved steps, newest first (the local copy keeps the
    // list in sync after a deletion).
    final List<StreakRun> runs = _runs;

    return BackdropFilter(
      filter: ImageFilter.blur(
        sigmaX: tokens.dimension('component.dialog.scrimBlur'),
        sigmaY: tokens.dimension('component.dialog.scrimBlur'),
      ),
      child: Container(
        // effect.scrim, same as FusionDialog.
        color: ext.scrim,
        alignment: Alignment.center,
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: maxWidth,
            maxHeight: MediaQuery.sizeOf(context).height * 0.72,
          ),
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: EdgeInsets.all(
                tokens.dimension('component.dialog.padding'),
              ),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(
                  tokens.dimension('component.dialog.radius'),
                ),
                border: isDark ? Border.all(color: ext.border) : null,
                boxShadow: isDark
                    ? null
                    : [
                        // effect.elevation.light
                        BoxShadow(
                          color:
                              const Color(0xFF12161B).withValues(alpha: 0.08),
                          blurRadius: 12,
                          offset: const Offset(0, 2),
                        ),
                      ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Streak history',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: tokens.dimension('component.dialog.titleSize'),
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.onSurface,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    runs.isEmpty
                        ? 'Every saved step of this tracker.'
                        : '${runs.length} saved '
                            '${runs.length == 1 ? 'step' : 'steps'}. '
                            'Tap the bin to delete one.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: secondary,
                      height: 1.4,
                    ),
                  ),
                  Flexible(
                    child: runs.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.only(top: 24, bottom: 8),
                            child: Text(
                              'No saved steps yet.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: secondary,
                              ),
                            ),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.only(top: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (int i = 0; i < runs.length; i++) ...[
                                  if (i > 0) const SizedBox(height: 4),
                                  _RunRow(
                                    run: runs[i],
                                    secondary: secondary,
                                    onDelete: () => _confirmDelete(runs[i]),
                                  ),
                                ],
                              ],
                            ),
                          ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    // component.button.height
                    height: 52,
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: FilledButton.styleFrom(
                        backgroundColor: ext.surfaceVariant,
                        foregroundColor: theme.colorScheme.onSurface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: ext.border),
                        ),
                      ),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One saved step: the date range in JetBrains Mono, the length
/// in days and the 44x44 delete button (suite touch target).
class _RunRow extends StatelessWidget {
  const _RunRow({
    required this.run,
    required this.secondary,
    required this.onDelete,
  });

  final StreakRun run;
  final Color secondary;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<FusionThemeExtension>()!;

    final int days = run.wholeDays;

    return Material(
      color: ext.surfaceVariant,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${_shortDate(run.startedAt)} - ${_shortDate(run.endedAt)}',
                style: TextStyle(
                  fontFamily: 'JetBrains Mono',
                  fontSize: 13,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '$days ${days == 1 ? 'day' : 'days'}',
              style: TextStyle(
                fontFamily: 'JetBrains Mono',
                fontSize: 12,
                color: secondary,
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              padding: EdgeInsets.zero,
              tooltip: 'Delete step',
              onPressed: onDelete,
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 20,
                color: ext.danger,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
