import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../../../shared/utils/currency_formatter.dart';
import '../models/budget_model.dart';
import '../utils/budget_pacing_helper.dart';

/// Compact daily safe-to-spend & pacing indicator for budget cards.
class BudgetPacingBadge extends StatelessWidget {
  const BudgetPacingBadge({
    super.key,
    required this.budget,
    this.now,
    this.showDayProgress = false,
    this.showEndedBadge = false,
    this.hidden = false,
  });

  final BudgetWithProgress budget;
  final DateTime? now;
  final bool showDayProgress;
  final bool showEndedBadge;
  final bool hidden;

  String _fmtCompact(double value) {
    if (hidden) {
      return CurrencyFormatter.formatAmount(value, hidden: true);
    }
    return CurrencyFormatter.formatCompact(value);
  }

  @override
  Widget build(BuildContext context) {
    final summary = BudgetPacingHelper.evaluate(budget, now: now);
    final l10n = context.l10n;
    final theme = Theme.of(context);

    if (summary.status == BudgetPaceStatus.ended) {
      if (!showEndedBadge) return const SizedBox.shrink();
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            l10n.budgetEndedBadge,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    final Color statusColor;
    final String statusText;
    switch (summary.status) {
      case BudgetPaceStatus.overBudget:
        statusColor = theme.colorScheme.error;
        statusText = l10n.pacingOverLimit;
      case BudgetPaceStatus.overPace:
        statusColor = theme.colorScheme.tertiary;
        statusText = l10n.pacingBehind(
          _fmtCompact(summary.paceDeltaAbsAmount),
        );
      case BudgetPaceStatus.onTrack:
        statusColor = theme.colorScheme.primary;
        statusText = summary.paceDeltaCents > 0
            ? l10n.pacingAhead(
                _fmtCompact(summary.paceDeltaAbsAmount),
              )
            : l10n.pacingOnTrack;
      case BudgetPaceStatus.upcoming:
        statusColor = theme.colorScheme.primary;
        statusText = l10n.budgetStartsInDays(summary.daysUntilStart);
      case BudgetPaceStatus.ended:
        return const SizedBox.shrink();
    }

    final safeDailyText = summary.safeDailyCents > 0
        ? l10n.pacingSafeDaily(_fmtCompact(summary.safeDailyAmount))
        : null;

    final leftItems = Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (safeDailyText != null)
          Text(
            safeDailyText,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            statusText,
            style: theme.textTheme.labelSmall?.copyWith(
              color: statusColor,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );

    if (!showDayProgress || summary.status == BudgetPaceStatus.upcoming) {
      return leftItems;
    }

    return Row(
      children: [
        Expanded(child: leftItems),
        const SizedBox(width: 8),
        Text(
          l10n.pacingTodayMarker(summary.elapsedDays, summary.totalDays),
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
