import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/budgets/models/budget_model.dart';
import 'package:budget_app/features/budgets/repositories/budget_repository.dart';
import 'package:budget_app/features/budgets/screens/budget_detail_screen.dart';
import 'package:budget_app/features/budgets/widgets/budget_pacing_badge.dart';
import 'package:budget_app/features/transactions/providers/transaction_providers.dart';
import 'package:budget_app/main.dart';
import 'package:budget_app/features/budgets/screens/budgets_screen.dart';
import 'package:budget_app/shared/theme/app_theme.dart';

void main() {

  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.customStatement('PRAGMA foreign_keys = ON');
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestApp(ProviderContainer container) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const BudgetsScreen(),
      ),
    );
  }

  Future<void> pumpBudgetsScreen(WidgetTester tester, ProviderContainer container) async {
    await tester.pumpWidget(buildTestApp(container));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  }

  testWidgets('BudgetsScreen renders with no budgets', (tester) async {
    final container = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    await pumpBudgetsScreen(tester, container);

    expect(find.text('No budgets set yet'), findsOneWidget);
    expect(find.byIcon(PhosphorIconsBold.plus), findsNWidgets(2));
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Name *'), findsOneWidget);
    expect(find.text('Amount (KES) *'), findsOneWidget);
    expect(find.text('Period'), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('BudgetsScreen shows overall budget card', (tester) async {
    final container = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    // Insert a budget
    final now = DateTime(2026, 11, 1);
    await db.into(db.budgets).insert(
      BudgetsCompanion.insert(
        name: 'Monthly Budget',
        amount: 50000.0,
        period: const Value('monthly'),
        startDate: now,
      ),
    );

    await pumpBudgetsScreen(tester, container);

    expect(find.text('Overall Budget'), findsOneWidget);
    expect(find.text('Create Budget'), findsNothing);
  });

  testWidgets('BudgetsScreen shows over-budget indicator when spent > amount', (tester) async {
    final container = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    // Insert a category
    final foodId = await db.into(db.categories).insert(
      CategoriesCompanion.insert(
        name: 'Food',
        icon: const Value('restaurant'),
        colorHex: const Value('#FF0000'),
      ),
    );

    // Insert a budget with low limit
    final today = DateTime.now();
    final monthStart = DateTime(today.year, today.month, 1);
    await db.into(db.budgets).insert(
      BudgetsCompanion.insert(
        name: 'Food Budget',
        amount: 1000.0,
        categoryId: Value(foodId),
        period: const Value('monthly'),
        startDate: monthStart,
      ),
    );

    // Insert an expense that exceeds the budget
    final accountId = await db.into(db.accounts).insert(
      AccountsCompanion.insert(
        name: 'M-Pesa',
        colorHex: const Value('#1B5E20'),
      ),
    );

    await db.into(db.transactions).insert(
      TransactionsCompanion.insert(
        header: 'Big Shopping',
        amount: 2000.0,
        type: const Value('expense'),
        categoryId: Value(foodId),
        transactionDate: today,
        accountId: Value(accountId),
      ),
    );

    await pumpBudgetsScreen(tester, container);

    expect(find.text('Over budget'), findsNothing);
    expect(find.textContaining('Over budget by'), findsOneWidget);
  });

  testWidgets('BudgetsScreen creates budget via FAB', (tester) async {
    final container = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    await pumpBudgetsScreen(tester, container);

    // Tap FAB to open dialog
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    // Verify dialog contents
    expect(find.text('Name *'), findsOneWidget);
    expect(find.text('Amount (KES) *'), findsOneWidget);
    expect(find.text('Period'), findsOneWidget);

    // Fill in form
    await tester.enterText(find.widgetWithText(TextField, 'Name *'), 'Test Budget');
    await tester.enterText(find.widgetWithText(TextField, 'Amount (KES) *'), '10000');

    // Select monthly period
    await tester.tap(find.text('Monthly'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Monthly').last);
    await tester.pumpAndSettle();

    // Save budget
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // Verify budget was created
    final budgets = await db.select(db.budgets).get();
    expect(budgets.length, 1);
    expect(budgets[0].name, 'Test Budget');
    expect(budgets[0].amount, 10000.0);
  });

  testWidgets('BudgetsScreen shows archived budgets, allows unarchiving, and contrasts category icon',
      (tester) async {
    final container = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    final catId = await db.into(db.categories).insert(
      CategoriesCompanion.insert(
        name: 'Utilities',
        icon: const Value('bolt'),
        colorHex: const Value('#FF9800'),
      ),
    );
    await db.into(db.budgets).insert(
      BudgetsCompanion.insert(
        name: 'Power Budget',
        amount: 3000.0,
        categoryId: Value(catId),
        startDate: DateTime(2026, 11, 1),
      ),
    );
    await db.into(db.budgets).insert(
      BudgetsCompanion.insert(
        name: 'Archived Travel',
        amount: 8000.0,
        categoryId: Value(catId),
        startDate: DateTime(2026, 11, 1),
        isArchived: const Value(true),
      ),
    );

    await pumpBudgetsScreen(tester, container);

    // Check contrast between CircleAvatar backgroundColor and Icon color
    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar).first);
    final icon = tester.widget<Icon>(find.byIcon(PhosphorIconsRegular.lightning).first);
    expect(avatar.backgroundColor, isNot(equals(icon.color)));

    // Switch to archived view
    expect(find.text('Archived Travel'), findsNothing);
    await tester.tap(find.byTooltip('Show archived'));
    await tester.pumpAndSettle();

    expect(find.text('Archived Travel'), findsOneWidget);

    // Unarchive
    await tester.tap(find.byTooltip('Unarchive'));
    await tester.pumpAndSettle();
    expect(find.text('No archived budgets'), findsOneWidget);
  });

  testWidgets('BudgetDetailScreen updates reactively and fixes final-day period text',
      (tester) async {
    final budgetObj = Budget(
      id: 1,
      name: 'Food',
      amount: 5000,
      period: 'monthly',
      categoryId: null,
      startDate: DateTime(2026, 11, 1),
      endDate: null,
      rollover: false,
      isArchived: false,
      createdAt: DateTime(2026, 11, 1),
    );
    final bp = BudgetWithProgress(budget: budgetObj, spent: 2000);
    // Final day of November at 18:00 (less than 24h left) must NOT say 'Period ended'
    final finalDayText = BudgetDetailScreen.formatPeriodInfo(
      bp,
      now: DateTime(2026, 11, 30, 18, 0),
    );
    expect(finalDayText, isNot('Period ended'));
    expect(finalDayText, contains('remaining 1 day'));

    // Reactive UI update check
    final container = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    final id = await db.into(db.budgets).insert(
      BudgetsCompanion.insert(
        name: 'Live Budget',
        amount: 5000.0,
        startDate: DateTime.now(),
      ),
    );
    final inserted = await (db.select(db.budgets)..where((b) => b.id.equals(id))).getSingle();
    final initial = BudgetWithProgress(budget: inserted, spent: 0);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: BudgetDetailScreen(budgetWithProgress: initial)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No expenses in this period yet'), findsOneWidget);

    await db.into(db.transactions).insert(
      TransactionsCompanion.insert(
        header: 'Fresh Expense',
        amount: 750.0,
        type: const Value('expense'),
        transactionDate: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Fresh Expense'), findsOneWidget);
    expect(find.textContaining('KES 750.00 / KES 5,000.00'), findsOneWidget);
  });

  testWidgets('BudgetsScreen creates multi-category & subcategory budget and tracks combined spending',
      (tester) async {
    final container = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    final allCats = await db.select(db.categories).get();
    final giftsParent = allCats.firstWhere((c) => c.name == 'Gifts & Treats');
    final friendsSub = allCats.firstWhere((c) => c.name == 'Treats & Buying for Friends');
    final miscParent = allCats.firstWhere((c) => c.name == 'Miscellaneous');
    final impulseSub = allCats.firstWhere((c) => c.name == 'Impulse / Unplanned');

    await db.into(db.transactions).insert(
      TransactionsCompanion.insert(
        header: 'Bought friend lunch',
        amount: 800.0,
        type: const Value('expense'),
        categoryId: Value(friendsSub.id),
        transactionDate: DateTime.now(),
      ),
    );
    await db.into(db.transactions).insert(
      TransactionsCompanion.insert(
        header: 'Random gadget',
        amount: 1200.0,
        type: const Value('expense'),
        categoryId: Value(impulseSub.id),
        transactionDate: DateTime.now(),
      ),
    );

    await pumpBudgetsScreen(tester, container);

    // Open Create Budget dialog
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Name *'),
      'Friends & Fun',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Amount (KES) *'),
      '5000',
    );

    // Open multi-category picker
    await tester.tap(find.text('Categories'));
    await tester.pumpAndSettle();

    // Search & expand Gifts & Treats to pick Treats & Buying for Friends
    await tester.enterText(
      find.widgetWithText(TextField, 'Search categories...'),
      'Friends',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Treats & Buying for Friends'));
    await tester.pumpAndSettle();

    // Clear search, select Miscellaneous parent category
    await tester.enterText(
      find.widgetWithText(TextField, 'Search categories...'),
      'Miscellaneous',
    );
    await tester.pumpAndSettle();
    final miscTile = find.ancestor(
      of: find.text('Miscellaneous'),
      matching: find.byType(ListTile),
    );
    await tester.tap(
      find.descendant(of: miscTile, matching: find.byType(Checkbox)),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 categories selected'), findsOneWidget);
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    // Chips shown in form dialog
    expect(find.widgetWithText(InputChip, 'Treats & Buying for Friends'), findsOneWidget);
    expect(find.widgetWithText(InputChip, 'Miscellaneous'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // Verify card shows combined spent across both categories (legend + list row)
    expect(find.text('Friends & Fun'), findsWidgets);
    expect(find.text('KES 2,000.00 / KES 5,000.00'), findsOneWidget);

    final createdBudgets = await db.select(db.budgets).get();
    expect(createdBudgets, hasLength(1));
    final linked = await db.select(db.budgetCategories).get();
    expect(
      linked.map((r) => r.categoryId).toSet(),
      equals({friendsSub.id, miscParent.id}),
    );
    expect(giftsParent.id, isNot(linked.first.categoryId));

    // Open BudgetDetailScreen and verify category chips + contributing txns
    await tester.tap(find.text('Friends & Fun').last);
    await tester.pumpAndSettle();

    expect(find.byType(BudgetDetailScreen), findsOneWidget);
    expect(find.widgetWithText(Chip, 'Treats & Buying for Friends'), findsOneWidget);
    expect(find.widgetWithText(Chip, 'Miscellaneous'), findsOneWidget);
    expect(find.text('Bought friend lunch'), findsOneWidget);
    expect(find.text('Random gadget'), findsOneWidget);
  });

  testWidgets(
      'BudgetsScreen renders newly created budget immediately even when recentTransactionsProvider is active, and switches from Archived to Active',
      (tester) async {
    final container =
        ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    // Pre-seed an archived budget so we can test creating while on Archived view
    await db.into(db.budgets).insert(
          BudgetsCompanion.insert(
            name: 'Old Archived',
            amount: 3000.0,
            startDate: DateTime.now(),
            isArchived: const Value(true),
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Consumer(
            builder: (context, ref, _) {
              // Simulates HomeScreen keeping TransactionRepository.watchRecent() alive
              ref.watch(recentTransactionsProvider);
              return const BudgetsScreen();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Switch to Archived view first
    await tester.tap(find.byTooltip('Show archived'));
    await tester.pumpAndSettle();
    expect(find.text('Old Archived'), findsOneWidget);

    // Create a brand new budget via FAB without any manual refresh
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Name *'),
      'Instant Groceries',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Amount (KES) *'),
      '6500',
    );
    await tester.tap(find.text('Categories'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // Should automatically switch back to Active and display immediately!
    expect(find.text('Instant Groceries'), findsOneWidget);
    expect(find.text('Old Archived'), findsNothing);
    // Regression check: only 1 BudgetPacingBadge on the category card (plus 1 on overview = 2 total, NOT 3!)
    expect(find.byType(BudgetPacingBadge), findsNWidgets(2));
  });

  testWidgets(
      'BudgetsScreen groups Monthly/Weekly/Custom without overflow and displays auto-overall & over-allocation reconciliation',
      (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final container =
        ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);
    final repo = BudgetRepository(db);
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);

    final food = await db.into(db.categories).insert(
          CategoriesCompanion.insert(name: 'Food Test'),
        );
    final travel = await db.into(db.categories).insert(
          CategoriesCompanion.insert(name: 'Travel Test'),
        );

    await repo.insertBudget(
      BudgetsCompanion.insert(
        name: 'Food Budget',
        amount: 4000.0,
        period: const Value('monthly'),
        startDate: monthStart,
      ),
      categoryIds: [food],
    );
    await repo.insertBudget(
      BudgetsCompanion.insert(
        name: 'Travel Budget',
        amount: 6000.0,
        period: const Value('monthly'),
        startDate: monthStart,
      ),
      categoryIds: [travel],
    );
    await repo.insertBudget(
      BudgetsCompanion.insert(
        name: 'Weekly Coffee',
        amount: 1000.0,
        period: const Value('weekly'),
        startDate: now,
      ),
      categoryIds: [food],
    );
    await repo.insertBudget(
      BudgetsCompanion.insert(
        name: 'Holiday Custom',
        amount: 5000.0,
        period: const Value('custom'),
        startDate: now,
        endDate: Value(now.add(const Duration(days: 5))),
      ),
      categoryIds: [travel],
    );

    await pumpBudgetsScreen(tester, container);

    // Auto-computed Monthly Overall sums 4000 + 6000 = 10,000.00 (shown in stat tiles)
    expect(find.text('Monthly Overall'), findsOneWidget);
    expect(find.text('KES 10,000.00'), findsWidgets);

    await tester.scrollUntilVisible(find.text('Weekly Overall'), 250);
    expect(find.text('Weekly Overall'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Holiday Custom'), 250);
    expect(find.text('Holiday Custom'), findsOneWidget);

    // Scroll back to top before inserting overall cap
    await tester.scrollUntilVisible(find.text('Monthly Overall'), -250);

    // Insert a manual monthly overall cap lower than 10,000 (8,000) -> live reconciliation warning!
    await repo.insertBudget(
      BudgetsCompanion.insert(
        name: 'Overall',
        amount: 8000.0,
        period: const Value('monthly'),
        startDate: monthStart,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Allocated KES 10,000.00 across 2 budgets'), findsOneWidget);
    expect(
      find.text('Category budgets exceed overall cap by KES 2,000.00'),
      findsOneWidget,
    );
  });

  testWidgets('BudgetFormDialog validates inline errors and preserves decimal category caps',
      (tester) async {
    final container =
        ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    final cats = await db.select(db.categories).get();
    final expenseCats =
        cats.where((c) => c.transactionType == 'expense').take(2).toList();
    final catA = expenseCats[0];
    final catB = expenseCats[1];

    final repo = BudgetRepository(db);
    final id = await repo.insertBudget(
      BudgetsCompanion.insert(
        name: 'Decimal Caps',
        amount: 5000.50,
        startDate: DateTime.now(),
      ),
      categoryIds: [catA.id, catB.id],
      categoryCaps: {catA.id: 1500.50},
    );

    final initial =
        (await repo.watchBudgetsWithProgress().first).firstWhere((b) => b.id == id);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showDialog<BudgetFormResult>(
                  context: ctx,
                  builder: (_) => BudgetFormDialog(
                    existing: initial,
                    initialCategories: initial.categories,
                  ),
                ),
                child: const Text('Open Form'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Form'));
    await tester.pumpAndSettle();

    // Base amount displays '5000.50' cleanly (not '5000.5' or truncated)
    expect(find.widgetWithText(TextField, '5000.50'), findsOneWidget);

    // Invalid empty name shows inline error without closing dialog
    await tester.enterText(find.widgetWithText(TextField, 'Name *'), '   ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Name is required'), findsOneWidget);
    expect(find.byType(BudgetFormDialog), findsOneWidget);

    // Invalid non-finite / zero amount shows inline error
    await tester.enterText(find.widgetWithText(TextField, 'Name *'), 'Decimal Caps');
    await tester.enterText(
      find.widgetWithText(TextField, 'Amount (KES) *'),
      'Infinity',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid amount'), findsOneWidget);

    // Open cap editor for catA -> preserves '1500.50' instead of truncating to '1501'
    await tester.tap(find.textContaining(catA.name).first);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '1500.50'), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });
}
