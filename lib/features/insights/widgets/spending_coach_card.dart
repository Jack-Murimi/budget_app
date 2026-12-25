import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/database/converters/cents_converter.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/utils/currency_formatter.dart';
import '../../budgets/screens/budget_detail_screen.dart';
import '../../budgets/screens/budgets_screen.dart';
import '../../fuliza/screens/fuliza_screen.dart';
import '../../goals/screens/goals_screen.dart';
import '../../transactions/screens/transactions_screen.dart';
import '../services/spending_coach_engine.dart';

class SpendingCoachCard extends StatefulWidget {
  final SpendingCoachReport report;
  final bool hiddenBalances;

  const SpendingCoachCard({
    super.key,
    required this.report,
    this.hiddenBalances = false,
  });

  @override
  State<SpendingCoachCard> createState() => _SpendingCoachCardState();
}

class _SpendingCoachCardState extends State<SpendingCoachCard> {
  static const int _defaultVisibleCount = 3;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    if (report.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;

    final hasOverflow = report.insights.length > _defaultVisibleCount;
    final visible = (_expanded || !hasOverflow)
        ? report.insights
        : report.insights.take(_defaultVisibleCount).toList();
    final hiddenCount = report.insights.length - _defaultVisibleCount;
    final savingsRate = report.savingsRatePercent;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: scheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.insightsCoachTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (savingsRate != null) ...[
                  const SizedBox(width: 8),
                  _SavingsRateBadge(ratePercent: savingsRate),
                ],
              ],
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < visible.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 20,
                  color: scheme.outlineVariant.withValues(alpha: 0.45),
                ),
              _CoachingInsightRow(
                insight: visible[i],
                hiddenBalances: widget.hiddenBalances,
                onAction: visible[i].action == CoachingAction.none
                    ? null
                    : () => _handleAction(context, visible[i]),
              ),
            ],
            if (hasOverflow) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    setState(() => _expanded = !_expanded);
                  },
                  icon: Icon(
                    _expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _expanded
                        ? l10n.insightsShowFewerSuggestions
                        : l10n.insightsShowMoreSuggestions(hiddenCount),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _handleAction(BuildContext context, CoachingInsight insight) {
    HapticFeedback.selectionClick();
    final Widget? page = switch (insight.action) {
      CoachingAction.none => null,
      CoachingAction.openGoals => const GoalsScreen(),
      CoachingAction.openBudgets => const BudgetsScreen(),
      CoachingAction.openBudgetDetail => insight.budget != null
          ? BudgetDetailScreen(budgetWithProgress: insight.budget!)
          : const BudgetsScreen(),
      CoachingAction.openFuliza => const FulizaScreen(),
      CoachingAction.openTransactions => const TransactionsScreen(),
    };
    if (page == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
  }
}

class _SavingsRateBadge extends StatelessWidget {
  final int ratePercent;

  const _SavingsRateBadge({required this.ratePercent});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = ratePercent >= 20
        ? scheme.primary
        : ratePercent >= 10
            ? scheme.tertiary
            : scheme.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        context.l10n.insightsSavedRateBadge(ratePercent),
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _CoachingInsightRow extends StatelessWidget {
  final CoachingInsight insight;
  final bool hiddenBalances;
  final VoidCallback? onAction;

  const _CoachingInsightRow({
    required this.insight,
    required this.hiddenBalances,
    required this.onAction,
  });

  String _fmt(int cents) => CurrencyFormatter.formatAmount(
        CentsConverter.fromCents(cents),
        hidden: hiddenBalances,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;

    final color = switch (insight.severity) {
      CoachingSeverity.alert => scheme.error,
      CoachingSeverity.warning => scheme.tertiary,
      CoachingSeverity.tip => scheme.primary,
      CoachingSeverity.positive => scheme.primary,
    };

    final isSavingsTip = insight.type == CoachingInsightType.noSavingsWithSurplus ||
        insight.type == CoachingInsightType.noSavingsGoals ||
        insight.type == CoachingInsightType.noPeriodSavingsWithSurplus ||
        insight.type == CoachingInsightType.noPeriodSavings ||
        insight.type == CoachingInsightType.lowSavingsRate;

    final icon = switch (insight.severity) {
      CoachingSeverity.alert => Icons.error_outline_rounded,
      CoachingSeverity.warning => Icons.warning_amber_rounded,
      CoachingSeverity.tip =>
        isSavingsTip ? Icons.savings_outlined : Icons.lightbulb_outline_rounded,
      CoachingSeverity.positive => Icons.check_circle_outline_rounded,
    };

    final (title, body) = _localizedCopy(l10n);
    final ctaLabel = _ctaLabel(l10n);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          margin: const EdgeInsets.only(top: 1),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (onAction != null && ctaLabel != null) ...[
                const SizedBox(height: 4),
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: onAction,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          ctaLabel,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: color,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  (String, String) _localizedCopy(AppLocalizations l10n) =>
      switch (insight.type) {
        CoachingInsightType.spendingExceedsIncome => (
            l10n.insightsCoachDeficitTitle,
            l10n.insightsCoachDeficitBody(
              _fmt(insight.primaryCents),
              insight.percentage,
            ),
          ),
        CoachingInsightType.overBudget => (
            l10n.insightsCoachOverBudgetTitle(insight.label),
            insight.count > 1
                ? l10n.insightsCoachOverBudgetMultiBody(
                    _fmt(insight.primaryCents),
                    insight.percentage,
                    insight.count,
                  )
                : l10n.insightsCoachOverBudgetBody(
                    _fmt(insight.primaryCents),
                    insight.percentage,
                  ),
          ),
        CoachingInsightType.overCategoryCap => (
            l10n.insightsCoachOverCapTitle(insight.label),
            l10n.insightsCoachOverCapBody(_fmt(insight.primaryCents)),
          ),
        CoachingInsightType.activeFuliza => (
            l10n.insightsCoachFulizaTitle,
            l10n.insightsCoachFulizaBody(_fmt(insight.primaryCents)),
          ),
        CoachingInsightType.categorySpike => (
            l10n.insightsCoachCatSpikeTitle(
              insight.label,
              insight.percentage,
            ),
            l10n.insightsCoachCatSpikeBody(
              _fmt(insight.primaryCents),
              insight.label,
              _fmt(insight.secondaryCents),
            ),
          ),
        CoachingInsightType.categoryConcentration => (
            l10n.insightsCoachConcentrationTitle(
              insight.label,
              insight.percentage,
            ),
            l10n.insightsCoachConcentrationBody(
              _fmt(insight.primaryCents),
              insight.label,
            ),
          ),
        CoachingInsightType.noSavingsWithSurplus => (
            l10n.insightsCoachNoSavingsSurplusTitle,
            l10n.insightsCoachNoSavingsSurplusBody(
              _fmt(insight.secondaryCents),
              _fmt(insight.primaryCents),
            ),
          ),
        CoachingInsightType.noSavingsGoals => (
            l10n.insightsCoachNoGoalsTitle,
            l10n.insightsCoachNoGoalsBody,
          ),
        CoachingInsightType.noPeriodSavingsWithSurplus => (
            l10n.insightsCoachNoPeriodSavingsSurplusTitle,
            insight.label.isNotEmpty
                ? l10n.insightsCoachNoPeriodSavingsSurplusGoalBody(
                    _fmt(insight.primaryCents),
                    insight.label,
                  )
                : l10n.insightsCoachNoPeriodSavingsSurplusBody(
                    _fmt(insight.primaryCents),
                  ),
          ),
        CoachingInsightType.noPeriodSavings => (
            l10n.insightsCoachNoPeriodSavingsTitle,
            insight.label.isNotEmpty
                ? l10n.insightsCoachNoPeriodSavingsGoalBody(insight.label)
                : l10n.insightsCoachNoPeriodSavingsBody,
          ),
        CoachingInsightType.lowSavingsRate => (
            l10n.insightsCoachLowSavingsTitle(insight.percentage),
            l10n.insightsCoachLowSavingsBody(_fmt(insight.primaryCents)),
          ),
        CoachingInsightType.highFeeDrag => (
            l10n.insightsCoachFeeDragTitle(_fmt(insight.primaryCents)),
            insight.percentage > 0 && insight.count > 0
                ? l10n.insightsCoachFeeDragBody(
                    insight.percentage,
                    insight.count,
                  )
                : l10n.insightsCoachFeeDragSimpleBody,
          ),
        CoachingInsightType.overallSpendSpike => (
            l10n.insightsCoachSpendSpikeTitle(insight.percentage),
            l10n.insightsCoachSpendSpikeBody(_fmt(insight.primaryCents)),
          ),
        CoachingInsightType.uncategorizedSpend => (
            l10n.insightsCoachUncatTitle(insight.count),
            l10n.insightsCoachUncatBody(
              _fmt(insight.primaryCents),
              insight.percentage,
            ),
          ),
        CoachingInsightType.noActiveBudgets => (
            l10n.insightsCoachNoBudgetsTitle,
            l10n.insightsCoachNoBudgetsBody(_fmt(insight.primaryCents)),
          ),
        CoachingInsightType.strongSavingsRate => (
            l10n.insightsCoachStrongSavingsTitle(insight.percentage),
            l10n.insightsCoachStrongSavingsBody(_fmt(insight.primaryCents)),
          ),
        CoachingInsightType.spendingDown => (
            l10n.insightsCoachSpendDownTitle(insight.percentage),
            l10n.insightsCoachSpendDownBody(_fmt(insight.primaryCents)),
          ),
        CoachingInsightType.healthyFinances => (
            l10n.insightsCoachHealthyTitle,
            l10n.insightsCoachHealthyBody,
          ),
      };

  String? _ctaLabel(AppLocalizations l10n) => switch (insight.type) {
        CoachingInsightType.noSavingsWithSurplus ||
        CoachingInsightType.noSavingsGoals =>
          l10n.insightsActionStartSaving,
        CoachingInsightType.noPeriodSavingsWithSurplus ||
        CoachingInsightType.noPeriodSavings ||
        CoachingInsightType.lowSavingsRate ||
        CoachingInsightType.strongSavingsRate =>
          l10n.insightsActionAddSavings,
        CoachingInsightType.noActiveBudgets => l10n.insightsActionSetBudget,
        CoachingInsightType.spendingExceedsIncome ||
        CoachingInsightType.overBudget ||
        CoachingInsightType.overCategoryCap ||
        CoachingInsightType.categorySpike ||
        CoachingInsightType.categoryConcentration ||
        CoachingInsightType.overallSpendSpike =>
          l10n.insightsActionReviewBudget,
        CoachingInsightType.activeFuliza ||
        CoachingInsightType.highFeeDrag =>
          l10n.insightsActionViewFuliza,
        CoachingInsightType.uncategorizedSpend =>
          l10n.insightsActionReviewTxns,
        CoachingInsightType.spendingDown ||
        CoachingInsightType.healthyFinances =>
          null,
      };
}
