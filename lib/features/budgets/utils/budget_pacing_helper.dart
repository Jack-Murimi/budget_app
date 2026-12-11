import '../../../core/database/converters/cents_converter.dart';
import '../models/budget_model.dart';
import 'budget_period_helper.dart';

enum BudgetPaceStatus {
  onTrack,
  overPace,
  overBudget,
  upcoming,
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
    this.daysUntilStart = 0,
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
  final int daysUntilStart;

  double get safeDailyAmount => CentsConverter.fromCents(safeDailyCents);
  double get paceDeltaAbsAmount =>
      CentsConverter.fromCents(paceDeltaCents.abs());
}

/// Computes integer-cents daily safe-to-spend & elapsed-vs-budget pacing.
abstract final class BudgetPacingHelper {
  static int _calendarDaysBetween(DateTime from, DateTime to) =>
      DateTime.utc(to.year, to.month, to.day)
          .difference(DateTime.utc(from.year, from.month, from.day))
          .inDays;

  static BudgetPacingSummary evaluate(
    BudgetWithProgress bp, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final (start, end) = BudgetPeriodHelper.getPeriodWindow(bp.budget, current);
    final startDay = DateTime(start.year, start.month, start.day);
    final endDay = DateTime(end.year, end.month, end.day);

    final totalDays = _calendarDaysBetween(startDay, endDay).clamp(1, 999999);
    final totalCents = bp.amountCents;
    final spentCents = bp.spentCents;
    final remainingCents = totalCents - spentCents;

    if (today.isBefore(startDay)) {
      final daysUntilStart =
          _calendarDaysBetween(today, startDay).clamp(1, 999999);
      final safeDailyCents =
          remainingCents > 0 ? (remainingCents ~/ totalDays) : 0;
      return BudgetPacingSummary(
        totalDays: totalDays,
        elapsedDays: 0,
        remainingDays: totalDays,
        safeDailyCents: safeDailyCents,
        expectedSpentToDateCents: 0,
        paceDeltaCents: -spentCents,
        elapsedFraction: 0.0,
        status: remainingCents < 0
            ? BudgetPaceStatus.overBudget
            : BudgetPaceStatus.upcoming,
        daysUntilStart: daysUntilStart,
      );
    }

    final rawElapsed = _calendarDaysBetween(startDay, today) + 1;
    final elapsedDays = rawElapsed.clamp(1, totalDays);
    final remainingDays = _calendarDaysBetween(today, endDay).clamp(0, 999999);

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

  static BudgetPacingSummary? evaluateOverview(
    BudgetPeriodOverview overview, {
    DateTime? now,
  }) {
    final synthetic = overview.toSyntheticBudgetWithProgress();
    if (synthetic == null) return null;
    return evaluate(synthetic, now: now);
  }
}
