import '../../../core/database/converters/cents_converter.dart';
import '../../../shared/utils/cashflow_calculator.dart';
import '../../../shared/utils/currency_converter.dart';
import '../../recurring/models/recurring_model.dart';
import '../models/transaction_model.dart';

class CalendarDaySummary {
  const CalendarDaySummary({
    required this.date,
    required this.incomeCents,
    required this.expenseCents,
    required this.transactions,
    required this.upcomingBills,
  });

  final DateTime date;
  final int incomeCents;
  final int expenseCents;
  final List<TransactionModel> transactions;
  final List<RecurringModel> upcomingBills;

  double get income => CentsConverter.fromCents(incomeCents);
  double get expense => CentsConverter.fromCents(expenseCents);
  bool get hasActivity =>
      transactions.isNotEmpty || upcomingBills.isNotEmpty;
}

class CalendarMonthData {
  const CalendarMonthData({
    required this.monthStart,
    required this.totalIncomeCents,
    required this.totalExpenseCents,
    required this.days,
  });

  final DateTime monthStart;
  final int totalIncomeCents;
  final int totalExpenseCents;
  final Map<DateTime, CalendarDaySummary> days;

  double get totalIncome => CentsConverter.fromCents(totalIncomeCents);
  double get totalExpense => CentsConverter.fromCents(totalExpenseCents);
  double get net => CentsConverter.fromCents(totalIncomeCents - totalExpenseCents);
}

/// Aggregates transactions and upcoming recurring bills into per-day buckets
/// for a given calendar month using integer-cents [CashflowCalculator] rules.
abstract final class CalendarAggregator {
  static DateTime dayKey(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static CalendarMonthData aggregateMonth({
    required DateTime month,
    required List<TransactionModel> transactions,
    required List<RecurringModel> recurring,
    Map<int, String>? accountCurrencies,
    Map<String, int> ratesScaled = CurrencyConverter.defaultRatesScaled,
  }) {
    final monthStart = DateTime(month.year, month.month, 1);
    final monthEnd = DateTime(month.year, month.month + 1, 1);

    final txnsByDay = <DateTime, List<TransactionModel>>{};
    for (final txn in transactions) {
      final dt = txn.transactionDate;
      if (dt.isBefore(monthStart) || !dt.isBefore(monthEnd)) continue;
      txnsByDay.putIfAbsent(dayKey(dt), () => []).add(txn);
    }

    final billsByDay = <DateTime, List<RecurringModel>>{};
    for (final bill in recurring) {
      if (!bill.isActive) continue;
      final due = bill.nextDueDate;
      if (due.isBefore(monthStart) || !due.isBefore(monthEnd)) continue;
      billsByDay.putIfAbsent(dayKey(due), () => []).add(bill);
    }

    final allDays = <DateTime>{...txnsByDay.keys, ...billsByDay.keys};
    final days = <DateTime, CalendarDaySummary>{};
    var totalIncomeCents = 0;
    var totalExpenseCents = 0;

    for (final day in allDays) {
      final dayTxns = txnsByDay[day] ?? const <TransactionModel>[];
      final dayBills = billsByDay[day] ?? const <RecurringModel>[];
      final cashflow = CashflowCalculator.summarize(
        dayTxns,
        accountCurrencies: accountCurrencies,
        ratesScaled: ratesScaled,
      );
      final incomeCents = CentsConverter.toCents(cashflow.income);
      final expenseCents = CentsConverter.toCents(cashflow.expenses);
      totalIncomeCents += incomeCents;
      totalExpenseCents += expenseCents;
      days[day] = CalendarDaySummary(
        date: day,
        incomeCents: incomeCents,
        expenseCents: expenseCents,
        transactions: dayTxns,
        upcomingBills: dayBills,
      );
    }

    return CalendarMonthData(
      monthStart: monthStart,
      totalIncomeCents: totalIncomeCents,
      totalExpenseCents: totalExpenseCents,
      days: days,
    );
  }
}
