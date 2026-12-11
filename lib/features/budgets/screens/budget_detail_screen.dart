import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/converters/cents_converter.dart';
import '../../../l10n/app_localizations_en.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/utils/category_icon_helper.dart';
import '../../../shared/utils/color_utils.dart';
import '../../../shared/utils/currency_formatter.dart';
import '../../../shared/widgets/motion.dart';
import '../../categories/providers/category_providers.dart';
import '../models/budget_model.dart';
import '../providers/budget_providers.dart';
import '../utils/budget_period_helper.dart';
import '../widgets/budget_pacing_badge.dart';
import '../widgets/budget_period_history_card.dart';
import 'budgets_screen.dart';

class BudgetDetailScreen extends ConsumerWidget {
  final BudgetWithProgress budgetWithProgress;

  const BudgetDetailScreen({
    super.key,
    required this.budgetWithProgress,
  });

  static final AppLocalizations _fallbackL10n = AppLocalizationsEn();

  static String formatPeriodInfo(
    BudgetWithProgress bp, {
    DateTime? now,
    AppLocalizations? l10n,
  }) {
    final strings = l10n ?? _fallbackL10n;
    if (bp.remainingCents <= 0) {
      return strings.noRemainingBudget;
    }

    final current = now ?? DateTime.now();
    if (BudgetPeriodHelper.isUpcoming(bp.budget, now: current)) {
      final daysUntil =
          BudgetPeriodHelper.daysUntilStart(bp.budget, now: current);
      return strings.budgetStartsInDays(daysUntil);
    }

    final (_, end) = BudgetPeriodHelper.getPeriodWindow(bp.budget, current);
    if (!current.isBefore(end)) {
      return strings.periodEnded;
    }

    final remainingDays = BudgetPeriodHelper.daysRemaining(
      bp.budget,
      now: current,
    ).clamp(1, 999999);
    final recommendedDailyCents = bp.remainingCents ~/ remainingDays;
    final daily = CurrencyFormatter.formatCompact(
      CentsConverter.fromCents(recommendedDailyCents),
    );

    return strings.recommendedDaily(daily, remainingDays);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final dashboard = ref.watch(budgetsDashboardProvider).valueOrNull;
    final liveBudget = dashboard?.allBudgets
            .where((b) => b.id == budgetWithProgress.id)
            .firstOrNull ??
        budgetWithProgress;
    final contributionsAsync =
        ref.watch(budgetContributionsProvider(liveBudget.budget));
    final historyAsync =
        ref.watch(budgetPeriodHistoryProvider(liveBudget.budget));
    final isPinned = ref.watch(pinnedBudgetIdsProvider).contains(liveBudget.id);
    final canPin = !liveBudget.isOverall && !liveBudget.isArchived;

    final periodKey =
        (liveBudget.period == 'monthly' || liveBudget.period == 'weekly')
            ? liveBudget.period
            : 'custom';
    final periodOverview = liveBudget.isOverall && !liveBudget.isArchived
        ? dashboard?.overviewForPeriod(periodKey)
        : null;

    final progressColor = liveBudget.isOverBudget
        ? theme.colorScheme.error
        : liveBudget.progress >= 0.75
            ? theme.colorScheme.tertiary
            : theme.colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: Text(liveBudget.name),
        actions: [
          if (canPin)
            IconButton(
              icon: Icon(
                isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
              ),
              tooltip: isPinned ? l10n.unpinFromHome : l10n.pinToHome,
              onPressed: () {
                final ok = ref
                    .read(pinnedBudgetIdsProvider.notifier)
                    .toggle(liveBudget.id);
                ScaffoldMessenger.of(context)
                  ..clearSnackBars()
                  ..showSnackBar(
                    SnackBar(
                      content: Text(
                        !ok
                            ? l10n.maxPinnedBudgetsReached(
                                PinnedBudgetsNotifier.maxPinned,
                              )
                            : (isPinned
                                ? l10n.budgetUnpinnedFromHome
                                : l10n.budgetPinnedToHome),
                      ),
                    ),
                  );
              },
            ),
          IconButton(
            icon: Icon(
              liveBudget.isArchived
                  ? Icons.unarchive_outlined
                  : Icons.archive_outlined,
            ),
            onPressed: () async {
              final nextArchived = !liveBudget.isArchived;
              await ref
                  .read(budgetRepositoryProvider)
                  .archiveBudget(liveBudget.id, archive: nextArchived);
              if (nextArchived) {
                ref.read(pinnedBudgetIdsProvider.notifier).unpin(liveBudget.id);
              }
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      nextArchived
                          ? l10n.budgetArchived
                          : l10n.budgetUnarchived,
                    ),
                  ),
                );
              }
            },
            tooltip: liveBudget.isArchived
                ? l10n.unarchiveBudgetTooltip
                : l10n.archiveBudgetTooltip,
          ),
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () =>
                _showEditDialog(context, ref, liveBudget, dashboard),
            tooltip: l10n.editBudgetTooltip,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _showDeleteDialog(context, ref, liveBudget),
            tooltip: l10n.deleteBudgetTooltip,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          FadeSlideIn(
            child: Card(
              margin: const EdgeInsets.all(16),
              color: theme.colorScheme.surfaceContainerHigh,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: progressColor.withValues(alpha: 0.35),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '${CurrencyFormatter.format(liveBudget.spent)} / ${CurrencyFormatter.format(liveBudget.amount)}',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: progressColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${liveBudget.percentage.toStringAsFixed(0)}%',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: progressColor,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (liveBudget.rolloverAmount > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        l10n.rolloverIncludes(
                          CurrencyFormatter.format(liveBudget.rolloverAmount),
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    AnimatedProgressBar(
                      value: liveBudget.progress,
                      color: progressColor,
                      minHeight: 10,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      liveBudget.isOverBudget
                          ? l10n.overBudgetBy(
                              CurrencyFormatter.format(
                                liveBudget.overBudgetAmount,
                              ),
                            )
                          : l10n.amountRemaining(
                              CurrencyFormatter.format(liveBudget.remaining),
                            ),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: liveBudget.isOverBudget
                            ? theme.colorScheme.error
                            : theme.colorScheme.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      formatPeriodInfo(liveBudget, l10n: l10n),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    BudgetPacingBadge(
                      budget: liveBudget,
                      showDayProgress: true,
                      showEndedBadge: liveBudget.period == 'custom',
                    ),
                    if (periodOverview != null &&
                        periodOverview.categoryBudgets.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _DetailAllocationBox(overview: periodOverview),
                    ],
                    if (!liveBudget.isOverall &&
                        liveBudget.categories.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final cat in liveBudget.categories)
                            Chip(
                              visualDensity: VisualDensity.compact,
                              avatar: Icon(
                                CategoryIconHelper.resolveCategoryIcon(
                                  iconName: cat.icon,
                                  categoryName: cat.name,
                                  type: cat.transactionType,
                                ),
                                size: 16,
                                color: parseHexColor(
                                  cat.colorHex,
                                  fallback: theme.colorScheme.primary,
                                ),
                              ),
                              label: Text(cat.name),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (liveBudget.isMultiCategory &&
              liveBudget.categoryBreakdown.isNotEmpty)
            FadeSlideIn(
              index: 1,
              child: _CategoryBreakdownCard(budget: liveBudget),
            ),
          if (historyAsync.valueOrNull case final history? when history.isNotEmpty)
            FadeSlideIn(
              index: 2,
              child: BudgetPeriodHistoryCard(
                period: liveBudget.period,
                history: history,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              l10n.contributingTransactions,
              style: theme.textTheme.titleMedium,
            ),
          ),
          contributionsAsync.when(
            data: (contributions) {
              if (contributions.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      l10n.noExpensesInPeriodYet,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                );
              }

              return Column(
                children: [
                  for (final (i, c) in contributions.indexed)
                    FadeSlideIn(
                      index: i > 8 ? 8 : i,
                      dy: 10,
                      child: _ContributionTile(contribution: c),
                    ),
                ],
              );
            },
            loading: () => const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(16),
              child: Center(child: Text(l10n.errorLabel('$e'))),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showEditDialog(
    BuildContext context,
    WidgetRef ref,
    BudgetWithProgress current,
    BudgetsDashboardData? dashboard,
  ) async {
    var selectedCategories = List<Category>.of(current.categories);
    if (selectedCategories.isEmpty && current.categoryId != null) {
      final cat = await ref
          .read(categoryRepositoryProvider)
          .getCategoryById(current.categoryId!);
      if (cat != null) selectedCategories = [cat];
    }
    if (!context.mounted) return;

    final otherOverallPeriods = <String>{
      for (final o in dashboard?.activeOverviews ?? const <BudgetPeriodOverview>[])
        if (o.manualOverallBudgets.any((b) => b.id != current.id)) o.period,
    };

    final result = await showDialog<BudgetFormResult>(
      context: context,
      builder: (_) => BudgetFormDialog(
        existing: current,
        initialCategories: selectedCategories,
        existingActiveOverallPeriods: otherOverallPeriods,
      ),
    );
    if (result == null) return;

    await ref.read(budgetRepositoryProvider).updateBudget(
          result.companion,
          categoryIds: result.categoryIds,
          categoryCaps: result.categoryCaps,
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.budgetUpdated)),
    );
  }

  Future<void> _showDeleteDialog(
    BuildContext context,
    WidgetRef ref,
    BudgetWithProgress current,
  ) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteBudgetTitle),
        content: Text(l10n.deleteBudgetConfirm(current.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await ref.read(budgetRepositoryProvider).deleteBudget(current.id);
      ref.read(pinnedBudgetIdsProvider.notifier).unpin(current.id);
      if (!context.mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.budgetDeleted)),
      );
    }
  }
}

class _DetailAllocationBox extends StatelessWidget {
  final BudgetPeriodOverview overview;

  const _DetailAllocationBox({required this.overview});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final isOverAllocated = overview.isOverAllocated;
    final statusColor = isOverAllocated
        ? theme.colorScheme.error
        : overview.unallocatedCents == 0
            ? theme.colorScheme.primary
            : theme.colorScheme.onSurfaceVariant;
    final statusText = isOverAllocated
        ? l10n.budgetsOverAllocatedBy(
            CurrencyFormatter.format(overview.overAllocatedAmount),
          )
        : overview.unallocatedCents == 0
            ? l10n.budgetsFullyAllocated
            : l10n.budgetsUnallocatedAmount(
                CurrencyFormatter.format(overview.unallocatedAmount),
              );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isOverAllocated
            ? theme.colorScheme.errorContainer.withValues(alpha: 0.45)
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.budgetsAllocatedAcross(
              CurrencyFormatter.format(overview.allocatedAmount),
              overview.categoryBudgetCount,
            ),
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            statusText,
            style: theme.textTheme.bodySmall?.copyWith(
              color: statusColor,
              fontWeight: isOverAllocated ? FontWeight.w700 : FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContributionTile extends StatelessWidget {
  final BudgetTransactionContribution contribution;

  const _ContributionTile({required this.contribution});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final t = contribution.transaction;
    final isIncome = t.type == 'income';

    final subtitleParts = <String>[
      '${t.transactionDate.day}/${t.transactionDate.month}/${t.transactionDate.year}',
      if (contribution.isPartialSplit)
        l10n.budgetSplitContribution(
          CurrencyFormatter.format(contribution.fullTxnKes),
        ),
      if (contribution.isForeignCurrency)
        CurrencyFormatter.format(
          contribution.originalTotal,
          currency: contribution.currency,
        ),
    ];

    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: (isIncome ? theme.colorScheme.primary : theme.colorScheme.error)
              .withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          isIncome ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
          size: 18,
          color:
              isIncome ? theme.colorScheme.primary : theme.colorScheme.error,
        ),
      ),
      title: Text(
        t.header,
        style:
            theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        subtitleParts.join(' · '),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: Text(
        CurrencyFormatter.format(contribution.contributedKes),
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color:
              isIncome ? theme.colorScheme.primary : theme.colorScheme.error,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _CategoryBreakdownCard extends StatelessWidget {
  final BudgetWithProgress budget;

  const _CategoryBreakdownCard({required this.budget});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final slices = budget.categoryBreakdown;
    final totalSpentCents = budget.spentCents;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.categoryBreakdownTitle,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            if (totalSpentCents > 0) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: SizedBox(
                  height: 10,
                  child: Row(
                    children: [
                      for (final slice in slices)
                        if (slice.spentCents > 0)
                          Expanded(
                            flex: slice.spentCents.clamp(1, 1 << 30),
                            child: Container(
                              color: parseHexColor(
                                slice.category.colorHex,
                                fallback: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            for (final (i, slice) in slices.indexed) ...[
              if (i > 0) const SizedBox(height: 10),
              _BreakdownRow(
                slice: slice,
                budgetLimitCents: budget.amountCents,
                totalSpentCents: totalSpentCents,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  final BudgetCategoryBreakdown slice;
  final int budgetLimitCents;
  final int totalSpentCents;

  const _BreakdownRow({
    required this.slice,
    required this.budgetLimitCents,
    required this.totalSpentCents,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final catColor = parseHexColor(
      slice.category.colorHex,
      fallback: theme.colorScheme.primary,
    );
    final sharePercent = totalSpentCents > 0
        ? (slice.spentCents * 100 / totalSpentCents).round()
        : 0;
    final barValue = slice.hasCap
        ? slice.capProgress
        : (budgetLimitCents > 0
            ? (slice.spentCents / budgetLimitCents).clamp(0.0, 1.0)
            : 0.0);
    final barColor = slice.isOverCap ? theme.colorScheme.error : catColor;

    final subtitleParts = <String>[
      l10n.categoryTxnCount(slice.transactionCount),
      if (slice.hasCap)
        slice.isOverCap
            ? l10n.categoryCapExceeded(
                CurrencyFormatter.formatCompact(slice.overCapAmount),
              )
            : l10n.categoryCapLabel(
                CurrencyFormatter.formatCompact(slice.capAmount!),
              )
      else if (totalSpentCents > 0)
        l10n.categoryBreakdownShare(sharePercent),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: catColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                CategoryIconHelper.resolveCategoryIcon(
                  iconName: slice.category.icon,
                  categoryName: slice.category.name,
                  type: slice.category.transactionType,
                ),
                size: 16,
                color: catColor,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    slice.category.name,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitleParts.join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              slice.hasCap
                  ? '${CurrencyFormatter.formatCompact(slice.spent)} / ${CurrencyFormatter.formatCompact(slice.capAmount!)}'
                  : CurrencyFormatter.format(slice.spent),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: slice.isOverCap ? theme.colorScheme.error : null,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        AnimatedProgressBar(
          value: barValue,
          color: barColor,
          minHeight: 5,
        ),
      ],
    );
  }
}
