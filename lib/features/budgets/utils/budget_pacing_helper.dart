import '../../../core/database/converters/cents_converter.dart';
import '../models/budget_model.dart';
import 'budget_period_helper.dart';

enum BudgetPaceStatus {
  onTrack,
  overPace,
  overBudget,
  ended,
}

class BudgetPacingSummary {
  const BudgetPacingSummary({
    required this.totalDays,
    required this.elapsedDays,
    required this.remainingDays,
    required this.safeDailyCents,
    required this.expectedSpentToDateCents,
    required this.paceDeltaCents,
    required this.elapsedFraction,
    required this.status,
  });

  final int totalDays;
  final int elapsedDays;
  final int remainingDays;
  final int safeDailyCents;
  final int expectedSpentToDateCents;

  /// `expectedSpentToDateCents - actualSpentCents` (`>= 0` means under/on pace).
  final int paceDeltaCents;
  final double elapsedFraction;
  final BudgetPaceStatus status;

  double get safeDailyAmount => CentsConverter.fromCents(safeDailyCents);
  double get paceDeltaAbsAmount =>
      CentsConverter.fromCents(paceDeltaCents.abs());
}

/// Computes integer-cents daily safe-to-spend & elapsed-vs-budget pacing.
abstract final class BudgetPacingHelper {
  static BudgetPacingSummary evaluate(
    BudgetWithProgress bp, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final (start, end) = BudgetPeriodHelper.getPeriodWindow(bp.budget, current);
    final startDay = DateTime(start.year, start.month, start.day);
    final endDay = DateTime(end.year, end.month, end.day);

    final totalDays = endDay.difference(startDay).inDays.clamp(1, 999999);
    final rawElapsed = today.difference(startDay).inDays + 1;
    final elapsedDays = rawElapsed.clamp(1, totalDays);
    final remainingDays = endDay.difference(today).inDays.clamp(0, 999999);

    final totalCents = CentsConverter.toCents(bp.amount);
    final spentCents = CentsConverter.toCents(bp.spent);
    final remainingCents = totalCents - spentCents;

    final safeDailyCents = (remainingDays > 0 && remainingCents > 0)
        ? (remainingCents ~/ remainingDays)
        : 0;

    final expectedSpentToDateCents = (totalCents * elapsedDays) ~/ totalDays;
    final paceDeltaCents = expectedSpentToDateCents - spentCents;
    final elapsedFraction = (elapsedDays / totalDays).clamp(0.0, 1.0);

    final BudgetPaceStatus status;
    if (!current.isBefore(end)) {
      status = BudgetPaceStatus.ended;
    } else if (remainingCents < 0) {
      status = BudgetPaceStatus.overBudget;
    } else if (paceDeltaCents < 0) {
      status = BudgetPaceStatus.overPace;
    } else {
      status = BudgetPaceStatus.onTrack;
    }

    return BudgetPacingSummary(
      totalDays: totalDays,
      elapsedDays: elapsedDays,
      remainingDays: remainingDays,
      safeDailyCents: safeDailyCents,
      expectedSpentToDateCents: expectedSpentToDateCents,
      paceDeltaCents: paceDeltaCents,
      elapsedFraction: elapsedFraction,
      status: status,
    );
  }
}
