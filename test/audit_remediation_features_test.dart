import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/core/database/converters/cents_converter.dart';
import 'package:budget_app/features/accounts/providers/mpesa_balance_sync_provider.dart';
import 'package:budget_app/features/accounts/repositories/account_repository.dart';
import 'package:budget_app/features/budgets/repositories/budget_repository.dart';
import 'package:budget_app/features/fuliza/repositories/fuliza_repository.dart';
import 'package:budget_app/features/home/widgets/spending_summary_card.dart';
import 'package:budget_app/features/insights/providers/insights_providers.dart';
import 'package:budget_app/features/portability/providers/auto_backup_provider.dart';
import 'package:budget_app/features/portability/services/database_backup_service.dart';
import 'package:budget_app/features/portability/services/encrypted_backup_service.dart';
import 'package:budget_app/features/portability/services/google_drive_backup_service.dart';
import 'package:budget_app/features/recurring/services/recurrence_engine.dart';
import 'package:budget_app/features/transactions/models/mpesa_parse_result.dart';
import 'package:budget_app/features/transactions/models/transaction_model.dart';
import 'package:budget_app/features/transactions/models/transaction_split_allocator.dart';
import 'package:budget_app/features/transactions/repositories/payee_category_repository.dart';
import 'package:budget_app/features/transactions/repositories/transaction_repository.dart';
import 'package:budget_app/features/transactions/screens/paybill_directory_screen.dart';
import 'package:budget_app/features/transactions/services/mpesa_parser.dart';
import 'package:budget_app/features/transactions/services/mpesa_result_handler.dart';
import 'package:budget_app/l10n/app_localizations.dart';
import 'package:budget_app/main.dart';
import 'package:budget_app/shared/providers/discreet_mode_provider.dart';
import 'package:budget_app/shared/providers/theme_provider.dart';
import 'package:drift/drift.dart' show InsertMode, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryPassphraseStore implements SecurePassphraseStore {
  String? _value;

  @override
  Future<String?> read() async => _value;

  @override
  Future<void> write(String passphrase) async => _value = passphrase;

  @override
  Future<void> delete() async => _value = null;
}

class _FakeCloudBackend implements CloudBackupBackend {
  _FakeCloudBackend({String? initialEmail, CloudBackupFileInfo? existingInfo})
      : _email = initialEmail,
        _existingInfo = existingInfo;

  String? _email;
  CloudBackupFileInfo? _existingInfo;
  int uploadCalls = 0;

  @override
  String? get currentUserEmail => _email;

  @override
  Future<String?> restoreSession() async => _email;

  @override
  Future<String?> signIn() async => _email ??= 'user@example.com';

  @override
  Future<void> signOut() async => _email = null;

  @override
  Future<CloudBackupFileInfo?> getLatestBackupInfo(String fileName) async =>
      _existingInfo;

  @override
  Future<CloudBackupFileInfo> uploadBackup(
    String fileName,
    String content,
  ) async {
    uploadCalls++;
    final info = CloudBackupFileInfo(
      id: 'cloud-1',
      name: fileName,
      modifiedTime: DateTime(2026, 12, 9, 12),
      sizeBytes: content.length,
    );
    _existingInfo = info;
    return info;
  }

  @override
  Future<String?> downloadBackup(String fileName) async => null;

  @override
  Future<bool> deleteBackup(String fileName) async => true;
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('MpesaParser Kenyan fixes', () {
    test('parses combined Receive Money + full Fuliza auto-deduct SMS accurately', () {
      const msg =
          'UK81234567 Confirmed. You have received Ksh1,000.00 from JOHN DOE 0712345678 on 9/12/26 at 10:15 AM. New M-PESA balance is Ksh700.00. Ksh300.00 has been used to fully pay your outstanding Fuliza M-PESA.';
      final res = MpesaParser.parse(msg);

      expect(res.isValid, isTrue);
      expect(res.type, MpesaTransactionType.receiveMoney);
      expect(res.resolvedTransactionType, 'income');
      expect(res.amount, 1000.00);
      expect(res.fulizaRepaymentAmount, 300.00);
      expect(res.hasFulizaRepayment, isTrue);
      expect(res.isFullFulizaRepayment, isTrue);
      expect(res.hasExplicitFulizaOutstanding, isTrue);
      expect(res.outstandingTotal, 0.0);
      expect(res.newBalance, 700.00);
      expect(res.counterpartyName, 'JOHN DOE');
      expect(res.counterpartyAccount, '0712345678');
    });

    test('parses combined Receive Money + partial Fuliza repayment with remaining balance', () {
      const msg =
          'UK81234568 Confirmed. You have received Ksh500.00 from JANE DOE 0722000111 on 9/12/26 at 11:00 AM. New M-PESA balance is Ksh0.00. Ksh500.00 has been used to partially pay your outstanding Fuliza M-PESA. Total Fuliza M-PESA outstanding amount is Ksh250.00 due on 15/12/26.';
      final res = MpesaParser.parse(msg);

      expect(res.isValid, isTrue);
      expect(res.type, MpesaTransactionType.receiveMoney);
      expect(res.amount, 500.00);
      expect(res.fulizaRepaymentAmount, 500.00);
      expect(res.isFullFulizaRepayment, isFalse);
      expect(res.hasExplicitFulizaOutstanding, isTrue);
      expect(res.outstandingTotal, 250.00);
    });

    test('parses Hustler Fund loan and repayment, KCB M-PESA, and Ziidi MMF', () {
      final hustlerLoan = MpesaParser.parse(
        'UK90001111 Confirmed. You have received Ksh1,500.00 from HUSTLER FUND on 9/12/26 at 9:00 AM. New M-PESA balance is Ksh1,500.00.',
      );
      expect(hustlerLoan.type, MpesaTransactionType.hustlerFundLoan);
      expect(hustlerLoan.resolvedTransactionType, 'income');
      expect(hustlerLoan.amount, 1500.00);

      final hustlerRepay = MpesaParser.parse(
        'UK90002222 Confirmed. Ksh500.00 paid to HUSTLER FUND REPAYMENT on 9/12/26 at 9:10 AM. New M-PESA balance is Ksh1,000.00.',
      );
      expect(hustlerRepay.type, MpesaTransactionType.hustlerFundRepayment);
      expect(hustlerRepay.resolvedTransactionType, 'expense');

      final kcbDeposit = MpesaParser.parse(
        'UK90003333 Confirmed. Ksh2,000.00 transferred to KCB M-PESA on 9/12/26 at 9:20 AM. New M-PESA balance is Ksh3,000.00.',
      );
      expect(kcbDeposit.type, MpesaTransactionType.kcbMpesa);
      expect(kcbDeposit.resolvedTransactionType, 'transfer');

      final ziidiWithdraw = MpesaParser.parse(
        'UK90004444 Confirmed. Ksh1,200.00 withdrawn from ZIIDI MMF on 9/12/26 at 9:30 AM. New M-PESA balance is Ksh4,200.00.',
      );
      expect(ziidiWithdraw.type, MpesaTransactionType.ziidiMmf);
      expect(ziidiWithdraw.resolvedTransactionType, 'income');
    });

    test('extracts original ref across varied Safaricom reversal formats', () {
      final rev1 = MpesaParser.parse(
        'UK91111111 Confirmed. Reversal of transaction UK80001234 has been completed. Ksh450.00 credited on 9/12/26 at 12:00 PM. New M-PESA balance is Ksh1,000.00.',
      );
      expect(rev1.type, MpesaTransactionType.reversal);
      expect(rev1.counterpartyAccount, 'UK80001234');

      final rev2 = MpesaParser.parse(
        'UK92222222 Confirmed. Transaction UK80005678 has been reversed on 9/12/26 at 12:05 PM. New M-PESA balance is Ksh1,450.00.',
      );
      expect(rev2.type, MpesaTransactionType.reversal);
      expect(rev2.counterpartyAccount, 'UK80005678');
    });
  });

  group('Fuliza chronological batch, balance math & implied daily fees', () {
    test('chronological batch import + combined Receive+Fuliza keeps M-Pesa and Fuliza balances accurate', () async {
      final accountRepo = AccountRepository(db);
      final txnRepo = TransactionRepository(db);
      final fulizaRepo = FulizaRepository(db);
      final payeeRepo = PayeeCategoryRepository(db);

      final existingMpesa = await accountRepo.getDefaultAccount();
      final mpesaId = existingMpesa!.id;
      await accountRepo.updateAccount(
        AccountsCompanion(
          id: Value(mpesaId),
          initialBalance: const Value(500.0),
        ),
      );

      final handler = MpesaResultHandler(
        transactionRepo: txnRepo,
        fulizaRepo: fulizaRepo,
        accountRepo: accountRepo,
        payeeRepo: payeeRepo,
      );

      // Day 1: Send 1000 using 500 Fuliza + 5 fee; Day 2: Receive 1000 with 505 Fuliza repay; Day 3: Drawdown 200.
      const batch = '''
UK11111111 Confirmed. Ksh1,000.00 sent to ALICE 0712000111 on 1/12/26 at 10:00 AM. New M-PESA balance is Ksh0.00. Transaction cost, Ksh0.00
UK11111111 Confirmed. Fuliza M-PESA amount is Ksh500.00. Access Fee charged Ksh5.00. Total Fuliza M-PESA outstanding amount is Ksh505.00 due on 31/12/26.
UK22222222 Confirmed. You have received Ksh1,000.00 from BOB 0712000222 on 2/12/26 at 11:00 AM. New M-PESA balance is Ksh495.00. Ksh505.00 has been used to fully pay your outstanding Fuliza M-PESA.
UK33333333 Confirmed. Ksh200.00 paid to KPLC PREPAID for account 12345 on 3/12/26 at 12:00 PM. New M-PESA balance is Ksh295.00. Transaction cost, Ksh0.00
''';
      final parsed = MpesaParser.parseBatch(batch).valid;
      // Deliberately pass out of order to verify chronological sorting.
      final reversed = parsed.reversed
          .map((r) => (result: r, categoryId: null as int?))
          .toList();
      final summary = await handler.bulkImportWithOverrides(reversed);

      expect(summary.importedTransactions, 3);
      expect(summary.importedFuliza, 1);

      final latestFuliza = await fulizaRepo.watchLatest().first;
      expect(latestFuliza, isNotNull);
      expect(latestFuliza!.outstandingTotal, 0.0);

      // M-Pesa balance math:
      // Start: 500
      // Day 1 send 1000 covered by 500 Fuliza -> -(1000 - 500) = -500 -> 0
      // Day 2 receive 1000 with 505 Fuliza repay -> +(1000 - 505) = +495 -> 495
      // Day 3 pay 200 -> -200 -> 295
      final accounts = await accountRepo.watchAccountsWithBalance().first;
      final mpesaAcc = accounts.firstWhere((a) => a.id == mpesaId);
      expect(mpesaAcc.balance, 295.0);
    });

    test('computeCostSummary detects implied daily Fuliza maintenance fees', () async {
      final records = [
        FulizaRecord(
          id: 1,
          mpesaRef: 'REF1',
          fulizaAmount: 1000.0,
          accessFee: 10.0,
          outstandingTotal: 1010.0,
          dueDate: null,
          createdAt: DateTime(2026, 12, 1),
        ),
        // After 3 days of silent Ksh 10/day maintenance fees (+30), user borrows another 100 (+1 fee)
        // Expected without daily fees = 1010 + 100 + 1 = 1111; reported = 1141 -> 30 implied daily fee.
        FulizaRecord(
          id: 2,
          mpesaRef: 'REF2',
          fulizaAmount: 100.0,
          accessFee: 1.0,
          outstandingTotal: 1141.0,
          dueDate: null,
          createdAt: DateTime(2026, 12, 4),
        ),
      ];

      final cost = FulizaRepository.computeCostSummary(records);
      expect(cost.accessFees, 11.0);
      expect(cost.impliedDailyFees, 30.0);
      expect(cost.totalTrueCost, 41.0);
      expect(cost.totalBorrowed, 1100.0);
    });

    test('prepareBatchPreview flags possible duplicate of manual entry within 15 minutes', () async {
      final txnRepo = TransactionRepository(db);
      final fulizaRepo = FulizaRepository(db);
      final accountRepo = AccountRepository(db);
      final payeeRepo = PayeeCategoryRepository(db);

      final when = DateTime(2026, 12, 9, 10, 30);
      await txnRepo.insert(
        TransactionsCompanion.insert(
          header: 'Naivas groceries',
          amount: 450.0,
          type: const Value('expense'),
          transactionDate: when,
        ),
      );

      final handler = MpesaResultHandler(
        transactionRepo: txnRepo,
        fulizaRepo: fulizaRepo,
        accountRepo: accountRepo,
        payeeRepo: payeeRepo,
      );
      final parsed = MpesaParser.parse(
        'UK99998888 Confirmed. Ksh450.00 paid to NAIVAS. on 9/12/26 at 10:35 AM. New M-PESA balance is Ksh1,000.00.',
      );
      final preview = await handler.prepareBatchPreview([parsed]);
      expect(preview.length, 1);
      expect(preview.first.isDuplicate, isFalse);
      expect(preview.first.isPossibleManualDuplicate, isTrue);
    });
  });

  group('Multi-currency transfers, budgets & split guard', () {
    test('cross-currency transfer converts incoming amount into destination currency', () async {
      final accountRepo = AccountRepository(db);
      await db.into(db.exchangeRates).insert(
            ExchangeRatesCompanion.insert(
              currencyCode: 'USD',
              rateToKesScaled: 1300000, // 130.00 KES
            ),
            mode: InsertMode.insertOrReplace,
          );
      final usdId = await accountRepo.insertAccount(
        AccountsCompanion.insert(
          name: 'USD Card',
          type: const Value('bank'),
          currency: const Value('USD'),
          initialBalance: const Value(100.0),
        ),
      );
      final kesId = await accountRepo.insertAccount(
        AccountsCompanion.insert(
          name: 'M-Pesa',
          type: const Value('mpesa'),
          currency: const Value('KES'),
          initialBalance: const Value(0.0),
          isDefault: const Value(true),
        ),
      );

      await accountRepo.createTransfer(
        fromAccountId: usdId,
        toAccountId: kesId,
        amount: 10.0,
        transactionCost: 1.0,
      );

      final balances = await accountRepo.watchAccountsWithBalance().first;
      final usd = balances.firstWhere((a) => a.id == usdId);
      final kes = balances.firstWhere((a) => a.id == kesId);
      expect(usd.balance, 89.0);
      expect(kes.balance, 1300.0);
    });

    test('BudgetRepository converts non-KES account expenses to KES in progress and history', () async {
      final accountRepo = AccountRepository(db);
      final budgetRepo = BudgetRepository(db);
      final usdId = await accountRepo.insertAccount(
        AccountsCompanion.insert(
          name: 'USD Account',
          type: const Value('bank'),
          currency: const Value('USD'),
        ),
      );
      await db.into(db.exchangeRates).insert(
            ExchangeRatesCompanion.insert(
              currencyCode: 'USD',
              rateToKesScaled: 1300000,
            ),
            mode: InsertMode.insertOrReplace,
          );
      final now = DateTime(2026, 12, 9, 12);
      final prevMonth = DateTime(2026, 11, 15, 12);
      await db.into(db.budgets).insert(
            BudgetsCompanion.insert(
              name: 'Overall',
              amount: 20000.0,
              period: const Value('monthly'),
              startDate: DateTime(2026, 11, 1),
            ),
          );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Cloud Hosting',
              amount: 10.0,
              type: const Value('expense'),
              accountId: Value(usdId),
              transactionDate: now,
            ),
          );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Prior Hosting',
              amount: 20.0,
              type: const Value('expense'),
              accountId: Value(usdId),
              transactionDate: prevMonth,
            ),
          );

      final budgets = await budgetRepo.watchBudgetsWithProgress(asOf: now).first;
      expect(budgets.single.spent, 1300.0);

      final history = await budgetRepo.getPeriodHistory(
        budgets.single.budget,
        periods: 1,
        asOf: now,
      );
      expect(history.single.spent, 2600.0);
    });

    test('TransactionSplitAllocator preserves total amount + fees when splits underflow', () {
      final allocs = TransactionSplitAllocator.allocateExpenseCents(
        fallbackCategoryId: 99,
        amountCents: 10000,
        feeCents: 300,
        splits: [
          (categoryId: 1, amountCents: 4000),
          (categoryId: 2, amountCents: 4000),
        ],
      );
      final total = allocs.fold<int>(0, (sum, a) => sum + a.cents);
      expect(total, 10300);
      expect(allocs.any((a) => a.categoryId == 99), isTrue);
    });
  });

  group('Backup hardening, Payee rules & Insights fee drag', () {
    test('DatabaseBackupService includes schemaVersion and ignores unknown columns on restore', () async {
      final backup = DatabaseBackupService(db);
      final snap = await backup.snapshot();
      expect(snap['schemaVersion'], db.schemaVersion);

      final tables = Map<String, dynamic>.from(snap['tables'] as Map);
      final cats = List<Map<String, dynamic>>.from(
        (tables['categories'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
      );
      if (cats.isNotEmpty) {
        cats.first['future_v99_column'] = 'ignore_me';
      }
      tables['categories'] = cats;
      snap['tables'] = tables;

      final target = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(target.close);
      await DatabaseBackupService(target).restore(snap);
      final restoredCats = await target.select(target.categories).get();
      expect(restoredCats.length, cats.length);
    });

    test('AutoDriveBackupCoordinator refuses to overwrite non-empty cloud backup when local DB has 0 txns', () async {
      final store = _InMemoryPassphraseStore();
      await store.write('passphrase-123');
      final backend = _FakeCloudBackend(
        initialEmail: 'jack@example.com',
        existingInfo: CloudBackupFileInfo(
          id: 'existing',
          name: GoogleDriveBackupService.defaultBackupFileName,
          modifiedTime: DateTime(2026, 12, 1),
          sizeBytes: 4096,
        ),
      );
      final drive = GoogleDriveBackupService(
        backend: backend,
        crypto: EncryptedBackupService(iterations: 10000),
      );

      final ran = await AutoDriveBackupCoordinator.runIfDue(
        db: db,
        settings: const AutoBackupSettings(enabled: true, intervalDays: 7),
        driveService: drive,
        passphraseStore: store,
        lastBackupAt: DateTime(2026, 11, 1),
        onBackedUp: (_) async {},
        now: DateTime(2026, 12, 9),
      );
      expect(ran, isFalse);
      expect(backend.uploadCalls, 0);
    });

    test('PayeeCategoryRepository isolates same payee by account and avoids short substring false positives', () async {
      final repo = PayeeCategoryRepository(db);
      final waterId = await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: 'Water'),
          );
      final rentId = await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: 'Rent'),
          );
      final foodId = await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: 'Food'),
          );

      await repo.learn('KCB Paybill', waterId, account: 'WATER-01');
      await repo.learn('KCB Paybill', rentId, account: 'RENT-99');
      expect(await repo.suggest('KCB Paybill', account: 'WATER-01'), waterId);
      expect(await repo.suggest('KCB Paybill', account: 'RENT-99'), rentId);

      // Short 3-char token "kcb" must not match "KCB Superstore" via substring.
      await repo.learn('KCB', foodId);
      expect(await repo.suggest('KCB Superstore'), isNull);
    });

    test('buildFeeDragSummary aggregates M-Pesa tariffs and Fuliza fees in period', () {
      final range = DateRange(DateTime(2026, 12, 1), DateTime(2027, 1, 1));
      final txns = [
        TransactionModel(
          id: 1,
          header: 'Send',
          description: 'Alice',
          amount: 1000,
          transactionCost: 13,
          fulizaAmount: 500,
          fulizaFee: 5,
          type: 'expense',
          categoryId: null,
          transactionDate: DateTime(2026, 12, 5),
          mpesaRef: 'R1',
          counterpartyName: 'Alice',
          counterpartyAccount: '0712345678',
          accountId: 1,
          toAccountId: null,
          isParsed: true,
          excludeFromBudget: false,
          createdAt: DateTime(2026, 12, 5),
        ),
      ];
      final feeSummary = buildFeeDragSummary(txns, range);
      expect(feeSummary.mpesaFees, 13.0);
      expect(feeSummary.fulizaAccessFees, 5.0);
      expect(feeSummary.totalFees, 18.0);
      expect(feeSummary.feeTransactionCount, 1);
    });

    test('RecurrenceEngine supports termly 4-month cadence', () {
      final start = DateTime(2026, 1, 15, 9, 0);
      final next = RecurrenceEngine.calculateNextDate(start, 'termly', 1);
      expect(next, DateTime(2026, 5, 15, 9, 0));
      expect(RecurrenceEngine.frequencyLabel('termly', 1), 'Termly (4 mo)');
    });
  });

  group('Discreet Mode, MpesaBalanceSync & PaybillDirectoryScreen widgets', () {
    testWidgets('SpendingSummaryCard masks amounts when hiddenBalances is true', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SpendingSummaryCard(
              netWorth: 24500,
              totalSpent: 8000,
              totalIncome: 30000,
              month: 'December',
              hiddenBalances: true,
            ),
          ),
        ),
      );

      expect(find.text('Ksh •••••'), findsWidgets);
      expect(find.textContaining('24,500'), findsNothing);
    });

    test('DiscreetModeNotifier persists toggle in SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      expect(container.read(discreetModeProvider), isFalse);
      await container.read(discreetModeProvider.notifier).toggle();
      expect(container.read(discreetModeProvider), isTrue);
      expect(prefs.getBool(kDiscreetModeKey), isTrue);
    });

    test('MpesaBalanceSyncNotifier detects drift >= 1 KES and respects dismissal', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      await container.read(mpesaBalanceSyncProvider.notifier).recordParsedBalance(
            balance: 1500.0,
            at: DateTime(2026, 12, 9, 12),
            refCode: 'UK90009999',
          );

      final syncState = container.read(mpesaBalanceSyncProvider);
      expect(syncState.driftCentsFor(1450.0), 5000);
      expect(syncState.driftCentsFor(1499.5), isNull);

      await container.read(mpesaBalanceSyncProvider.notifier).dismissCurrentDrift();
      expect(
        container.read(mpesaBalanceSyncProvider).driftCentsFor(1450.0),
        isNull,
      );
      // Verify CentsConverter consistency
      expect(CentsConverter.fromCents(5000), 50.0);
    });

    testWidgets('PaybillDirectoryScreen groups saved accounts and filters by search', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Kenya Power',
              description: const Value('KPLC PREPAID'),
              amount: 1200.0,
              type: const Value('expense'),
              counterpartyName: const Value('KPLC PREPAID'),
              counterpartyAccount: const Value('14289900112'),
              transactionDate: DateTime(2026, 12, 8),
            ),
          );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Naivas',
              description: const Value('NAIVAS WESTLANDS'),
              amount: 850.0,
              type: const Value('expense'),
              counterpartyName: const Value('NAIVAS WESTLANDS'),
              counterpartyAccount: const Value('554433'),
              transactionDate: DateTime(2026, 12, 9),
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
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PaybillDirectoryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('KPLC PREPAID'), findsOneWidget);
      expect(find.text('NAIVAS WESTLANDS'), findsOneWidget);

      await tester.enterText(find.byType(SearchBar), '142899');
      await tester.pumpAndSettle();

      expect(find.text('KPLC PREPAID'), findsOneWidget);
      expect(find.text('NAIVAS WESTLANDS'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    });
  });
}
