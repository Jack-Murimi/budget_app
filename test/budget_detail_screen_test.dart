import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/budgets/models/budget_model.dart';
import 'package:budget_app/features/budgets/repositories/budget_repository.dart';
import 'package:budget_app/features/budgets/screens/budget_detail_screen.dart';
import 'package:budget_app/features/transactions/models/transaction_model.dart';
import 'package:budget_app/features/transactions/repositories/transaction_repository.dart';
import 'package:budget_app/main.dart';
import 'package:drift/drift.dart' show InsertMode, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {

  late AppDatabase db;
  late BudgetRepository repo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.customStatement('PRAGMA foreign_keys = ON');
    repo = BudgetRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> unmountTree(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  }

  testWidgets('BudgetDetailScreen shows rollover, over-budget, edit, archive & delete',
      (tester) async {
    final now = DateTime.now();
    final lastMonthStart = DateTime(now.year, now.month - 1, 1);

    final id = await db.into(db.budgets).insert(
          BudgetsCompanion.insert(
            name: 'Groceries',
            amount: 5000.0,
            period: const Value('monthly'),
            startDate: lastMonthStart,
            rollover: const Value(true),
          ),
        );
    // Spend 3000 last month -> 2000 rollover into this month (total = 7000)
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Last Month Food',
            amount: 3000.0,
            type: const Value('expense'),
            transactionDate: DateTime(now.year, now.month - 1, 15),
          ),
        );

    final initial =
        (await repo.watchBudgetsWithProgress().first).firstWhere((b) => b.id == id);
    expect(initial.rolloverAmount, 2000.0);

    final container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.push(
                    ctx,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          BudgetDetailScreen(budgetWithProgress: initial),
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(
      find.text('Includes KES 2,000.00 rollover from previous period'),
      findsOneWidget,
    );
    expect(find.text('KES 0.00 / KES 7,000.00'), findsOneWidget);

    // Exceed budget (spent 8000 > 7000) -> shows Over budget by KES 1,000.00
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Huge Haul',
            amount: 8000.0,
            type: const Value('expense'),
            transactionDate: now,
          ),
        );
    await tester.pumpAndSettle();

    expect(find.text('Huge Haul'), findsOneWidget);
    expect(find.text('Over budget by KES 1,000.00'), findsOneWidget);

    // Archive and unarchive toggle
    await tester.tap(find.byTooltip('Archive budget'));
    await tester.pumpAndSettle();
    expect(find.text('Budget archived'), findsOneWidget);
    expect(find.byTooltip('Unarchive budget'), findsOneWidget);

    ScaffoldMessenger.of(tester.element(find.byType(BudgetDetailScreen)))
        .clearSnackBars();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Unarchive budget'));
    await tester.pumpAndSettle();
    expect(find.text('Budget unarchived'), findsOneWidget);

    ScaffoldMessenger.of(tester.element(find.byType(BudgetDetailScreen)))
        .clearSnackBars();
    await tester.pumpAndSettle();

    // Edit budget
    await tester.tap(find.byTooltip('Edit budget'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Name *'),
      'Household Food',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Budget updated'), findsOneWidget);
    expect(find.text('Household Food'), findsOneWidget);

    ScaffoldMessenger.of(tester.element(find.byType(BudgetDetailScreen)))
        .clearSnackBars();
    await tester.pumpAndSettle();

    // Delete budget -> pops screen and removes row
    await tester.tap(find.byTooltip('Delete budget'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.byType(BudgetDetailScreen), findsNothing);
    expect(find.text('Budget deleted'), findsOneWidget);
    expect(await db.select(db.budgets).get(), isEmpty);

    await unmountTree(tester);
  });

  testWidgets('BudgetDetailScreen shows Category Breakdown for multi-category budget and toggles pin to Home',
      (tester) async {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final catTreats = await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            name: 'Treats',
            colorHex: const Value('#E91E63'),
          ),
        );
    final catMisc = await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            name: 'Miscellaneous',
            colorHex: const Value('#9C27B0'),
          ),
        );

    final id = await repo.insertBudget(
      BudgetsCompanion.insert(
        name: 'Fun & Misc',
        amount: 5000.0,
        period: const Value('monthly'),
        startDate: monthStart,
      ),
      categoryIds: [catTreats, catMisc],
    );

    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Java Coffee',
            amount: 1500.0,
            type: const Value('expense'),
            categoryId: Value(catTreats),
            transactionDate: now,
          ),
        );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Gift Wrap',
            amount: 500.0,
            type: const Value('expense'),
            categoryId: Value(catMisc),
            transactionDate: now,
          ),
        );

    final initial =
        (await repo.watchBudgetsWithProgress().first).firstWhere((b) => b.id == id);
    expect(initial.isMultiCategory, isTrue);

    final container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: BudgetDetailScreen(budgetWithProgress: initial),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final breakdownCard = find.ancestor(
      of: find.text('Category Breakdown'),
      matching: find.byType(Card),
    );
    expect(breakdownCard, findsOneWidget);
    expect(
      find.descendant(
        of: breakdownCard,
        matching: find.text('KES 1,500.00'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: breakdownCard,
        matching: find.text('KES 500.00'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('75% of spent'), findsOneWidget);
    expect(find.textContaining('25% of spent'), findsOneWidget);

    await tester.tap(find.byTooltip('Pin to Home'));
    await tester.pumpAndSettle();
    expect(find.text('Pinned to Home'), findsOneWidget);
    expect(find.byTooltip('Unpin from Home'), findsOneWidget);

    await unmountTree(tester);
  });

  testWidgets(
      'BudgetDetailScreen displays split & FX KES contributions without leakage, upcoming custom info, and reactive period history',
      (tester) async {
    final now = DateTime.now();
    final twoMonthsAgo = DateTime(now.year, now.month - 2, 1);
    final lastMonthMid = DateTime(now.year, now.month - 1, 15);
    final monthStart = DateTime(now.year, now.month, 1);

    final usdAcc = await db.into(db.accounts).insert(
          AccountsCompanion.insert(
            name: 'USD Wallet',
            currency: const Value('USD'),
          ),
        );
    await db.into(db.exchangeRates).insert(
          ExchangeRatesCompanion.insert(
            currencyCode: 'USD',
            rateToKesScaled: 1300000, // 130.00 KES
          ),
          mode: InsertMode.insertOrReplace,
        );
    final food = await db.into(db.categories).insert(
          CategoriesCompanion.insert(name: 'Food Split Detail'),
        );
    final transport = await db.into(db.categories).insert(
          CategoriesCompanion.insert(name: 'Transport Split Detail'),
        );
    final utilities = await db.into(db.categories).insert(
          CategoriesCompanion.insert(name: 'Utilities Split Detail'),
        );

    final transportBudgetId = await repo.insertBudget(
      BudgetsCompanion.insert(
        name: 'Transport Watch',
        amount: 10000.0,
        period: const Value('monthly'),
        startDate: twoMonthsAgo,
      ),
      categoryIds: [transport],
    );

    final txnRepo = TransactionRepository(db);
    // Split USD transaction: 10 USD (= 1,300 KES): 4 USD Transport (= 520 KES) + 6 USD Utilities (= 780 KES)
    // Parent categoryId = Food (so Food must not leak, and Transport shows KES 520.00, not $10 / KES 1,300!)
    await txnRepo.insertWithSplits(
      TransactionsCompanion.insert(
        header: 'Airport Uber Split',
        amount: 10.0,
        type: const Value('expense'),
        categoryId: Value(food),
        accountId: Value(usdAcc),
        transactionDate: monthStart.add(const Duration(days: 1)).isAfter(now)
            ? now
            : monthStart,
      ),
      [
        TransactionSplitModel(categoryId: transport, amount: 4.0),
        TransactionSplitModel(categoryId: utilities, amount: 6.0),
      ],
    );

    final initial = (await repo.watchBudgetsWithProgress().first)
        .firstWhere((b) => b.id == transportBudgetId);

    final container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: BudgetDetailScreen(budgetWithProgress: initial),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Airport Uber Split'), findsOneWidget);
    expect(find.text('KES 520.00'), findsWidgets);
    expect(find.textContaining('Split share of KES 1,300.00'), findsOneWidget);
    expect(find.textContaining('USD 10.00'), findsOneWidget);
    expect(find.text('Past Periods'), findsOneWidget);

    // Insert a past-period transaction while BudgetDetailScreen is open -> history updates reactively!
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Last Month Cab',
            amount: 2500.0,
            type: const Value('expense'),
            categoryId: Value(transport),
            transactionDate: lastMonthMid,
          ),
        );
    await tester.pumpAndSettle();
    expect(find.textContaining('KES 2.5K / KES 10.0K'), findsOneWidget);

    // Verify upcoming custom budget copy
    final upcoming = BudgetWithProgress(
      budget: Budget(
        id: 99,
        name: 'Future Safari',
        amount: 20000,
        period: 'custom',
        categoryId: null,
        startDate: DateTime(2026, 12, 20),
        endDate: DateTime(2026, 12, 25),
        rollover: false,
        isArchived: false,
        createdAt: DateTime(2026, 12, 1),
      ),
      spent: 0,
    );
    expect(
      BudgetDetailScreen.formatPeriodInfo(
        upcoming,
        now: DateTime(2026, 12, 15),
      ),
      'Starts in 5 days',
    );

    await unmountTree(tester);
  });
}
