import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/debts/repositories/debt_repository.dart';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {

  late AppDatabase db;
  late DebtRepository repo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.customStatement('PRAGMA foreign_keys = ON');
    repo = DebtRepository(db);
  });

  tearDown(() => db.close());

  test(
      'records repayment, updates outstanding balance, and creates ledger transaction',
      () async {
    final accountId = await db
        .into(db.accounts)
        .insert(AccountsCompanion.insert(name: 'M-Pesa'));
    final debtId = await repo.create(
      direction: 'borrowed',
      counterparty: 'M-Shwari',
      principal: 1000,
      interest: 50,
      product: 'mshwari',
      accountId: accountId,
    );
    final debt = await (db.select(db.debts)
          ..where((row) => row.id.equals(debtId)))
        .getSingle();

    await repo.repay(
        debt: debt,
        amount: 400,
        accountId: accountId,
        paymentDate: DateTime(2026, 11, 7));

    final updated = await (db.select(db.debts)
          ..where((row) => row.id.equals(debtId)))
        .getSingle();
    final repayments = await (db.select(db.debtRepayments)
          ..where((row) => row.debtId.equals(debtId)))
        .get();
    final transactions = await db.select(db.transactions).get();
    expect(updated.outstanding, 650);
    expect(repayments.single.amount, 400);
    expect(repayments.single.transactionId, isNotNull);
    expect(transactions.map((row) => row.type),
        containsAll(['income', 'expense']));
  });

  test('overpaying a lent loan tracks excess and reduces the next loan',
      () async {
    final accountId = (await db.select(db.accounts).get()).first.id;
    final debtId = await repo.create(
      direction: 'lent',
      counterparty: 'Amina',
      principal: 200,
      interest: 0,
      product: 'personal',
      accountId: accountId,
    );
    var debt = await (db.select(db.debts)
          ..where((row) => row.id.equals(debtId)))
        .getSingle();

    // Amina owes 200 and sends 300 -> outstanding = -100 (100 excess).
    await repo.repay(debt: debt, amount: 300, accountId: accountId);

    var entry =
        (await repo.watchAllLent().first).firstWhere((d) => d.debt.id == debtId);
    expect(entry.debt.outstanding, -100.0);
    expect(entry.hasExcess, isTrue);
    expect(entry.excessAmount, 100.0);
    expect(entry.isSettled, isFalse);
    expect(entry.repaid, 300.0);
    // Positive-only open lent list excludes excess accounts.
    expect(await repo.watchLent().first, isEmpty);

    // Next time she asks for 250 via recordLoanGiven -> reduced by 100 excess to 150.
    await repo.recordLoanGiven(
      counterparty: 'amina',
      transaction: TransactionsCompanion.insert(
        header: 'Lent Amina again',
        amount: 250,
        accountId: Value(accountId),
        transactionDate: DateTime(2026, 11, 10),
      ),
    );
    entry =
        (await repo.watchAllLent().first).firstWhere((d) => d.debt.id == debtId);
    expect(entry.debt.principal, 450.0);
    expect(entry.debt.outstanding, 150.0);
    expect(entry.hasExcess, isFalse);

    // Overpay again -> 250 on 150 leaves -100 excess, then create(100) settles to 0.
    await repo.repay(debt: entry.debt, amount: 250, accountId: accountId);
    final createdId = await repo.create(
      direction: 'lent',
      counterparty: 'Amina',
      principal: 100,
      interest: 0,
      product: 'personal',
      accountId: accountId,
    );
    expect(createdId, debtId);
    entry =
        (await repo.watchAllLent().first).firstWhere((d) => d.debt.id == debtId);
    expect(entry.debt.outstanding, 0.0);
    expect(entry.isSettled, isTrue);

    // Repay 100 on settled -> -100 excess, then lend 40 -> -60 excess.
    await repo.repay(debt: entry.debt, amount: 100, accountId: accountId);
    await repo.create(
      direction: 'lent',
      counterparty: 'Amina',
      principal: 40,
      interest: 0,
      product: 'personal',
      accountId: accountId,
    );
    entry =
        (await repo.watchAllLent().first).firstWhere((d) => d.debt.id == debtId);
    expect(entry.debt.outstanding, -60.0);
    expect(entry.hasExcess, isTrue);
    expect(entry.excessAmount, 60.0);
  });

  test('recordLentRepaymentByCounterparty & repayLentByCounterparty handle unrecorded loans, dedup, and merge',
      () async {
    final accountId = (await db.select(db.accounts).get()).first.id;

    // Unrecorded old loan: Brian pays 300 before any loan was recorded.
    final txId1 = await repo.recordLentRepaymentByCounterparty(
      counterparty: 'Brian',
      transaction: TransactionsCompanion.insert(
        header: 'Brian repayment',
        amount: 300,
        type: const Value('income'),
        accountId: Value(accountId),
        mpesaRef: const Value('UNREC_1'),
        transactionDate: DateTime(2026, 11, 1),
      ),
    );
    expect(txId1, isNotNull);

    // Duplicate mpesaRef is ignored cleanly.
    final dupTx = await repo.recordLentRepaymentByCounterparty(
      counterparty: 'Brian',
      transaction: TransactionsCompanion.insert(
        header: 'Brian repayment dup',
        amount: 300,
        type: const Value('income'),
        accountId: Value(accountId),
        mpesaRef: const Value('UNREC_1'),
        transactionDate: DateTime(2026, 11, 1),
      ),
    );
    expect(dupTx, isNull);

    var brianEntry = (await repo.watchAllLent().first).single;
    expect(brianEntry.debt.principal, 0.0);
    expect(brianEntry.debt.outstanding, -300.0);
    expect(brianEntry.hasExcess, isTrue);
    expect(brianEntry.excessAmount, 300.0);

    // Second unrecorded repayment via repayLentByCounterparty merges case-insensitively.
    final mergedId = await repo.repayLentByCounterparty(
      counterparty: 'brian',
      amount: 150,
      accountId: accountId,
      paymentDate: DateTime(2026, 11, 2),
    );
    expect(mergedId, brianEntry.debt.id);
    brianEntry = (await repo.watchAllLent().first).single;
    expect(brianEntry.debt.outstanding, -450.0);
    expect(brianEntry.excessAmount, 450.0);
    expect(brianEntry.repayments.length, 2);

    // Later lending 500 to Brian leaves only 50 owed.
    await repo.recordLoanGiven(
      counterparty: 'Brian',
      transaction: TransactionsCompanion.insert(
        header: 'Loan to Brian',
        amount: 500,
        accountId: Value(accountId),
        transactionDate: DateTime(2026, 11, 3),
      ),
    );
    brianEntry = (await repo.watchAllLent().first).single;
    expect(brianEntry.debt.principal, 500.0);
    expect(brianEntry.debt.outstanding, 50.0);
    expect(brianEntry.hasExcess, isFalse);

    // updateDebt allows 0 principal for lent debts and preserves negative outstanding;
    // editing principal to 200 recalculates outstanding = 200 - 450 = -250.
    await repo.updateDebt(
      id: brianEntry.debt.id,
      counterparty: 'Brian',
      product: 'personal',
      principal: 0,
      interest: 0,
    );
    var updated = await (db.select(db.debts)
          ..where((d) => d.id.equals(brianEntry.debt.id)))
        .getSingle();
    expect(updated.outstanding, -450.0);

    await repo.updateDebt(
      id: brianEntry.debt.id,
      counterparty: 'Brian',
      product: 'personal',
      principal: 200,
      interest: 0,
    );
    updated = await (db.select(db.debts)
          ..where((d) => d.id.equals(brianEntry.debt.id)))
        .getSingle();
    expect(updated.outstanding, -250.0);

    // Deleting a 150 repayment restores outstanding from -250 to -100,
    // and deleting the 300 repayment restores it to +200.
    final reps = await (db.select(db.debtRepayments)
          ..where((r) => r.debtId.equals(brianEntry.debt.id))
          ..orderBy([(r) => OrderingTerm.asc(r.amount)]))
        .get();
    await repo.deleteRepayment(reps.first.id, deleteLinkedTransaction: true);
    updated = await (db.select(db.debts)
          ..where((d) => d.id.equals(brianEntry.debt.id)))
        .getSingle();
    expect(updated.outstanding, -100.0);

    await repo.deleteRepayment(reps.last.id, deleteLinkedTransaction: true);
    updated = await (db.select(db.debts)
          ..where((d) => d.id.equals(brianEntry.debt.id)))
        .getSingle();
    expect(updated.outstanding, 200.0);
  });

  test('watchLent returns only open lent debts', () async {
    final lentOpenId = await repo.create(
      direction: 'lent',
      counterparty: 'Bob',
      principal: 200,
      interest: 0,
      product: 'personal',
    );
    final lentSettledId = await repo.create(
      direction: 'lent',
      counterparty: 'Charlie',
      principal: 100,
      interest: 0,
      product: 'personal',
    );
    final settledDebt = await (db.select(db.debts)
          ..where((row) => row.id.equals(lentSettledId)))
        .getSingle();
    await repo.repay(debt: settledDebt, amount: 100);

    await repo.create(
      direction: 'borrowed',
      counterparty: 'Bank',
      principal: 500,
      interest: 0,
      product: 'personal',
    );

    final lentDebts = await repo.watchLent().first;
    expect(lentDebts.length, 1);
    expect(lentDebts.single.debt.id, lentOpenId);
    expect(lentDebts.single.debt.counterparty, 'Bob');
  });

  test('repay with transactionId links existing transaction without creating duplicate', () async {
    final accountId = await db
        .into(db.accounts)
        .insert(AccountsCompanion.insert(name: 'Cash'));
    final debtId = await repo.create(
      direction: 'lent',
      counterparty: 'David',
      principal: 500,
      interest: 0,
      product: 'personal',
    );
    final debt = await (db.select(db.debts)
          ..where((row) => row.id.equals(debtId)))
        .getSingle();

    final customTxId = await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Repayment from David',
            amount: 200,
            type: const Value('income'),
            accountId: Value(accountId),
            transactionDate: DateTime(2026, 11, 8),
          ),
        );

    final txCountBefore = (await db.select(db.transactions).get()).length;

    await repo.repay(
      debt: debt,
      amount: 200,
      accountId: accountId,
      paymentDate: DateTime(2026, 11, 8),
      transactionId: customTxId,
    );

    final txCountAfter = (await db.select(db.transactions).get()).length;
    expect(txCountAfter, txCountBefore, reason: 'Must not create duplicate transaction');

    final repayments = await (db.select(db.debtRepayments)
          ..where((row) => row.debtId.equals(debtId)))
        .get();
    expect(repayments.single.transactionId, customTxId);
    expect(repayments.single.accountId, accountId);
    expect(repayments.single.amount, 200);

    final updated = await (db.select(db.debts)
          ..where((row) => row.id.equals(debtId)))
        .getSingle();
    expect(updated.outstanding, 300);
  });

  test('recordLoanReceived records debt with shortfall and transaction with actual amount', () async {
    final accountId = await db
        .into(db.accounts)
        .insert(AccountsCompanion.insert(name: 'M-Pesa'));

    final tx = TransactionsCompanion.insert(
      header: 'Bridge loan received',
      amount: 600,
      type: const Value('income'),
      accountId: Value(accountId),
      transactionDate: DateTime(2026, 11, 11),
    );

    final txId = await repo.recordLoanReceived(
      transaction: tx,
      counterparty: 'Bridge',
      actualReceived: 570,
      product: 'bridge',
    );
    expect(txId, isNotNull);

    // Verify transaction amount is 570 (actual credited into account)
    final savedTx = await (db.select(db.transactions)
          ..where((row) => row.id.equals(txId!)))
        .getSingle();
    expect(savedTx.amount, 570);
    expect(savedTx.debtId, isNotNull);

    // Verify debt has principal 600, shortfall 30, outstanding 600
    final savedDebt = await (db.select(db.debts)
          ..where((row) => row.id.equals(savedTx.debtId!)))
        .getSingle();
    expect(savedDebt.direction, 'borrowed');
    expect(savedDebt.counterparty, 'Bridge');
    expect(savedDebt.principal, 600);
    expect(savedDebt.outstanding, 600);
    expect(savedDebt.disbursementShortfall, 30);
    expect(savedDebt.interest, 0);
  });

  test('repay borrowed loan with extra amount records extra as interest and settles debt', () async {
    final accountId = await db
        .into(db.accounts)
        .insert(AccountsCompanion.insert(name: 'M-Pesa'));

    final debtId = await repo.create(
      direction: 'borrowed',
      counterparty: 'Bridge',
      principal: 600,
      interest: 0,
      product: 'bridge',
      disbursementShortfall: 30,
      accountId: accountId,
    );

    final debt = await (db.select(db.debts)
          ..where((row) => row.id.equals(debtId)))
        .getSingle();

    // Repay 603.68 (600 principal + 3.68 interest)
    await repo.repay(
      debt: debt,
      amount: 603.68,
      accountId: accountId,
      paymentDate: DateTime(2026, 11, 12),
    );

    final updated = await (db.select(db.debts)
          ..where((row) => row.id.equals(debtId)))
        .getSingle();
    expect(updated.outstanding, 0.0);
    expect(updated.interest, closeTo(3.68, 0.001));

    // Watch bridge debts returns the settled loan with correct total charges
    final bridgeDebts = await repo.watchBridgeDebts().first;
    expect(bridgeDebts.length, 1);
    final bridgeLoan = bridgeDebts.first;
    expect(bridgeLoan.isSettled, true);
    expect(bridgeLoan.debt.disbursementShortfall, 30);
    expect(bridgeLoan.debt.interest, closeTo(3.68, 0.001));
    // Total charges = 30 + 3.68 = 33.68
    expect(bridgeLoan.debt.disbursementShortfall + bridgeLoan.debt.interest,
        closeTo(33.68, 0.001));
  });

  test('create with shortfall sets debtId and records net credited cash', () async {
    final accountId = (await db.select(db.accounts).get()).first.id;
    final debtId = await repo.create(
      direction: 'borrowed',
      counterparty: 'Bridge',
      principal: 600,
      interest: 0,
      product: 'bridge',
      disbursementShortfall: 30,
      accountId: accountId,
    );

    final txn = await (db.select(db.transactions)
          ..where((t) => t.debtId.equals(debtId)))
        .getSingle();
    expect(txn.amount, 570.0);
    expect(txn.debtId, debtId);
  });

  test('recordLoanGiven, recordLoanReceived, and recordRepaymentWithTransaction deduplicate mpesaRef atomically',
      () async {
    final accountId = (await db.select(db.accounts).get()).first.id;

    final givenId = await repo.recordLoanGiven(
      counterparty: 'John',
      transaction: TransactionsCompanion.insert(
        header: 'Lent John',
        amount: 500,
        accountId: Value(accountId),
        mpesaRef: const Value('REF_LENT_1'),
        transactionDate: DateTime(2026, 11, 1),
      ),
    );
    expect(givenId, isNotNull);

    final dupGiven = await repo.recordLoanGiven(
      counterparty: 'John',
      transaction: TransactionsCompanion.insert(
        header: 'Lent John dup',
        amount: 500,
        accountId: Value(accountId),
        mpesaRef: const Value('REF_LENT_1'),
        transactionDate: DateTime(2026, 11, 1),
      ),
    );
    expect(dupGiven, isNull);
    var johnDebt = (await db.select(db.debts).get())
        .firstWhere((d) => d.counterparty == 'John');
    expect(johnDebt.principal, 500.0);

    final repayId = await repo.recordRepaymentWithTransaction(
      debtId: johnDebt.id,
      transaction: TransactionsCompanion.insert(
        header: 'John repaid',
        amount: 200,
        type: const Value('income'),
        accountId: Value(accountId),
        mpesaRef: const Value('REF_REPAY_1'),
        transactionDate: DateTime(2026, 11, 2),
      ),
    );
    expect(repayId, isNotNull);

    final dupRepay = await repo.recordRepaymentWithTransaction(
      debtId: johnDebt.id,
      transaction: TransactionsCompanion.insert(
        header: 'John repaid dup',
        amount: 200,
        type: const Value('income'),
        accountId: Value(accountId),
        mpesaRef: const Value('REF_REPAY_1'),
        transactionDate: DateTime(2026, 11, 2),
      ),
    );
    expect(dupRepay, isNull);
    johnDebt = (await db.select(db.debts).get())
        .firstWhere((d) => d.counterparty == 'John');
    expect(johnDebt.outstanding, 300.0);

    // Duplicate mpesaRef on recordLoanReceived must not create a debt row.
    final recDup = await repo.recordLoanReceived(
      counterparty: 'Bridge',
      transaction: TransactionsCompanion.insert(
        header: 'Bridge dup',
        amount: 600,
        type: const Value('income'),
        accountId: Value(accountId),
        mpesaRef: const Value('REF_LENT_1'),
        transactionDate: DateTime(2026, 11, 3),
      ),
    );
    expect(recDup, isNull);
    expect(
      (await db.select(db.debts).get())
          .any((d) => d.counterparty == 'Bridge'),
      isFalse,
    );
  });

  test('repay re-reads fresh debt state and watchAll sorts null dueDates stably',
      () async {
    final debtId1 = await repo.create(
      direction: 'lent',
      counterparty: 'Zack',
      principal: 500,
      interest: 0,
      product: 'personal',
    );
    await repo.create(
      direction: 'lent',
      counterparty: 'Amy',
      principal: 300,
      interest: 0,
      product: 'personal',
    );
    final staleSnapshot = await (db.select(db.debts)
          ..where((row) => row.id.equals(debtId1)))
        .getSingle();

    final stream = repo.watchAll();
    final nextEmission = stream.skip(1).first;

    // First repayment lowers live outstanding to 200.
    await repo.repay(debt: staleSnapshot, amount: 300);

    // Stale snapshot still claims 500 outstanding, but live check computes 200 - 400 = -200.
    await repo.repay(debt: staleSnapshot, amount: 400);
    final refreshed = await (db.select(db.debts)
          ..where((row) => row.id.equals(debtId1)))
        .getSingle();
    expect(refreshed.outstanding, -200.0);

    final emitted = await nextEmission;
    expect(emitted.length, 2);
    expect(emitted.first.debt.id, debtId1);
  });

  test('updateDebt, deleteRepayment, and deleteDebt maintain consistent state', () async {
    final accountId = (await db.select(db.accounts).get()).first.id;
    final debtId = await repo.create(
      direction: 'borrowed',
      counterparty: 'SACCO',
      principal: 10000,
      interest: 500,
      product: 'personal',
      accountId: accountId,
    );
    var debt = await (db.select(db.debts)..where((d) => d.id.equals(debtId))).getSingle();
    await repo.repay(debt: debt, amount: 2500, accountId: accountId);

    // Update principal & interest -> outstanding = 12000 + 1000 - 2500 = 10500
    await repo.updateDebt(
      id: debtId,
      counterparty: 'Kenya SACCO',
      product: 'personal',
      principal: 12000,
      interest: 1000,
      clearDueDate: true,
    );
    debt = await (db.select(db.debts)..where((d) => d.id.equals(debtId))).getSingle();
    expect(debt.counterparty, 'Kenya SACCO');
    expect(debt.outstanding, 10500);

    // Delete repayment with linked txn cleanup -> outstanding restored to 13000
    final rep = (await db.select(db.debtRepayments).get()).single;
    await repo.deleteRepayment(rep.id, deleteLinkedTransaction: true);
    debt = await (db.select(db.debts)..where((d) => d.id.equals(debtId))).getSingle();
    expect(debt.outstanding, 13000);
    expect((await db.select(db.transactions).get()).length, 1);

    // Delete debt preserving remaining disbursement txn -> debt gone, txn unlinked
    await repo.deleteDebt(debtId, deleteLinkedTransactions: false);
    expect(await db.select(db.debts).get(), isEmpty);
    final remainingTxn = (await db.select(db.transactions).get()).single;
    expect(remainingTxn.debtId, isNull);
  });
}
