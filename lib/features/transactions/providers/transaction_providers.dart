import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/database/app_database.dart';
import '../../../shared/utils/cashflow_calculator.dart';
import '../../../shared/utils/currency_converter.dart';
import '../../../main.dart';
import '../../accounts/providers/account_providers.dart';
import '../../categories/providers/category_providers.dart';
import '../../recurring/providers/recurring_providers.dart';
import '../models/calendar_day_summary.dart';
import '../repositories/transaction_repository.dart';
import '../models/transaction_model.dart';

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.watch(dbProvider));
});

final recentTransactionsProvider = StreamProvider<List<TransactionModel>>((ref) {
  return ref.watch(transactionRepositoryProvider).watchRecent();
});

class MonthSummary {
  final double totalExpenses;
  final double totalIncome;
  final String month;

  const MonthSummary({
    required this.totalExpenses,
    required this.totalIncome,
    required this.month,
  });

  double get net => totalIncome - totalExpenses;
}

final monthSummaryProvider = FutureProvider<MonthSummary>((ref) async {
  final rowsFuture = ref.watch(currentMonthTransactionsProvider.future);
  final accountsFuture = ref.watch(allAccountsWithBalanceProvider.future);
  final ratesFuture = ref.watch(exchangeRatesProvider.future);
  final rows = await rowsFuture;
  final accounts = await accountsFuture;
  final rateRows = await ratesFuture;

  final rates = <String, int>{
    ...CurrencyConverter.defaultRatesScaled,
    for (final r in rateRows) r.currencyCode: r.rateToKesScaled,
  };
  final accountCurrencies = <int, String>{
    for (final a in accounts) a.id: a.currency,
  };

  final now = DateTime.now();
  final summary = CashflowCalculator.summarize(
    rows,
    accountCurrencies: accountCurrencies,
    ratesScaled: rates,
  );
  return MonthSummary(
    totalExpenses: summary.expenses,
    totalIncome: summary.income,
    month: DateFormat('MMMM yyyy').format(now),
  );
});

/// Action provider: insert a transaction and return its ID.
final insertTransactionProvider = Provider<Future<int> Function(TransactionsCompanion)>((ref) {
  final repo = ref.watch(transactionRepositoryProvider);
  return repo.insert;
});

final allTransactionsProvider = StreamProvider<List<TransactionModel>>((ref) {
  return ref.watch(transactionRepositoryProvider).watchAll();
});

final currentMonthTransactionsProvider =
    StreamProvider<List<TransactionModel>>((ref) {
  final repo = ref.watch(transactionRepositoryProvider);
  final now = DateTime.now();
  return repo.watchMonthSummary(year: now.year, month: now.month);
});

final transactionSearchQueryProvider = StateProvider<String>((ref) => '');
final transactionTypeFilterProvider = StateProvider<String>((ref) => 'all'); // 'all', 'expense', 'income', 'transfer'
final transactionCategoryFilterProvider = StateProvider<int?>((ref) => null);
final transactionDateRangeFilterProvider = StateProvider<String>((ref) => 'all'); // 'all', 'today', 'this_week', 'this_month'
final transactionAccountFilterProvider = StateProvider<int?>((ref) => null);

final filteredTransactionsProvider = Provider<AsyncValue<List<TransactionModel>>>((ref) {
  final allAsync = ref.watch(allTransactionsProvider);
  final query = ref.watch(transactionSearchQueryProvider).trim().toLowerCase();
  final type = ref.watch(transactionTypeFilterProvider);
  final categoryId = ref.watch(transactionCategoryFilterProvider);
  final categories = ref.watch(categoriesStreamProvider).valueOrNull ?? const [];
  final dateRange = ref.watch(transactionDateRangeFilterProvider);
  final accountId = ref.watch(transactionAccountFilterProvider);

  final matchingCategoryIds = categoryId == null
      ? null
      : <int>{
          categoryId,
          for (final c in categories)
            if (c.parentId == categoryId) c.id,
        };

  return allAsync.whenData((txns) {
    return txns.where((t) {
      if (query.isNotEmpty) {
        final matchesHeader = t.header.toLowerCase().contains(query);
        final matchesDesc = t.description.toLowerCase().contains(query);
        final matchesRef = t.mpesaRef?.toLowerCase().contains(query) ?? false;
        final matchesCounterparty = t.counterpartyName.toLowerCase().contains(query);
        if (!matchesHeader && !matchesDesc && !matchesRef && !matchesCounterparty) {
          return false;
        }
      }

      if (type != 'all' && t.type != type) {
        return false;
      }

      if (matchingCategoryIds != null) {
        final matchesParent = matchingCategoryIds.contains(t.categoryId);
        final matchesSplit =
            t.splits.any((s) => matchingCategoryIds.contains(s.categoryId));
        if (!matchesParent && !matchesSplit) {
          return false;
        }
      }

      if (accountId != null && t.accountId != accountId && t.toAccountId != accountId) {
        return false;
      }

      if (dateRange != 'all') {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        if (dateRange == 'today') {
          if (t.transactionDate.isBefore(today)) return false;
        } else if (dateRange == 'this_week') {
          final startOfWeek = today.subtract(Duration(days: today.weekday - 1));
          if (t.transactionDate.isBefore(startOfWeek)) return false;
        } else if (dateRange == 'this_month') {
          final startOfMonth = DateTime(now.year, now.month, 1);
          if (t.transactionDate.isBefore(startOfMonth)) return false;
        }
      }

      return true;
    }).toList();
  });
});

final calendarMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, 1);
});

final calendarMonthDataProvider = Provider<AsyncValue<CalendarMonthData>>((ref) {
  final month = ref.watch(calendarMonthProvider);
  final txnsAsync = ref.watch(allTransactionsProvider);
  final recurring = ref.watch(allRecurringProvider).valueOrNull ?? const [];
  final accountCurrencies = ref.watch(accountCurrencyMapProvider);
  final rates = ref.watch(exchangeRateMapProvider);
  return txnsAsync.whenData(
    (txns) => CalendarAggregator.aggregateMonth(
      month: month,
      transactions: txns,
      recurring: recurring,
      accountCurrencies: accountCurrencies,
      ratesScaled: rates,
    ),
  );
});

