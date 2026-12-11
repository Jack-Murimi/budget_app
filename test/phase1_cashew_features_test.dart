import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/budgets/models/budget_model.dart';
import 'package:budget_app/features/budgets/repositories/budget_repository.dart';
import 'package:budget_app/features/budgets/utils/budget_pacing_helper.dart';
import 'package:budget_app/features/budgets/utils/budget_period_helper.dart';
import 'package:budget_app/features/recurring/models/recurring_model.dart';
import 'package:budget_app/features/transactions/models/calendar_day_summary.dart';
import 'package:budget_app/features/transactions/models/transaction_model.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BudgetPacingHelper', () {
    Budget makeBudget({double amount = 30000.0}) => Budget(
          id: 1,
          name: 'Monthly',
          amount: amount,
          period: 'monthly',
          categoryId: null,
          startDate: DateTime(2026, 11, 1),
          endDate: null,
          rollover: false,
          isArchived: false,
          createdAt: DateTime(2026, 11, 1),
        );

    test('computes onTrack and safeDailyCents on day 10 of 30', () {
      final bp = BudgetWithProgress(budget: makeBudget(), spent: 8000.0);
      final summary = BudgetPacingHelper.evaluate(
        bp,
        now: DateTime(2026, 11, 10, 12),
      );
      expect(summary.totalDays, 30);
      expect(summary.elapsedDays, 10);
      expect(summary.remainingDays, 21);
      expect(summary.status, BudgetPaceStatus.onTrack);
      // Expected to date = 30000 * 10 / 30 = 10000; delta = 2000
      expect(summary.expectedSpentToDateCents, 1000000);
      expect(summary.paceDeltaCents, 200000);
      // Remaining = 22000 over 21 days -> 1047.61/day
      expect(summary.safeDailyCents, 2200000 ~/ 21);
    });

    test('detects overPace when spending ahead of elapsed days', () {
      final bp = BudgetWithProgress(budget: makeBudget(), spent: 15000.0);
      final summary = BudgetPacingHelper.evaluate(
        bp,
        now: DateTime(2026, 11, 10),
      );
      expect(summary.status, BudgetPaceStatus.overPace);
      expect(summary.paceDeltaCents, -500000);
    });

    test('detects overBudget when spent exceeds total', () {
      final bp = BudgetWithProgress(budget: makeBudget(), spent: 32000.0);
      final summary = BudgetPacingHelper.evaluate(
        bp,
        now: DateTime(2026, 11, 10),
      );
      expect(summary.status, BudgetPaceStatus.overBudget);
      expect(summary.safeDailyCents, 0);
    });

    test('handles upcoming, ended, and single-day custom budgets cleanly', () {
      final upcomingBudget = Budget(
        id: 2,
        name: 'December Trip',
        amount: 10000.0,
        period: 'custom',
        categoryId: null,
        startDate: DateTime(2026, 12, 20),
        endDate: DateTime(2026, 12, 29),
        rollover: false,
        isArchived: false,
        createdAt: DateTime(2026, 12, 1),
      );
      final bp = BudgetWithProgress(budget: upcomingBudget, spent: 0.0);

      final beforeStart = DateTime(2026, 12, 15);
      expect(BudgetPeriodHelper.isUpcoming(upcomingBudget, now: beforeStart),
          isTrue);
      expect(BudgetPeriodHelper.daysUntilStart(upcomingBudget, now: beforeStart),
          5);
      expect(BudgetPeriodHelper.totalDays(upcomingBudget, now: beforeStart), 10);
      expect(
          BudgetPeriodHelper.daysRemaining(upcomingBudget, now: beforeStart), 10);

      final upcomingSummary =
          BudgetPacingHelper.evaluate(bp, now: beforeStart);
      expect(upcomingSummary.status, BudgetPaceStatus.upcoming);
      expect(upcomingSummary.elapsedDays, 0);
      expect(upcomingSummary.remainingDays, 10);
      expect(upcomingSummary.daysUntilStart, 5);
      expect(upcomingSummary.safeDailyCents, 1000000 ~/ 10);

      final afterEnd = DateTime(2026, 12, 30);
      expect(BudgetPeriodHelper.isEnded(upcomingBudget, now: afterEnd), isTrue);
      expect(BudgetPeriodHelper.daysRemaining(upcomingBudget, now: afterEnd), 0);
      expect(
        BudgetPacingHelper.evaluate(bp, now: afterEnd).status,
        BudgetPaceStatus.ended,
      );

      final singleDay = upcomingBudget.copyWith(
        startDate: DateTime(2026, 12, 25),
        endDate: Value(DateTime(2026, 12, 25)),
      );
      expect(
        BudgetPeriodHelper.totalDays(singleDay, now: DateTime(2026, 12, 25)),
        1,
      );
      expect(
        BudgetPeriodHelper.daysRemaining(singleDay, now: DateTime(2026, 12, 25)),
        1,
      );
    });
  });

  group('CalendarAggregator', () {
    TransactionModel makeTxn({
      required int id,
      required double amount,
      required String type,
      required DateTime date,
    }) =>
        TransactionModel(
          id: id,
          header: 'Txn $id',
          amount: amount,
          type: type,
          transactionDate: date,
          createdAt: date,
          accountId: 1,
        );

    test('aggregates daily income/expense excluding transfers and adds bills', () {
      final month = DateTime(2026, 12, 1);
      final txns = [
        makeTxn(
          id: 1,
          amount: 5000,
          type: 'income',
          date: DateTime(2026, 12, 5, 9),
        ),
        makeTxn(
          id: 2,
          amount: 1200,
          type: 'expense',
          date: DateTime(2026, 12, 5, 14),
        ),
        makeTxn(
          id: 3,
          amount: 3000,
          type: 'transfer',
          date: DateTime(2026, 12, 5, 16),
        ),
      ];
      final recurring = [
        RecurringModel(
          id: 1,
          accountId: 1,
          amount: 2999,
          type: 'expense',
          payee: 'Internet',
          frequency: 'monthly',
          intervalCount: 1,
          startDate: DateTime(2026, 1, 15),
          nextDueDate: DateTime(2026, 12, 15),
          isActive: true,
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        ),
      ];

      final data = CalendarAggregator.aggregateMonth(
        month: month,
        transactions: txns,
        recurring: recurring,
      );

      expect(data.totalIncome, 5000.0);
      expect(data.totalExpense, 1200.0);
      expect(data.net, 3800.0);

      final dec5 = data.days[DateTime(2026, 12, 5)];
      expect(dec5, isNotNull);
      expect(dec5!.income, 5000.0);
      expect(dec5.expense, 1200.0);
      expect(dec5.transactions.length, 3);

      final dec15 = data.days[DateTime(2026, 12, 15)];
      expect(dec15, isNotNull);
      expect(dec15!.upcomingBills.length, 1);
      expect(dec15.upcomingBills.first.payee, 'Internet');
    });
  });

  group('BudgetRepository.getPeriodHistory', () {
    late AppDatabase db;
    late BudgetRepository repo;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = BudgetRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('aggregates completed past monthly periods respecting startDate', () async {
      final catId = await db.into(db.categories).insert(
            CategoriesCompanion.insert(
              name: 'Food',
              transactionType: const Value('expense'),
            ),
          );
      final budgetId = await repo.insertBudget(
        BudgetsCompanion.insert(
          name: 'Food Budget',
          amount: 10000.0,
          period: const Value('monthly'),
          categoryId: Value(catId),
          startDate: DateTime(2026, 10, 1),
        ),
        categoryIds: [catId],
      );
      final budget = await (db.select(db.budgets)
            ..where((b) => b.id.equals(budgetId)))
          .getSingle();

      // Oct expense: 6,000
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Oct Groceries',
              amount: 6000.0,
              type: const Value('expense'),
              categoryId: Value(catId),
              transactionDate: DateTime(2026, 10, 15),
            ),
          );
      // Nov expense: 11,500 (over budget)
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Nov Groceries',
              amount: 11500.0,
              type: const Value('expense'),
              categoryId: Value(catId),
              transactionDate: DateTime(2026, 11, 10),
            ),
          );

      final history = await repo.getPeriodHistory(
        budget,
        asOf: DateTime(2026, 12, 3),
      );
      expect(history.length, 2);
      // Newest first: Nov 2026, then Oct 2026
      expect(history[0].start, DateTime(2026, 11, 1));
      expect(history[0].spent, 11500.0);
      expect(history[0].isOverBudget, isTrue);

      expect(history[1].start, DateTime(2026, 10, 1));
      expect(history[1].spent, 6000.0);
      expect(history[1].isOverBudget, isFalse);
    });
  });
}
