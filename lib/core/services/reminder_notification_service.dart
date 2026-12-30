import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../features/budgets/services/budget_alert_evaluator.dart';
import '../../features/debts/models/debt_model.dart';
import '../../features/recurring/models/recurring_model.dart';
import '../../features/settings/daily_reminder_provider.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/utils/currency_formatter.dart';
import '../database/app_database.dart';

enum ReminderKind { recurringBill, debtDue, fulizaDue }

class ReminderItem {
  final int notificationId;
  final ReminderKind kind;
  final String title;
  final String body;
  final DateTime dueDate;
  final bool isOverdue;

  const ReminderItem({
    required this.notificationId,
    required this.kind,
    required this.title,
    required this.body,
    required this.dueDate,
    required this.isOverdue,
  });
}

class DailyReminderSchedulePlan {
  final bool repeating;
  final List<DateTime> triggerTimes;
  final bool skippedToday;

  const DailyReminderSchedulePlan({
    required this.repeating,
    required this.triggerTimes,
    required this.skippedToday,
  });
}

class ReminderNotificationService {
  static const _remindersChannelId = 'budgetke_reminders';
  static const _remindersChannelName = 'Bill & Debt Reminders';
  static const _budgetChannelId = 'budgetke_budget_alerts';
  static const _budgetChannelName = 'Budget Alerts';
  static const _dailyChannelId = 'budgetke_daily_log';
  static const _dailyChannelName = 'Daily Transaction Reminders';
  static const _notifiedPrefix = 'notified_day_';

  static const dailyRepeatingNotificationId = 50000;
  static const dailyRollingStartId = 50001;
  static const dailyRollingDays = 7;
  static const dailyTestNotificationId = 50099;

  static const payloadAddTransaction = 'smartpesa://add_transaction';
  static const payloadBatchPaste = 'smartpesa://batch_paste';
  static const actionAddTransactionId = 'daily_add_txn';
  static const actionBatchPasteId = 'daily_paste_mpesa';

  final FlutterLocalNotificationsPlugin _plugin;
  final SharedPreferences? _prefs;
  bool _initialized = false;
  bool _tzInitialized = false;
  void Function(String deepLink)? _onNotificationLink;

  ReminderNotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    SharedPreferences? prefs,
  })  : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _prefs = prefs;

  /// Pure builder for recurring bills (with [notify] enabled), unsettled
  /// debts with due dates, and active Fuliza balances due within [windowDays].
  static List<ReminderItem> buildDueReminders({
    required List<RecurringModel> recurring,
    required List<DebtWithRepayments> debts,
    required FulizaRecord? latestFuliza,
    DateTime? now,
    int windowDays = 3,
  }) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final cutoff = today.add(Duration(days: windowDays));
    final items = <ReminderItem>[];

    for (final r in recurring) {
      if (!r.isActive || !r.notify) continue;
      final overdue = r.isOverdueAt(today);
      final dueSoon = r.isDueSoonAt(today, days: windowDays);
      if (!overdue && !dueSoon) continue;
      final dueDay = DateTime(
        r.nextDueDate.year,
        r.nextDueDate.month,
        r.nextDueDate.day,
      );
      items.add(
        ReminderItem(
          notificationId: 10000 + r.id,
          kind: ReminderKind.recurringBill,
          title: overdue ? 'Bill overdue: ${r.payee}' : 'Bill due: ${r.payee}',
          body: '${CurrencyFormatter.format(r.amount)} (${r.frequency})',
          dueDate: dueDay,
          isOverdue: overdue,
        ),
      );
    }

    for (final entry in debts) {
      final d = entry.debt;
      if (entry.isSettled || entry.hasExcess || d.dueDate == null) continue;
      final dueDay = DateTime(d.dueDate!.year, d.dueDate!.month, d.dueDate!.day);
      final overdue = dueDay.isBefore(today);
      final dueSoon = !dueDay.isAfter(cutoff);
      if (!overdue && !dueSoon) continue;
      final verb = d.direction == 'borrowed' ? 'owe' : 'owed by';
      items.add(
        ReminderItem(
          notificationId: 20000 + d.id,
          kind: ReminderKind.debtDue,
          title: overdue
              ? 'Debt overdue: ${d.counterparty}'
              : 'Debt due: ${d.counterparty}',
          body:
              '${CurrencyFormatter.format(d.outstanding)} $verb ${d.counterparty}',
          dueDate: dueDay,
          isOverdue: overdue,
        ),
      );
    }

    if (latestFuliza != null &&
        latestFuliza.outstandingTotal > 0 &&
        latestFuliza.dueDate != null) {
      final fDue = latestFuliza.dueDate!;
      final dueDay = DateTime(fDue.year, fDue.month, fDue.day);
      final overdue = dueDay.isBefore(today);
      final dueSoon = !dueDay.isAfter(cutoff);
      if (overdue || dueSoon) {
        items.add(
          ReminderItem(
            notificationId: 30001,
            kind: ReminderKind.fulizaDue,
            title: overdue ? 'Fuliza M-PESA overdue' : 'Fuliza M-PESA due soon',
            body:
                'Outstanding: ${CurrencyFormatter.format(latestFuliza.outstandingTotal)}',
            dueDate: dueDay,
            isOverdue: overdue,
          ),
        );
      }
    }

    items.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return items;
  }

  static tz.Location resolveLocalLocation({DateTime? now}) {
    final offset = (now ?? DateTime.now()).timeZoneOffset;
    if (offset == const Duration(hours: 3)) {
      try {
        return tz.getLocation('Africa/Nairobi');
      } catch (_) {}
    }
    tz.Location? fallbackMatch;
    for (final loc in tz.timeZoneDatabase.locations.values) {
      if (loc.currentTimeZone.offset == offset) {
        if (loc.name.startsWith('Etc/GMT')) {
          return loc;
        }
        fallbackMatch ??= loc;
      }
    }
    return fallbackMatch ?? tz.UTC;
  }

  /// Plans either a repeating daily schedule or a rolling future schedule that
  /// skips today when a transaction has already been logged on [now]'s date.
  static DailyReminderSchedulePlan computeDailyReminderPlan({
    required DailyReminderSettings settings,
    required bool hasLoggedToday,
    DateTime? now,
    int rollingDays = dailyRollingDays,
  }) {
    if (!settings.enabled) {
      return const DailyReminderSchedulePlan(
        repeating: false,
        triggerTimes: [],
        skippedToday: false,
      );
    }

    final ref = now ?? DateTime.now();
    final todayTrigger = DateTime(
      ref.year,
      ref.month,
      ref.day,
      settings.hour,
      settings.minute,
    );

    if (settings.smartSkipIfLoggedToday &&
        hasLoggedToday &&
        todayTrigger.isAfter(ref)) {
      return DailyReminderSchedulePlan(
        repeating: false,
        skippedToday: true,
        triggerTimes: [
          for (var i = 1; i <= rollingDays; i++)
            todayTrigger.add(Duration(days: i)),
        ],
      );
    }

    final nextTrigger = todayTrigger.isAfter(ref)
        ? todayTrigger
        : todayTrigger.add(const Duration(days: 1));
    return DailyReminderSchedulePlan(
      repeating: true,
      skippedToday: false,
      triggerTimes: [nextTrigger],
    );
  }

  static String? resolveDeepLinkForResponse(NotificationResponse response) {
    switch (response.actionId) {
      case actionBatchPasteId:
        return payloadBatchPaste;
      case actionAddTransactionId:
        return payloadAddTransaction;
      default:
        final payload = response.payload?.trim();
        if (payload != null && payload.isNotEmpty) {
          return payload;
        }
        return null;
    }
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final link = resolveDeepLinkForResponse(response);
    if (link != null) {
      _onNotificationLink?.call(link);
    }
  }

  Future<bool> _ensureInitialized() async {
    if (_initialized) return true;
    if (kIsWeb) return false;
    try {
      if (!_tzInitialized) {
        tz_data.initializeTimeZones();
        tz.setLocalLocation(resolveLocalLocation());
        _tzInitialized = true;
      }
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
        linux: LinuxInitializationSettings(
          defaultActionName: 'Open notification',
        ),
      );
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: _handleNotificationResponse,
      );
      _initialized = true;
      return true;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('Notification init skipped: $e');
      return false;
    }
  }

  /// Registers tap/action routing and returns any deep link that launched the
  /// app from a cold notification tap.
  Future<String?> initializeForApp({
    required void Function(String deepLink) onNotificationLink,
  }) async {
    _onNotificationLink = onNotificationLink;
    if (!await _ensureInitialized()) return null;
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp == true &&
          details?.notificationResponse != null) {
        return resolveDeepLinkForResponse(details!.notificationResponse!);
      }
    } on MissingPluginException {
      return null;
    } catch (e) {
      debugPrint('Notification launch details skipped: $e');
    }
    return null;
  }

  Future<void> requestPermissionIfNeeded() async {
    if (kIsWeb) return;
    if (!await _ensureInitialized()) return;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        await _plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        await _plugin
            .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, badge: true, sound: true);
      }
    } on MissingPluginException {
      // No-op in headless/test environments.
    } catch (e) {
      debugPrint('Notification permission request failed: $e');
    }
  }

  Future<void> syncReminders({
    required List<RecurringModel> recurring,
    required List<DebtWithRepayments> debts,
    required FulizaRecord? latestFuliza,
    bool requestPermission = false,
  }) async {
    final items = buildDueReminders(
      recurring: recurring,
      debts: debts,
      latestFuliza: latestFuliza,
    );
    if (items.isEmpty) return;
    if (!await _ensureInitialized()) return;
    if (requestPermission) {
      await requestPermissionIfNeeded();
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayKey =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _remindersChannelId,
        _remindersChannelName,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    for (final item in items) {
      try {
        if (!item.dueDate.isAfter(today)) {
          final prefKey = '$_notifiedPrefix${item.notificationId}';
          if (_prefs?.getString(prefKey) == todayKey) continue;
          await _plugin.show(
            id: item.notificationId,
            title: item.title,
            body: item.body,
            notificationDetails: details,
          );
          await _prefs?.setString(prefKey, todayKey);
        } else {
          final scheduled = tz.TZDateTime.from(
            DateTime(
              item.dueDate.year,
              item.dueDate.month,
              item.dueDate.day,
              9,
              0,
            ),
            tz.local,
          );
          if (scheduled.isAfter(tz.TZDateTime.now(tz.local))) {
            await _plugin.zonedSchedule(
              id: item.notificationId,
              title: item.title,
              body: item.body,
              scheduledDate: scheduled,
              notificationDetails: details,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            );
          }
        }
      } on MissingPluginException {
        return;
      } catch (e) {
        debugPrint('Reminder notification skipped: $e');
      }
    }
  }

  NotificationDetails _buildDailyNotificationDetails({
    required String body,
    required String addActionLabel,
    required String pasteActionLabel,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _dailyChannelId,
        _dailyChannelName,
        importance: Importance.high,
        priority: Priority.high,
        styleInformation: BigTextStyleInformation(body),
        actions: [
          AndroidNotificationAction(
            actionAddTransactionId,
            addActionLabel,
            showsUserInterface: true,
            cancelNotification: true,
          ),
          AndroidNotificationAction(
            actionBatchPasteId,
            pasteActionLabel,
            showsUserInterface: true,
            cancelNotification: true,
          ),
        ],
      ),
      iOS: const DarwinNotificationDetails(),
    );
  }

  Future<void> _cancelDailySchedules() async {
    try {
      await _plugin.cancel(id: dailyRepeatingNotificationId);
      for (var i = 0; i < dailyRollingDays; i++) {
        await _plugin.cancel(id: dailyRollingStartId + i);
      }
    } on MissingPluginException {
      // No-op in tests.
    } catch (e) {
      debugPrint('Daily reminder cancel skipped: $e');
    }
  }

  Future<void> syncDailyLogReminder({
    required DailyReminderSettings settings,
    required bool hasLoggedToday,
    required String title,
    required String body,
    String addActionLabel = 'Add Entry',
    String pasteActionLabel = 'Paste M-Pesa',
    bool requestPermission = false,
    DateTime? now,
  }) async {
    if (!await _ensureInitialized()) return;
    await _cancelDailySchedules();

    final plan = computeDailyReminderPlan(
      settings: settings,
      hasLoggedToday: hasLoggedToday,
      now: now,
    );
    if (plan.triggerTimes.isEmpty) return;

    if (requestPermission) {
      await requestPermissionIfNeeded();
    }

    final details = _buildDailyNotificationDetails(
      body: body,
      addActionLabel: addActionLabel,
      pasteActionLabel: pasteActionLabel,
    );

    try {
      if (plan.repeating) {
        await _plugin.zonedSchedule(
          id: dailyRepeatingNotificationId,
          title: title,
          body: body,
          scheduledDate: tz.TZDateTime.from(plan.triggerTimes.first, tz.local),
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: payloadAddTransaction,
        );
      } else {
        for (var i = 0; i < plan.triggerTimes.length; i++) {
          await _plugin.zonedSchedule(
            id: dailyRollingStartId + i,
            title: title,
            body: body,
            scheduledDate: tz.TZDateTime.from(plan.triggerTimes[i], tz.local),
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: payloadAddTransaction,
          );
        }
      }
    } on MissingPluginException {
      return;
    } catch (e) {
      debugPrint('Daily reminder scheduling skipped: $e');
    }
  }

  Future<void> sendTestDailyReminder({
    required String title,
    required String body,
    String addActionLabel = 'Add Entry',
    String pasteActionLabel = 'Paste M-Pesa',
  }) async {
    if (!await _ensureInitialized()) return;
    await requestPermissionIfNeeded();
    final details = _buildDailyNotificationDetails(
      body: body,
      addActionLabel: addActionLabel,
      pasteActionLabel: pasteActionLabel,
    );
    try {
      await _plugin.show(
        id: dailyTestNotificationId,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payloadAddTransaction,
      );
    } on MissingPluginException {
      // No-op in tests.
    } catch (e) {
      debugPrint('Test daily reminder skipped: $e');
    }
  }

  Future<void> showBudgetAlert(BudgetThresholdAlert alert) async {
    if (!await _ensureInitialized()) return;
    final pct = alert.budget.percentage.round();
    final isExceeded = alert.level == BudgetAlertLevel.exceeded100;
    final title = isExceeded
        ? 'Over budget: ${alert.budget.name}'
        : 'Budget warning: ${alert.budget.name}';
    final body = isExceeded
        ? '${alert.budget.name} reached $pct% (${CurrencyFormatter.format(alert.budget.spent)} / ${CurrencyFormatter.format(alert.budget.amount)})'
        : '${alert.budget.name} reached $pct% of your limit';

    try {
      await _plugin.show(
        id: 40000 + alert.budget.id,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _budgetChannelId,
            _budgetChannelName,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    } on MissingPluginException {
      // No-op in tests.
    } catch (e) {
      debugPrint('Budget alert notification skipped: $e');
    }
  }
}

final reminderNotificationServiceProvider =
    Provider<ReminderNotificationService>((ref) {
  return ReminderNotificationService(
    prefs: ref.watch(sharedPreferencesProvider),
  );
});
