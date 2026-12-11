import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/converters/cents_converter.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/utils/category_icon_helper.dart';
import '../../../shared/utils/color_utils.dart';
import '../../../shared/utils/currency_formatter.dart';
import '../../../shared/widgets/motion.dart';
import '../../categories/widgets/multi_category_picker.dart';
import '../models/budget_model.dart';
import '../providers/budget_providers.dart';
import '../utils/budget_period_helper.dart';
import '../widgets/budget_pacing_badge.dart';
import 'budget_detail_screen.dart';

class BudgetsScreen extends ConsumerStatefulWidget {
  const BudgetsScreen({super.key});

  @override
  ConsumerState<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends ConsumerState<BudgetsScreen> {
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final dashboardAsync = ref.watch(budgetsDashboardProvider);
    final pinnedIds = ref.watch(pinnedBudgetIdsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.budgetsTitle),
        actions: [
          IconButton(
            icon: Icon(
              _showArchived
                  ? Icons.unarchive_rounded
                  : Icons.archive_outlined,
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() => _showArchived = !_showArchived);
            },
            tooltip: _showArchived ? l10n.showActive : l10n.showArchived,
          ),
        ],
      ),
      body: dashboardAsync.when(
        data: (dashboard) {
          if (_showArchived) {
            final archived = dashboard.archivedBudgets;
            return RefreshIndicator(
              onRefresh: () async => ref.invalidate(budgetsDashboardProvider),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 96, top: 4),
                children: [
                  if (archived.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        l10n.noArchivedBudgets,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                        textAlign: TextAlign.center,
                      ),
                    )
                  else
                    for (final (i, b) in archived.indexed)
                      FadeSlideIn(
                        key: ValueKey('archived-${b.id}'),
                        index: i,
                        child: b.isOverall
                            ? _buildManualOverallHeroCard(b)
                            : _buildCategoryBudgetCard(b),
                      ),
                ],
              ),
            );
          }

          if (dashboard.activeBudgets.isEmpty) {
            return _EmptyState(
              onCreateBudget: () => _showCreateDialog(dashboard),
            );
          }

          final items = _buildActiveFeedItems(dashboard, pinnedIds, l10n);

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(budgetsDashboardProvider),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 96, top: 4),
              children: [
                for (final (i, item) in items.indexed)
                  FadeSlideIn(
                    key: item.key,
                    index: i,
                    child: item.widget,
                  ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(l10n.errorLabel('$e'))),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          HapticFeedback.lightImpact();
          _showCreateDialog(dashboardAsync.valueOrNull);
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  List<({Key key, Widget widget})> _buildActiveFeedItems(
    BudgetsDashboardData dashboard,
    List<int> pinnedIds,
    AppLocalizations l10n,
  ) {
    final items = <({Key key, Widget widget})>[];
    final showHeaders = dashboard.activeOverviews.length > 1;

    for (final overview in dashboard.activeOverviews) {
      if (showHeaders) {
        items.add((
          key: ValueKey('header-${overview.period}'),
          widget: _PeriodSectionHeader(
            label: _periodLabel(overview.period, l10n),
            countLabel: l10n.budgetCountLabel(overview.budgetCount),
          ),
        ));
      }

      if (overview.period != 'custom') {
        if (overview.hasSingleManualOverall) {
          final overall = overview.manualOverallBudgets.first;
          items.add((
            key: ValueKey('budget-${overall.id}'),
            widget: _buildManualOverallHeroCard(overall, overview: overview),
          ));
        } else {
          items.add((
            key: ValueKey('overview-${overview.period}'),
            widget: _buildPeriodOverviewCard(overview),
          ));
          if (overview.hasMultipleManualOveralls) {
            for (final overall in overview.manualOverallBudgets) {
              items.add((
                key: ValueKey('budget-${overall.id}'),
                widget: _buildIndividualOverallCard(overall),
              ));
            }
          }
        }

        for (final b in overview.categoryBudgets) {
          items.add((
            key: ValueKey('budget-${b.id}'),
            widget: _buildCategoryBudgetCard(
              b,
              isPinned: pinnedIds.contains(b.id),
            ),
          ));
        }
      } else {
        if (overview.budgetCount >= 2) {
          items.add((
            key: const ValueKey('overview-custom'),
            widget: _buildPeriodOverviewCard(overview),
          ));
        }
        final customBudgets = [
          ...overview.manualOverallBudgets,
          ...overview.categoryBudgets,
        ];
        for (final b in customBudgets) {
          if (b.isOverall) {
            items.add((
              key: ValueKey('budget-${b.id}'),
              widget: _buildManualOverallHeroCard(
                b,
                overview: overview.budgetCount == 1 ? overview : null,
              ),
            ));
          } else {
            items.add((
              key: ValueKey('budget-${b.id}'),
              widget: _buildCategoryBudgetCard(
                b,
                isPinned: pinnedIds.contains(b.id),
              ),
            ));
          }
        }
      }
    }

    return items;
  }

  String _periodLabel(String period, AppLocalizations l10n) => switch (period) {
        'monthly' => l10n.monthly,
        'weekly' => l10n.weekly,
        _ => l10n.custom,
      };

  String _formatDateRange(Budget budget) {
    final fmt = DateFormat('d MMM');
    final (start, endExclusive) =
        BudgetPeriodHelper.getPeriodWindow(budget, DateTime.now());
    final inclusiveEnd = DateTime(
      endExclusive.year,
      endExclusive.month,
      endExclusive.day - 1,
    );
    return '${fmt.format(start)} – ${fmt.format(inclusiveEnd)}';
  }

  Color _progressColor(ThemeData theme, BudgetWithProgress b) {
    if (b.isOverBudget) return theme.colorScheme.error;
    if (b.progress >= 0.75) return theme.colorScheme.tertiary;
    return theme.colorScheme.primary;
  }

  Widget _buildManualOverallHeroCard(
    BudgetWithProgress b, {
    BudgetPeriodOverview? overview,
  }) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final isOver = b.isOverBudget;
    final progressColor = _progressColor(theme, b);
    final daysLeft = BudgetPeriodHelper.daysRemaining(b.budget);
    final isEnded = BudgetPeriodHelper.isEnded(b.budget);
    final customName = b.name.trim();
    final showCustomName = customName.isNotEmpty &&
        customName.toLowerCase() != l10n.overallBudget.toLowerCase();

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _openDetail(b),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: progressColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.account_balance_wallet_rounded,
                      size: 22,
                      color: progressColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.overallBudget,
                          style: theme.textTheme.titleMedium,
                        ),
                        if (showCustomName)
                          Text(
                            customName,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        const SizedBox(height: 2),
                        Text(
                          '${CurrencyFormatter.format(b.spent)} / ${CurrencyFormatter.format(b.amount)}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_showArchived)
                    IconButton(
                      icon: const Icon(Icons.unarchive_outlined),
                      tooltip: l10n.unarchive,
                      onPressed: () => _unarchiveBudget(b.id),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        isEnded
                            ? l10n.budgetEndedBadge
                            : l10n.daysCount(daysLeft),
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              if (b.period == 'custom') ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.date_range_outlined,
                      size: 13,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _formatDateRange(b.budget),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
              if (b.rolloverAmount > 0) ...[
                const SizedBox(height: 6),
                Text(
                  l10n.rolloverPlusBadge(
                    CurrencyFormatter.format(b.rolloverAmount),
                  ),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              AnimatedProgressBar(
                value: b.progress,
                color: progressColor,
                minHeight: 8,
              ),
              const SizedBox(height: 8),
              Text(
                isOver
                    ? l10n.overBudgetBy(
                        CurrencyFormatter.format(b.overBudgetAmount),
                      )
                    : l10n.amountLeft(CurrencyFormatter.format(b.remaining)),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: isOver
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 8),
              BudgetPacingBadge(
                budget: b,
                showEndedBadge: b.period == 'custom',
              ),
              if (overview != null &&
                  (overview.categoryBudgets.isNotEmpty ||
                      overview.hasOverlappingCategories)) ...[
                const SizedBox(height: 12),
                _AllocationReconciliationBox(overview: overview),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPeriodOverviewCard(BudgetPeriodOverview overview) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final isOver = overview.isOverBudget;
    final progressColor = isOver
        ? theme.colorScheme.error
        : overview.progress >= 0.75
            ? theme.colorScheme.tertiary
            : theme.colorScheme.primary;
    final title = overview.period == 'custom'
        ? l10n.customBudgetsSummary
        : l10n.periodOverallTitle(_periodLabel(overview.period, l10n));
    final synthetic = overview.toSyntheticBudgetWithProgress();

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: progressColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.pie_chart_outline_rounded,
                    size: 21,
                    color: progressColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        l10n.budgetCountLabel(overview.budgetCount),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: progressColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${overview.percentage.toStringAsFixed(0)}%',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: progressColor,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.budgetsSpentLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        CurrencyFormatter.format(overview.effectiveSpent),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        l10n.budgetsBudgetedLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        CurrencyFormatter.format(overview.effectiveLimit),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            AnimatedProgressBar(
              value: overview.progress,
              color: progressColor,
              minHeight: 8,
            ),
            const SizedBox(height: 8),
            Text(
              isOver
                  ? l10n.budgetExceededByLabel(
                      CurrencyFormatter.format(overview.overBudgetAmount),
                    )
                  : l10n.amountLeft(
                      CurrencyFormatter.format(
                        CentsConverter.fromCents(overview.remainingCents),
                      ),
                    ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: isOver
                    ? theme.colorScheme.error
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (synthetic != null) ...[
              const SizedBox(height: 8),
              BudgetPacingBadge(
                budget: synthetic,
                showEndedBadge: overview.period == 'custom',
              ),
            ],
            if (overview.hasManualOverall &&
                (overview.categoryBudgets.isNotEmpty ||
                    overview.hasOverlappingCategories)) ...[
              const SizedBox(height: 12),
              _AllocationReconciliationBox(overview: overview),
            ] else if ((!overview.hasManualOverall &&
                    overview.unbudgetedSpentCents > 0) ||
                overview.hasOverlappingCategories) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!overview.hasManualOverall &&
                        overview.unbudgetedSpentCents > 0)
                      Text(
                        l10n.budgetsIncludesUnbudgeted(
                          CurrencyFormatter.format(overview.unbudgetedSpent),
                          CurrencyFormatter.format(overview.allPeriodSpent),
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    if (!overview.hasManualOverall &&
                        overview.unbudgetedSpentCents > 0 &&
                        overview.hasOverlappingCategories)
                      const SizedBox(height: 4),
                    if (overview.hasOverlappingCategories)
                      Text(
                        l10n.budgetsOverlappingCategoriesHint,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildIndividualOverallCard(BudgetWithProgress b) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final isOver = b.isOverBudget;
    final progressColor = _progressColor(theme, b);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _openDetail(b),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: progressColor.withValues(alpha: 0.14),
                    child: Icon(
                      Icons.account_balance_wallet_rounded,
                      color: progressColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.name,
                          style: theme.textTheme.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          l10n.overallBudgetAllExpenses,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      l10n.budgetOverallTag,
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${CurrencyFormatter.format(b.spent)} / ${CurrencyFormatter.format(b.amount)}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Text(
                    '${b.percentage.toStringAsFixed(0)}%',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: progressColor,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              if (b.rolloverAmount > 0) ...[
                const SizedBox(height: 4),
                Text(
                  l10n.rolloverPlusBadge(
                    CurrencyFormatter.format(b.rolloverAmount),
                  ),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              AnimatedProgressBar(
                value: b.progress,
                color: progressColor,
                minHeight: 7,
              ),
              const SizedBox(height: 8),
              Text(
                isOver
                    ? l10n.overBudgetBy(
                        CurrencyFormatter.format(b.overBudgetAmount),
                      )
                    : l10n.amountLeft(CurrencyFormatter.format(b.remaining)),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: isOver
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 6),
              BudgetPacingBadge(
                budget: b,
                showEndedBadge: b.period == 'custom',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryBudgetCard(
    BudgetWithProgress b, {
    bool isPinned = false,
  }) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final isOver = b.isOverBudget;
    final progressColor = _progressColor(theme, b);
    final categoryColor = parseHexColor(
      b.categoryColorHex,
      fallback: theme.colorScheme.primary,
    );

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _openDetail(b),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: categoryColor.withValues(alpha: 0.15),
                    child: Icon(
                      b.isMultiCategory
                          ? Icons.layers_outlined
                          : CategoryIconHelper.resolveCategoryIcon(
                              iconName: b.categoryIcon,
                              categoryName: b.categoryName,
                            ),
                      color: categoryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.name,
                          style: theme.textTheme.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (b.categorySummary.isNotEmpty)
                          Text(
                            b.categorySummary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_showArchived)
                    IconButton(
                      icon: const Icon(Icons.unarchive_outlined),
                      tooltip: l10n.unarchive,
                      onPressed: () => _unarchiveBudget(b.id),
                    )
                  else ...[
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        isPinned
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        size: 20,
                        color: isPinned
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      tooltip: isPinned ? l10n.unpinFromHome : l10n.pinToHome,
                      onPressed: () {
                        final ok = ref
                            .read(pinnedBudgetIdsProvider.notifier)
                            .toggle(b.id);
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
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        _periodLabel(b.budget.period, l10n),
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  ],
                ],
              ),
              if (b.period == 'custom') ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.date_range_outlined,
                      size: 13,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _formatDateRange(b.budget),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${CurrencyFormatter.format(b.spent)} / ${CurrencyFormatter.format(b.amount)}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Text(
                    '${b.percentage.toStringAsFixed(0)}%',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: progressColor,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              if (b.rolloverAmount > 0) ...[
                const SizedBox(height: 4),
                Text(
                  l10n.rolloverPlusBadge(
                    CurrencyFormatter.format(b.rolloverAmount),
                  ),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              AnimatedProgressBar(
                value: b.progress,
                color: progressColor,
                minHeight: 7,
              ),
              const SizedBox(height: 8),
              Text(
                isOver
                    ? l10n.overBudgetBy(
                        CurrencyFormatter.format(b.overBudgetAmount),
                      )
                    : l10n.amountLeft(CurrencyFormatter.format(b.remaining)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: isOver
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 6),
              BudgetPacingBadge(
                budget: b,
                showEndedBadge: b.period == 'custom',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _unarchiveBudget(int id) async {
    await ref.read(budgetRepositoryProvider).archiveBudget(id, archive: false);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(context.l10n.budgetUnarchived)),
      );
  }

  void _openDetail(BudgetWithProgress b) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BudgetDetailScreen(budgetWithProgress: b),
      ),
    );
  }

  Future<void> _showCreateDialog(BudgetsDashboardData? dashboard) async {
    final activeOverallPeriods = <String>{
      for (final o in dashboard?.activeOverviews ?? const <BudgetPeriodOverview>[])
        if (o.hasManualOverall) o.period,
    };

    final result = await showDialog<BudgetFormResult>(
      context: context,
      builder: (_) => BudgetFormDialog(
        existingActiveOverallPeriods: activeOverallPeriods,
      ),
    );
    if (result == null) return;
    await ref.read(budgetRepositoryProvider).insertBudget(
          result.companion,
          categoryIds: result.categoryIds,
          categoryCaps: result.categoryCaps,
        );
    if (!mounted) return;
    if (_showArchived) {
      setState(() => _showArchived = false);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.budgetCreated)),
    );
  }
}

class _PeriodSectionHeader extends StatelessWidget {
  final String label;
  final String countLabel;

  const _PeriodSectionHeader({
    required this.label,
    required this.countLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 2),
      child: Row(
        children: [
          Text(
            label.toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const Spacer(),
          Text(
            countLabel,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _AllocationReconciliationBox extends StatelessWidget {
  final BudgetPeriodOverview overview;

  const _AllocationReconciliationBox({required this.overview});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final isOverAllocated = overview.isOverAllocated;
    final bgColor = isOverAllocated
        ? theme.colorScheme.errorContainer.withValues(alpha: 0.45)
        : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.55);

    final String statusText;
    final Color statusColor;
    if (isOverAllocated) {
      statusText = l10n.budgetsOverAllocatedBy(
        CurrencyFormatter.format(overview.overAllocatedAmount),
      );
      statusColor = theme.colorScheme.error;
    } else if (overview.unallocatedCents == 0) {
      statusText = l10n.budgetsFullyAllocated;
      statusColor = theme.colorScheme.primary;
    } else {
      statusText = l10n.budgetsUnallocatedAmount(
        CurrencyFormatter.format(overview.unallocatedAmount),
      );
      statusColor = theme.colorScheme.onSurfaceVariant;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (overview.categoryBudgets.isNotEmpty) ...[
            Text(
              l10n.budgetsAllocatedAcross(
                CurrencyFormatter.format(overview.allocatedAmount),
                overview.categoryBudgetCount,
              ),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface,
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
          if (overview.hasOverlappingCategories) ...[
            if (overview.categoryBudgets.isNotEmpty) const SizedBox(height: 4),
            Text(
              l10n.budgetsOverlappingCategoriesHint,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Shared create/edit budget dialog that owns and disposes its controllers.
class BudgetFormDialog extends StatefulWidget {
  final BudgetWithProgress? existing;
  final List<Category> initialCategories;
  final Set<String> existingActiveOverallPeriods;

  const BudgetFormDialog({
    super.key,
    this.existing,
    this.initialCategories = const [],
    this.existingActiveOverallPeriods = const {},
  });

  @override
  State<BudgetFormDialog> createState() => _BudgetFormDialogState();
}

class _BudgetFormDialogState extends State<BudgetFormDialog> {
  static String _formatEditableAmount(double value) {
    if (!value.isFinite) return '';
    final cents = CentsConverter.toCents(value);
    if (cents % 100 == 0) {
      return (cents ~/ 100).toString();
    }
    return (cents / 100.0).toStringAsFixed(2);
  }

  static double? _parseValidPositiveAmount(String raw) {
    final cleaned = raw.replaceAll(',', '').trim();
    if (cleaned.isEmpty) return null;
    final value = double.tryParse(cleaned);
    if (value == null || !value.isFinite) return null;
    if (value <= 0 || value > 1e11) return null;
    final cents = CentsConverter.toCents(value);
    if (cents <= 0) return null;
    return CentsConverter.fromCents(cents);
  }

  static DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  late final TextEditingController _nameCtrl = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _amountCtrl = TextEditingController(
    text: widget.existing != null
        ? _formatEditableAmount(widget.existing!.baseAmount)
        : '',
  );

  late String _period = widget.existing?.period ?? 'monthly';
  late List<Category> _selectedCategories = List.of(widget.initialCategories);
  late final Map<int, double?> _categoryCaps = {
    for (final b in widget.existing?.categoryBreakdown ??
        const <BudgetCategoryBreakdown>[])
      if (b.capAmount != null) b.category.id: b.capAmount,
  };
  late bool _rollover = widget.existing?.budget.rollover ?? false;
  late DateTime _customStart = _dateOnly(
    widget.existing?.budget.startDate ?? DateTime.now(),
  );
  late DateTime _customEnd = () {
    final existingEnd = widget.existing?.budget.endDate;
    if (existingEnd != null) {
      final normalized = _dateOnly(existingEnd);
      if (!normalized.isBefore(_customStart)) return normalized;
    }
    return DateTime(
      _customStart.year,
      _customStart.month,
      _customStart.day + 30,
    );
  }();

  String? _nameError;
  String? _amountError;
  String? _dateError;

  bool get _isEdit => widget.existing != null;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  void _syncCapsWithSelectedCategories() {
    final selectedIds = {for (final c in _selectedCategories) c.id};
    _categoryCaps.removeWhere((id, _) => !selectedIds.contains(id));
  }

  String _periodDisplayName(String period, AppLocalizations l10n) =>
      switch (period) {
        'monthly' => l10n.monthly,
        'weekly' => l10n.weekly,
        _ => l10n.custom,
      };

  Future<void> _editCategoryCap(Category cat) async {
    final existingCap = _categoryCaps[cat.id];
    final initialText =
        existingCap != null ? _formatEditableAmount(existingCap) : '';

    final updated = await showDialog<double?>(
      context: context,
      builder: (_) => _CategoryCapDialog(
        categoryName: cat.name,
        initialText: initialText,
        hasExistingCap: existingCap != null,
        parseAmount: _parseValidPositiveAmount,
      ),
    );
    if (!mounted || updated == null) return;
    setState(() {
      if (updated < 0) {
        _categoryCaps.remove(cat.id);
      } else {
        _categoryCaps[cat.id] = updated;
      }
    });
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _customStart,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      final normalized = _dateOnly(picked);
      setState(() {
        _customStart = normalized;
        if (_customEnd.isBefore(_customStart)) {
          _customEnd = _customStart;
        }
        _dateError = null;
      });
    }
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _customEnd.isBefore(_customStart) ? _customStart : _customEnd,
      firstDate: _customStart,
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _customEnd = _dateOnly(picked);
        _dateError = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final fmt = DateFormat('d MMM yyyy');

    final showDuplicateOverallHint = _selectedCategories.isEmpty &&
        widget.existingActiveOverallPeriods.contains(_period);

    final enteredAmount = _parseValidPositiveAmount(_amountCtrl.text);
    final capsTotalCents = _selectedCategories.length > 1
        ? _selectedCategories.fold<int>(0, (sum, cat) {
            final cap = _categoryCaps[cat.id];
            return sum + (cap != null ? CentsConverter.toCents(cap) : 0);
          })
        : 0;
    final showCapsExceedWarning = enteredAmount != null &&
        capsTotalCents > CentsConverter.toCents(enteredAmount);

    return AlertDialog(
      title: Text(_isEdit ? l10n.editBudget : l10n.createBudget),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameCtrl,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: l10n.nameRequired,
                border: const OutlineInputBorder(),
                errorText: _nameError,
                counterText: '',
              ),
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: l10n.budgetAmountRequired,
                border: const OutlineInputBorder(),
                errorText: _amountError,
              ),
              onChanged: (_) => setState(() => _amountError = null),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _period,
              decoration: InputDecoration(
                labelText: l10n.period,
                border: const OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem(value: 'monthly', child: Text(l10n.monthly)),
                DropdownMenuItem(value: 'weekly', child: Text(l10n.weekly)),
                DropdownMenuItem(value: 'custom', child: Text(l10n.custom)),
              ],
              onChanged: (v) {
                if (v != null) {
                  setState(() {
                    _period = v;
                    _dateError = null;
                  });
                }
              },
            ),
            if (_period == 'custom') ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickStartDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 16),
                      label: Text(l10n.startWithDate(fmt.format(_customStart))),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickEndDate,
                      icon: const Icon(Icons.event_outlined, size: 16),
                      label: Text(l10n.endWithDate(fmt.format(_customEnd))),
                    ),
                  ),
                ],
              ),
              if (_dateError != null) ...[
                const SizedBox(height: 6),
                Text(
                  _dateError!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ],
            const SizedBox(height: 16),
            ListTile(
              title: Text(l10n.categories),
              subtitle: Text(
                l10n.categoriesSelectedCount(_selectedCategories.length),
              ),
              trailing: _selectedCategories.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      tooltip: l10n.useOverallBudget,
                      onPressed: () => setState(() {
                        _selectedCategories = [];
                        _categoryCaps.clear();
                      }),
                    )
                  : const Icon(Icons.chevron_right),
              onTap: () async {
                final picked = await showMultiCategoryPicker(
                  context,
                  initialSelectedIds:
                      _selectedCategories.map((c) => c.id).toSet(),
                );
                if (picked != null && mounted) {
                  setState(() {
                    _selectedCategories = picked;
                    _syncCapsWithSelectedCategories();
                  });
                }
              },
            ),
            if (_selectedCategories.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final cat in _selectedCategories)
                    InputChip(
                      avatar: Icon(
                        CategoryIconHelper.resolveCategoryIcon(
                          iconName: cat.icon,
                          categoryName: cat.name,
                          type: cat.transactionType,
                        ),
                        size: 16,
                        color: parseHexColor(cat.colorHex),
                      ),
                      label: Text(
                        _selectedCategories.length > 1 &&
                                _categoryCaps[cat.id] != null
                            ? '${cat.name} · ${CurrencyFormatter.formatCompact(_categoryCaps[cat.id]!)}'
                            : cat.name,
                      ),
                      onPressed: _selectedCategories.length > 1
                          ? () => _editCategoryCap(cat)
                          : null,
                      onDeleted: () => setState(() {
                        _selectedCategories.removeWhere((c) => c.id == cat.id);
                        _syncCapsWithSelectedCategories();
                      }),
                    ),
                ],
              ),
            ],
            if (showDuplicateOverallHint) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer
                      .withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  l10n.budgetExistingOverallHint(
                    _periodDisplayName(_period, l10n),
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
            if (showCapsExceedWarning) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color:
                      theme.colorScheme.tertiaryContainer.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  l10n.budgetCapsExceedTotalWarning(
                    CurrencyFormatter.format(
                      CentsConverter.fromCents(capsTotalCents),
                    ),
                    CurrencyFormatter.format(enteredAmount),
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onTertiaryContainer,
                  ),
                ),
              ),
            ],
            if (_period != 'custom') ...[
              const SizedBox(height: 8),
              SwitchListTile(
                title: Text(l10n.rolloverRemainingBudget),
                subtitle: _isEdit ? Text(l10n.rolloverSubtitle) : null,
                value: _rollover,
                onChanged: (v) => setState(() => _rollover = v),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameCtrl.text.trim();
            final amount = _parseValidPositiveAmount(_amountCtrl.text);
            if (name.isEmpty) {
              setState(() => _nameError = l10n.budgetNameRequiredError);
              return;
            }
            if (amount == null) {
              setState(() => _amountError = l10n.errorValidAmount);
              return;
            }
            if (_period == 'custom' && _customEnd.isBefore(_customStart)) {
              setState(() => _dateError = l10n.budgetEndBeforeStartError);
              return;
            }

            final startDate = _period == 'custom'
                ? _customStart
                : (widget.existing?.budget.startDate ?? DateTime.now());
            final endDate = _period == 'custom' ? _customEnd : null;
            final rolloverFlag = _period == 'custom' ? false : _rollover;
            final categoryIds = _selectedCategories.map((c) => c.id).toList();
            final primaryCategoryId =
                categoryIds.isEmpty ? null : categoryIds.first;
            final capsToSave = categoryIds.length > 1
                ? {
                    for (final cid in categoryIds)
                      if (_categoryCaps[cid] != null) cid: _categoryCaps[cid],
                  }
                : const <int, double?>{};

            if (_isEdit) {
              Navigator.pop(
                context,
                BudgetFormResult(
                  companion: BudgetsCompanion(
                    id: Value(widget.existing!.id),
                    name: Value(name),
                    amount: Value(amount),
                    period: Value(_period),
                    categoryId: Value(primaryCategoryId),
                    startDate: Value(startDate),
                    endDate: Value(endDate),
                    rollover: Value(rolloverFlag),
                  ),
                  categoryIds: categoryIds,
                  categoryCaps: capsToSave,
                ),
              );
            } else {
              Navigator.pop(
                context,
                BudgetFormResult(
                  companion: BudgetsCompanion.insert(
                    name: name,
                    amount: amount,
                    period: Value(_period),
                    categoryId: Value(primaryCategoryId),
                    startDate: startDate,
                    endDate: Value(endDate),
                    rollover: Value(rolloverFlag),
                  ),
                  categoryIds: categoryIds,
                  categoryCaps: capsToSave,
                ),
              );
            }
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

class _CategoryCapDialog extends StatefulWidget {
  final String categoryName;
  final String initialText;
  final bool hasExistingCap;
  final double? Function(String) parseAmount;

  const _CategoryCapDialog({
    required this.categoryName,
    required this.initialText,
    required this.hasExistingCap,
    required this.parseAmount,
  });

  @override
  State<_CategoryCapDialog> createState() => _CategoryCapDialogState();
}

class _CategoryCapDialogState extends State<_CategoryCapDialog> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.initialText);
  String? _capError;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.setCategoryCapTitle(widget.categoryName)),
      content: TextField(
        controller: _ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: l10n.categoryCapOptional,
          prefixText: 'KES ',
          border: const OutlineInputBorder(),
          errorText: _capError,
        ),
        autofocus: true,
        onChanged: (_) {
          if (_capError != null) {
            setState(() => _capError = null);
          }
        },
      ),
      actions: [
        if (widget.hasExistingCap)
          TextButton(
            onPressed: () => Navigator.pop(context, -1.0),
            child: Text(l10n.clearCap),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            final raw = _ctrl.text.replaceAll(',', '').trim();
            if (raw.isEmpty) {
              Navigator.pop(context, -1.0);
              return;
            }
            final val = widget.parseAmount(raw);
            if (val == null) {
              setState(() => _capError = l10n.errorValidAmount);
              return;
            }
            Navigator.pop(context, val);
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onCreateBudget});

  final VoidCallback onCreateBudget;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return FadeSlideIn(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color:
                      theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.account_balance_wallet_rounded,
                  size: 38,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                l10n.noBudgetsSetYet,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: onCreateBudget,
                icon: const Icon(Icons.add_rounded),
                label: Text(l10n.createBudget),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
