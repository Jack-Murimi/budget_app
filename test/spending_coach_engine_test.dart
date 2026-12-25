import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/accounts/models/account_model.dart';
import 'package:budget_app/features/budgets/models/budget_model.dart';
import 'package:budget_app/features/goals/screens/goals_screen.dart';
import 'package:budget_app/features/insights/providers/insights_providers.dart';
import 'package:budget_app/features/insights/screens/insights_screen.dart';
import 'package:budget_app/features/insights/services/spending_coach_engine.dart';
import 'package:budget_app/features/transactions/models/transaction_model.dart';
import 'package:budget_app/l10n/app_localizations.dart';
import 'package:budget_app/main.dart';
import 'package:budget_app/shared/providers/discreet_mode_provider.dart';
import 'package:budget_app/shared/providers/theme_provider.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final monthRange = DateRange(DateTime(2026, 12, 1), DateTime(2027, 1, 1));
  final lastMonthRange = DateRange(DateTime(2026, 11, 1), DateTime(2026, 12, 1));
  final nowMidMonth = DateTime(2026, 12, 10);

  const emptyFees = FeeDragSummary(
    mpesaFees: 0,
    fulizaAccessFees: 0,
    fulizaDailyFees: 0,
    totalFees: 0,
    feeTransactionCount: 0,
  );

  Category makeCategory(
    int id,
    String name, {
    int? parentId,
    String icon = 'category',
    String type = 'expense',
  }) =>
      Category(
        id: id,
        name: name,
        icon: icon,
        colorHex: '#008A45',
        transactionType: type,
        parentId: parentId,
        isDefault: false,
        isArchived: false,
        sortOrder: 0,
        createdAt: DateTime(2026, 1, 1),
      );

  AccountWithBalance makeAccount(int id, String name, {String currency = 'KES'}) =>
      AccountWithBalance(
        account: Account(
          id: id,
          name: name,
          type: 'bank',
          currency: currency,
          colorHex: '#1565C0',
          icon: 'account_balance',
          initialBalance: 0,
          isDefault: false,
          isArchived: false,
          createdAt: DateTime(2026, 1, 1),
        ),
        balance: 0,
      );

  BudgetWithProgress makeBudget({
    required int id,
    required String name,
    required double amount,
    required double spent,
    List<Category> categories = const [],
    List<BudgetCategoryBreakdown> breakdown = const [],
  }) =>
      BudgetWithProgress(
        budget: Budget(
          id: id,
          name: name,
          amount: amount,
          period: 'monthly',
          categoryId: categories.isNotEmpty ? categories.first.id : null,
          startDate: DateTime(2026, 12, 1),
          endDate: null,
          rollover: false,
          isArchived: false,
          createdAt: DateTime(2026, 12, 1),
        ),
        spent: spent,
        categories: categories,
        categoryBreakdown: breakdown,
      );

  SavingsGoal makeGoal({
    required int id,
    required String name,
    required double target,
    required double current,
  }) =>
      SavingsGoal(
        id: id,
        name: name,
        targetAmount: target,
        currentAmount: current,
        targetDate: DateTime(2027, 6, 1),
        createdAt: DateTime(2026, 1, 1),
      );

  TransactionModel makeTxn({
    required int id,
    required String type,
    required double amount,
    required DateTime date,
    int? categoryId,
    int? accountId = 1,
    int? toAccountId,
    double cost = 0,
    double fulizaFee = 0,
    List<TransactionSplitModel> splits = const [],
  }) =>
      TransactionModel(
        id: id,
        header: 'Txn $id',
        amount: amount,
        transactionCost: cost,
        fulizaFee: fulizaFee,
        type: type,
        categoryId: categoryId,
        accountId: accountId,
        toAccountId: toAccountId,
        transactionDate: date,
        createdAt: date,
        splits: splits,
      );

  InsightsSummary makeSummary({
    double income = 0,
    double expenses = 0,
    double previousExpenses = 0,
  }) =>
      InsightsSummary(
        income: income,
        expenses: expenses,
        previousExpenses: previousExpenses,
        byDay: const {},
      );

  SpendingCoachReport analyze({
    List<TransactionModel> txns = const [],
    DateRange? range,
    InsightsPeriod period = InsightsPeriod.month,
    InsightsSummary? summary,
    FeeDragSummary feeDrag = emptyFees,
    List<Category> categories = const [],
    List<BudgetWithProgress> budgets = const [],
    List<SavingsGoal> goals = const [],
    List<GoalContribution> contributions = const [],
    List<AccountWithBalance> accounts = const [],
    FulizaRecord? latestFuliza,
    Map<int, String>? accountCurrencies,
    Map<String, int> ratesScaled = const {'USD': 1300000},
    DateTime? now,
  }) =>
      SpendingCoachEngine.analyze(
        allTransactions: txns,
        range: range ?? monthRange,
        period: period,
        summary: summary ?? makeSummary(),
        feeDrag: feeDrag,
        categories: categories,
        activeBudgets: budgets,
        savingsGoals: goals,
        goalContributions: contributions,
        accounts: accounts,
        latestFuliza: latestFuliza,
        accountCurrencies: accountCurrencies,
        ratesScaled: ratesScaled,
        now: now ?? nowMidMonth,
      );

  group('SpendingCoachEngine unit tests', () {
    test('returns empty report when period has no income, expenses, or savings', () {
      final report = analyze();
      expect(report.isEmpty, isTrue);
      expect(report.periodSavedCents, 0);
      expect(report.savingsRatePercent, isNull);
      expect(report.alertCount, 0);
    });

    test('flags deficit, overBudget, activeFuliza, and hides overBudget on lastMonth', () {
      final food = makeCategory(1, 'Food');
      final overCat = makeBudget(
        id: 1,
        name: 'Food Budget',
        amount: 5000,
        spent: 6500,
        categories: [food],
      );
      final overOverall = makeBudget(
        id: 2,
        name: 'Overall',
        amount: 10000,
        spent: 15000,
      );
      final fuliza = FulizaRecord(
        id: 1,
        mpesaRef: 'FUL123',
        fulizaAmount: 1000,
        accessFee: 10,
        outstandingTotal: 1010,
        createdAt: DateTime(2026, 12, 5),
      );

      final currReport = analyze(
        summary: makeSummary(income: 10000, expenses: 12000),
        budgets: [overOverall, overCat],
        latestFuliza: fuliza,
      );
      final types = currReport.insights.map((i) => i.type).toList();
      expect(types, contains(CoachingInsightType.spendingExceedsIncome));
      expect(types, contains(CoachingInsightType.overBudget));
      expect(types, contains(CoachingInsightType.activeFuliza));
      expect(currReport.alertCount, greaterThanOrEqualTo(3));

      final overInsight = currReport.insights
          .firstWhere((i) => i.type == CoachingInsightType.overBudget);
      // Category budget takes precedence over overall budget.
      expect(overInsight.label, 'Food Budget');
      expect(overInsight.primaryCents, 150000);
      expect(overInsight.count, 2);

      final lastMonthReport = analyze(
        range: lastMonthRange,
        period: InsightsPeriod.lastMonth,
        summary: makeSummary(income: 10000, expenses: 12000),
        budgets: [overCat],
        latestFuliza: fuliza,
      );
      expect(
        lastMonthReport.insights.map((i) => i.type),
        isNot(contains(CoachingInsightType.overBudget)),
      );
      expect(
        lastMonthReport.insights.map((i) => i.type),
        isNot(contains(CoachingInsightType.activeFuliza)),
      );
    });

    test('flags overCategoryCap when whole budget is under limit', () {
      final dining = makeCategory(2, 'Dining');
      final budget = makeBudget(
        id: 3,
        name: 'Lifestyle',
        amount: 10000,
        spent: 8000,
        categories: [dining],
        breakdown: [
          BudgetCategoryBreakdown(
            category: dining,
            spent: 4500,
            transactionCount: 5,
            capAmount: 3000,
          ),
        ],
      );
      final report = analyze(
        summary: makeSummary(income: 20000, expenses: 8000),
        budgets: [budget],
      );
      final capInsight = report.insights
          .firstWhere((i) => i.type == CoachingInsightType.overCategoryCap);
      expect(capInsight.label, 'Dining');
      expect(capInsight.primaryCents, 150000);
      expect(capInsight.budget?.id, 3);
    });

    test('detects categorySpike with parent roll-up, splits, and USD conversion, and dedupes concentration', () {
      final foodParent = makeCategory(1, 'Food');
      final groceriesSub = makeCategory(2, 'Groceries', parentId: 1);
      final transport = makeCategory(3, 'Transport');
      final txns = [
        // Previous month: Food = 1000, Transport = 500
        makeTxn(
          id: 1,
          type: 'expense',
          amount: 1000,
          date: DateTime(2026, 11, 10),
          categoryId: 2,
        ),
        makeTxn(
          id: 2,
          type: 'expense',
          amount: 500,
          date: DateTime(2026, 11, 12),
          categoryId: 3,
        ),
        // Current month: split USD txn (10 USD to Groceries, 5 USD to Transport at 130 => 1300 + 650)
        makeTxn(
          id: 3,
          type: 'expense',
          amount: 15,
          date: DateTime(2026, 12, 4),
          accountId: 2,
          splits: const [
            TransactionSplitModel(categoryId: 2, amount: 10),
            TransactionSplitModel(categoryId: 3, amount: 5),
          ],
        ),
        // Additional local Food spend: 1700 => Food total = 3000 (+2000, +200%)
        makeTxn(
          id: 4,
          type: 'expense',
          amount: 1700,
          date: DateTime(2026, 12, 6),
          categoryId: 1,
        ),
      ];
      final report = analyze(
        txns: txns,
        categories: [foodParent, groceriesSub, transport],
        accountCurrencies: const {1: 'KES', 2: 'USD'},
        summary: makeSummary(
          income: 10000,
          expenses: 3650,
          previousExpenses: 1500,
        ),
      );
      final spike = report.insights
          .firstWhere((i) => i.type == CoachingInsightType.categorySpike);
      expect(spike.label, 'Food');
      expect(spike.primaryCents, 200000);
      expect(spike.secondaryCents, 300000);
      expect(spike.percentage, 200);
      // Deduped: Food is also >40% of spend, so concentration must not repeat it.
      expect(
        report.insights.map((i) => i.type),
        isNot(contains(CoachingInsightType.categoryConcentration)),
      );
    });

    test('flags categoryConcentration when top category differs from spiked category', () {
      final rent = makeCategory(1, 'Rent');
      final food = makeCategory(2, 'Food');
      final txns = [
        makeTxn(id: 1, type: 'expense', amount: 1000, date: DateTime(2026, 11, 5), categoryId: 2),
        makeTxn(id: 2, type: 'expense', amount: 2500, date: DateTime(2026, 12, 5), categoryId: 2),
        makeTxn(id: 3, type: 'expense', amount: 10000, date: DateTime(2026, 12, 2), categoryId: 1),
      ];
      final report = analyze(
        txns: txns,
        categories: [rent, food],
        summary: makeSummary(income: 20000, expenses: 12500, previousExpenses: 1000),
      );
      expect(
        report.insights.map((i) => i.type),
        contains(CoachingInsightType.categorySpike),
      );
      final conc = report.insights
          .firstWhere((i) => i.type == CoachingInsightType.categoryConcentration);
      expect(conc.label, 'Rent');
      expect(conc.percentage, 80);
    });

    test('covers all savings coaching paths and prevents double-counting goal transfers', () {
      final goal = makeGoal(id: 1, name: 'Emergency Fund', target: 50000, current: 1000);
      final savingsCat = makeCategory(9, 'Savings / Chama / Sacco Contribution', icon: 'savings', type: 'transfer');
      final saccoAcc = makeAccount(5, 'Stima Sacco');

      // 1. No goals, no savings, with surplus -> suggested = min(net=3000, 20% of 10000 = 2000)
      final noSavingsSurplus = analyze(
        summary: makeSummary(income: 10000, expenses: 7000),
      );
      final nsInsight = noSavingsSurplus.insights
          .firstWhere((i) => i.type == CoachingInsightType.noSavingsWithSurplus);
      expect(nsInsight.primaryCents, 200000);
      expect(nsInsight.secondaryCents, 300000);

      // 2. No goals, no surplus
      final noGoals = analyze(
        summary: makeSummary(income: 10000, expenses: 10000),
      );
      expect(
        noGoals.insights.map((i) => i.type),
        contains(CoachingInsightType.noSavingsGoals),
      );

      // 3. Has goal, zero period savings, with surplus
      final noPeriodSurplus = analyze(
        goals: [goal],
        summary: makeSummary(income: 10000, expenses: 6000),
      );
      final npsInsight = noPeriodSurplus.insights
          .firstWhere((i) => i.type == CoachingInsightType.noPeriodSavingsWithSurplus);
      expect(npsInsight.label, 'Emergency Fund');
      expect(npsInsight.primaryCents, 400000);

      // 4. Has goal, zero period savings, no surplus
      final noPeriodDeficit = analyze(
        goals: [goal],
        summary: makeSummary(income: 5000, expenses: 6000),
      );
      expect(
        noPeriodDeficit.insights.map((i) => i.type),
        contains(CoachingInsightType.noPeriodSavings),
      );

      // 5. Low savings rate (<10%)
      final lowRate = analyze(
        goals: [goal],
        contributions: [
          GoalContribution(
            id: 1,
            goalId: 1,
            amount: 500,
            contributionDate: DateTime(2026, 12, 3),
          ),
        ],
        summary: makeSummary(income: 10000, expenses: 4000),
      );
      expect(lowRate.savingsRatePercent, 5);
      expect(
        lowRate.insights.map((i) => i.type),
        contains(CoachingInsightType.lowSavingsRate),
      );

      // 6. Strong savings rate (>=20%) with linked transfer + unlinked Sacco transfer (no double count!)
      final strong = analyze(
        goals: [goal],
        categories: [savingsCat],
        accounts: [saccoAcc],
        contributions: [
          GoalContribution(
            id: 2,
            goalId: 1,
            amount: 1500,
            transactionId: 10,
            contributionDate: DateTime(2026, 12, 4),
          ),
        ],
        txns: [
          // Linked to contribution #2 -> MUST NOT be double-counted.
          makeTxn(
            id: 10,
            type: 'transfer',
            amount: 1500,
            date: DateTime(2026, 12, 4),
            categoryId: 9,
            toAccountId: 5,
          ),
          // Unlinked Sacco transfer -> MUST count once.
          makeTxn(
            id: 11,
            type: 'transfer',
            amount: 1000,
            date: DateTime(2026, 12, 5),
            toAccountId: 5,
          ),
        ],
        summary: makeSummary(income: 10000, expenses: 5000),
      );
      // Expected total saved = 1500 + 1000 = 2500 (25%), NOT 4000 (40%).
      expect(strong.periodSavedCents, 250000);
      expect(strong.savingsRatePercent, 25);
      expect(
        strong.insights.map((i) => i.type),
        contains(CoachingInsightType.strongSavingsRate),
      );
    });

    test('flags highFeeDrag, overallSpendSpike, uncategorizedSpend, and noActiveBudgets', () {
      final txns = [
        makeTxn(id: 1, type: 'expense', amount: 1000, date: DateTime(2026, 12, 1)),
        makeTxn(id: 2, type: 'expense', amount: 1000, date: DateTime(2026, 12, 2)),
        makeTxn(id: 3, type: 'expense', amount: 1000, date: DateTime(2026, 12, 3)),
      ];
      final report = analyze(
        txns: txns,
        summary: makeSummary(income: 10000, expenses: 3000, previousExpenses: 1500),
        feeDrag: const FeeDragSummary(
          mpesaFees: 200,
          fulizaAccessFees: 0,
          fulizaDailyFees: 0,
          totalFees: 200,
          feeTransactionCount: 3,
        ),
      );
      final types = report.insights.map((i) => i.type).toList();
      expect(types, contains(CoachingInsightType.highFeeDrag));
      expect(types, contains(CoachingInsightType.overallSpendSpike));
      expect(types, contains(CoachingInsightType.uncategorizedSpend));
      expect(types, contains(CoachingInsightType.noActiveBudgets));
    });

    test('spendingDown is blocked early in current month and shown on completed lastMonth', () {
      final earlyMonth = analyze(
        range: monthRange,
        summary: makeSummary(income: 10000, expenses: 2000, previousExpenses: 5000),
        now: DateTime(2026, 12, 10),
      );
      expect(
        earlyMonth.insights.map((i) => i.type),
        isNot(contains(CoachingInsightType.spendingDown)),
      );

      final completed = analyze(
        range: lastMonthRange,
        period: InsightsPeriod.lastMonth,
        summary: makeSummary(income: 10000, expenses: 2000, previousExpenses: 5000),
        now: DateTime(2026, 12, 10),
      );
      expect(
        completed.insights.map((i) => i.type),
        contains(CoachingInsightType.spendingDown),
      );
    });

    test('returns healthyFinances when active user has no alerts, warnings, or tips', () {
      final food = makeCategory(1, 'Food');
      final transport = makeCategory(2, 'Transport');
      final utilities = makeCategory(3, 'Utilities');
      final goal = makeGoal(id: 1, name: 'Emergency Fund', target: 50000, current: 10000);
      final budget = makeBudget(
        id: 1,
        name: 'Monthly',
        amount: 20000,
        spent: 5000,
        categories: [food, transport, utilities],
      );
      final report = analyze(
        txns: [
          makeTxn(id: 1, type: 'expense', amount: 1700, date: DateTime(2026, 12, 5), categoryId: 1),
          makeTxn(id: 2, type: 'expense', amount: 1700, date: DateTime(2026, 12, 6), categoryId: 2),
          makeTxn(id: 3, type: 'expense', amount: 1600, date: DateTime(2026, 12, 7), categoryId: 3),
        ],
        categories: [food, transport, utilities],
        budgets: [budget],
        goals: [goal],
        contributions: [
          GoalContribution(
            id: 1,
            goalId: 1,
            amount: 1500, // 15% savings rate — neither low (<10%) nor strong (>=20%)
            contributionDate: DateTime(2026, 12, 5),
          ),
        ],
        summary: makeSummary(income: 10000, expenses: 5000, previousExpenses: 5000),
        now: DateTime(2026, 12, 10),
      );
      expect(report.insights.length, 1);
      expect(report.insights.first.type, CoachingInsightType.healthyFinances);
    });
  });

  group('SpendingCoachCard widget tests', () {
    testWidgets('InsightsScreen renders coach, masks in Discreet Mode, expands, and navigates to GoalsScreen',
        (tester) async {
      SharedPreferences.setMockInitialValues({kDiscreetModeKey: false});
      final prefs = await SharedPreferences.getInstance();
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final lastMonthDay = DateTime(now.year, now.month - 1, 10);

      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Salary',
              amount: 20000,
              type: const Value('income'),
              transactionDate: today,
            ),
          );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Prev spend',
              amount: 3000,
              type: const Value('expense'),
              transactionDate: lastMonthDay,
            ),
          );
      for (var i = 1; i <= 3; i++) {
        await db.into(db.transactions).insert(
              TransactionsCompanion.insert(
                header: 'Unplanned $i',
                amount: 2000,
                transactionCost: const Value(100),
                type: const Value('expense'),
                transactionDate: today,
              ),
            );
      }

      final container = ProviderContainer(
        overrides: [
          dbProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: InsightsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Spending Coach'), findsOneWidget);
      expect(find.text('No savings set aside yet'), findsOneWidget);
      expect(find.textContaining('Show '), findsOneWidget);

      // Expand hidden suggestions and collapse back.
      await tester.ensureVisible(find.textContaining('Show '));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Show '));
      await tester.pumpAndSettle();
      expect(find.text('Show fewer'), findsOneWidget);
      expect(find.text('Track spending with a budget'), findsOneWidget);

      // Enable Discreet Mode and verify amounts are masked.
      container.read(discreetModeProvider.notifier).toggle();
      await tester.pumpAndSettle();
      expect(find.textContaining('••••'), findsWidgets);

      // Tap Start saving CTA -> navigates to GoalsScreen.
      await tester.ensureVisible(find.text('Start saving'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start saving'));
      await tester.pumpAndSettle();
      expect(find.byType(GoalsScreen), findsOneWidget);
    });

    testWidgets('InsightsScreen renders SpendingCoachCard in Kiswahili without errors',
        (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      final now = DateTime.now();
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Mshahara',
              amount: 15000,
              type: const Value('income'),
              transactionDate: DateTime(now.year, now.month, now.day),
            ),
          );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Matumizi',
              amount: 5000,
              type: const Value('expense'),
              transactionDate: DateTime(now.year, now.month, now.day),
            ),
          );

      final container = ProviderContainer(
        overrides: [dbProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            locale: Locale('sw'),
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: InsightsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mshauri wa Matumizi'), findsOneWidget);
      expect(find.text('Bado hujaweka akiba yoyote'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
