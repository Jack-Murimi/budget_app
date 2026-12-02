import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/budgets/repositories/budget_repository.dart';
import 'package:budget_app/features/portability/services/database_backup_service.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late AppDatabase restoredDb;
  late BudgetRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    restoredDb = AppDatabase.forTesting(NativeDatabase.memory());
    repo = BudgetRepository(db);
  });

  tearDown(() async {
    await db.close();
    await restoredDb.close();
  });

  test('persists per-category caps, detects overCap, and roundtrips backup',
      () async {
    final foodId = await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            name: 'Food',
            transactionType: const Value('expense'),
          ),
        );
    final travelId = await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            name: 'Travel',
            transactionType: const Value('expense'),
          ),
        );

    final now = DateTime.now();
    await repo.insertBudget(
      BudgetsCompanion.insert(
        name: 'Living',
        amount: 20000.0,
        period: const Value('monthly'),
        startDate: DateTime(now.year, now.month, 1),
      ),
      categoryIds: [foodId, travelId],
      categoryCaps: {foodId: 8000.0},
    );

    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Supermarket',
            amount: 9500.0,
            type: const Value('expense'),
            categoryId: Value(foodId),
            transactionDate: now,
          ),
        );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Matatu',
            amount: 2000.0,
            type: const Value('expense'),
            categoryId: Value(travelId),
            transactionDate: now,
          ),
        );

    final budgets = await repo.watchBudgetsWithProgress(asOf: now).first;
    expect(budgets.length, 1);
    final breakdown = budgets.first.categoryBreakdown;
    final foodSlice = breakdown.firstWhere((b) => b.category.id == foodId);
    final travelSlice = breakdown.firstWhere((b) => b.category.id == travelId);

    expect(foodSlice.hasCap, isTrue);
    expect(foodSlice.capAmount, 8000.0);
    expect(foodSlice.spent, 9500.0);
    expect(foodSlice.isOverCap, isTrue);

    expect(travelSlice.hasCap, isFalse);
    expect(travelSlice.capAmount, isNull);
    expect(travelSlice.isOverCap, isFalse);

    // Backup & restore roundtrip preserves capAmount.
    final snap = await DatabaseBackupService(db).snapshot();
    await DatabaseBackupService(restoredDb).restore(snap);
    final restoredBudgets =
        await BudgetRepository(restoredDb).watchBudgetsWithProgress(asOf: now).first;
    final restoredFood = restoredBudgets.first.categoryBreakdown
        .firstWhere((b) => b.category.id == foodId);
    expect(restoredFood.capAmount, 8000.0);
  });
}
