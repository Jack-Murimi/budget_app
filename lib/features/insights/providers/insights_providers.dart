import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/converters/cents_converter.dart';
import '../../../shared/utils/cashflow_calculator.dart';
import '../../../shared/utils/currency_converter.dart';
import '../../accounts/models/account_model.dart';
import '../../accounts/providers/account_providers.dart';
import '../../budgets/models/budget_model.dart';
import '../../budgets/providers/budget_providers.dart';
import '../../categories/providers/category_providers.dart';
import '../../fuliza/providers/fuliza_providers.dart';
import '../../fuliza/repositories/fuliza_repository.dart';
import '../../goals/providers/goal_providers.dart';
import '../../transactions/models/transaction_model.dart';
import '../../transactions/providers/transaction_providers.dart';
import '../services/spending_coach_engine.dart';

enum InsightsPeriod { week, month, lastMonth, year, custom }

class DateRange {
  final DateTime start;
  final DateTime end;

  const DateRange(this.start, this.end);

  bool contains(DateTime date) => !date.isBefore(start) && date.isBefore(end);
}

final insightsPeriodProvider =
    StateProvider<InsightsPeriod>((ref) => InsightsPeriod.month);
final insightsCustomRangeProvider = StateProvider<DateRange?>((ref) => null);

final insightsRangeProvider = Provider<DateRange>((ref) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  switch (ref.watch(insightsPeriodProvider)) {
    case InsightsPeriod.week:
      return DateRange(today.subtract(Duration(days: today.weekday - 1)),
          today.add(const Duration(days: 1)));
    case InsightsPeriod.month:
      return DateRange(
          DateTime(now.year, now.month), DateTime(now.year, now.month + 1));
    case InsightsPeriod.lastMonth:
      return DateRange(
          DateTime(now.year, now.month - 1), DateTime(now.year, now.month));
    case InsightsPeriod.year:
      return DateRange(DateTime(now.year), DateTime(now.year + 1));
    case InsightsPeriod.custom:
      return ref.watch(insightsCustomRangeProvider) ??
          DateRange(
              DateTime(now.year, now.month), DateTime(now.year, now.month + 1));
  }
});

final insightsTransactionsProvider =
    Provider<AsyncValue<List<TransactionModel>>>((ref) {
  final range = ref.watch(insightsRangeProvider);
  return ref.watch(allTransactionsProvider).whenData(
        (items) => items
            .where((item) => range.contains(item.transactionDate))
            .toList(),
      );
});

class InsightsSummary {
  final double income;
  final double expenses;
  final double previousExpenses;
  final Map<DateTime, Cashflow> byDay;

  const InsightsSummary({
    required this.income,
    required this.expenses,
    required this.previousExpenses,
    required this.byDay,
  });

  double get net => income - expenses;
  double get expenseDelta => previousExpenses == 0
      ? 0
      : (expenses - previousExpenses) / previousExpenses;
}

class Cashflow {
  final double income;
  final double expenses;
  const Cashflow(this.income, this.expenses);
}

final insightsSummaryProvider = Provider<AsyncValue<InsightsSummary>>((ref) {
  final range = ref.watch(insightsRangeProvider);
  final accountCurrencies = ref.watch(accountCurrencyMapProvider);
  final rates = ref.watch(exchangeRateMapProvider);
  return ref.watch(allTransactionsProvider).whenData(
        (items) => buildInsightsSummary(
          items,
          range,
          accountCurrencies: accountCurrencies,
          ratesScaled: rates,
        ),
      );
});

final netWorthTrendProvider =
    Provider<AsyncValue<Map<DateTime, double>>>((ref) {
  final range = ref.watch(insightsRangeProvider);
  final accounts = ref.watch(accountsWithBalanceProvider);
  final transactions = ref.watch(allTransactionsProvider);
  final rates = ref.watch(exchangeRateMapProvider);
  return accounts.whenData((items) {
    final openingBalancesCentsByAccount = <int, int>{
      for (final item in items)
        if (!item.isArchived)
          item.id: CentsConverter.toCents(item.account.initialBalance),
    };
    final accountCurrencies = <int, String>{
      for (final item in items)
        if (!item.isArchived) item.id: item.currency,
    };
    final openingCents = openingBalancesCentsByAccount.values
        .fold<int>(0, (sum, c) => sum + c);
    final openingBalance = CentsConverter.fromCents(openingCents);
    return transactions
            .whenData(
              (rows) => buildNetWorthTrend(
                rows,
                range,
                openingBalance,
                openingBalancesCentsByAccount: openingBalancesCentsByAccount,
                accountCurrencies: accountCurrencies,
                ratesScaled: rates,
              ),
            )
            .valueOrNull ??
        const <DateTime, double>{};
  });
});

int _accountInflowCents(TransactionModel item) {
  final net = CentsConverter.toCents(item.amount) -
      CentsConverter.toCents(item.fulizaAmount);
  return net > 0 ? net : 0;
}

int _accountOutflowCents(TransactionModel item) {
  final rawOutflow = CentsConverter.toCents(item.amount) +
      CentsConverter.toCents(item.transactionCost) -
      CentsConverter.toCents(item.fulizaAmount);
  return rawOutflow > 0 ? rawOutflow : 0;
}

int _convertBetweenCurrencies({
  required int amountCents,
  required String fromCurrency,
  required String toCurrency,
  required Map<String, int> ratesScaled,
}) {
  final fromCode = fromCurrency.toUpperCase();
  final toCode = toCurrency.toUpperCase();
  if (fromCode == toCode) return amountCents;
  final kesCents = CurrencyConverter.convertToKesCents(
    amountCents: amountCents,
    currency: fromCode,
    ratesScaled: ratesScaled,
  );
  if (toCode == CurrencyConverter.baseCurrency) return kesCents;
  final toRate =
      ratesScaled[toCode] ?? CurrencyConverter.defaultRatesScaled[toCode];
  if (toRate == null || toRate <= 0) return kesCents;
  final numer = kesCents * CurrencyConverter.scale;
  if (numer >= 0) return (numer + (toRate ~/ 2)) ~/ toRate;
  return -((-numer + (toRate ~/ 2)) ~/ toRate);
}

Map<DateTime, double> buildNetWorthTrend(
  List<TransactionModel> items,
  DateRange range,
  double openingBalance, {
  Map<int, int>? openingBalancesCentsByAccount,
  Map<int, String>? accountCurrencies,
  Map<String, int> ratesScaled = CurrencyConverter.defaultRatesScaled,
}) {
  if (openingBalancesCentsByAccount != null) {
    final balancesByAccount = Map<int, int>.from(openingBalancesCentsByAccount);
    final dailyChangesByAccount = <DateTime, Map<int, int>>{};

    void addAccountDelta(DateTime date, int accountId, int deltaCents) {
      if (!balancesByAccount.containsKey(accountId) || deltaCents == 0) return;
      if (date.isBefore(range.start)) {
        balancesByAccount[accountId] =
            (balancesByAccount[accountId] ?? 0) + deltaCents;
      } else if (range.contains(date)) {
        final day = DateTime(date.year, date.month, date.day);
        final byAccount =
            dailyChangesByAccount.putIfAbsent(day, () => <int, int>{});
        byAccount[accountId] = (byAccount[accountId] ?? 0) + deltaCents;
      }
    }

    for (final item in items) {
      if (item.type == 'income') {
        final accountId = item.accountId;
        if (accountId != null) {
          addAccountDelta(
            item.transactionDate,
            accountId,
            _accountInflowCents(item),
          );
        }
      } else if (item.type == 'expense') {
        final accountId = item.accountId;
        if (accountId != null) {
          addAccountDelta(
            item.transactionDate,
            accountId,
            -_accountOutflowCents(item),
          );
        }
      } else if (item.type == 'transfer') {
        final fromId = item.accountId;
        if (fromId != null) {
          addAccountDelta(
            item.transactionDate,
            fromId,
            -(CentsConverter.toCents(item.amount) +
                CentsConverter.toCents(item.transactionCost)),
          );
        }
        final toId = item.toAccountId;
        if (toId != null) {
          final fromCurrency = fromId != null
              ? (accountCurrencies?[fromId] ?? CurrencyConverter.baseCurrency)
              : CurrencyConverter.baseCurrency;
          final toCurrency =
              accountCurrencies?[toId] ?? CurrencyConverter.baseCurrency;
          addAccountDelta(
            item.transactionDate,
            toId,
            _convertBetweenCurrencies(
              amountCents: CentsConverter.toCents(item.amount),
              fromCurrency: fromCurrency,
              toCurrency: toCurrency,
              ratesScaled: ratesScaled,
            ),
          );
        }
      }
    }

    final trend = <DateTime, double>{};
    for (var day = range.start;
        day.isBefore(range.end);
        day = DateTime(day.year, day.month, day.day + 1)) {
      final changes = dailyChangesByAccount[day];
      if (changes != null) {
        for (final entry in changes.entries) {
          balancesByAccount[entry.key] =
              (balancesByAccount[entry.key] ?? 0) + entry.value;
        }
      }
      var totalKesCents = 0;
      for (final entry in balancesByAccount.entries) {
        totalKesCents += CurrencyConverter.convertToKesCents(
          amountCents: entry.value,
          currency:
              accountCurrencies?[entry.key] ?? CurrencyConverter.baseCurrency,
          ratesScaled: ratesScaled,
        );
      }
      trend[day] = CentsConverter.fromCents(totalKesCents);
    }
    return trend;
  }

  var balanceCents = CentsConverter.toCents(openingBalance);
  final dailyChangesCents = <DateTime, int>{};
  for (final item in items) {
    if (item.accountId == null) continue;
    final changeCents = switch (item.type) {
      'income' => _accountInflowCents(item),
      'expense' => -_accountOutflowCents(item),
      'transfer' => -CentsConverter.toCents(item.transactionCost),
      _ => 0,
    };
    if (item.transactionDate.isBefore(range.start)) {
      balanceCents += changeCents;
    } else if (range.contains(item.transactionDate)) {
      final day = DateTime(item.transactionDate.year,
          item.transactionDate.month, item.transactionDate.day);
      dailyChangesCents[day] = (dailyChangesCents[day] ?? 0) + changeCents;
    }
  }
  final trend = <DateTime, double>{};
  for (var day = range.start;
      day.isBefore(range.end);
      day = DateTime(day.year, day.month, day.day + 1)) {
    balanceCents += dailyChangesCents[day] ?? 0;
    trend[day] = CentsConverter.fromCents(balanceCents);
  }
  return trend;
}

DateTime previousPeriodStart(DateRange range) {
  final start = range.start;
  final end = range.end;
  if (start.day == 1 && end == DateTime(start.year, start.month + 1, 1)) {
    return DateTime(start.year, start.month - 1, 1);
  }
  if (start.month == 1 &&
      start.day == 1 &&
      end == DateTime(start.year + 1, 1, 1)) {
    return DateTime(start.year - 1, 1, 1);
  }
  return start.subtract(end.difference(start));
}

InsightsSummary buildInsightsSummary(
  List<TransactionModel> items,
  DateRange range, {
  Map<int, String>? accountCurrencies,
  Map<String, int> ratesScaled = CurrencyConverter.defaultRatesScaled,
}) {
  var incomeCents = 0;
  var expensesCents = 0;
  var previousExpensesCents = 0;
  final dailyCents = <DateTime, List<int>>{};
  final previousStart = previousPeriodStart(range);
  for (final item in items) {
    if (range.contains(item.transactionDate)) {
      final day = DateTime(item.transactionDate.year,
          item.transactionDate.month, item.transactionDate.day);
      final totals = dailyCents.putIfAbsent(day, () => [0, 0]);
      if (item.type == 'income') {
        final amountCents = CashflowCalculator.toKesCents(
          CentsConverter.toCents(item.amount),
          accountId: item.accountId,
          accountCurrencies: accountCurrencies,
          ratesScaled: ratesScaled,
        );
        incomeCents += amountCents;
        totals[0] += amountCents;
      } else if (item.type == 'expense') {
        final expenseCents = CashflowCalculator.toKesCents(
          CashflowCalculator.expenseTotalCents(item),
          accountId: item.accountId,
          accountCurrencies: accountCurrencies,
          ratesScaled: ratesScaled,
        );
        expensesCents += expenseCents;
        totals[1] += expenseCents;
      }
    } else if (!item.transactionDate.isBefore(previousStart) &&
        item.transactionDate.isBefore(range.start) &&
        item.type == 'expense') {
      previousExpensesCents += CashflowCalculator.toKesCents(
        CashflowCalculator.expenseTotalCents(item),
        accountId: item.accountId,
        accountCurrencies: accountCurrencies,
        ratesScaled: ratesScaled,
      );
    }
  }
  return InsightsSummary(
    income: CentsConverter.fromCents(incomeCents),
    expenses: CentsConverter.fromCents(expensesCents),
    previousExpenses: CentsConverter.fromCents(previousExpensesCents),
    byDay: {
      for (final entry in dailyCents.entries)
        entry.key: Cashflow(
          CentsConverter.fromCents(entry.value[0]),
          CentsConverter.fromCents(entry.value[1]),
        )
    },
  );
}

class FeeDragSummary {
  final double mpesaFees;
  final double fulizaAccessFees;
  final double fulizaDailyFees;
  final double totalFees;
  final int feeTransactionCount;

  const FeeDragSummary({
    required this.mpesaFees,
    required this.fulizaAccessFees,
    required this.fulizaDailyFees,
    required this.totalFees,
    required this.feeTransactionCount,
  });
}

FeeDragSummary buildFeeDragSummary(
  List<TransactionModel> items,
  DateRange range, {
  List<FulizaRecord> fulizaRecords = const [],
  Map<int, String>? accountCurrencies,
  Map<String, int> ratesScaled = CurrencyConverter.defaultRatesScaled,
}) {
  var mpesaFeesCents = 0;
  var fulizaTxnFeesCents = 0;
  var feeTxnCount = 0;

  for (final item in items) {
    if (!range.contains(item.transactionDate) || item.excludeFromBudget) {
      continue;
    }
    final txnCostCents = CashflowCalculator.toKesCents(
      CentsConverter.toCents(item.transactionCost),
      accountId: item.accountId,
      accountCurrencies: accountCurrencies,
      ratesScaled: ratesScaled,
    );
    final fulizaFeeCents = CashflowCalculator.toKesCents(
      CentsConverter.toCents(item.fulizaFee),
      accountId: item.accountId,
      accountCurrencies: accountCurrencies,
      ratesScaled: ratesScaled,
    );
    if (txnCostCents > 0 || fulizaFeeCents > 0) {
      feeTxnCount++;
    }
    mpesaFeesCents += txnCostCents;
    fulizaTxnFeesCents += fulizaFeeCents;
  }

  final rangeFuliza = fulizaRecords
      .where((r) => range.contains(r.createdAt))
      .toList();
  final fulizaSummary = FulizaRepository.computeCostSummary(rangeFuliza);
  final fulizaAccessFromRecordsCents =
      CentsConverter.toCents(fulizaSummary.accessFees);
  final fulizaDailyCents =
      CentsConverter.toCents(fulizaSummary.impliedDailyFees);
  final effectiveAccessCents = fulizaAccessFromRecordsCents > fulizaTxnFeesCents
      ? fulizaAccessFromRecordsCents
      : fulizaTxnFeesCents;

  return FeeDragSummary(
    mpesaFees: CentsConverter.fromCents(mpesaFeesCents),
    fulizaAccessFees: CentsConverter.fromCents(effectiveAccessCents),
    fulizaDailyFees: CentsConverter.fromCents(fulizaDailyCents),
    totalFees: CentsConverter.fromCents(
      mpesaFeesCents + effectiveAccessCents + fulizaDailyCents,
    ),
    feeTransactionCount: feeTxnCount,
  );
}

final feeDragSummaryProvider = Provider<AsyncValue<FeeDragSummary>>((ref) {
  final range = ref.watch(insightsRangeProvider);
  final accountCurrencies = ref.watch(accountCurrencyMapProvider);
  final rates = ref.watch(exchangeRateMapProvider);
  final fulizaRecords =
      ref.watch(fulizaRecordsProvider).valueOrNull ?? const <FulizaRecord>[];
  return ref.watch(allTransactionsProvider).whenData(
        (items) => buildFeeDragSummary(
          items,
          range,
          fulizaRecords: fulizaRecords,
          accountCurrencies: accountCurrencies,
          ratesScaled: rates,
        ),
      );
});

final spendingCoachProvider = Provider<AsyncValue<SpendingCoachReport>>((ref) {
  final summaryAsync = ref.watch(insightsSummaryProvider);
  final txnsAsync = ref.watch(allTransactionsProvider);
  final range = ref.watch(insightsRangeProvider);
  final period = ref.watch(insightsPeriodProvider);
  final feeDrag = ref.watch(feeDragSummaryProvider).valueOrNull ??
      const FeeDragSummary(
        mpesaFees: 0,
        fulizaAccessFees: 0,
        fulizaDailyFees: 0,
        totalFees: 0,
        feeTransactionCount: 0,
      );
  final categories =
      ref.watch(categoriesStreamProvider).valueOrNull ?? const <Category>[];
  final activeBudgets = ref.watch(budgetsWithProgressProvider).valueOrNull ??
      const <BudgetWithProgress>[];
  final savingsGoals =
      ref.watch(savingsGoalsProvider).valueOrNull ?? const <SavingsGoal>[];
  final goalContributions =
      ref.watch(allGoalContributionsProvider).valueOrNull ??
          const <GoalContribution>[];
  final accounts = ref.watch(accountsWithBalanceProvider).valueOrNull ??
      const <AccountWithBalance>[];
  final latestFuliza = ref.watch(latestFulizaProvider).valueOrNull;
  final accountCurrencies = ref.watch(accountCurrencyMapProvider);
  final rates = ref.watch(exchangeRateMapProvider);

  return summaryAsync.whenData(
    (summary) => SpendingCoachEngine.analyze(
      allTransactions: txnsAsync.valueOrNull ?? const <TransactionModel>[],
      range: range,
      period: period,
      summary: summary,
      feeDrag: feeDrag,
      categories: categories,
      activeBudgets: activeBudgets,
      savingsGoals: savingsGoals,
      goalContributions: goalContributions,
      accounts: accounts,
      latestFuliza: latestFuliza,
      accountCurrencies: accountCurrencies,
      ratesScaled: rates,
    ),
  );
});
