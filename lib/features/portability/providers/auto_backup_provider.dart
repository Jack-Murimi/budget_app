import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/database/app_database.dart';
import '../../../shared/providers/theme_provider.dart';
import '../services/google_drive_backup_service.dart';

const kAutoDriveBackupEnabledKey = 'auto_drive_backup_enabled';
const kAutoDriveBackupIntervalDaysKey = 'auto_drive_backup_interval_days';
const kAutoDrivePassphraseKey = 'auto_drive_backup_passphrase';

abstract class SecurePassphraseStore {
  Future<String?> read();
  Future<void> write(String passphrase);
  Future<void> delete();
}

class FlutterSecurePassphraseStore implements SecurePassphraseStore {
  const FlutterSecurePassphraseStore([
    FlutterSecureStorage? storage,
  ]) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: kAutoDrivePassphraseKey);

  @override
  Future<void> write(String passphrase) =>
      _storage.write(key: kAutoDrivePassphraseKey, value: passphrase);

  @override
  Future<void> delete() => _storage.delete(key: kAutoDrivePassphraseKey);
}

class AutoBackupSettings {
  const AutoBackupSettings({
    this.enabled = false,
    this.intervalDays = 7,
  });

  final bool enabled;
  final int intervalDays;
}

class AutoBackupNotifier extends Notifier<AutoBackupSettings> {
  @override
  AutoBackupSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    if (prefs == null) return const AutoBackupSettings();
    return AutoBackupSettings(
      enabled: prefs.getBool(kAutoDriveBackupEnabledKey) ?? false,
      intervalDays: prefs.getInt(kAutoDriveBackupIntervalDaysKey) ?? 7,
    );
  }

  Future<void> enable({
    required String passphrase,
    int? intervalDays,
    SecurePassphraseStore? store,
  }) async {
    final days = intervalDays ?? state.intervalDays;
    await (store ?? const FlutterSecurePassphraseStore()).write(passphrase);
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs != null) {
      await prefs.setBool(kAutoDriveBackupEnabledKey, true);
      await prefs.setInt(kAutoDriveBackupIntervalDaysKey, days);
    }
    state = AutoBackupSettings(enabled: true, intervalDays: days);
  }

  Future<void> setIntervalDays(int days) async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs != null) {
      await prefs.setInt(kAutoDriveBackupIntervalDaysKey, days);
    }
    state = AutoBackupSettings(enabled: state.enabled, intervalDays: days);
  }

  Future<void> disable({SecurePassphraseStore? store}) async {
    try {
      await (store ?? const FlutterSecurePassphraseStore()).delete();
    } catch (_) {}
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs != null) {
      await prefs.setBool(kAutoDriveBackupEnabledKey, false);
    }
    state = AutoBackupSettings(enabled: false, intervalDays: state.intervalDays);
  }
}

final autoBackupProvider =
    NotifierProvider<AutoBackupNotifier, AutoBackupSettings>(
  AutoBackupNotifier.new,
);

abstract final class AutoDriveBackupCoordinator {
  static Future<bool> runIfDue({
    required AppDatabase db,
    required AutoBackupSettings settings,
    required GoogleDriveBackupService driveService,
    required SecurePassphraseStore passphraseStore,
    required DateTime? lastBackupAt,
    required Future<void> Function(DateTime when) onBackedUp,
    DateTime? now,
  }) async {
    if (!settings.enabled) return false;
    final current = now ?? DateTime.now();
    if (lastBackupAt != null &&
        current.difference(lastBackupAt) <
            Duration(days: settings.intervalDays)) {
      return false;
    }
    final passphrase = await passphraseStore.read();
    if (passphrase == null || passphrase.isEmpty) return false;

    final email =
        driveService.currentUserEmail ?? await driveService.restoreSession();
    if (email == null) return false;

    // Never overwrite a non-empty cloud backup with an empty local database.
    final txnCountRow =
        await db.customSelect('SELECT COUNT(*) AS c FROM transactions').getSingle();
    final localTxnCount = txnCountRow.read<int>('c');
    if (localTxnCount == 0) {
      final existing = await driveService.getBackupInfo();
      if (existing != null && (existing.sizeBytes ?? 0) > 0) {
        return false;
      }
    }

    await driveService.backup(db, passphrase: passphrase);
    await onBackedUp(current);
    return true;
  }
}
