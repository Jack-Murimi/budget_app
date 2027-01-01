import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/converters/cents_converter.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/utils/color_utils.dart';
import '../../../shared/utils/currency_formatter.dart';
import '../../../shared/utils/phosphor_icon_helper.dart';
import '../../../shared/widgets/motion.dart';
import '../../categories/widgets/multi_category_picker.dart';
import '../models/budget_model.dart';
import '../providers/budget_providers.dart';
import '../utils/budget_period_helper.dart';
import '../widgets/breeze_budget_widgets.dart';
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
    final p = BreezePalette.of(context);
    final dashboardAsync = ref.watch(budgetsDashboardProvider);
    final pinnedIds = ref.watch(pinnedBudgetIdsProvider);

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: p.line),
        ),
        title: Text(
          l10n.budgetsTitle,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: p.ink,
                letterSpacing: -0.3,
              ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: BreezeCircleIconButton(
              icon: _showArchived
                  ? PhosphorIconsRegular.trayArrowUp
                  : PhosphorIconsRegular.archive,
              active: _showArchived,
              tooltip: _showArchived ? l10n.showActive : l10n.showArchived,
              onPressed: () {
                HapticFeedback.selectionClick();
                setState(() => _showArchived = !_showArchived);
              },
            ),
          ),
        ],
      ),
      body: dashboardAsync.when(
        data: (dashboard) {
          if (_showArchived) {
            final archived = dashboard.archivedBudgets;
            return RefreshIndicator(
              color: p.primary,
              onRefresh: () async => ref.invalidate(budgetsDashboardProvider),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 108),
                children: [
                  if (archived.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: p.surface2,
                              shape: BoxShape.circle,
                              border: Border.all(color: p.line),
                            ),
                            child: Icon(
                              PhosphorIconsRegular.archive,
                              size: 28,
                              color: p.ink2,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            l10n.noArchivedBudgets,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: p.ink2),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: p.line),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (var i = 0; i < archived.length; i++) ...[
                            if (i > 0)
                              Divider(height: 1, thickness: 1, color: p.line),
                            _buildBudgetListRow(
                              archived[i],
                              p: p,
                              isArchivedView: true,
                            ),
                          ],
                        ],
                      ),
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

          final items = _buildActiveFeedItems(dashboard, pinnedIds, l10n, p);

          return RefreshIndicator(
            color: p.primary,
            onRefresh: () async => ref.invalidate(budgetsDashboardProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
              children: [
                for (final (i, item) in items.indexed)
                  FadeSlideIn(
                    key: item.key,
                    index: i,
                    child: Padding(
                      padding: EdgeInsets.only(bottom: item.bottomGap),
                      child: item.widget,
                    ),
                  ),
              ],
            ),
          );
        },
        loading: () => Center(
          child: CircularProgressIndicator(color: p.primary),
        ),
        error: (e, _) => Center(
          child: Text(l10n.errorLabel('$e'), style: TextStyle(color: p.ink2)),
        ),
      ),
      floatingActionButton: SizedBox(
        width: 56,
        height: 56,
        child: FloatingActionButton(
          onPressed: () {
            HapticFeedback.lightImpact();
            _showCreateDialog(dashboardAsync.valueOrNull);
          },
          backgroundColor: p.primary,
          foregroundColor: const Color(0xFF101112),
          elevation: 4,
          shape: const CircleBorder(),
          child: const Icon(PhosphorIconsBold.plus, size: 24),
        ),
      ),
    );
  }

  List<({Key key, Widget widget, double bottomGap})> _buildActiveFeedItems(
    BudgetsDashboardData dashboard,
    List<int> pinnedIds,
    AppLocalizations l10n,
    BreezePalette p,
  ) {
    final items = <({Key key, Widget widget, double bottomGap})>[];
    final showHeaders = dashboard.activeOverviews.length > 1;

    for (final overview in dashboard.activeOverviews) {
      if (showHeaders) {
        items.add((
          key: ValueKey('header-${overview.period}'),
          widget: _PeriodSectionHeader(
            label: _periodLabel(overview.period, l10n),
            countLabel: l10n.budgetCountLabel(overview.budgetCount),
          ),
          bottomGap: 8,
        ));
      }

      if (overview.period != 'custom') {
        // 1. Stitch 2-column summary stat tiles
        items.add((
          key: ValueKey('stats-${overview.period}'),
          widget: _buildStatTilesRow(overview, l10n, p),
          bottomGap: 14,
        ));

        // 2. Stitch Donut Ring Overview / Manual Overall Hero
        if (overview.hasSingleManualOverall) {
          final overall = overview.manualOverallBudgets.first;
          items.add((
            key: ValueKey('budget-${overall.id}'),
            widget: _buildManualOverallDonutCard(overall, overview, p),
            bottomGap: 18,
          ));
        } else {
          items.add((
            key: ValueKey('overview-${overview.period}'),
            widget: _buildPeriodDonutCard(overview, l10n, p),
            bottomGap: 18,
          ));
        }

        // Extra manual overall budgets (when >1 in same period)
        final extraOveralls = overview.hasMultipleManualOveralls
            ? overview.manualOverallBudgets
            : const <BudgetWithProgress>[];
        final rows = [...extraOveralls, ...overview.categoryBudgets];

        if (rows.isNotEmpty) {
          items.add((
            key: ValueKey('list-header-${overview.period}'),
            widget: _buildListSectionHeader(
              title: l10n.budgetsTitle,
              count: rows.length,
              actionLabel: l10n.createBudget,
              onAction: () => _showCreateDialog(dashboard),
              p: p,
              showAddAction: false,
            ),
            bottomGap: 10,
          ));
          items.add((
            key: ValueKey('list-card-${overview.period}'),
            widget: _buildGroupedLimitsCard(rows, pinnedIds, p),
            bottomGap: 20,
          ));
        }
      } else {
        if (overview.budgetCount >= 2) {
          items.add((
            key: const ValueKey('stats-custom'),
            widget: _buildStatTilesRow(overview, l10n, p),
            bottomGap: 14,
          ));
          items.add((
            key: const ValueKey('overview-custom'),
            widget: _buildPeriodDonutCard(overview, l10n, p),
            bottomGap: 18,
          ));
        }
        final customBudgets = [
          ...overview.manualOverallBudgets,
          ...overview.categoryBudgets,
        ];
        if (customBudgets.isNotEmpty) {
          items.add((
            key: const ValueKey('list-card-custom'),
            widget: _buildGroupedLimitsCard(
              customBudgets,
              pinnedIds,
              p,
              showOverallTitleWhenSingle: overview.budgetCount == 1,
            ),
            bottomGap: 20,
          ));
        }
      }
    }

    return items;
  }

  Widget _buildStatTilesRow(
    BudgetPeriodOverview overview,
    AppLocalizations l10n,
    BreezePalette p,
  ) {
    final isOver = overview.isOverBudget;
    final spentColor = isOver
        ? p.danger
        : overview.progress >= 0.75
            ? p.warning
            : p.primary;

    final synthetic = overview.toSyntheticBudgetWithProgress();
    final daysLeft = synthetic != null
        ? BudgetPeriodHelper.daysRemaining(synthetic.budget)
        : 0;
    final isEnded = synthetic != null
        ? BudgetPeriodHelper.isEnded(synthetic.budget)
        : false;

    final remainingAmount = CentsConverter.fromCents(overview.remainingCents);
    final remainingLabel =
        isOver ? l10n.pacingOverLimit : l10n.budgetsBudgetedLabel;
    final remainingValue = isOver
        ? CurrencyFormatter.format(overview.overBudgetAmount)
        : CurrencyFormatter.format(overview.effectiveLimit);
    final remainingFootLeft = isOver
        ? (isEnded ? l10n.budgetEndedBadge : l10n.daysCount(daysLeft))
        : l10n.amountLeft(CurrencyFormatter.formatCompact(remainingAmount));
    final remainingColor = isOver ? p.danger : p.success;
    final remainingProgress = isOver
        ? 1.0
        : (overview.effectiveLimitCents > 0
            ? (overview.remainingCents / overview.effectiveLimitCents)
                .clamp(0.0, 1.0)
            : 0.0);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        Expanded(
          child: BreezeStatTile(
            label: l10n.budgetsSpentLabel,
            badgeText: '${overview.percentage.toStringAsFixed(0)}%',
            badgeColor: spentColor,
            valueText: CurrencyFormatter.format(overview.effectiveSpent),
            footLeft: _periodLabel(overview.period, l10n),
            footRight: CurrencyFormatter.formatCompact(overview.effectiveLimit),
            progress: overview.progress,
            progressColor: spentColor,
            sparkPoints: isOver
                ? const [0.85, 0.65, 0.4, 0.15]
                : const [0.25, 0.4, 0.55, 0.7],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: BreezeStatTile(
            label: remainingLabel,
            badgeText: isEnded
                ? l10n.budgetEndedBadge
                : (isOver ? '!' : '${(remainingProgress * 100).round()}%'),
            badgeColor: remainingColor,
            valueText: remainingValue,
            footLeft: remainingFootLeft,
            footRight: l10n.budgetCountLabel(overview.budgetCount),
            progress: remainingProgress,
            progressColor: remainingColor,
            sparkPoints: isOver
                ? const [0.2, 0.45, 0.75, 0.9]
                : const [0.2, 0.35, 0.48, 0.6],
          ),
        ),
      ],
      ),
    );
  }

  Widget _buildManualOverallDonutCard(
    BudgetWithProgress overall,
    BudgetPeriodOverview overview,
    BreezePalette p,
  ) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final segments = _buildDonutSegments(overview, p);
    final customName = overall.name.trim();
    final showCustomName = customName.isNotEmpty &&
        customName.toLowerCase() != l10n.overallBudget.toLowerCase();
    final monthLabel = DateFormat('MMMM yyyy').format(DateTime.now());

    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(overall),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.overallBudget,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: p.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (showCustomName)
                          Text(
                            customName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: p.ink2,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    monthLabel,
                    style: theme.textTheme.labelSmall?.copyWith(color: p.ink2),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildDonutAndLegend(
                segments: segments,
                totalCents: overall.amountCents,
                centerAmount: CurrencyFormatter.formatCompact(overall.spent),
                centerSubtitle: '${overall.percentage.toStringAsFixed(0)}% used',
                subtitle:
                    '${CurrencyFormatter.format(overall.spent)} / ${CurrencyFormatter.format(overall.amount)}',
                p: p,
              ),
              const SizedBox(height: 14),
              BreezeProgressBar(
                value: overall.progress,
                color: _progressColor(p, overall),
                height: 7,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      overall.isOverBudget
                          ? l10n.overBudgetBy(
                              CurrencyFormatter.format(
                                overall.overBudgetAmount,
                              ),
                            )
                          : l10n.amountLeft(
                              CurrencyFormatter.format(overall.remaining),
                            ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: overall.isOverBudget ? p.danger : p.ink2,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  if (overall.rolloverAmount > 0)
                    BreezeStatusPill(
                      label: l10n.rolloverPlusBadge(
                        CurrencyFormatter.formatCompact(overall.rolloverAmount),
                      ),
                      color: p.primary,
                      backgroundColor: p.primarySoft,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              BudgetPacingBadge(
                budget: overall,
                showEndedBadge: overall.period == 'custom',
              ),
              if (overview.categoryBudgets.isNotEmpty ||
                  overview.hasOverlappingCategories) ...[
                const SizedBox(height: 12),
                _AllocationReconciliationBox(overview: overview),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPeriodDonutCard(
    BudgetPeriodOverview overview,
    AppLocalizations l10n,
    BreezePalette p,
  ) {
    final theme = Theme.of(context);
    final title = overview.period == 'custom'
        ? l10n.customBudgetsSummary
        : l10n.periodOverallTitle(_periodLabel(overview.period, l10n));
    final monthLabel = DateFormat('MMMM yyyy').format(DateTime.now());
    final segments = _buildDonutSegments(overview, p);
    final synthetic = overview.toSyntheticBudgetWithProgress();
    final progressColor = overview.isOverBudget
        ? p.danger
        : overview.progress >= 0.75
            ? p.warning
            : p.primary;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: p.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                monthLabel,
                style: theme.textTheme.labelSmall?.copyWith(color: p.ink2),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildDonutAndLegend(
            segments: segments,
            totalCents: overview.effectiveLimitCents,
            centerAmount:
                CurrencyFormatter.formatCompact(overview.effectiveSpent),
            centerSubtitle: '${overview.percentage.toStringAsFixed(0)}% used',
            subtitle: l10n.budgetCountLabel(overview.budgetCount),
            p: p,
          ),
          const SizedBox(height: 14),
          BreezeProgressBar(
            value: overview.progress,
            color: progressColor,
            height: 7,
          ),
          const SizedBox(height: 8),
          Text(
            overview.isOverBudget
                ? l10n.budgetExceededByLabel(
                    CurrencyFormatter.format(overview.overBudgetAmount),
                  )
                : l10n.amountLeft(
                    CurrencyFormatter.format(
                      CentsConverter.fromCents(overview.remainingCents),
                    ),
                  ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: overview.isOverBudget ? p.danger : p.ink2,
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: p.surface2,
                borderRadius: BorderRadius.circular(12),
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
                        color: p.ink2,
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
                        color: p.ink2,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<BreezeDonutSegment> _buildDonutSegments(
    BudgetPeriodOverview overview,
    BreezePalette p,
  ) {
    final palette = p.chartPalette;
    final candidates = overview.categoryBudgets.isNotEmpty
        ? overview.categoryBudgets
        : overview.manualOverallBudgets;
    final sorted = [...candidates]
      ..sort((a, b) => b.spentCents.compareTo(a.spentCents));

    final segments = <BreezeDonutSegment>[];
    for (var i = 0; i < sorted.length && i < 4; i++) {
      final b = sorted[i];
      if (b.spentCents <= 0) continue;
      segments.add(
        BreezeDonutSegment(
          label: b.name,
          cents: b.spentCents,
          formattedAmount: CurrencyFormatter.formatCompact(b.spent),
          color: palette[i % palette.length],
        ),
      );
    }
    return segments;
  }

  Widget _buildDonutAndLegend({
    required List<BreezeDonutSegment> segments,
    required int totalCents,
    required String centerAmount,
    required String centerSubtitle,
    required String subtitle,
    required BreezePalette p,
  }) {
    final theme = Theme.of(context);
    return Row(
      children: [
        BreezeDonutRing(
          segments: segments,
          totalCents: totalCents,
          centerAmount: centerAmount,
          centerSubtitle: centerSubtitle,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: p.ink2,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 10),
              if (segments.isEmpty)
                Text(
                  '—',
                  style: theme.textTheme.bodySmall?.copyWith(color: p.ink2),
                )
              else
                for (final seg in segments)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: seg.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            seg.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: p.ink,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          seg.formattedAmount,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: p.ink2,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildListSectionHeader({
    required String title,
    required int count,
    required String actionLabel,
    required VoidCallback onAction,
    required BreezePalette p,
    bool showAddAction = true,
  }) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            color: p.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: p.surface2,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '$count',
            style: theme.textTheme.labelSmall?.copyWith(
              color: p.ink2,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const Spacer(),
        if (showAddAction)
          TextButton.icon(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: p.primary,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(PhosphorIconsRegular.plus, size: 15),
            label: Text(actionLabel),
          ),
      ],
    );
  }

  Widget _buildGroupedLimitsCard(
    List<BudgetWithProgress> budgets,
    List<int> pinnedIds,
    BreezePalette p, {
    bool showOverallTitleWhenSingle = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < budgets.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: p.line),
            _buildBudgetListRow(
              budgets[i],
              p: p,
              isPinned: pinnedIds.contains(budgets[i].id),
              showOverallHeader:
                  showOverallTitleWhenSingle && budgets[i].isOverall,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBudgetListRow(
    BudgetWithProgress b, {
    required BreezePalette p,
    bool isPinned = false,
    bool isArchivedView = false,
    bool showOverallHeader = false,
  }) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final isOver = b.isOverBudget;
    final isEnded = BudgetPeriodHelper.isEnded(b.budget);
    final progressColor = _progressColor(p, b);
    final categoryColor = parseHexColor(
      b.categoryColorHex,
      fallback: b.isOverall ? progressColor : p.primary,
    );

    final statusLabel = isEnded
        ? l10n.budgetEndedBadge
        : isOver
            ? l10n.pacingOverLimit
            : (b.progress >= 0.75
                ? '${b.percentage.toStringAsFixed(0)}%'
                : l10n.pacingOnTrack);
    final statusColor = isEnded
        ? p.ink2
        : isOver
            ? p.danger
            : (b.progress >= 0.75 ? p.warning : p.success);
    final statusBg = isEnded
        ? p.surface2
        : isOver
            ? p.danger.withValues(alpha: 0.14)
            : (b.progress >= 0.75
                ? p.warning.withValues(alpha: 0.14)
                : p.primarySoft);

    final iconData = b.isOverall
        ? PhosphorIconsRegular.wallet
        : b.isMultiCategory
            ? PhosphorIconsRegular.stack
            : PhosphorIconHelper.resolveCategoryIcon(
                iconName: b.categoryIcon,
                categoryName: b.categoryName,
              );

    return InkWell(
      onTap: () => _openDetail(b),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: categoryColor.withValues(alpha: 0.15),
                  child: Icon(
                    iconData,
                    size: 20,
                    color: categoryColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              showOverallHeader ? l10n.overallBudget : b.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: p.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          BreezeStatusPill(
                            label: statusLabel,
                            color: statusColor,
                            backgroundColor: statusBg,
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        b.isOverall
                            ? l10n.overallBudgetAllExpenses
                            : (b.categorySummary.isNotEmpty
                                ? b.categorySummary
                                : _periodLabel(b.budget.period, l10n)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: p.ink2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (isArchivedView)
                  IconButton(
                    icon: const Icon(PhosphorIconsRegular.trayArrowUp, size: 20),
                    tooltip: l10n.unarchive,
                    color: p.primary,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _unarchiveBudget(b.id),
                  )
                else if (!b.isOverall)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      isPinned
                          ? PhosphorIconsFill.pushPin
                          : PhosphorIconsRegular.pushPin,
                      size: 18,
                      color: isPinned ? p.primary : p.ink2,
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
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${CurrencyFormatter.format(b.spent)} / ${CurrencyFormatter.format(b.amount)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: isOver ? p.danger : p.ink,
                      fontWeight: FontWeight.w600,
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
            if (b.period == 'custom' || b.rolloverAmount > 0) ...[
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (b.period == 'custom')
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          PhosphorIconsRegular.calendarBlank,
                          size: 13,
                          color: p.ink2,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _formatDateRange(b.budget),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: p.ink2,
                          ),
                        ),
                      ],
                    ),
                  if (b.rolloverAmount > 0)
                    Text(
                      l10n.rolloverPlusBadge(
                        CurrencyFormatter.format(b.rolloverAmount),
                      ),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: p.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            BreezeProgressBar(
              value: b.progress,
              color: progressColor,
              height: 6,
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
                color: isOver ? p.danger : p.ink2,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (!isArchivedView) ...[
              const SizedBox(height: 6),
              BudgetPacingBadge(
                budget: b,
                showEndedBadge: b.period == 'custom',
              ),
            ],
          ],
        ),
      ),
    );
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

  Color _progressColor(BreezePalette p, BudgetWithProgress b) {
    if (b.isOverBudget) return p.danger;
    if (b.progress >= 0.75) return p.warning;
    return p.primary;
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
      for (final o
          in dashboard?.activeOverviews ?? const <BudgetPeriodOverview>[])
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
    final p = BreezePalette.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 2, right: 2),
      child: Row(
        children: [
          Text(
            label.toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
              color: p.ink2,
            ),
          ),
          const Spacer(),
          Text(
            countLabel,
            style: theme.textTheme.labelSmall?.copyWith(color: p.ink2),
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
    final p = BreezePalette.of(context);
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final isOverAllocated = overview.isOverAllocated;
    final bgColor = isOverAllocated
        ? p.danger.withValues(alpha: 0.14)
        : p.surface2;

    final String statusText;
    final Color statusColor;
    if (isOverAllocated) {
      statusText = l10n.budgetsOverAllocatedBy(
        CurrencyFormatter.format(overview.overAllocatedAmount),
      );
      statusColor = p.danger;
    } else if (overview.unallocatedCents == 0) {
      statusText = l10n.budgetsFullyAllocated;
      statusColor = p.primary;
    } else {
      statusText = l10n.budgetsUnallocatedAmount(
        CurrencyFormatter.format(overview.unallocatedAmount),
      );
      statusColor = p.ink2;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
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
                color: p.ink,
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
                color: p.ink2,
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
                      icon: const Icon(PhosphorIconsRegular.calendar, size: 16),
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
                      icon: const Icon(PhosphorIconsRegular.calendarCheck,
                          size: 16),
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
                      icon: const Icon(PhosphorIconsRegular.x),
                      tooltip: l10n.useOverallBudget,
                      onPressed: () => setState(() {
                        _selectedCategories = [];
                        _categoryCaps.clear();
                      }),
                    )
                  : const Icon(PhosphorIconsRegular.caretRight),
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
                        PhosphorIconHelper.resolveCategoryIcon(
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
    final p = BreezePalette.of(context);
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
                  color: p.primarySoft,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.primary.withValues(alpha: 0.3)),
                ),
                child: Icon(
                  PhosphorIconsRegular.chartPieSlice,
                  size: 36,
                  color: p.primary,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                l10n.noBudgetsSetYet,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: p.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: p.primary,
                  foregroundColor: const Color(0xFF101112),
                  shape: const StadiumBorder(),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
                onPressed: onCreateBudget,
                icon: const Icon(PhosphorIconsBold.plus, size: 18),
                label: Text(
                  l10n.createBudget,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
