import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/accounts/repositories/exchange_rate_repository.dart';
import 'package:budget_app/features/accounts/screens/accounts_screen.dart';
import 'package:budget_app/features/home/screens/home_screen.dart';
import 'package:budget_app/features/home/widgets/category_pie_chart.dart';
import 'package:budget_app/features/transactions/models/transaction_model.dart';
import 'package:budget_app/main.dart';
import 'package:budget_app/shared/providers/theme_provider.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'HomeScreen displays converted Net worth hero card, KES-converted monthly summary, and opens AccountsScreen on tap',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.customStatement('PRAGMA foreign_keys = ON');
    addTearDown(db.close);

    await ExchangeRateRepository(db).upsertRate(
      currencyCode: 'USD',
      rateToKes: 130.0,
    );

    final accounts = await db.select(db.accounts).get();
    final mpesaId = accounts.firstWhere((a) => a.type == 'mpesa').id;
    await (db.update(db.accounts)..where((a) => a.id.equals(mpesaId))).write(
      const AccountsCompanion(initialBalance: Value(10000.0)),
    );
    final usdAccId = await db.into(db.accounts).insert(
          AccountsCompanion.insert(
            name: 'USD Freelance',
            currency: const Value('USD'),
            initialBalance: const Value(100.0),
          ),
        );

    final now = DateTime.now();
    // +100 USD income (= +13,000 KES) -> USD balance becomes 200 USD (26,000 KES)
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'USD Client',
            amount: 100.0,
            type: const Value('income'),
            accountId: Value(usdAccId),
            transactionDate: now,
          ),
        );
    // -2,000 KES expense -> M-Pesa balance becomes 8,000 KES
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Groceries',
            amount: 2000.0,
            type: const Value('expense'),
            accountId: Value(mpesaId),
            transactionDate: now,
          ),
        );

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
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Total net worth = 8,000 + 200 * 130 = 34,000.00 KES
    expect(find.text('KES 34,000.00'), findsOneWidget);
    expect(find.text('Net worth'), findsOneWidget);
    expect(find.text('spent this month'), findsNothing);

    // Monthly net cashflow pill = 13,000 - 2,000 = +KES 11,000.00
    expect(find.text('+KES 11,000.00'), findsOneWidget);
    // Summary pills use compact formatting
    expect(find.text('KES 13.0K'), findsOneWidget);
    expect(find.text('KES 2.0K'), findsOneWidget);

    await tester.tap(find.text('Net worth'));
    await tester.pumpAndSettle();
    expect(find.byType(AccountsScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets('CategoryPieChartSection converts foreign currency expenses to KES',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.customStatement('PRAGMA foreign_keys = ON');
    addTearDown(db.close);

    await ExchangeRateRepository(db).upsertRate(
      currencyCode: 'USD',
      rateToKes: 130.0,
    );
    final usdAccId = await db.into(db.accounts).insert(
          AccountsCompanion.insert(
            name: 'USD Card',
            currency: const Value('USD'),
          ),
        );
    final catId = await db.into(db.categories).insert(
          CategoriesCompanion.insert(name: 'Software'),
        );

    final now = DateTime.now();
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
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CategoryPieChartSection(
                transactions: [
                  TransactionModel(
                    id: 1,
                    header: 'Cloud Hosting',
                    amount: 10.0,
                    type: 'expense',
                    categoryId: catId,
                    accountId: usdAccId,
                    transactionDate: now,
                    createdAt: now,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 10 USD * 130 = 1,300 KES
    expect(find.text('1,300'), findsOneWidget);
    expect(find.text('Ksh 1,300 (100.0%)'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets(
      'HomeScreen shows Accounts header with See all and masks all Home cards when Discreet Mode is toggled',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.customStatement('PRAGMA foreign_keys = ON');
    addTearDown(db.close);

    final accounts = await db.select(db.accounts).get();
    final mpesaId = accounts.firstWhere((a) => a.type == 'mpesa').id;
    final catId = await db.into(db.categories).insert(
          CategoriesCompanion.insert(name: 'Food'),
        );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Lunch',
            amount: 1200.0,
            type: const Value('expense'),
            categoryId: Value(catId),
            accountId: Value(mpesaId),
            transactionDate: DateTime.now(),
          ),
        );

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
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Accounts'), findsOneWidget);
    expect(find.text('See all'), findsAtLeastNWidgets(2));
    expect(find.text('Ksh 1,200 (100.0%)'), findsOneWidget);

    // Toggle Discreet Mode via AppBar eye icon
    await tester.tap(find.byIcon(PhosphorIconsRegular.eye));
    await tester.pumpAndSettle();

    expect(find.text('Ksh •••••'), findsWidgets);
    expect(find.text('Ksh ••••• (100.0%)'), findsOneWidget);
    expect(find.text('KES -1,200.00'), findsNothing);
    expect(find.text('Ksh 1,200 (100.0%)'), findsNothing);

    // Disable Discreet Mode and verify Accounts 'See all' opens AccountsScreen
    await tester.tap(find.byIcon(PhosphorIconsRegular.eyeSlash));
    await tester.pumpAndSettle();
    final accountsSeeAll = find.text('See all').first;
    await tester.ensureVisible(accountsSeeAll);
    await tester.tap(accountsSeeAll);
    await tester.pumpAndSettle();
    expect(find.byType(AccountsScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });
}
