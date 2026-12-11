import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/budgets/models/budget_model.dart';
import 'package:budget_app/features/budgets/repositories/budget_repository.dart';
import 'package:budget_app/features/budgets/services/budget_alert_evaluator.dart';
import 'package:budget_app/features/transactions/models/transaction_model.dart';
import 'package:budget_app/features/transactions/models/transaction_split_allocator.dart';
import 'package:budget_app/features/transactions/repositories/transaction_repository.dart';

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

  group('BudgetRepository', () {
    test('insert overall and category-specific budgets with proper ordering', () async {
      final food = await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          name: 'Food',
          colorHex: const Value('#FF0000'),
        ),
      );

      final overallId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Monthly Budget',
          amount: 50000.0,
          startDate: DateTime(2026, 11, 1),
        ),
      );

      final categoryId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Food Budget',
          amount: 15000.0,
          categoryId: Value(food),
          startDate: DateTime(2026, 11, 1),
        ),
      );

      expect(overallId, greaterThan(0));
      expect(categoryId, greaterThan(0));

      final progressList = await repo.watchBudgetsWithProgress(asOf: DateTime(2026, 11, 15)).first;
      expect(progressList.length, 2);
      expect(progressList[0].isOverall, true);
      expect(progressList[0].name, 'Monthly Budget');
      expect(progressList[1].isOverall, false);
      expect(progressList[1].categoryId, food);
      expect(progressList[1].categoryName, 'Food');
      expect(progressList[1].categoryColorHex, '#FF0000');
    });

    test('watchBudgetsWithProgress emits updated progress when a new transaction is added', () async {
      final asOf = DateTime(2026, 11, 15);
      final account = await db.into(db.accounts).insert(
        AccountsCompanion.insert(name: 'M-Pesa'),
      );
      final food = await db.into(db.categories).insert(
        CategoriesCompanion.insert(name: 'Food'),
      );

      await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Food Budget',
          amount: 10000.0,
          categoryId: Value(food),
          startDate: DateTime(2026, 11, 1),
        ),
      );

      final stream = repo.watchBudgetsWithProgress(asOf: asOf);

      final expectation = expectLater(
        stream,
        emitsInOrder([
          predicate<List<BudgetWithProgress>>(
            (list) => list.length == 1 && list.first.spent == 0.0,
          ),
          predicate<List<BudgetWithProgress>>(
            (list) => list.length == 1 && list.first.spent == 2550.0,
          ),
        ]),
      );

      await Future<void>.delayed(const Duration(milliseconds: 20));

      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Groceries',
          amount: 2500.0,
          transactionCost: const Value(50.0),
          type: const Value('expense'),
          categoryId: Value(food),
          transactionDate: DateTime(2026, 11, 5),
          accountId: Value(account),
        ),
      );

      await expectation;
    });

    test('watchBudgetTransactions streams matching transactions and emits updates', () async {
      final asOf = DateTime(2026, 11, 15);
      final account = await db.into(db.accounts).insert(
        AccountsCompanion.insert(name: 'M-Pesa'),
      );
      final food = await db.into(db.categories).insert(
        CategoriesCompanion.insert(name: 'Food'),
      );
      final transport = await db.into(db.categories).insert(
        CategoriesCompanion.insert(name: 'Transport'),
      );

      final budgetId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Food Budget',
          amount: 10000.0,
          categoryId: Value(food),
          startDate: DateTime(2026, 11, 1),
        ),
      );
      final budget = await (db.select(db.budgets)..where((b) => b.id.equals(budgetId))).getSingle();

      // In-period Food expense (should match)
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Groceries',
          amount: 2000.0,
          type: const Value('expense'),
          categoryId: Value(food),
          transactionDate: DateTime(2026, 11, 5),
          accountId: Value(account),
        ),
      );

      // In-period Transport expense (should NOT match)
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Taxi',
          amount: 800.0,
          type: const Value('expense'),
          categoryId: Value(transport),
          transactionDate: DateTime(2026, 11, 6),
          accountId: Value(account),
        ),
      );

      // Excluded expense (should NOT match)
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Gift Dinner',
          amount: 1000.0,
          type: const Value('expense'),
          categoryId: Value(food),
          transactionDate: DateTime(2026, 11, 7),
          excludeFromBudget: const Value(true),
          accountId: Value(account),
        ),
      );

      // Out-of-period expense (should NOT match)
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'October Food',
          amount: 500.0,
          type: const Value('expense'),
          categoryId: Value(food),
          transactionDate: DateTime(2026, 10, 20),
          accountId: Value(account),
        ),
      );

      final stream = repo.watchBudgetTransactions(budget, asOf: asOf);

      final expectation = expectLater(
        stream,
        emitsInOrder([
          predicate<List<Transaction>>(
            (txns) => txns.length == 1 && txns.first.header == 'Groceries',
          ),
          predicate<List<Transaction>>(
            (txns) =>
                txns.length == 2 &&
                txns.first.header == 'Dinner' &&
                txns.last.header == 'Groceries',
          ),
        ]),
      );

      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Insert another matching transaction (Dinner on 11/12, more recent than 11/5)
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Dinner',
          amount: 1500.0,
          type: const Value('expense'),
          categoryId: Value(food),
          transactionDate: DateTime(2026, 11, 12),
          accountId: Value(account),
        ),
      );

      await expectation;
    });

    test('expense in subcategory counts towards parent category budget', () async {
      final asOf = DateTime(2026, 11, 15);
      final account = await db.into(db.accounts).insert(
        AccountsCompanion.insert(name: 'M-Pesa'),
      );
      final parentCat = await db.into(db.categories).insert(
        CategoriesCompanion.insert(name: 'Food & Dining'),
      );
      final subCat = await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          name: 'Groceries',
          parentId: Value(parentCat),
        ),
      );

      final budgetId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Food Budget',
          amount: 10000.0,
          categoryId: Value(parentCat),
          startDate: DateTime(2026, 11, 1),
        ),
      );
      final budget = await (db.select(db.budgets)..where((b) => b.id.equals(budgetId))).getSingle();

      // Add expense to subcategory
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Carrefour Groceries',
          amount: 3200.0,
          transactionCost: const Value(50.0),
          type: const Value('expense'),
          categoryId: Value(subCat),
          transactionDate: DateTime(2026, 11, 10),
          accountId: Value(account),
        ),
      );

      // Verify watchBudgetsWithProgress counts subcategory transaction towards parent category budget
      final progressList = await repo.watchBudgetsWithProgress(asOf: asOf).first;
      expect(progressList.length, 1);
      final progress = progressList.first;
      expect(progress.spent, 3250.0);
      expect(progress.remaining, 6750.0);
      expect(progress.categoryName, 'Food & Dining');

      // Verify watchBudgetTransactions includes subcategory transaction
      final txns = await repo.watchBudgetTransactions(budget, asOf: asOf).first;
      expect(txns.length, 1);
      expect(txns.first.header, 'Carrefour Groceries');
      expect(txns.first.categoryId, subCat);
    });

    test('updateBudget updates budget and returns true', () async {
      final budgetId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Monthly Budget',
          amount: 50000.0,
          startDate: DateTime(2026, 11, 1),
        ),
      );

      final updated = await repo.updateBudget(
        BudgetsCompanion(
          id: Value(budgetId),
          name: const Value('Updated Budget'),
          amount: const Value(60000.0),
        ),
      );
      expect(updated, true);

      final saved = await (db.select(db.budgets)..where((b) => b.id.equals(budgetId))).getSingle();
      expect(saved.name, 'Updated Budget');
      expect(saved.amount, 60000.0);
      expect(saved.startDate, DateTime(2026, 11, 1));
    });

    test('deleteBudget deletes budget', () async {
      final budgetId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Monthly Budget',
          amount: 50000.0,
          startDate: DateTime(2026, 11, 1),
        ),
      );

      await repo.deleteBudget(budgetId);

      final budgets = await db.select(db.budgets).get();
      expect(budgets.isEmpty, true);
    });

    test('archiveBudget toggles archive status', () async {
      final budgetId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Budget To Archive',
          amount: 5000.0,
          startDate: DateTime(2026, 11, 1),
        ),
      );

      await repo.archiveBudget(budgetId, archive: true);

      final active = await repo.watchBudgetsWithProgress(includeArchived: false).first;
      expect(active.isEmpty, true);

      final all = await repo.watchBudgetsWithProgress(includeArchived: true).first;
      expect(all.length, 1);
      expect(all.first.isArchived, true);
    });

    test('over-budget calculation and progress flags', () async {
      final asOf = DateTime(2026, 11, 15);
      final account = await db.into(db.accounts).insert(
        AccountsCompanion.insert(name: 'M-Pesa'),
      );
      final food = await db.into(db.categories).insert(
        CategoriesCompanion.insert(name: 'Food'),
      );

      await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Food Budget',
          amount: 5000.0,
          categoryId: Value(food),
          startDate: DateTime(2026, 11, 1),
        ),
      );

      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Big Feast',
          amount: 6000.0,
          fulizaFee: const Value(40.0),
          type: const Value('expense'),
          categoryId: Value(food),
          transactionDate: DateTime(2026, 11, 10),
          accountId: Value(account),
        ),
      );

      final progressList = await repo.watchBudgetsWithProgress(asOf: asOf).first;
      expect(progressList.length, 1);
      final bp = progressList.first;

      expect(bp.spent, 6040.0);
      expect(bp.remaining, -1040.0);
      expect(bp.isOverBudget, true);
      expect(bp.progress, 1.0); // clamped to 1.0
      expect(bp.percentage, closeTo(120.8, 0.1));
    });

    test('custom period uses startDate and inclusive endDate', () async {
      final account = await db.into(db.accounts).insert(
        AccountsCompanion.insert(name: 'M-Pesa'),
      );
      await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Holiday Budget',
          amount: 10000.0,
          period: const Value('custom'),
          startDate: DateTime(2026, 12, 10),
          endDate: Value(DateTime(2026, 12, 20)),
        ),
      );

      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Before window',
          amount: 500.0,
          type: const Value('expense'),
          transactionDate: DateTime(2026, 12, 9, 23, 59),
          accountId: Value(account),
        ),
      );
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'On end date',
          amount: 1200.0,
          type: const Value('expense'),
          transactionDate: DateTime(2026, 12, 20, 18, 0),
          accountId: Value(account),
        ),
      );
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'After end date',
          amount: 700.0,
          type: const Value('expense'),
          transactionDate: DateTime(2026, 12, 21, 0, 1),
          accountId: Value(account),
        ),
      );

      final progress = await repo
          .watchBudgetsWithProgress(asOf: DateTime(2026, 12, 15))
          .first;
      expect(progress.single.spent, 1200.0);
    });

    test('rollover carries over unused amount from previous period only when eligible', () async {
      final account = await db.into(db.accounts).insert(
        AccountsCompanion.insert(name: 'M-Pesa'),
      );
      await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Eligible Rollover',
          amount: 5000.0,
          period: const Value('monthly'),
          startDate: DateTime(2026, 10, 1),
          rollover: const Value(true),
        ),
      );
      await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Brand New Rollover',
          amount: 4000.0,
          period: const Value('monthly'),
          startDate: DateTime(2026, 11, 5),
          rollover: const Value(true),
        ),
      );

      // Spent 3000 in October -> 2000 unspent rolls over to Eligible in November
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Oct Spend',
          amount: 3000.0,
          type: const Value('expense'),
          transactionDate: DateTime(2026, 10, 15),
          accountId: Value(account),
        ),
      );

      final list = await repo
          .watchBudgetsWithProgress(asOf: DateTime(2026, 11, 15))
          .first;
      final eligible = list.firstWhere((b) => b.name == 'Eligible Rollover');
      final brandNew = list.firstWhere((b) => b.name == 'Brand New Rollover');

      expect(eligible.rolloverAmount, 2000.0);
      expect(eligible.amount, 7000.0);
      expect(eligible.remaining, 7000.0);

      expect(brandNew.rolloverAmount, 0.0);
      expect(brandNew.amount, 4000.0);
    });

    test('multi-category budget combines subcategories from different parents', () async {
      final asOf = DateTime(2026, 11, 15);
      final account = await db.into(db.accounts).insert(
        AccountsCompanion.insert(name: 'M-Pesa'),
      );
      final foodParent = await db.into(db.categories).insert(
        CategoriesCompanion.insert(name: 'Food'),
      );
      final eatingOut = await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          name: 'Eating Out',
          parentId: Value(foodParent),
        ),
      );
      final snacks = await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          name: 'Snacks',
          parentId: Value(foodParent),
        ),
      );
      final giftsParent = await db.into(db.categories).insert(
        CategoriesCompanion.insert(name: 'Gifts'),
      );
      final friendTreats = await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          name: 'Treats',
          parentId: Value(giftsParent),
        ),
      );

      final budgetId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Social & Snacks',
          amount: 10000.0,
          startDate: DateTime(2026, 11, 1),
        ),
        categoryIds: [eatingOut, friendTreats],
      );
      final budget = await (db.select(db.budgets)
            ..where((b) => b.id.equals(budgetId)))
          .getSingle();

      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Lunch',
          amount: 1200.0,
          type: const Value('expense'),
          categoryId: Value(eatingOut),
          transactionDate: DateTime(2026, 11, 4),
          accountId: Value(account),
        ),
      );
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Coffee for Friend',
          amount: 600.0,
          type: const Value('expense'),
          categoryId: Value(friendTreats),
          transactionDate: DateTime(2026, 11, 5),
          accountId: Value(account),
        ),
      );
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Other Snack',
          amount: 900.0,
          type: const Value('expense'),
          categoryId: Value(snacks),
          transactionDate: DateTime(2026, 11, 6),
          accountId: Value(account),
        ),
      );

      final progress =
          (await repo.watchBudgetsWithProgress(asOf: asOf).first).single;
      expect(progress.isOverall, false);
      expect(progress.isMultiCategory, true);
      expect(progress.spent, 1800.0);
      expect(progress.categorySummary, 'Eating Out · Treats');

      final txns = await repo.watchBudgetTransactions(budget, asOf: asOf).first;
      expect(
        txns.map((t) => t.header),
        equals(['Coffee for Friend', 'Lunch']),
      );
    });

    test('multi-category budget combines parent + subcategory without double-counting overlap',
        () async {
      final asOf = DateTime(2026, 11, 15);
      final account = await db.into(db.accounts).insert(
        AccountsCompanion.insert(name: 'M-Pesa'),
      );
      final foodParent = await db.into(db.categories).insert(
        CategoriesCompanion.insert(name: 'Food'),
      );
      final groceries = await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          name: 'Groceries',
          parentId: Value(foodParent),
        ),
      );
      final miscParent = await db.into(db.categories).insert(
        CategoriesCompanion.insert(name: 'Miscellaneous'),
      );
      final impulse = await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          name: 'Impulse',
          parentId: Value(miscParent),
        ),
      );

      final budgetId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Food & Impulse',
          amount: 12000.0,
          startDate: DateTime(2026, 11, 1),
        ),
        // Intentionally include overlapping parent + child to verify deduplication.
        categoryIds: [foodParent, groceries, impulse],
      );
      final budget = await (db.select(db.budgets)
            ..where((b) => b.id.equals(budgetId)))
          .getSingle();

      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Naivas',
          amount: 2500.0,
          type: const Value('expense'),
          categoryId: Value(groceries),
          transactionDate: DateTime(2026, 11, 3),
          accountId: Value(account),
        ),
      );
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Gadget',
          amount: 1500.0,
          type: const Value('expense'),
          categoryId: Value(impulse),
          transactionDate: DateTime(2026, 11, 4),
          accountId: Value(account),
        ),
      );

      final progress =
          (await repo.watchBudgetsWithProgress(asOf: asOf).first).single;
      expect(progress.spent, 4000.0);

      final txns = await repo.watchBudgetTransactions(budget, asOf: asOf).first;
      expect(txns, hasLength(2));
    });

    test('updateBudget transitions between overall, multi, single, and deleteBudget cascades',
        () async {
      final catA = await db.into(db.categories).insert(
        CategoriesCompanion.insert(name: 'Cat A'),
      );
      final catB = await db.into(db.categories).insert(
        CategoriesCompanion.insert(name: 'Cat B'),
      );

      final id = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Flexible Budget',
          amount: 5000.0,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      expect(await repo.getBudgetCategoryIds(id), isEmpty);

      // overall -> multi
      await repo.updateBudget(
        BudgetsCompanion(id: Value(id)),
        categoryIds: [catA, catB],
      );
      expect(await repo.getBudgetCategoryIds(id), unorderedEquals([catA, catB]));

      // multi -> single
      await repo.updateBudget(
        BudgetsCompanion(id: Value(id)),
        categoryIds: [catB],
      );
      expect(await repo.getBudgetCategoryIds(id), equals([catB]));

      // single -> overall
      await repo.updateBudget(
        BudgetsCompanion(id: Value(id)),
        categoryIds: const [],
      );
      expect(await repo.getBudgetCategoryIds(id), isEmpty);
      final savedOverall = await (db.select(db.budgets)
            ..where((b) => b.id.equals(id)))
          .getSingle();
      expect(savedOverall.categoryId, isNull);

      // multi -> delete cascades
      await repo.updateBudget(
        BudgetsCompanion(id: Value(id)),
        categoryIds: [catA, catB],
      );
      expect(await repo.getBudgetCategoryIds(id), hasLength(2));
      await repo.deleteBudget(id);
      expect(await db.select(db.budgetCategories).get(), isEmpty);
    });

    test('categoryBreakdown aggregates per-category spend, rolls up unselected subcategories, and sorts descending',
        () async {
      final asOf = DateTime(2026, 11, 15);
      final account = await db.into(db.accounts).insert(
        AccountsCompanion.insert(name: 'M-Pesa'),
      );
      final treats = await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          name: 'Treats',
          colorHex: const Value('#E91E63'),
        ),
      );
      final treatsCoffee = await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          name: 'Coffee Treats',
          parentId: Value(treats),
          colorHex: const Value('#F06292'),
        ),
      );
      final misc = await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          name: 'Miscellaneous',
          colorHex: const Value('#9C27B0'),
        ),
      );
      final snacks = await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          name: 'Snacks',
          colorHex: const Value('#FF9800'),
        ),
      );

      await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Discretionary',
          amount: 10000.0,
          startDate: DateTime(2026, 11, 1),
        ),
        categoryIds: [treats, misc, snacks],
      );

      // Subcategory rolls up into selected parent Treats
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Artcaffe',
          amount: 1200.0,
          transactionCost: const Value(20.0),
          type: const Value('expense'),
          categoryId: Value(treatsCoffee),
          transactionDate: DateTime(2026, 11, 2),
          accountId: Value(account),
        ),
      );
      // Direct expense on Misc (largest total)
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Phone Cable',
          amount: 2000.0,
          type: const Value('expense'),
          categoryId: Value(misc),
          transactionDate: DateTime(2026, 11, 3),
          accountId: Value(account),
        ),
      );
      await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          header: 'Adapter',
          amount: 500.0,
          type: const Value('expense'),
          categoryId: Value(misc),
          transactionDate: DateTime(2026, 11, 4),
          accountId: Value(account),
        ),
      );

      final progress =
          (await repo.watchBudgetsWithProgress(asOf: asOf).first).single;
      expect(progress.categoryBreakdown, hasLength(3));
      expect(progress.categoryBreakdown[0].category.id, misc);
      expect(progress.categoryBreakdown[0].spent, 2500.0);
      expect(progress.categoryBreakdown[0].transactionCount, 2);
      expect(progress.categoryBreakdown[1].category.id, treats);
      expect(progress.categoryBreakdown[1].spent, 1220.0);
      expect(progress.categoryBreakdown[1].transactionCount, 1);
      expect(progress.categoryBreakdown[2].category.id, snacks);
      expect(progress.categoryBreakdown[2].spent, 0.0);
      expect(progress.categoryBreakdown[2].transactionCount, 0);
    });

    test(
        'watchDashboard & watchBudgetsWithProgress emit live budget inserts/edits/archives/deletes even while TransactionRepository.watchRecent is active',
        () async {
      final txnRepo = TransactionRepository(db);
      final txnSub = txnRepo.watchRecent().listen((_) {});
      addTearDown(txnSub.cancel);

      // Give TransactionRepository's stream a tick to register in StreamQueryStore first.
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final events = <List<BudgetWithProgress>>[];
      final budgetSub =
          repo.watchBudgetsWithProgress(asOf: DateTime(2026, 11, 15)).listen(
                events.add,
              );
      addTearDown(budgetSub.cancel);

      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(events.last, isEmpty);

      final id = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Groceries',
          amount: 5000.0,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(events.last.map((b) => b.name), equals(['Groceries']));

      await repo.updateBudget(
        BudgetsCompanion(id: Value(id), amount: const Value(7500.0)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(events.last.single.amount, 7500.0);

      await repo.archiveBudget(id, archive: true);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(events.last, isEmpty);

      await repo.archiveBudget(id, archive: false);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(events.last, hasLength(1));

      await repo.deleteBudget(id);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(events.last, isEmpty);
    });

    test(
        'watchDashboard groups by period, auto-computes deduplicated overall totals, tracks unbudgeted spend, and reconciles manual caps',
        () async {
      final asOf = DateTime(2026, 11, 15);
      final monthStart = DateTime(2026, 11, 1);
      final account = await db.into(db.accounts).insert(
            AccountsCompanion.insert(name: 'M-Pesa'),
          );
      final food = await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: 'Food'),
          );
      final groceries = await db.into(db.categories).insert(
            CategoriesCompanion.insert(
              name: 'Groceries',
              parentId: Value(food),
            ),
          );
      final transport = await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: 'Transport'),
          );
      final utilities = await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: 'Utilities'),
          );

      // Two monthly category budgets with overlapping category (Food + Groceries)
      final b1 = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Food Budget',
          amount: 4000.0,
          period: const Value('monthly'),
          startDate: monthStart,
        ),
        categoryIds: [food],
      );
      final b2 = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Groceries + Commute',
          amount: 6000.0,
          period: const Value('monthly'),
          startDate: monthStart,
        ),
        categoryIds: [groceries, transport],
      );
      // Weekly budget (should stay grouped separately from monthly!)
      await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Weekly Snacks',
          amount: 1500.0,
          period: const Value('weekly'),
          startDate: asOf,
        ),
        categoryIds: [food],
      );
      // Custom budget (grouped separately)
      await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Trip',
          amount: 9000.0,
          period: const Value('custom'),
          startDate: DateTime(2026, 11, 10),
          endDate: Value(DateTime(2026, 11, 20)),
        ),
        categoryIds: [transport],
      );
      // Archived monthly budget (must NOT be counted in activeOverviews)
      await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Old Archived',
          amount: 50000.0,
          period: const Value('monthly'),
          startDate: monthStart,
          isArchived: const Value(true),
        ),
      );

      // Spend 2000 on Groceries (covered by BOTH b1 & b2 — must count ONCE in overview!)
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Naivas',
              amount: 2000.0,
              type: const Value('expense'),
              categoryId: Value(groceries),
              transactionDate: DateTime(2026, 11, 14),
              accountId: Value(account),
            ),
          );
      // Spend 1000 on Transport (covered by b2)
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Matatu',
              amount: 1000.0,
              type: const Value('expense'),
              categoryId: Value(transport),
              transactionDate: DateTime(2026, 11, 15),
              accountId: Value(account),
            ),
          );
      // Spend 500 on Utilities (outside monthly category budgets)
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Water',
              amount: 500.0,
              type: const Value('expense'),
              categoryId: Value(utilities),
              transactionDate: DateTime(2026, 11, 15),
              accountId: Value(account),
            ),
          );

      var dash = await repo.watchDashboard(asOf: asOf).first;
      expect(dash.activeOverviews.map((o) => o.period),
          equals(['monthly', 'weekly', 'custom']));

      final monthly = dash.overviewForPeriod('monthly')!;
      expect(monthly.hasManualOverall, isFalse);
      expect(monthly.categoryBudgetCount, 2);
      expect(monthly.allocatedAmount, 10000.0); // 4000 + 6000
      expect(monthly.effectiveLimit, 10000.0);
      expect(monthly.hasOverlappingCategories, isTrue);
      // Deduplicated covered spend = 2000 + 1000 = 3000 (NOT 2000 + 2000 + 1000 = 5000!)
      expect(monthly.coveredSpent, 3000.0);
      expect(monthly.effectiveSpent, 3000.0);
      // All period spend = 2000 + 1000 + 500 = 3500 -> unbudgeted = 500
      expect(monthly.allPeriodSpent, 3500.0);
      expect(monthly.unbudgetedSpent, 500.0);

      // Weekly stays independent: 2000 on Nov 14 (within Nov 9..Nov 16 week)
      final weekly = dash.overviewForPeriod('weekly')!;
      expect(weekly.effectiveLimit, 1500.0);
      expect(weekly.effectiveSpent, 2000.0);
      expect(weekly.isOverBudget, isTrue);

      // Add a manual monthly overall budget of 8,000 -> over-allocated by 2,000
      final overallId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Monthly Cap',
          amount: 8000.0,
          period: const Value('monthly'),
          startDate: monthStart,
        ),
      );
      dash = await repo.watchDashboard(asOf: asOf).first;
      final monthlyWithCap = dash.overviewForPeriod('monthly')!;
      expect(monthlyWithCap.hasSingleManualOverall, isTrue);
      expect(monthlyWithCap.effectiveLimit, 8000.0);
      expect(monthlyWithCap.effectiveSpent, 3500.0);
      expect(monthlyWithCap.isOverAllocated, isTrue);
      expect(monthlyWithCap.overAllocatedAmount, 2000.0);
      expect(monthlyWithCap.unallocatedCents, 0);

      // Raise manual overall cap to 12,000 -> 2,000 unallocated
      await repo.updateBudget(
        BudgetsCompanion(id: Value(overallId), amount: const Value(12000.0)),
      );
      dash = await repo.watchDashboard(asOf: asOf).first;
      final monthlyRoom = dash.overviewForPeriod('monthly')!;
      expect(monthlyRoom.isOverAllocated, isFalse);
      expect(monthlyRoom.unallocatedAmount, 2000.0);

      // Add a second manual overall budget of 3,000 -> combined 15,000 overall limit
      await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Extra Overall',
          amount: 3000.0,
          period: const Value('monthly'),
          startDate: monthStart,
        ),
      );
      dash = await repo.watchDashboard(asOf: asOf).first;
      final monthlyMultiOverall = dash.overviewForPeriod('monthly')!;
      expect(monthlyMultiOverall.hasMultipleManualOveralls, isTrue);
      expect(monthlyMultiOverall.manualOverallAmount, 15000.0);
      expect(monthlyMultiOverall.effectiveLimit, 15000.0);
      expect(monthlyMultiOverall.effectiveSpent, 3500.0);
      expect(monthlyMultiOverall.unallocatedAmount, 5000.0);
      expect(b1, greaterThan(0));
      expect(b2, greaterThan(0));
    });

    test(
        'watchBudgetContributions excludes zero-split fallback leakage, reports exact split & FX KES shares, and conserves FX cents',
        () async {
      final asOf = DateTime(2026, 11, 15);
      final usdAccount = await db.into(db.accounts).insert(
            AccountsCompanion.insert(
              name: 'USD Card',
              currency: const Value('USD'),
            ),
          );
      await db.into(db.exchangeRates).insert(
            ExchangeRatesCompanion.insert(
              currencyCode: 'USD',
              rateToKesScaled: 1333300, // 133.33 KES
            ),
            mode: InsertMode.insertOrReplace,
          );
      final food = await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: 'Food'),
          );
      final transport = await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: 'Transport'),
          );
      final utilities = await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: 'Utilities'),
          );

      final foodBudgetId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Food Budget',
          amount: 50000.0,
          startDate: DateTime(2026, 11, 1),
        ),
        categoryIds: [food],
      );
      final transportBudgetId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Transport Budget',
          amount: 50000.0,
          startDate: DateTime(2026, 11, 1),
        ),
        categoryIds: [transport],
      );
      final utilitiesBudgetId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Utilities Budget',
          amount: 50000.0,
          startDate: DateTime(2026, 11, 1),
        ),
        categoryIds: [utilities],
      );
      final overallId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Overall',
          amount: 100000.0,
          startDate: DateTime(2026, 11, 1),
        ),
      );

      final txnRepo = TransactionRepository(db);
      // Parent categoryId = Food, but 100% of splits belong to Transport & Utilities!
      await txnRepo.insertWithSplits(
        TransactionsCompanion.insert(
          header: 'USD Receipt',
          amount: 10.0,
          type: const Value('expense'),
          categoryId: Value(food),
          accountId: Value(usdAccount),
          transactionDate: DateTime(2026, 11, 12),
        ),
        [
          TransactionSplitModel(categoryId: transport, amount: 3.33),
          TransactionSplitModel(categoryId: utilities, amount: 6.67),
        ],
      );

      final budgets = await repo.watchBudgetsWithProgress(asOf: asOf).first;
      final foodB = budgets.firstWhere((b) => b.id == foodBudgetId);
      final transportB = budgets.firstWhere((b) => b.id == transportBudgetId);
      final utilitiesB = budgets.firstWhere((b) => b.id == utilitiesBudgetId);
      final overallB = budgets.firstWhere((b) => b.id == overallId);

      // Food must have 0 spent and 0 contributing transactions (no fallback leakage!)
      expect(foodB.spentCents, 0);
      final foodContribs =
          await repo.watchBudgetContributions(foodB.budget, asOf: asOf).first;
      expect(foodContribs, isEmpty);

      // 10.00 USD * 133.33 = 1333.30 KES = 133330 cents conserved exactly across splits
      expect(
        transportB.spentCents + utilitiesB.spentCents,
        equals(overallB.spentCents),
      );
      expect(overallB.spentCents, 133330);

      final transportContribs = await repo
          .watchBudgetContributions(transportB.budget, asOf: asOf)
          .first;
      expect(transportContribs, hasLength(1));
      expect(transportContribs.single.contributedKesCents, transportB.spentCents);
      expect(transportContribs.single.isPartialSplit, isTrue);
      expect(transportContribs.single.isForeignCurrency, isTrue);
      expect(transportContribs.single.originalTotal, 10.0);
    });

    test(
        'getPeriodHistory carries over rollover and watchPeriodHistory updates reactively',
        () async {
      final asOf = DateTime(2026, 11, 15);
      final food = await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: 'Food'),
          );
      final budgetId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Rollover Food',
          amount: 5000.0,
          period: const Value('monthly'),
          startDate: DateTime(2026, 9, 1),
          rollover: const Value(true),
        ),
        categoryIds: [food],
      );
      final budget = await (db.select(db.budgets)
            ..where((b) => b.id.equals(budgetId)))
          .getSingle();

      // Sep expense: 3000 -> 2000 rolls into Oct (so Oct budgeted = 7000)
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Sep Groceries',
              amount: 3000.0,
              type: const Value('expense'),
              categoryId: Value(food),
              transactionDate: DateTime(2026, 9, 15),
            ),
          );

      final historyEvents = <List<BudgetPeriodSnapshot>>[];
      final sub = repo
          .watchPeriodHistory(budget, periods: 2, asOf: asOf)
          .listen(historyEvents.add);
      addTearDown(sub.cancel);

      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(historyEvents.last, hasLength(2));
      // Oct (index 0) gets +2000 carry-in from Sep -> 7000
      expect(historyEvents.last[0].budgeted, 7000.0);
      expect(historyEvents.last[0].spent, 0.0);
      // Sep (index 1) has no prior period before startDate -> 5000
      expect(historyEvents.last[1].budgeted, 5000.0);
      expect(historyEvents.last[1].spent, 3000.0);

      // Insert Oct transaction while watching -> reactive stream updates!
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Oct Groceries',
              amount: 6000.0,
              type: const Value('expense'),
              categoryId: Value(food),
              transactionDate: DateTime(2026, 10, 12),
            ),
          );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(historyEvents.last[0].spent, 6000.0);
      expect(historyEvents.last[0].isOverBudget, isFalse);
    });

    test('integer-cents math avoids float drift in models, alerts, and over-allocated splits',
        () {
      final budget = Budget(
        id: 1,
        name: 'Precision',
        amount: 0.30,
        period: 'monthly',
        categoryId: null,
        startDate: DateTime(2026, 11, 1),
        endDate: null,
        rollover: false,
        isArchived: false,
        createdAt: DateTime(2026, 11, 1),
      );
      final exact = BudgetWithProgress(
        budget: budget,
        spent: 0.1 + 0.2,
      );
      expect(exact.isOverBudget, isFalse);
      expect(exact.remainingCents, 0);

      // 24.0 / 30.0 = 80% exact boundary
      final before = [
        BudgetWithProgress(
          budget: budget.copyWith(amount: 30.0),
          spent: 23.99,
        ),
      ];
      final after = [
        BudgetWithProgress(
          budget: budget.copyWith(amount: 30.0),
          spent: 24.0,
        ),
      ];
      final alerts = BudgetAlertEvaluator.evaluateCrossedThresholds(
        before: before,
        after: after,
      );
      expect(alerts, hasLength(1));
      expect(alerts.single.level, BudgetAlertLevel.warning80);

      // Over-allocated split rows + non-positive split ignored
      final scaled = TransactionSplitAllocator.allocateExpenseCents(
        fallbackCategoryId: 99,
        amountCents: 10000,
        feeCents: 300,
        splits: const [
          (categoryId: 1, amountCents: 8000),
          (categoryId: 2, amountCents: 4000),
          (categoryId: 3, amountCents: 0),
        ],
      );
      expect(scaled, hasLength(2));
      expect(scaled.fold<int>(0, (s, a) => s + a.cents), 10300);
    });
  });
}
