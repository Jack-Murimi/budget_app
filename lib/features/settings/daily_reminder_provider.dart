import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/reminder_notification_service.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/providers/theme_provider.dart';
import '../transactions/providers/transaction_providers.dart';

const kDailyReminderEnabledKey = 'daily_log_reminder_enabled';
const kDailyReminderHourKey = 'daily_log_reminder_hour';
const kDailyReminderMinuteKey = 'daily_log_reminder_minute';
const kDailyReminderSmartSkipKey = 'daily_log_reminder_smart_skip';

@immutable
class DailyReminderSettings {
  final bool enabled;
  final int hour;
  final int minute;
  final bool smartSkipIfLoggedToday;

  const DailyReminderSettings({
    this.enabled = false,
    this.hour = 20,
    this.minute = 0,
    this.smartSkipIfLoggedToday = true,
  });

  TimeOfDay get timeOfDay => TimeOfDay(hour: hour, minute: minute);

  DailyReminderSettings copyWith({
    bool? enabled,
    int? hour,
    int? minute,
    bool? smartSkipIfLoggedToday,
  }) {
    return DailyReminderSettings(
      enabled: enabled ?? this.enabled,
      hour: (hour ?? this.hour).clamp(0, 23),
      minute: (minute ?? this.minute).clamp(0, 59),
      smartSkipIfLoggedToday:
          smartSkipIfLoggedToday ?? this.smartSkipIfLoggedToday,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DailyReminderSettings &&
        other.enabled == enabled &&
        other.hour == hour &&
        other.minute == minute &&
        other.smartSkipIfLoggedToday == smartSkipIfLoggedToday;
  }

  @override
  int get hashCode =>
      Object.hash(enabled, hour, minute, smartSkipIfLoggedToday);
}

class DailyReminderNotifier extends StateNotifier<DailyReminderSettings> {
  final SharedPreferences? _prefs;

  DailyReminderNotifier(this._prefs) : super(_load(_prefs));

  static DailyReminderSettings _load(SharedPreferences? prefs) {
    if (prefs == null) return const DailyReminderSettings();
    return DailyReminderSettings(
      enabled: prefs.getBool(kDailyReminderEnabledKey) ?? false,
      hour: (prefs.getInt(kDailyReminderHourKey) ?? 20).clamp(0, 23),
      minute: (prefs.getInt(kDailyReminderMinuteKey) ?? 0).clamp(0, 59),
      smartSkipIfLoggedToday:
          prefs.getBool(kDailyReminderSmartSkipKey) ?? true,
    );
  }

  Future<void> setEnabled(bool enabled) async {
    state = state.copyWith(enabled: enabled);
    await _prefs?.setBool(kDailyReminderEnabledKey, enabled);
  }

  Future<void> setTime(int hour, int minute) async {
    final next = state.copyWith(hour: hour, minute: minute);
    state = next;
    await _prefs?.setInt(kDailyReminderHourKey, next.hour);
    await _prefs?.setInt(kDailyReminderMinuteKey, next.minute);
  }

  Future<void> setSmartSkip(bool smartSkip) async {
    state = state.copyWith(smartSkipIfLoggedToday: smartSkip);
    await _prefs?.setBool(kDailyReminderSmartSkipKey, smartSkip);
  }
}

final dailyReminderProvider =
    StateNotifierProvider<DailyReminderNotifier, DailyReminderSettings>((ref) {
  return DailyReminderNotifier(ref.watch(sharedPreferencesProvider));
});

/// Recomputes today's smart-skip state and syncs the local daily reminder
/// notification schedule.
Future<void> syncDailyReminderNow(
  WidgetRef ref,
  AppLocalizations l10n, {
  bool requestPermission = false,
}) async {
  try {
    final settings = ref.read(dailyReminderProvider);
    final hasLoggedToday = settings.enabled && settings.smartSkipIfLoggedToday
        ? await ref
            .read(transactionRepositoryProvider)
            .hasTransactionOnDate(DateTime.now())
        : false;
    await ref.read(reminderNotificationServiceProvider).syncDailyLogReminder(
          settings: settings,
          hasLoggedToday: hasLoggedToday,
          title: l10n.dailyReminderNotifTitle,
          body: l10n.dailyReminderNotifBody,
          addActionLabel: l10n.dailyReminderActionAdd,
          pasteActionLabel: l10n.dailyReminderActionPaste,
          requestPermission: requestPermission,
        );
  } catch (e) {
    debugPrint('Daily reminder sync skipped: $e');
  }
}
