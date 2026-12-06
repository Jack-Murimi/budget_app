import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/accounts/providers/account_providers.dart';
import 'package:budget_app/features/accounts/repositories/exchange_rate_repository.dart';
import 'package:budget_app/features/insights/providers/insights_providers.dart';
import 'package:budget_app/features/insights/screens/insights_screen.dart';
import 'package:budget_app/features/transactions/models/transaction_model.dart';
import 'package:budget_app/features/transactions/providers/transaction_providers.dart';
import 'package:budget_app/main.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {

  TransactionModel item(
    String type,
    double amount,
    DateTime date, {
    double cost = 0,
    double fulizaFee = 0,
  }) =>
      TransactionModel(
        id: amount.toInt(),
        header: type,
        amount: amount,
        transactionCost: cost,
        fulizaFee: fulizaFee,
        type: type,
        transactionDate: date,
        createdAt: date,
      );

  test('summarizes current and previous period cashflow including fees', () {
    final summary = buildInsightsSummary([
      item('income', 1000, DateTime(2026, 11, 4)),
      item('expense', 250, DateTime(2026, 11, 4), cost: 13, fulizaFee: 2),
      item('expense', 100, DateTime(2026, 10, 28), cost: 5),
      item('transfer', 500, DateTime(2026, 11, 5)),
    ], DateRange(DateTime(2026, 11), DateTime(2026, 12)));

    expect(summary.income, 1000);
    expect(summary.expenses, 265);
    expect(summary.previousExpenses, 105);
    expect(summary.net, 735);
  });

  test('uses calendar month boundary for previous period comparison', () {
    final summary = buildInsightsSummary([
      item('expense', 300, DateTime(2026, 3, 10)),
      item('expense', 200, DateTime(2026, 2, 14)),
      // Jan 30 must NOT be included when comparing March against February
      item('expense', 999, DateTime(2026, 1, 30)),
    ], DateRange(DateTime(2026, 3, 1), DateTime(2026, 4, 1)));

    expect(summary.expenses, 300);
    expect(summary.previousExpenses, 200);
    expect(summary.expenseDelta, closeTo(0.5, 1e-9));
  });

  test('builds net worth trend from account transactions', () {
    final date = DateTime(2026, 11, 1);
    final trend = buildNetWorthTrend([
      TransactionModel(
          id: 1,
          header: 'Pay',
          amount: 200,
          type: 'income',
          accountId: 1,
          transactionDate: date,
          createdAt: date),
      TransactionModel(
          id: 2,
          header: 'Food',
          amount: 50,
          type: 'expense',
          accountId: 1,
          transactionDate: date.add(const Duration(days: 1)),
          createdAt: date),
    ], DateRange(date, date.add(const Duration(days: 3))), 100);

    expect(trend[date], 300);
    expect(trend[date.add(const Duration(days: 1))], 250);
    expect(trend[date.add(const Duration(days: 2))], 250);
  });

  test('netWorthTrendProvider excludes archived accounts to match totalNetWorthProvider',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final activeAccId = await db.into(db.accounts).insert(
          AccountsCompanion.insert(
            name: 'Active Bank',
            initialBalance: const Value(1000.0),
          ),
        );
    final archivedAccId = await db.into(db.accounts).insert(
          AccountsCompanion.insert(
            name: 'Old Bank',
            initialBalance: const Value(500.0),
            isArchived: const Value(true),
          ),
        );
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Salary',
            amount: 250.0,
            type: const Value('income'),
            accountId: Value(activeAccId),
            transactionDate: today,
          ),
        );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Deposit',
            amount: 200.0,
            type: const Value('income'),
            accountId: Value(archivedAccId),
            transactionDate: today,
          ),
        );

    final container =
        ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    final sub = container.listen(netWorthTrendProvider, (_, __) {});
    addTearDown(sub.close);
    await container.read(accountsWithBalanceProvider.future);
    await container.read(allTransactionsProvider.future);
    await container.read(exchangeRatesProvider.future);

    final trend = container.read(netWorthTrendProvider).value!;
    final netWorth = container.read(totalNetWorthProvider).value!;
    expect(trend[today], 1250.0);
    expect(trend[today], netWorth);
  });

  test('netWorthTrendProvider aligns multi-currency, transfers, and Fuliza expenses with totalNetWorthProvider',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await ExchangeRateRepository(db).upsertRate(
      currencyCode: 'USD',
      rateToKes: 130.0,
    );

    final kesAccId = await db.into(db.accounts).insert(
          AccountsCompanion.insert(
            name: 'KES Wallet',
            initialBalance: const Value(5000.0),
          ),
        );
    final usdAccId = await db.into(db.accounts).insert(
          AccountsCompanion.insert(
            name: 'USD Wallet',
            currency: const Value('USD'),
            initialBalance: const Value(100.0),
          ),
        );
    final savingsId = await db.into(db.accounts).insert(
          AccountsCompanion.insert(
            name: 'Savings',
            initialBalance: const Value(1000.0),
          ),
        );

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Fuliza-funded expense on KES account: amount 400 + cost 10, fuliza 300, fulizaFee 15.
    // Account balance deduction is max(400 + 10 - 300, 0) = 110.
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Fuliza purchase',
            amount: 400.0,
            transactionCost: const Value(10.0),
            fulizaAmount: const Value(300.0),
            fulizaFee: const Value(15.0),
            type: const Value('expense'),
            accountId: Value(kesAccId),
            transactionDate: today,
          ),
        );
    // Transfer from KES Wallet to Savings with fee 20
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Move to savings',
            amount: 1000.0,
            transactionCost: const Value(20.0),
            type: const Value('transfer'),
            accountId: Value(kesAccId),
            toAccountId: Value(savingsId),
            transactionDate: today,
          ),
        );
    // USD income of $10 -> +1,300 KES
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'USD Gig',
            amount: 10.0,
            type: const Value('income'),
            accountId: Value(usdAccId),
            transactionDate: today,
          ),
        );

    final container =
        ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    final sub = container.listen(netWorthTrendProvider, (_, __) {});
    addTearDown(sub.close);
    await container.read(accountsWithBalanceProvider.future);
    await container.read(allTransactionsProvider.future);
    await container.read(exchangeRatesProvider.future);

    final trend = container.read(netWorthTrendProvider).value!;
    final netWorth = container.read(totalNetWorthProvider).value!;
    // KES Wallet: 5000 - 110 - 1020 = 3870
    // Savings: 1000 + 1000 = 2000
    // USD Wallet: (100 + 10) * 130 = 14300
    // Total = 20170
    expect(netWorth, 20170.0);
    expect(trend[today], netWorth);
  });

  test('buildInsightsSummary converts foreign currency account transactions to KES', () {
    final date = DateTime(2026, 11, 10);
    final summary = buildInsightsSummary(
      [
        TransactionModel(
          id: 1,
          header: 'USD Client',
          amount: 100,
          type: 'income',
          accountId: 2,
          transactionDate: date,
          createdAt: date,
        ),
        TransactionModel(
          id: 2,
          header: 'USD Tooling',
          amount: 10,
          type: 'expense',
          accountId: 2,
          transactionDate: date,
          createdAt: date,
        ),
        TransactionModel(
          id: 3,
          header: 'Local Lunch',
          amount: 500,
          type: 'expense',
          accountId: 1,
          transactionDate: date,
          createdAt: date,
        ),
      ],
      DateRange(DateTime(2026, 11, 1), DateTime(2026, 12, 1)),
      accountCurrencies: const {1: 'KES', 2: 'USD'},
      ratesScaled: const {'USD': 1300000},
    );

    expect(summary.income, 13000.0);
    expect(summary.expenses, 1800.0);
    expect(summary.net, 11200.0);
  });

  testWidgets('InsightsScreen displays 50% delta and opens Custom picker without crashing',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final now = DateTime.now();
    final thisMonthDay = DateTime(now.year, now.month, 1);
    final lastMonthDay = DateTime(now.year, now.month - 1, 10);

    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Prev expense',
            amount: 100.0,
            type: const Value('expense'),
            transactionDate: lastMonthDay,
          ),
        );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Curr expense',
            amount: 150.0,
            type: const Value('expense'),
            transactionDate: thisMonthDay,
          ),
        );

    final container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: InsightsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Up 50% from previous period'), findsOneWidget);

    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(DateRangePickerDialog), findsOneWidget);
  });

  test('aggregateCashflowBuckets aggregates weekly over >31d and monthly over >120d', () {
    final byDay = {
      DateTime(2026, 1, 5): const Cashflow(100, 40),
      DateTime(2026, 1, 6): const Cashflow(200, 60),
      DateTime(2026, 2, 10): const Cashflow(500, 120),
    };

    final weekly = aggregateCashflowBuckets(
      byDay,
      DateRange(DateTime(2026, 1, 1), DateTime(2026, 3, 15)),
    );
    expect(weekly.title, 'Weekly cashflow');
    expect(weekly.buckets.length, 2);
    expect(weekly.buckets.first.income, 300);
    expect(weekly.buckets.first.expenses, 100);

    final monthly = aggregateCashflowBuckets(
      byDay,
      DateRange(DateTime(2026, 1, 1), DateTime(2027, 1, 1)),
    );
    expect(monthly.title, 'Monthly cashflow');
    expect(monthly.buckets.length, 2);
    expect(monthly.buckets.first.label, 'Jan');
    expect(monthly.buckets.first.expenses, 100);
    expect(monthly.buckets.last.label, 'Feb');
  });

  testWidgets('InsightsScreen shows burn rate and rolls >5 categories into Other with KES values',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (var i = 1; i <= 7; i++) {
      final catId = await db.into(db.categories).insert(
        CategoriesCompanion.insert(name: 'Cat $i'),
      );
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Spend $i',
          amount: (100 * i).toDouble(),
          type: const Value('expense'),
          categoryId: Value(catId),
          transactionDate: today,
        ),
      );
    }

    final container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: InsightsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Avg daily spend:'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Other'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Other'), findsOneWidget);
    // Cat 1 (100) + Cat 2 (200) = KES 300.00 in Other (Cat 3 is also 300.00)
    expect(find.textContaining('KES 300.00'), findsNWidgets(2));
  });
}
