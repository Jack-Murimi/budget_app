import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../l10n/l10n.dart';
import '../../../shared/utils/currency_formatter.dart';
import '../models/budget_model.dart';

class BudgetPeriodHistoryCard extends StatelessWidget {
  const BudgetPeriodHistoryCard({
    super.key,
    required this.period,
    required this.history,
  });

  final String period;
  final List<BudgetPeriodSnapshot> history;

  String _formatPeriodLabel(BudgetPeriodSnapshot snap) {
    if (period == 'monthly') {
      return DateFormat('MMM yyyy').format(snap.start);
    }
    final inclusiveEnd = DateTime(
      snap.end.year,
      snap.end.month,
      snap.end.day - 1,
    );
    return '${DateFormat('d MMM').format(snap.start)} – ${DateFormat('d MMM').format(inclusiveEnd)}';
  }

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final l10n = context.l10n;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                Icons.history_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                l10n.budgetHistoryHeading,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final snap in history) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _formatPeriodLabel(snap),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        '${CurrencyFormatter.formatCompact(snap.spent)} / ${CurrencyFormatter.formatCompact(snap.budgeted)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: snap.isOverBudget
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        snap.isOverBudget
                            ? Icons.warning_amber_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 16,
                        color: snap.isOverBudget
                            ? theme.colorScheme.error
                            : theme.colorScheme.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: snap.progress,
                      minHeight: 6,
                      color: snap.isOverBudget
                          ? theme.colorScheme.error
                          : theme.colorScheme.primary,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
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
}
