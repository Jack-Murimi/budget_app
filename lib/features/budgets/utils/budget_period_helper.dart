import '../../../core/database/app_database.dart';

/// Shared DST-safe calendar date-window and remaining-days calculations.
abstract final class BudgetPeriodHelper {
  static int _calendarDaysBetween(DateTime from, DateTime to) =>
      DateTime.utc(to.year, to.month, to.day)
          .difference(DateTime.utc(from.year, from.month, from.day))
          .inDays;

  /// Returns the half-open `[start, end)` window for [budget] at [now].
  static (DateTime, DateTime) getPeriodWindow(Budget budget, DateTime now) {
    switch (budget.period) {
      case 'monthly':
        final start = DateTime(now.year, now.month, 1);
        final end = DateTime(now.year, now.month + 1, 1);
        return (start, end);
      case 'weekly':
        final weekday = now.weekday;
        final start = DateTime(now.year, now.month, now.day - (weekday - 1));
        final end = DateTime(start.year, start.month, start.day + 7);
        return (start, end);
      default:
        final start = DateTime(
          budget.startDate.year,
          budget.startDate.month,
          budget.startDate.day,
        );
        if (budget.endDate != null) {
          final exclusiveEnd = DateTime(
            budget.endDate!.year,
            budget.endDate!.month,
            budget.endDate!.day + 1,
          );
          final minEnd = DateTime(start.year, start.month, start.day + 1);
          return (start, exclusiveEnd.isBefore(minEnd) ? minEnd : exclusiveEnd);
        }
        return (start, DateTime(start.year, start.month, start.day + 30));
    }
  }

  /// Returns the immediately preceding `[start, end)` window for rollover
  /// calculation, or `null` for non-recurring custom budgets.
  static (DateTime, DateTime)? getPreviousPeriodWindow(
    Budget budget,
    DateTime now,
  ) {
    switch (budget.period) {
      case 'monthly':
        final start = DateTime(now.year, now.month - 1, 1);
        final end = DateTime(now.year, now.month, 1);
        return (start, end);
      case 'weekly':
        final weekday = now.weekday;
        final currentStart =
            DateTime(now.year, now.month, now.day - (weekday - 1));
        final prevStart = DateTime(
          currentStart.year,
          currentStart.month,
          currentStart.day - 7,
        );
        return (prevStart, currentStart);
      default:
        return null;
    }
  }

  static int totalDays(Budget budget, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final (start, end) = getPeriodWindow(budget, current);
    return _calendarDaysBetween(start, end).clamp(1, 999999);
  }

  static bool isUpcoming(Budget budget, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final (start, _) = getPeriodWindow(budget, current);
    final startDay = DateTime(start.year, start.month, start.day);
    return today.isBefore(startDay);
  }

  static bool isEnded(Budget budget, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final (_, end) = getPeriodWindow(budget, current);
    return !current.isBefore(end);
  }

  static int daysUntilStart(Budget budget, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final (start, _) = getPeriodWindow(budget, current);
    return _calendarDaysBetween(today, start).clamp(0, 999999);
  }

  /// Returns non-negative calendar days remaining in [budget]'s current window.
  /// For upcoming budgets whose start date is in the future, returns the full
  /// window length instead of inflating with pre-start days.
  static int daysRemaining(Budget budget, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final (start, end) = getPeriodWindow(budget, current);
    final startDay = DateTime(start.year, start.month, start.day);
    if (today.isBefore(startDay)) {
      return _calendarDaysBetween(startDay, end).clamp(0, 999999);
    }
    return _calendarDaysBetween(today, end).clamp(0, 999999);
  }
}
