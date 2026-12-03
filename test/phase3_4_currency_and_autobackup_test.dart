import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/accounts/providers/account_providers.dart';
import 'package:budget_app/features/accounts/repositories/exchange_rate_repository.dart';
import 'package:budget_app/features/portability/providers/auto_backup_provider.dart';
import 'package:budget_app/features/portability/services/database_backup_service.dart';
import 'package:budget_app/features/portability/services/encrypted_backup_service.dart';
import 'package:budget_app/features/portability/services/google_drive_backup_service.dart';
import 'package:budget_app/main.dart';
import 'package:budget_app/shared/utils/currency_converter.dart';
import 'package:budget_app/shared/utils/currency_formatter.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryPassphraseStore implements SecurePassphraseStore {
  String? _value;

  @override
  Future<String?> read() async => _value;

  @override
  Future<void> write(String passphrase) async => _value = passphrase;

  @override
  Future<void> delete() async => _value = null;
}

class _FakeBackend implements CloudBackupBackend {
  _FakeBackend({String? initialEmail}) : _email = initialEmail;
  String? _email;
  String? lastUploaded;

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
      null;

  @override
  Future<CloudBackupFileInfo> uploadBackup(
    String fileName,
    String content,
  ) async {
    lastUploaded = content;
    return CloudBackupFileInfo(
      id: '1',
      name: fileName,
      modifiedTime: DateTime(2026, 12, 3),
      sizeBytes: content.length,
    );
  }

  @override
  Future<String?> downloadBackup(String fileName) async => lastUploaded;

  @override
  Future<bool> deleteBackup(String fileName) async {
    final existed = lastUploaded != null;
    lastUploaded = null;
    return existed;
  }
}

void main() {
  group('Multi-currency conversion & net worth', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('CurrencyConverter & CurrencyFormatter handle KES and USD', () {
      final kesCents = CurrencyConverter.convertToKesCents(
        amountCents: 10000, // $100.00
        currency: 'USD',
        ratesScaled: const {'USD': 1295000}, // 129.50 KES
      );
      expect(kesCents, 1295000); // KES 12,950.00
      expect(CurrencyFormatter.format(100, currency: 'USD'), 'USD 100.00');
      expect(CurrencyFormatter.format(100), 'KES 100.00');
    });

    test('ExchangeRateRepository updates rate and totalNetWorthProvider converts to KES',
        () async {
      final rateRepo = ExchangeRateRepository(db);
      await rateRepo.upsertRate(currencyCode: 'USD', rateToKes: 130.0);

      await db.into(db.accounts).insert(
            AccountsCompanion.insert(
              name: 'M-Pesa',
              initialBalance: const Value(5000.0),
              currency: const Value('KES'),
            ),
          );
      await db.into(db.accounts).insert(
            AccountsCompanion.insert(
              name: 'USD Wallet',
              initialBalance: const Value(100.0),
              currency: const Value('USD'),
            ),
          );

      final container = ProviderContainer(
        overrides: [dbProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      // Wait for streams to emit
      await container.read(accountsWithBalanceProvider.future);
      await container.read(exchangeRatesProvider.future);

      final netWorth = container.read(totalNetWorthProvider).valueOrNull;
      // 5000 KES + 100 USD * 130 = 18000 KES
      expect(netWorth, 18000.0);

      // Backup snapshot includes exchange_rates
      final snap = await DatabaseBackupService(db).snapshot();
      final tables = snap['tables'] as Map<String, dynamic>;
      expect(tables.containsKey('exchange_rates'), isTrue);
    });
  });

  group('AutoDriveBackupCoordinator', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('skips when disabled or within interval, uploads when due', () async {
      final store = _InMemoryPassphraseStore();
      await store.write('auto-pass-123');
      final backend = _FakeBackend(initialEmail: 'jack@example.com');
      final drive = GoogleDriveBackupService(
        backend: backend,
        crypto: EncryptedBackupService(iterations: 10000),
      );

      var markedCount = 0;
      final now = DateTime(2026, 12, 3, 10);

      // Disabled -> skips
      expect(
        await AutoDriveBackupCoordinator.runIfDue(
          db: db,
          settings: const AutoBackupSettings(enabled: false, intervalDays: 7),
          driveService: drive,
          passphraseStore: store,
          lastBackupAt: null,
          onBackedUp: (_) async => markedCount++,
          now: now,
        ),
        isFalse,
      );

      // Within interval -> skips
      expect(
        await AutoDriveBackupCoordinator.runIfDue(
          db: db,
          settings: const AutoBackupSettings(enabled: true, intervalDays: 7),
          driveService: drive,
          passphraseStore: store,
          lastBackupAt: now.subtract(const Duration(days: 3)),
          onBackedUp: (_) async => markedCount++,
          now: now,
        ),
        isFalse,
      );

      // Due -> uploads encrypted backup and marks backed up
      expect(
        await AutoDriveBackupCoordinator.runIfDue(
          db: db,
          settings: const AutoBackupSettings(enabled: true, intervalDays: 7),
          driveService: drive,
          passphraseStore: store,
          lastBackupAt: now.subtract(const Duration(days: 8)),
          onBackedUp: (_) async => markedCount++,
          now: now,
        ),
        isTrue,
      );
      expect(markedCount, 1);
      expect(backend.lastUploaded, contains('budget-ke-aes-gcm-backup-v1'));
    });
  });
}
