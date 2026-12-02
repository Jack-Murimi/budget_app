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
  });

  final BudgetWithProgress budget;
  final DateTime? now;
  final bool showDayProgress;

  @override
  Widget build(BuildContext context) {
    final summary = BudgetPacingHelper.evaluate(budget, now: now);
    if (summary.status == BudgetPaceStatus.ended) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final theme = Theme.of(context);

    final Color statusColor;
    final String statusText;
    switch (summary.status) {
      case BudgetPaceStatus.overBudget:
        statusColor = theme.colorScheme.error;
        statusText = l10n.pacingOverLimit;
      case BudgetPaceStatus.overPace:
        statusColor = theme.colorScheme.tertiary;
        statusText = l10n.pacingBehind(
          CurrencyFormatter.formatCompact(summary.paceDeltaAbsAmount),
        );
      case BudgetPaceStatus.onTrack:
        statusColor = theme.colorScheme.primary;
        statusText = summary.paceDeltaCents > 0
            ? l10n.pacingAhead(
                CurrencyFormatter.formatCompact(summary.paceDeltaAbsAmount),
              )
            : l10n.pacingOnTrack;
      case BudgetPaceStatus.ended:
        return const SizedBox.shrink();
    }

    final safeDailyText = summary.safeDailyCents > 0
        ? l10n.pacingSafeDaily(
            CurrencyFormatter.formatCompact(summary.safeDailyAmount),
          )
        : null;

    return Row(
      children: [
        if (safeDailyText != null) ...[
          Flexible(
            child: Text(
              safeDailyText,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
        ],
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
        if (showDayProgress) ...[
          const Spacer(),
          Text(
            l10n.pacingTodayMarker(summary.elapsedDays, summary.totalDays),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
