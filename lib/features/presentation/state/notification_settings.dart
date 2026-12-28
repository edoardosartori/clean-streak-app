import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App-level notification settings (December 2026 notifications
/// step): ONE generic daily reminder for the whole app and ONE
/// master switch for the milestone notifications of every timer.
/// Neither is per-tracker data, so they live in SharedPreferences
/// (like the theme mode), not in the Hive box and not in the
/// Drive backup.
///
/// ChangeNotifier: the portrait layout listens and re-applies the
/// scheduler state on every change (tracker plan + daily
/// reminder). Both default ON (user decision).
///
/// The notifications sheet works on a DRAFT: its switches edit
/// local dialog state and the sheet calls [apply] only on Save,
/// so Cancel (or a scrim tap) leaves everything untouched.
class NotificationSettings extends ChangeNotifier {
  NotificationSettings._(
    this._preferences, {
    required bool timerEnabled,
    required bool dailyEnabled,
    required int dailyHour,
    required int dailyMinute,
  })  : _timerEnabled = timerEnabled,
        _dailyEnabled = dailyEnabled,
        _dailyHour = dailyHour,
        _dailyMinute = dailyMinute;

  static const String _timerEnabledKey = 'notifications_timer_enabled';
  static const String _dailyEnabledKey = 'notifications_daily_enabled';
  static const String _dailyHourKey = 'notifications_daily_hour';
  static const String _dailyMinuteKey = 'notifications_daily_minute';

  /// Default reminder time: 20:00 (proposal, changeable in the
  /// sheet).
  static const int defaultDailyHour = 20;
  static const int defaultDailyMinute = 0;

  final SharedPreferences _preferences;

  bool _timerEnabled;
  bool _dailyEnabled;
  int _dailyHour;
  int _dailyMinute;

  /// Milestone notifications of every timer. False = the plan
  /// applied by the controller is empty, so the scheduler sweep
  /// cancels every pending milestone notification.
  bool get timerEnabled => _timerEnabled;

  /// The generic daily reminder.
  bool get dailyEnabled => _dailyEnabled;

  int get dailyHour => _dailyHour;
  int get dailyMinute => _dailyMinute;

  static Future<NotificationSettings> load(
    SharedPreferences preferences,
  ) async {
    return NotificationSettings._(
      preferences,
      timerEnabled: preferences.getBool(_timerEnabledKey) ?? true,
      dailyEnabled: preferences.getBool(_dailyEnabledKey) ?? true,
      dailyHour: preferences.getInt(_dailyHourKey) ?? defaultDailyHour,
      dailyMinute: preferences.getInt(_dailyMinuteKey) ?? defaultDailyMinute,
    );
  }

  /// True when the bell chip should show its "off" glyph.
  bool get allOff => !_timerEnabled && !_dailyEnabled;

  Future<void> setTimerEnabled(bool value) async {
    if (value == _timerEnabled) {
      return;
    }
    _timerEnabled = value;
    notifyListeners();
    await _preferences.setBool(_timerEnabledKey, value);
  }

  Future<void> setDailyEnabled(bool value) async {
    if (value == _dailyEnabled) {
      return;
    }
    _dailyEnabled = value;
    notifyListeners();
    await _preferences.setBool(_dailyEnabledKey, value);
  }

  Future<void> setDailyTime({required int hour, required int minute}) async {
    if (hour == _dailyHour && minute == _dailyMinute) {
      return;
    }
    _dailyHour = hour;
    _dailyMinute = minute;
    notifyListeners();
    await _preferences.setInt(_dailyHourKey, hour);
    await _preferences.setInt(_dailyMinuteKey, minute);
  }

  /// Commits a whole edited set at once (the notifications sheet
  /// Save): ONE notification for the portrait listener, so the
  /// scheduler state is re-applied a single time, not once per
  /// field. All four values are persisted; the writes are
  /// idempotent.
  Future<void> apply({
    required bool timerEnabled,
    required bool dailyEnabled,
    required int dailyHour,
    required int dailyMinute,
  }) async {
    final bool changed = timerEnabled != _timerEnabled ||
        dailyEnabled != _dailyEnabled ||
        dailyHour != _dailyHour ||
        dailyMinute != _dailyMinute;
    _timerEnabled = timerEnabled;
    _dailyEnabled = dailyEnabled;
    _dailyHour = dailyHour;
    _dailyMinute = dailyMinute;
    if (changed) {
      notifyListeners();
    }
    await _preferences.setBool(_timerEnabledKey, timerEnabled);
    await _preferences.setBool(_dailyEnabledKey, dailyEnabled);
    await _preferences.setInt(_dailyHourKey, dailyHour);
    await _preferences.setInt(_dailyMinuteKey, dailyMinute);
  }
}
