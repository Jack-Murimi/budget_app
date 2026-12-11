import '../models/budget_model.dart';

enum BudgetAlertLevel { warning80, exceeded100 }

class BudgetThresholdAlert {
  final BudgetWithProgress budget;
  final BudgetAlertLevel level;

  const BudgetThresholdAlert({
    required this.budget,
    required this.level,
  });
}

abstract final class BudgetAlertEvaluator {
  /// Returns active budgets that crossed 80% or 100% between [before] and
  /// [after], ordered with exceeded budgets before 80% warnings and specific
  /// category/multi-category budgets before the overall budget.
  static List<BudgetThresholdAlert> evaluateCrossedThresholds({
    required List<BudgetWithProgress> before,
    required List<BudgetWithProgress> after,
  }) {
    final beforeById = {for (final b in before) b.id: b};
    final alerts = <BudgetThresholdAlert>[];

    for (final curr in after) {
      final currAmount = curr.amountCents;
      final currSpent = curr.spentCents;
      if (curr.isArchived || currAmount <= 0) continue;
      final prev = beforeById[curr.id];
      final prevAmount = prev?.amountCents ?? 0;
      final prevSpent = prev?.spentCents ?? 0;

      final currExceeded = currSpent >= currAmount;
      final prevExceeded = prevAmount > 0 && prevSpent >= prevAmount;
      final currWarning = currSpent * 100 >= currAmount * 80;
      final prevWarning = prevAmount > 0 && prevSpent * 100 >= prevAmount * 80;

      if (currExceeded && !prevExceeded) {
        alerts.add(
          BudgetThresholdAlert(
            budget: curr,
            level: BudgetAlertLevel.exceeded100,
          ),
        );
      } else if (currWarning && !prevWarning) {
        alerts.add(
          BudgetThresholdAlert(
            budget: curr,
            level: BudgetAlertLevel.warning80,
          ),
        );
      }
    }

    alerts.sort((a, b) {
      if (a.level != b.level) {
        return a.level == BudgetAlertLevel.exceeded100 ? -1 : 1;
      }
      if (a.budget.isOverall != b.budget.isOverall) {
        return a.budget.isOverall ? 1 : -1;
      }
      return b.budget.percentage.compareTo(a.budget.percentage);
    });

    return alerts;
  }
}
