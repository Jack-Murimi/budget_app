import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../core/services/widget_update_service.dart';
import '../../../l10n/l10n.dart';
import '../../../main.dart';
import '../../../shared/providers/discreet_mode_provider.dart';
import '../../../shared/providers/theme_provider.dart';
import '../../../shared/providers/user_profile_provider.dart';
import '../../../shared/utils/color_utils.dart';
import '../../../shared/utils/currency_formatter.dart';
import '../../../shared/widgets/motion.dart';
import '../../accounts/models/payment_provider.dart';
import '../../accounts/providers/account_providers.dart';
import '../../accounts/screens/account_detail_screen.dart';
import '../../accounts/screens/accounts_screen.dart';
import '../../accounts/widgets/account_brand_badge.dart';
import '../../accounts/widgets/add_account_dialog.dart';
import '../../accounts/widgets/provider_picker_sheet.dart';
import '../../add_transaction/screens/add_transaction_screen.dart';
import '../../budgets/providers/budget_providers.dart';
import '../../budgets/screens/budget_detail_screen.dart';
import '../../budgets/screens/budgets_screen.dart';
import '../../budgets/widgets/breeze_budget_widgets.dart';
import '../../budgets/widgets/budget_pacing_badge.dart';
import '../../debts/providers/debt_providers.dart';
import '../../debts/screens/debts_screen.dart';
import '../../fuliza/providers/fuliza_providers.dart';
import '../../fuliza/screens/fuliza_screen.dart';
import '../../insights/screens/insights_screen.dart';
import '../../portability/providers/backup_reminder_provider.dart';
import '../../portability/screens/data_portability_screen.dart';
import '../../recurring/providers/recurring_providers.dart';
import '../../recurring/screens/recurring_screen.dart';
import '../../settings/daily_reminder_sheet.dart';
import '../../transactions/providers/transaction_providers.dart';
import '../../transactions/screens/transactions_screen.dart';
import '../providers/navigation_providers.dart';
import '../widgets/category_pie_chart.dart';
import '../widgets/floating_action_buttons.dart';
import '../widgets/home_alert_banner.dart';
import '../widgets/spending_summary_card.dart';
import '../widgets/transaction_list_item.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  double? _lastSyncedSpend;
  double? _lastSyncedBalance;
  bool _alertsExpanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncWidgetIfReady();
    });
  }

  void _syncWidgetIfReady() {
    final spend = ref.read(monthSummaryProvider).valueOrNull?.totalExpenses;
    final balance = ref.read(totalNetWorthProvider).valueOrNull;
    if (spend == null || balance == null) return;
    if (spend == _lastSyncedSpend && balance == _lastSyncedBalance) return;
    _lastSyncedSpend = spend;
    _lastSyncedBalance = balance;
    WidgetUpdateService.update(
      monthSpend: spend,
      totalBalance: balance,
      prefs: ref.read(sharedPreferencesProvider),
    );
  }

  String _greeting(AppLocalizations l10n) {
    final hour = DateTime.now().hour;
    if (hour < 12) return l10n.greetingMorning;
    if (hour < 17) return l10n.greetingAfternoon;
    return l10n.greetingEvening;
  }

  Future<void> _editDisplayName(BuildContext context) async {
    final current = ref.read(userDisplayNameProvider);
    final controller = TextEditingController(text: current);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          maxLength: 32,
          decoration: const InputDecoration(
            hintText: 'e.g. Jack',
            counterText: '',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: Text(context.l10n.save),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved != null && mounted) {
      await ref.read(userDisplayNameProvider.notifier).setName(saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final p = BreezePalette.of(context);
    final displayName = ref.watch(userDisplayNameProvider);
    final effectiveName = displayName.isNotEmpty ? displayName : l10n.appTitle;
    final avatarInitial = effectiveName.characters.first.toUpperCase();
    final transactionsAsync = ref.watch(recentTransactionsProvider);
    final monthTxnsAsync = ref.watch(currentMonthTransactionsProvider);
    final summaryAsync = ref.watch(monthSummaryProvider);
    final netWorthAsync = ref.watch(totalNetWorthProvider);
    final discreet = ref.watch(discreetModeProvider);
    final dueRecurring =
        ref.watch(dueOrOverdueRecurringProvider).valueOrNull ?? const [];
    final hasNotificationDot = dueRecurring.isNotEmpty;

    ref.listen<AsyncValue<MonthSummary>>(
      monthSummaryProvider,
      (_, __) => _syncWidgetIfReady(),
    );
    ref.listen<AsyncValue<double>>(
      totalNetWorthProvider,
      (_, __) => _syncWidgetIfReady(),
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: p.line),
        ),
        titleSpacing: 16,
        title: Row(
          children: [
            Semantics(
              button: true,
              label: 'Edit profile name',
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  _editDisplayName(context);
                },
                customBorder: const CircleBorder(),
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.primarySoft,
                    border: Border.all(color: p.line, width: 1),
                  ),
                  child: Text(
                    avatarInitial,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: p.isDark ? p.success : p.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    displayName.isNotEmpty
                        ? '${l10n.appTitle} · ${_greeting(l10n)}'
                        : _greeting(l10n),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: p.ink2,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    effectiveName,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: p.ink,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          BreezeCircleIconButton(
            icon: PhosphorIconsRegular.magnifyingGlass,
            tooltip: l10n.navTransactions,
            onPressed: () {
              HapticFeedback.selectionClick();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const TransactionsScreen(),
                ),
              );
            },
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                BreezeCircleIconButton(
                  icon: PhosphorIconsRegular.bell,
                  tooltip: l10n.dailyReminderTitle,
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    showDailyReminderSheet(context, ref);
                  },
                ),
                if (hasNotificationDot)
                  Positioned(
                    top: 2,
                    right: 2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: p.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.background, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(recentTransactionsProvider);
          ref.invalidate(currentMonthTransactionsProvider);
          ref.invalidate(monthSummaryProvider);
          ref.invalidate(accountsWithBalanceProvider);
          ref.invalidate(allAccountsWithBalanceProvider);
          ref.invalidate(exchangeRatesProvider);
          ref.invalidate(budgetsDashboardProvider);
        },
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Builder(
                    builder: (context) {
                      final summary = summaryAsync.valueOrNull;
                      final netWorth = netWorthAsync.valueOrNull;
                      if (summary != null && netWorth != null) {
                        return FadeSlideIn(
                          child: SpendingSummaryCard(
                            netWorth: netWorth,
                            totalSpent: summary.totalExpenses,
                            totalIncome: summary.totalIncome,
                            month: summary.month,
                            hiddenBalances: discreet,
                            onToggleDiscreet: () {
                              HapticFeedback.selectionClick();
                              ref.read(discreetModeProvider.notifier).toggle();
                            },
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AccountsScreen(),
                              ),
                            ),
                          ),
                        );
                      }
                      if (summaryAsync.hasError || netWorthAsync.hasError) {
                        return const SizedBox.shrink();
                      }
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: LinearProgressIndicator(),
                      );
                    },
                  ),
                  Consumer(
                    builder: (context, ref, _) {
                      final alerts = <_HomeAlertItem>[];
                      final dueRecurring =
                          ref.watch(dueOrOverdueRecurringProvider).valueOrNull ??
                              const [];
                      if (dueRecurring.isNotEmpty) {
                        final overdueCount =
                            dueRecurring.where((i) => i.isOverdue).length;
                        final isAlert = overdueCount > 0;
                        alerts.add(
                          _HomeAlertItem(
                            priority: isAlert ? 0 : 2,
                            icon: isAlert
                                ? Icons.warning_amber_rounded
                                : Icons.schedule_rounded,
                            message: isAlert
                                ? l10n.billsOverdueCount(overdueCount)
                                : l10n.billsDueSoonCount(dueRecurring.length),
                            isAlert: isAlert,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const RecurringScreen(),
                              ),
                            ),
                          ),
                        );
                      }

                      final debts =
                          ref.watch(debtsProvider).valueOrNull ?? const [];
                      final fuliza =
                          ref.watch(latestFulizaProvider).valueOrNull;
                      final now = DateTime.now();
                      final today = DateTime(now.year, now.month, now.day);
                      final cutoff = today.add(const Duration(days: 3));
                      var overdueCount = 0;
                      var dueSoonCount = 0;
                      var hasDebtDue = false;
                      var hasFulizaDue = false;

                      for (final entry in debts) {
                        final d = entry.debt;
                        if (entry.isSettled ||
                            entry.hasExcess ||
                            d.dueDate == null) {
                          continue;
                        }
                        final dueDay = DateTime(
                          d.dueDate!.year,
                          d.dueDate!.month,
                          d.dueDate!.day,
                        );
                        if (dueDay.isBefore(today)) {
                          overdueCount++;
                          hasDebtDue = true;
                        } else if (!dueDay.isAfter(cutoff)) {
                          dueSoonCount++;
                          hasDebtDue = true;
                        }
                      }

                      if (fuliza != null &&
                          fuliza.outstandingTotal > 0 &&
                          fuliza.dueDate != null) {
                        final fDue = fuliza.dueDate!;
                        final dueDay =
                            DateTime(fDue.year, fDue.month, fDue.day);
                        if (dueDay.isBefore(today)) {
                          overdueCount++;
                          hasFulizaDue = true;
                        } else if (!dueDay.isAfter(cutoff)) {
                          dueSoonCount++;
                          hasFulizaDue = true;
                        }
                      }

                      final totalDue = overdueCount + dueSoonCount;
                      if (totalDue > 0) {
                        final isAlert = overdueCount > 0;
                        alerts.add(
                          _HomeAlertItem(
                            priority: isAlert ? 1 : 3,
                            icon: isAlert
                                ? Icons.event_busy_rounded
                                : Icons.event_available_rounded,
                            message: isAlert
                                ? l10n.debtOverdueBanner(overdueCount)
                                : l10n.debtDueSoonBanner(totalDue),
                            isAlert: isAlert,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => (!hasDebtDue && hasFulizaDue)
                                    ? const FulizaScreen()
                                    : const DebtsScreen(),
                              ),
                            ),
                          ),
                        );
                      }

                      final backupState = ref.watch(backupReminderProvider);
                      final hasTxns =
                          ref.watch(hasAnyTransactionsProvider).valueOrNull ??
                              false;
                      if (backupState.shouldShow(hasTransactions: hasTxns)) {
                        final days = backupState.daysSinceLastBackup();
                        alerts.add(
                          _HomeAlertItem(
                            priority: 4,
                            icon: Icons.cloud_upload_outlined,
                            title: l10n.backupReminderTitle,
                            message: days == null
                                ? l10n.backupReminderNever
                                : l10n.backupReminderDaysAgo(days),
                            isAlert: false,
                            onDismiss: () => ref
                                .read(backupReminderProvider.notifier)
                                .dismiss(),
                            dismissTooltip: l10n.dismissBackupReminder,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DataPortabilityScreen(
                                  db: ref.read(dbProvider),
                                ),
                              ),
                            ),
                          ),
                        );
                      }

                      if (alerts.isEmpty) return const SizedBox.shrink();
                      alerts.sort((a, b) => a.priority.compareTo(b.priority));
                      final visible =
                          _alertsExpanded ? alerts : [alerts.first];
                      final extra = _alertsExpanded ? 0 : alerts.length - 1;

                      return Column(
                        children: [
                          for (final (i, alert) in visible.indexed)
                            HomeAlertBanner(
                              icon: alert.icon,
                              title: alert.title,
                              message: alert.message,
                              isAlert: alert.isAlert,
                              onTap: alert.onTap,
                              extraCount: i == 0 ? extra : 0,
                              onExpandExtras: (i == 0 && extra > 0)
                                  ? () =>
                                      setState(() => _alertsExpanded = true)
                                  : null,
                              onDismiss: alert.onDismiss,
                              dismissTooltip: alert.dismissTooltip,
                            ),
                        ],
                      );
                    },
                  ),
                  Consumer(
                    builder: (context, ref, _) {
                      final theme = Theme.of(context);
                      final overviewAsync =
                          ref.watch(overallBudgetOverviewProvider);
                      return overviewAsync.when(
                        data: (overview) {
                          if (overview == null) return const SizedBox.shrink();
                          final synthetic =
                              overview.toSyntheticBudgetWithProgress();
                          final statusColor = overview.isOverBudget
                              ? theme.colorScheme.error
                              : overview.progress >= 0.75
                                  ? theme.colorScheme.tertiary
                                  : theme.colorScheme.primary;
                          final barGradient = overview.isOverBudget
                              ? LinearGradient(
                                  colors: [
                                    theme.colorScheme.tertiary,
                                    theme.colorScheme.error,
                                  ],
                                )
                              : overview.progress >= 0.65
                                  ? LinearGradient(
                                      colors: [
                                        theme.colorScheme.primary,
                                        theme.colorScheme.tertiary,
                                      ],
                                    )
                                  : LinearGradient(
                                      colors: [
                                        theme.colorScheme.primary,
                                        Color.lerp(
                                          theme.colorScheme.primary,
                                          theme.colorScheme.tertiary,
                                          0.35,
                                        )!,
                                      ],
                                    );
                          return FadeSlideIn(
                            index: 2,
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 14, 16, 6),
                              child: Pressable(
                                haptic: true,
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => const BudgetsScreen()),
                                ),
                                child: Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 32,
                                              height: 32,
                                              decoration: BoxDecoration(
                                                color: statusColor.withValues(
                                                    alpha: 0.14),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Icon(
                                                Icons
                                                    .account_balance_wallet_rounded,
                                                size: 17,
                                                color: statusColor,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                l10n.overallBudget,
                                                style:
                                                    theme.textTheme.titleSmall,
                                              ),
                                            ),
                                            if (!overview.hasManualOverall)
                                              Container(
                                                margin: const EdgeInsets.only(
                                                    right: 4),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: theme.colorScheme
                                                      .surfaceContainerHighest,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          999),
                                                ),
                                                child: Text(
                                                  l10n.budgetCountLabel(
                                                      overview.budgetCount),
                                                  style: theme
                                                      .textTheme.labelSmall
                                                      ?.copyWith(
                                                    color: theme.colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                                ),
                                              ),
                                            Icon(
                                              Icons.chevron_right_rounded,
                                              size: 20,
                                              color: theme.colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Text.rich(
                                          TextSpan(
                                            children: [
                                              TextSpan(
                                                text: CurrencyFormatter
                                                    .formatAmount(
                                                  overview.effectiveSpent,
                                                  hidden: discreet,
                                                ),
                                                style: theme
                                                    .textTheme.bodyMedium
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  fontFeatures: const [
                                                    FontFeature
                                                        .tabularFigures()
                                                  ],
                                                ),
                                              ),
                                              TextSpan(
                                                text:
                                                    ' / ${CurrencyFormatter.formatAmount(overview.effectiveLimit, hidden: discreet)} (${overview.percentage.toStringAsFixed(1)}%)',
                                                style: theme
                                                    .textTheme.bodyMedium
                                                    ?.copyWith(
                                                  color: theme.colorScheme
                                                      .onSurfaceVariant,
                                                  fontFeatures: const [
                                                    FontFeature
                                                        .tabularFigures()
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        AnimatedProgressBar(
                                          value: overview.progress,
                                          color: statusColor,
                                          gradient: barGradient,
                                          minHeight: 8,
                                        ),
                                        if (synthetic != null) ...[
                                          const SizedBox(height: 8),
                                          BudgetPacingBadge(
                                            budget: synthetic,
                                            showDayProgress: true,
                                            hidden: discreet,
                                          ),
                                        ],
                                        if (overview.isOverAllocated) ...[
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.warning_amber_rounded,
                                                size: 15,
                                                color:
                                                    theme.colorScheme.error,
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  l10n.budgetsOverAllocatedBy(
                                                    CurrencyFormatter
                                                        .formatAmount(
                                                      overview
                                                          .overAllocatedAmount,
                                                      hidden: discreet,
                                                    ),
                                                  ),
                                                  style: theme
                                                      .textTheme.labelSmall
                                                      ?.copyWith(
                                                    color:
                                                        theme.colorScheme.error,
                                                    fontWeight: FontWeight.w600,
                                                    fontFeatures: const [
                                                      FontFeature
                                                          .tabularFigures()
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ] else if (!overview.hasManualOverall &&
                                            overview.unbudgetedSpentCents >
                                                0) ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            l10n.budgetsUnbudgetedExtra(
                                              CurrencyFormatter.formatAmount(
                                                overview.unbudgetedSpent,
                                                hidden: discreet,
                                              ),
                                            ),
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                              color: theme.colorScheme
                                                  .onSurfaceVariant,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures()
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                        loading: () => const SizedBox.shrink(),
                        error: (_, __) => const SizedBox.shrink(),
                      );
                    },
                  ),
                  Consumer(
                    builder: (context, ref, _) {
                      final theme = Theme.of(context);
                      final pinned =
                          ref.watch(pinnedBudgetsProvider).valueOrNull ??
                              const [];
                      if (pinned.isEmpty) return const SizedBox.shrink();

                      return FadeSlideIn(
                        index: 2,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.push_pin_rounded,
                                    size: 15,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    l10n.pinnedBudgets,
                                    style:
                                        theme.textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              for (final budget in pinned) ...[
                                Pressable(
                                  haptic: true,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => BudgetDetailScreen(
                                        budgetWithProgress: budget,
                                      ),
                                    ),
                                  ),
                                  child: Card(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 12,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  budget.name,
                                                  style: theme
                                                      .textTheme.titleSmall,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                '${budget.percentage.toStringAsFixed(0)}%',
                                                style: theme
                                                    .textTheme.labelMedium
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  color: budget.isOverBudget
                                                      ? theme.colorScheme.error
                                                      : budget.progress >= 0.75
                                                          ? theme.colorScheme
                                                              .tertiary
                                                          : theme.colorScheme
                                                              .primary,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures()
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${CurrencyFormatter.formatAmount(budget.spent, hidden: discreet)} / ${CurrencyFormatter.formatAmount(budget.amount, hidden: discreet)}',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: theme.colorScheme
                                                  .onSurfaceVariant,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures()
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          AnimatedProgressBar(
                                            value: budget.progress,
                                            color: budget.isOverBudget
                                                ? theme.colorScheme.error
                                                : budget.progress >= 0.75
                                                    ? theme.colorScheme.tertiary
                                                    : theme.colorScheme.primary,
                                            minHeight: 6,
                                          ),
                                          const SizedBox(height: 8),
                                          BudgetPacingBadge(
                                            budget: budget,
                                            hidden: discreet,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  Consumer(
                    builder: (context, ref, _) {
                      final theme = Theme.of(context);
                      final accountsAsync =
                          ref.watch(accountsWithBalanceProvider);
                      return accountsAsync.when(
                        data: (accounts) => accounts.isEmpty
                            ? const SizedBox.shrink()
                            : FadeSlideIn(
                                index: 2,
                                dy: 10,
                                child: Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(0, 10, 0, 10),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                            16, 0, 8, 8),
                                        child: Row(
                                          children: [
                                            Text(
                                              l10n.moreAccounts,
                                              style:
                                                  theme.textTheme.titleMedium,
                                            ),
                                            const Spacer(),
                                            TextButton(
                                              onPressed: () => Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      const AccountsScreen(),
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(l10n.seeAll),
                                                  const SizedBox(width: 2),
                                                  const Icon(
                                                    Icons.chevron_right_rounded,
                                                    size: 18,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      SingleChildScrollView(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 16),
                                        scrollDirection: Axis.horizontal,
                                        child: Row(
                                          children: accounts.map((a) {
                                            final isDefault = a.isDefault;
                                            final accountColor = parseHexColor(
                                              a.colorHex,
                                              fallback:
                                                  theme.colorScheme.primary,
                                            );
                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                  right: 10),
                                              child: Pressable(
                                                haptic: true,
                                                onTap: () => Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        AccountDetailScreen(
                                                            account: a),
                                                  ),
                                                ),
                                                child: Container(
                                                  width: 138,
                                                  padding:
                                                      const EdgeInsets.all(14),
                                                  decoration: BoxDecoration(
                                                    color: isDefault
                                                        ? accountColor
                                                            .withValues(
                                                                alpha: 0.14)
                                                        : theme.colorScheme
                                                            .surfaceContainerLow,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            18),
                                                    border: Border.all(
                                                      color: isDefault
                                                          ? accountColor
                                                              .withValues(
                                                                  alpha: 0.55)
                                                          : theme.colorScheme
                                                              .outlineVariant
                                                              .withValues(
                                                                  alpha: 0.65),
                                                      width:
                                                          isDefault ? 1.25 : 1,
                                                    ),
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      AccountBrandBadge
                                                          .fromAccount(
                                                        a,
                                                        size: 32,
                                                        borderRadius: 9,
                                                      ),
                                                      const SizedBox(
                                                          height: 12),
                                                      Text(
                                                        a.name,
                                                        style: theme.textTheme
                                                            .labelMedium
                                                            ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: theme
                                                              .colorScheme
                                                              .onSurfaceVariant,
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        CurrencyFormatter
                                                            .formatAmount(
                                                          a.balance,
                                                          hidden: discreet,
                                                          currency: a.currency,
                                                        ),
                                                        style: theme.textTheme
                                                            .titleSmall
                                                            ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          fontFeatures: const [
                                                            FontFeature
                                                                .tabularFigures()
                                                          ],
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                        loading: () => const SizedBox.shrink(),
                        error: (_, __) => const SizedBox.shrink(),
                      );
                    },
                  ),
                  monthTxnsAsync.when(
                    data: (txns) => FadeSlideIn(
                      index: 3,
                      child: CategoryPieChartSection(
                        transactions: txns,
                        onViewInsights: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const InsightsScreen(),
                          ),
                        ),
                      ),
                    ),
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                    child: Row(
                      children: [
                        Text(
                          l10n.recentTransactions,
                          style: theme.textTheme.titleMedium,
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () =>
                              ref.read(selectedTabProvider.notifier).state = 1,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(l10n.seeAll),
                              const SizedBox(width: 2),
                              const Icon(Icons.arrow_forward_rounded, size: 16),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            transactionsAsync.when(
              data: (txns) => txns.isEmpty
                  ? const SliverToBoxAdapter(child: _EmptyState())
                  : SliverList.builder(
                      itemCount: txns.length,
                      itemBuilder: (context, i) {
                        final t = txns[i];
                        final item = TransactionListItem(
                          key: ValueKey(t.id),
                          transaction: t,
                        );
                        if (i < 6) {
                          return FadeSlideIn(
                            key: ValueKey('fade-${t.id}'),
                            index: i,
                            dy: 10,
                            child: item,
                          );
                        }
                        return item;
                      },
                    ),
              loading: () => const SliverToBoxAdapter(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  ),
                ),
              ),
              error: (_, __) => SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 48,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.couldNotLoadTransactions,
                        style: Theme.of(context).textTheme.titleSmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      FilledButton.tonalIcon(
                        onPressed: () {
                          ref.invalidate(recentTransactionsProvider);
                          ref.invalidate(monthSummaryProvider);
                        },
                        icon: const Icon(Icons.refresh),
                        label: Text(l10n.retry),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SliverPadding(padding: EdgeInsets.only(bottom: 120)),
          ],
        ),
      ),
    );
  }
}

class _HomeAlertItem {
  const _HomeAlertItem({
    required this.priority,
    required this.icon,
    this.title,
    required this.message,
    required this.isAlert,
    required this.onTap,
    this.onDismiss,
    this.dismissTooltip,
  });

  final int priority;
  final IconData icon;
  final String? title;
  final String message;
  final bool isAlert;
  final VoidCallback onTap;
  final VoidCallback? onDismiss;
  final String? dismissTooltip;
}

class _EmptyState extends ConsumerWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return FadeSlideIn(
      index: 3,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Column(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer
                        .withValues(alpha: 0.55),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.receipt_long_rounded,
                    size: 32,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.noTransactionsYet,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.pasteOrAddHint,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: () =>
                          HomeFloatingActionButtons.pasteFromClipboard(
                        context,
                        ref,
                      ),
                      icon: const Icon(Icons.content_paste_rounded, size: 18),
                      label: Text(l10n.pasteMpesaSmsAction),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final picked = await showProviderPickerSheet(
                          context,
                          initialGroup: PaymentProviderGroup.bank,
                        );
                        if (!context.mounted || picked == null) return;
                        switch (picked) {
                          case PickedProvider(:final provider):
                            await showAddAccountDialog(
                              context,
                              initialProvider: provider,
                            );
                          case PickedCustom():
                            await showAddAccountDialog(context);
                        }
                      },
                      icon: const Icon(Icons.account_balance_rounded, size: 18),
                      label: Text(l10n.addBankQuick),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => const AddTransactionScreen(),
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(l10n.addManuallyQuick),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
