import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/add_transaction/screens/add_transaction_screen.dart';
import 'package:budget_app/features/debts/repositories/debt_repository.dart';
import 'package:budget_app/features/debts/screens/debts_screen.dart';
import 'package:budget_app/features/debts/screens/loan_detail_screen.dart';
import 'package:budget_app/main.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {

  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestApp(ProviderContainer container) {
    return UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: DebtsScreen()),
    );
  }

  testWidgets('renders horizontal pills and switches tabs and FAB labels',
      (tester) async {
    final container =
        ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    await tester.pumpWidget(buildTestApp(container));
    await tester.pumpAndSettle();

    expect(find.text('Loans & Debts'), findsOneWidget);
    expect(find.text('They owe me'), findsOneWidget);
    expect(find.text('I owe them'), findsOneWidget);
    expect(find.text('Lend money'), findsOneWidget);
    expect(find.text('No loans given'), findsOneWidget);

    // Switch to "I owe them"
    await tester.tap(find.text('I owe them'));
    await tester.pumpAndSettle();

    expect(find.text('Add debt'), findsOneWidget);
    expect(find.text('No debts owed'), findsOneWidget);

    // Switch back to "They owe me"
    await tester.tap(find.text('They owe me'));
    await tester.pumpAndSettle();

    expect(find.text('Lend money'), findsOneWidget);
  });

  testWidgets('shows lent loan and navigates to LoanDetailScreen',
      (tester) async {
    final repo = DebtRepository(db);
    final debtId = await repo.create(
      direction: 'lent',
      counterparty: 'Alice Smith',
      principal: 5000,
      interest: 0,
      product: 'personal',
    );

    final debt =
        await (db.select(db.debts)..where((row) => row.id.equals(debtId)))
            .getSingle();

    await repo.repay(debt: debt, amount: 2000);

    final container =
        ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    await tester.pumpWidget(buildTestApp(container));
    await tester.pumpAndSettle();

    // Person card should be visible
    expect(find.text('Alice Smith'), findsOneWidget);
    expect(find.text('1 repayment'), findsOneWidget);

    // Tap to open LoanDetailScreen
    await tester.tap(find.text('Alice Smith'));
    await tester.pumpAndSettle();

    expect(find.byType(LoanDetailScreen), findsOneWidget);
    expect(find.text('Total lent'), findsOneWidget);
    expect(find.text('Repaid'), findsOneWidget);
    expect(find.text('Outstanding'), findsOneWidget);
    expect(find.text('Record repayment'), findsOneWidget);
    expect(find.text('Loan disbursed'), findsOneWidget);
    expect(find.text('Repayment'), findsOneWidget);

    // Tap record repayment and verify dialog opens
    await tester.tap(find.text('Record repayment'));
    await tester.pumpAndSettle();
    expect(find.text('Repay Alice Smith'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('shows settled loan with badge and separated section',
      (tester) async {
    final repo = DebtRepository(db);
    final debtId = await repo.create(
      direction: 'lent',
      counterparty: 'Bob Builder',
      principal: 1000,
      interest: 0,
      product: 'personal',
    );
    final debt =
        await (db.select(db.debts)..where((row) => row.id.equals(debtId)))
            .getSingle();
    await repo.repay(debt: debt, amount: 1000);

    final container =
        ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    await tester.pumpWidget(buildTestApp(container));
    await tester.pumpAndSettle();

    expect(find.text('Bob Builder'), findsOneWidget);
    expect(find.text('Settled'), findsWidgets);
  });

  testWidgets('shows borrowed debt on borrowed tab', (tester) async {
    final repo = DebtRepository(db);
    await repo.create(
      direction: 'borrowed',
      counterparty: 'Bank Loan',
      principal: 15000,
      interest: 500,
      product: 'mshwari',
    );

    final container =
        ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    await tester.pumpWidget(buildTestApp(container));
    await tester.pumpAndSettle();

    // Default tab is "They owe me" - should not show Bank Loan
    expect(find.text('Bank Loan'), findsNothing);

    // Switch to "I owe them"
    await tester.tap(find.text('I owe them'));
    await tester.pumpAndSettle();

    expect(find.text('Bank Loan'), findsOneWidget);
    expect(find.text('Repay'), findsOneWidget);

    // Tapping a borrowed debt opens LoanDetailScreen with Total borrowed
    await tester.tap(find.text('Bank Loan'));
    await tester.pumpAndSettle();

    expect(find.byType(LoanDetailScreen), findsOneWidget);
    expect(find.text('Total borrowed'), findsOneWidget);
  });

  testWidgets('creating debt with explicit account picker and editing/deleting via LoanDetailScreen',
      (tester) async {
    final container =
        ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    await tester.pumpWidget(buildTestApp(container));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lend money'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Person (borrower)'),
      'Grace',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Principal (KES)'),
      '2000',
    );
    // Account picker is visible and selectable
    expect(find.text('Account'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Grace'), findsOneWidget);

    // Open LoanDetailScreen and edit
    await tester.tap(find.text('Grace'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit debt'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Person or lender').evaluate().isNotEmpty
          ? find.widgetWithText(TextFormField, 'Person or lender')
          : find.widgetWithText(TextFormField, 'Person (borrower)'),
      'Grace Updated',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Grace Updated'), findsOneWidget);

    // Delete debt cleanly
    await tester.tap(find.byTooltip('Delete debt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.byType(LoanDetailScreen), findsNothing);
    expect(await db.select(db.debts).get(), isEmpty);
  });

  testWidgets('DebtsScreen shows excess badge/amount and records unrecorded repayment from AppBar',
      (tester) async {
    final repo = DebtRepository(db);
    await repo.repayLentByCounterparty(
      counterparty: 'Otieno',
      amount: 300,
    );

    final container =
        ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    await tester.pumpWidget(buildTestApp(container));
    await tester.pumpAndSettle();

    expect(find.text('Otieno'), findsOneWidget);
    expect(find.text('Excess'), findsWidgets);
    expect(find.text('KES 300.00'), findsOneWidget);

    // Record another unrecorded repayment via AppBar button.
    await tester.tap(find.byTooltip('Record repayment'));
    await tester.pumpAndSettle();
    expect(find.text('Record loan repayment'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Person (borrower)'),
      'Wamboi',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Amount (KES)'),
      '450',
    );
    await tester.tap(find.text('Record'));
    await tester.pumpAndSettle();

    expect(find.text('Wamboi'), findsOneWidget);
    expect(find.text('KES 450.00'), findsOneWidget);
    final wamboi = (await db.select(db.debts).get())
        .firstWhere((d) => d.counterparty == 'Wamboi');
    expect(wamboi.principal, 0.0);
    expect(wamboi.outstanding, -450.0);
  });

  testWidgets('TransactionForm records unrecorded Loan Repayment Received and overpayment excess',
      (tester) async {
    await db.customStatement('PRAGMA foreign_keys = ON');
    final container =
        ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: AddTransactionScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // 1. No existing lent debts: switch to Income, enter 300 from Ken, pick Loan Repayment Received.
    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '300');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title *'),
      'Old loan repaid',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Received from'),
      'Ken',
    );
    await tester.pumpAndSettle();

    final chooseCat = find.text('Choose a category');
    await tester.ensureVisible(chooseCat);
    await tester.tap(chooseCat);
    await tester.pumpAndSettle();
    final catFinder = find.text('Loan Repayment Received').first;
    await tester.ensureVisible(catFinder);
    await tester.tap(catFinder);
    await tester.pumpAndSettle();

    expect(
      find.text('Unrecorded loan — will credit Ken as excess'),
      findsOneWidget,
    );

    final saveBtn = find.widgetWithText(FilledButton, 'Save Transaction');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    final kenDebt = (await db.select(db.debts).get())
        .firstWhere((d) => d.counterparty == 'Ken');
    expect(kenDebt.principal, 0.0);
    expect(kenDebt.outstanding, -300.0);

    // 2. Existing lent debt: Mary owes 200 and sends 350 -> 150 excess.
    final accountId = (await db.select(db.accounts).get()).first.id;
    final maryId = await DebtRepository(db).create(
      direction: 'lent',
      counterparty: 'Mary',
      principal: 200,
      interest: 0,
      product: 'personal',
      accountId: accountId,
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          key: ValueKey('second_form'),
          home: AddTransactionScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '350');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title *'),
      'Mary repayment',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Received from'),
      'Mary',
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Choose a category'));
    await tester.tap(find.text('Choose a category'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Loan Repayment Received').first);
    await tester.tap(find.text('Loan Repayment Received').first);
    await tester.pumpAndSettle();

    expect(
      find.text('Will leave an excess of KES 150.00 (reduces their next loan)'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save Transaction'));
    await tester.tap(find.widgetWithText(FilledButton, 'Save Transaction'));
    await tester.pumpAndSettle();

    final maryDebt = await (db.select(db.debts)
          ..where((d) => d.id.equals(maryId)))
        .getSingle();
    expect(maryDebt.outstanding, -150.0);
    // Ensure transaction was saved with income type.
    final txns = await db.select(db.transactions).get();
    expect(txns.any((t) => t.header == 'Mary repayment' && t.amount == 350.0),
        isTrue);
  });
}
