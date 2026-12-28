import '../../domain/milestone_notification_planner.dart';

/// System milestone notifications (Step 4d) and the generic daily
/// reminder (December 2026 notifications step).
///
/// The controller mirrors every data mutation to the scheduler
/// fire-and-forget, exactly like the repository. The plan is
/// always the full desired state, so re-applying it is idempotent:
/// stale pending notifications are cancelled and the rest are
/// overwritten thanks to the deterministic ids.
///
/// The daily reminder is a separate concern with its own fixed id
/// and its own channel: [applyDailyReminder] owns it completely,
/// and [apply] never touches it.
abstract class MilestoneScheduler {
  /// Applies [plan]: cancels everything that is no longer wanted
  /// (including the milestones that fired while the app was
  /// closed), then (re)schedules every upcoming milestone. An
  /// empty plan (timer notifications off) cancels every pending
  /// milestone notification.
  Future<void> apply(MilestoneNotificationPlan plan);

  /// Schedules (or cancels) the generic daily reminder: one
  /// notification for the whole app, every day at [hour]:[minute]
  /// local time. Disabled = the pending reminder is cancelled.
  Future<void> applyDailyReminder({
    required bool enabled,
    required int hour,
    required int minute,
  });

  /// Asks for POST_NOTIFICATIONS only when the OS reports it as
  /// actually missing (December 2026 lesson: MIUI revokes the
  /// notification permission of "unused" apps, and a stored
  /// one-shot flag can never see a revoke). Asking when already
  /// granted is a silent no-op, so this is safe at every boot and
  /// on every toggle.
  Future<void> requestPermissionIfNeeded();

  /// The live OS notification permission, for the check row in
  /// the notifications sheet (December 2026): true when the app
  /// is allowed to show notifications. Read fresh on every call,
  /// never a cached flag, so a revoke in the system settings is
  /// always visible.
  Future<bool> areNotificationsEnabled();

  /// The tracker id of the notification that cold-started the app
  /// (null on a normal launch), so the home opens on that card.
  Future<String?> launchTrackerId();

  /// Called when the user taps a milestone notification while the
  /// app is running (foreground or background). The portrait layout
  /// registers itself here to select the card.
  set onTrackerTapped(void Function(String trackerId)? handler);
}

/// Drops every plan and never prompts: used when the plugin cannot
/// be initialized. Everything else keeps working.
class NoopMilestoneScheduler implements MilestoneScheduler {
  @override
  Future<void> apply(MilestoneNotificationPlan plan) async {}

  @override
  Future<void> applyDailyReminder({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {}

  @override
  Future<void> requestPermissionIfNeeded() async {}

  /// The plugin is unavailable, so there is nothing that can be
  /// granted from here: the row must not nag.
  @override
  Future<bool> areNotificationsEnabled() async => true;

  @override
  Future<String?> launchTrackerId() async => null;

  @override
  set onTrackerTapped(void Function(String trackerId)? handler) {}
}
