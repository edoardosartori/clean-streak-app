import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/milestone_notification_planner.dart';
import 'milestone_scheduler.dart';

/// [MilestoneScheduler] on top of flutter_local_notifications.
///
/// Setup performed by [create]:
/// - timezone database + device location (zonedSchedule needs a
///   TZDateTime)
/// - plugin initialization, with the tap callback routed to
///   [onTrackerTapped] (the payload is the tracker id)
///
/// Foreground behaviour: nothing to configure on Android. When the
/// app is open the 1 s tick queues the in-app celebration and the
/// marking save re-applies the plan, which cancels the fired
/// notification within the same second.
///
/// The generic daily reminder (December 2026) lives on its own
/// fixed id and its own channel: [apply] skips that id in its
/// sweep, so the milestone plans never eat the reminder, and
/// [applyDailyReminder] never touches the milestone ids.
///
/// The icon drawable is kept in the release build by
/// android/app/src/main/res/raw/keep.xml: it is referenced only
/// from the [_icon] string here, so the resource shrinker would
/// strip it and [create] would fail in every release build.
class FlutterMilestoneScheduler implements MilestoneScheduler {
  FlutterMilestoneScheduler._(this._plugin);

  static const String _channelId = 'milestones';
  static const String _channelName = 'Milestones';
  static const String _channelDescription = 'Milestone notifications';

  /// The daily reminder: a fixed id outside the planner's hash
  /// space, and a payload the tap handler ignores (it is not a
  /// tracker id).
  static const int _dailyReminderId = 777777777;
  static const String _dailyPayload = 'daily-reminder';
  static const String _dailyChannelId = 'daily-reminder';
  static const String _dailyChannelName = 'Daily reminder';
  static const String _dailyChannelDescription =
      'The daily reminder notification';
  static const String _dailyTitle = 'Clean Streak';
  static const String _dailyBody = 'Remember to journal today.';

  /// White silhouette drawable: the status bar renders the alpha
  /// channel only, so the launcher mipmap would be a white square.
  /// Kept alive in release builds by res/raw/keep.xml (see the
  /// class doc).
  static const String _icon = '@drawable/ic_notification';

  final FlutterLocalNotificationsPlugin _plugin;

  void Function(String trackerId)? _onTrackerTapped;

  static Future<FlutterMilestoneScheduler> create() async {
    // Timezone database + device location.
    tz.initializeTimeZones();
    final TimezoneInfo localTimezone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(localTimezone.identifier));

    final FlutterLocalNotificationsPlugin plugin =
        FlutterLocalNotificationsPlugin();
    final FlutterMilestoneScheduler scheduler =
        FlutterMilestoneScheduler._(plugin);
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
      ),
      onDidReceiveNotificationResponse: scheduler._onNotificationResponse,
    );
    return scheduler;
  }

  void _onNotificationResponse(NotificationResponse response) {
    final String? payload = response.payload;
    // The daily reminder is generic: it opens the app, no card.
    if (payload != null &&
        payload.isNotEmpty &&
        payload != _dailyPayload) {
      _onTrackerTapped?.call(payload);
    }
  }

  @override
  set onTrackerTapped(void Function(String trackerId)? handler) {
    _onTrackerTapped = handler;
  }

  @override
  Future<void> apply(MilestoneNotificationPlan plan) async {
    // 1. Cancel what is no longer scheduled: deleted cards, and
    //    the pending dates of reset/relapsed cards (the wanted ids
    //    are overwritten right after). The daily reminder is not
    //    part of the plan: its id belongs to applyDailyReminder.
    final Set<int> wanted = <int>{
      for (final MilestoneNotification n in plan.toSchedule) n.id
    };
    final List<PendingNotificationRequest> pending =
        await _plugin.pendingNotificationRequests();
    for (final PendingNotificationRequest request in pending) {
      if (request.id == _dailyReminderId) {
        continue;
      }
      if (!wanted.contains(request.id)) {
        await _plugin.cancel(id: request.id);
      }
    }

    // 2. Cancel the milestones that already fired while the app
    //    was closed: the in-app celebrations cover them.
    for (final int id in plan.toCancel) {
      await _plugin.cancel(id: id);
    }

    // 3. (Re)schedule: same id = overwrite, never a duplicate.
    final AndroidScheduleMode scheduleMode = await _resolveScheduleMode();
    for (final MilestoneNotification notification in plan.toSchedule) {
      await _plugin.zonedSchedule(
        id: notification.id,
        title: notification.title,
        body: notification.body,
        scheduledDate: tz.TZDateTime.from(notification.fireAt, tz.local),
        notificationDetails: _notificationDetails,
        androidScheduleMode: scheduleMode,
        payload: notification.trackerId,
      );
    }
  }

  @override
  Future<void> applyDailyReminder({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    // The reminder is always cancelled first: disabled, or the
    // old time slot when only the time changed. Same id right
    // after = overwrite anyway, this just keeps it explicit.
    await _plugin.cancel(id: _dailyReminderId);
    if (!enabled) {
      return;
    }

    // Next occurrence of hour:minute local: today when still in
    // the future, tomorrow otherwise (a reminder fired while the
    // app was closed never double-fires the same day).
    final DateTime now = DateTime.now();
    DateTime next = DateTime(now.year, now.month, now.day, hour, minute);
    if (!next.isAfter(now)) {
      next = next.add(const Duration(days: 1));
    }

    final AndroidScheduleMode scheduleMode = await _resolveScheduleMode();
    await _plugin.zonedSchedule(
      id: _dailyReminderId,
      title: _dailyTitle,
      body: _dailyBody,
      scheduledDate: tz.TZDateTime.from(next, tz.local),
      notificationDetails: _dailyNotificationDetails,
      androidScheduleMode: scheduleMode,
      payload: _dailyPayload,
    );
  }

  @override
  Future<void> requestPermissionIfNeeded() async {
    // The ACTUAL permission state, not a stored one-shot flag
    // (December 2026 lesson): MIUI revokes the notification
    // permission of "unused" apps, and the old flag could never
    // see a revoke, so the app never asked again and every
    // notification silently vanished. The OS shows its dialog at
    // most once on its own; asking when already granted is a
    // silent no-op, so this is safe at every boot and on every
    // settings change.
    final AndroidFlutterLocalNotificationsPlugin? android = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) {
      return;
    }
    final bool? enabled = await android.areNotificationsEnabled();
    if (enabled ?? false) {
      return;
    }
    await android.requestNotificationsPermission();
  }

  @override
  Future<bool> areNotificationsEnabled() async {
    // The source of truth of the check row in the notifications
    // sheet: the live OS state, false only when the platform
    // implementation is missing (never in practice).
    final AndroidFlutterLocalNotificationsPlugin? android = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    return await android?.areNotificationsEnabled() ?? false;
  }

  @override
  Future<String?> launchTrackerId() async {
    final NotificationAppLaunchDetails? details =
        await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) {
      return null;
    }
    final String? payload = details.notificationResponse?.payload;
    if (payload == null || payload.isEmpty || payload == _dailyPayload) {
      return null;
    }
    return payload;
  }

  static const NotificationDetails _notificationDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static const NotificationDetails _dailyNotificationDetails =
      NotificationDetails(
    android: AndroidNotificationDetails(
      _dailyChannelId,
      _dailyChannelName,
      channelDescription: _dailyChannelDescription,
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  /// USE_EXACT_ALARM is declared in the manifest and granted with
  /// the install, so exact alarms are the default. If the platform
  /// ever reports otherwise, fall back silently to inexact: a
  /// slightly late notification beats no notification.
  Future<AndroidScheduleMode> _resolveScheduleMode() async {
    final bool? canExact = await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.canScheduleExactNotifications();
    return (canExact ?? false)
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }
}
