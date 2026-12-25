import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/database/app_database.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/providers/theme_provider.dart';
import '../../../shared/widgets/motion.dart';
import '../providers/auto_backup_provider.dart';
import '../providers/backup_reminder_provider.dart';
import '../services/csv_portability_service.dart';
import '../services/database_backup_service.dart';
import '../services/encrypted_backup_service.dart';
import '../services/google_drive_backup_service.dart';

enum _CsvExportChoice { folder, transactions, accounts, categories }

class DataPortabilityScreen extends StatefulWidget {
  const DataPortabilityScreen({
    super.key,
    required this.db,
    this.pickSaveLocation,
    this.pickOpenFile,
    this.pickDirectoryPath,
    this.onBackupCompleted,
    this.driveBackupService,
  });

  final AppDatabase db;
  final Future<FileSaveLocation?> Function({String? suggestedName})?
      pickSaveLocation;
  final Future<XFile?> Function({List<XTypeGroup> acceptedTypeGroups})?
      pickOpenFile;
  final Future<String?> Function()? pickDirectoryPath;
  final VoidCallback? onBackupCompleted;
  final GoogleDriveBackupService? driveBackupService;

  @override
  State<DataPortabilityScreen> createState() => _DataPortabilityScreenState();
}

class _DataPortabilityScreenState extends State<DataPortabilityScreen> {
  late final GoogleDriveBackupService _driveService;
  bool _busy = false;
  String? _statusMessage;
  String? _driveEmail;
  CloudBackupFileInfo? _driveBackupInfo;

  ProviderContainer? _maybeContainer() {
    try {
      return ProviderScope.containerOf(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  SharedPreferences? _maybePrefs() =>
      _maybeContainer()?.read(sharedPreferencesProvider);

  @override
  void initState() {
    super.initState();
    final prefs = _maybePrefs();
    _driveService =
        widget.driveBackupService ?? GoogleDriveBackupService(prefs: prefs);
    final cached = _driveService.currentUserEmail;
    if (cached != null) {
      _driveEmail = cached;
      _refreshDriveBackupInfo();
      return;
    }
    final shouldRestore = widget.driveBackupService != null
        ? (prefs == null || prefs.getBool(kGoogleDriveConnectedKey) == true)
        : (prefs?.getBool(kGoogleDriveConnectedKey) == true);
    if (shouldRestore) {
      _restoreDriveSession();
    }
  }

  Future<void> _restoreDriveSession() async {
    try {
      final email = await _driveService.restoreSession();
      if (!mounted || email == null) return;
      setState(() => _driveEmail = email);
      await _refreshDriveBackupInfo();
    } catch (e) {
      if (mounted) {
        _message(
          context.l10n
              .couldNotConnectGoogle(GoogleDriveBackupService.formatError(e)),
        );
      }
    }
  }

  Future<void> _refreshDriveBackupInfo({bool reportErrors = false}) async {
    try {
      final info = await _driveService.getBackupInfo();
      if (mounted) setState(() => _driveBackupInfo = info);
    } catch (e) {
      if (reportErrors && mounted) {
        _message(
          context.l10n
              .couldNotConnectGoogle(GoogleDriveBackupService.formatError(e)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.portabilityTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_busy) ...[
            const LinearProgressIndicator(),
            if (_statusMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _statusMessage!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 16),
          ],
          FadeSlideIn(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer
                                .withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.table_chart_outlined,
                            color: theme.colorScheme.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.csvHeading,
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n.csvDescription,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _busy ? null : _exportCsv,
                      icon: const Icon(Icons.download_outlined),
                      label: Text(l10n.exportCsvFiles),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _importCsv,
                      icon: const Icon(Icons.upload_file_outlined),
                      label: Text(l10n.importTransactionsCsv),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          FadeSlideIn(
            index: 1,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.tertiaryContainer
                                .withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.shield_outlined,
                            color: theme.colorScheme.tertiary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.encryptedBackupHeading,
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n.encryptedBackupDesc,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _busy ? null : _backup,
                      icon: const Icon(Icons.lock_outline),
                      label: Text(l10n.createEncryptedBackup),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _restore,
                      icon: const Icon(Icons.restore_outlined),
                      label: Text(l10n.restoreEncryptedBackup),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          FadeSlideIn(
            index: 2,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.secondaryContainer
                                .withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.cloud_outlined,
                            color: theme.colorScheme.secondary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.googleDriveBackupHeading,
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n.googleDriveBackupDesc,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_driveEmail == null) ...[
                      FilledButton.icon(
                        onPressed: _busy ? null : _connectDrive,
                        icon: const Icon(Icons.login_outlined),
                        label: Text(l10n.connectGoogleAccount),
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Icon(
                            Icons.account_circle_outlined,
                            size: 18,
                            color: theme.colorScheme.secondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.googleAccountConnected(_driveEmail!),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          TextButton(
                            onPressed: _busy ? null : _disconnectDrive,
                            child: Text(l10n.disconnectGoogleAccount),
                          ),
                        ],
                      ),
                      if (_driveBackupInfo?.modifiedTime != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          l10n.cloudBackupLastUpdated(
                            DateFormat.yMMMd().add_jm().format(
                                  _driveBackupInfo!.modifiedTime!,
                                ),
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _busy ? null : _backupToDrive,
                        icon: const Icon(Icons.cloud_upload_outlined),
                        label: Text(l10n.backupToGoogleDrive),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _restoreFromDrive,
                        icon: const Icon(Icons.cloud_download_outlined),
                        label: Text(l10n.restoreFromGoogleDrive),
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _busy ? null : _deleteDriveBackup,
                          style: TextButton.styleFrom(
                            foregroundColor: theme.colorScheme.error,
                          ),
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: Text(l10n.deleteCloudBackup),
                        ),
                      ),
                      if (_maybeContainer() != null) ...[
                        const Divider(height: 24),
                        Builder(
                          builder: (context) {
                            final container = _maybeContainer()!;
                            final auto = container.read(autoBackupProvider);
                            return Column(
                              children: [
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(l10n.autoDriveBackupTitle),
                                  subtitle: Text(l10n.autoDriveBackupDesc),
                                  value: auto.enabled,
                                  onChanged: _busy
                                      ? null
                                      : (v) => _toggleAutoDrive(v),
                                ),
                                if (auto.enabled)
                                  DropdownButtonFormField<int>(
                                    initialValue: auto.intervalDays,
                                    decoration: InputDecoration(
                                      labelText: l10n.autoDriveBackupFrequency,
                                      border: const OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                    items: [
                                      DropdownMenuItem(
                                        value: 1,
                                        child: Text(l10n.autoDriveDaily),
                                      ),
                                      DropdownMenuItem(
                                        value: 7,
                                        child: Text(l10n.autoDriveWeekly),
                                      ),
                                    ],
                                    onChanged: (days) async {
                                      if (days == null) return;
                                      await container
                                          .read(autoBackupProvider.notifier)
                                          .setIntervalDays(days);
                                      if (mounted) setState(() {});
                                    },
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _runBusy(
    String status,
    Future<void> Function() action, {
    String? errorMessage,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = status;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        _message(errorMessage ?? context.l10n.operationFailed('$e'));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMessage = null;
        });
      }
    }
  }

  Future<void> _exportCsv() async {
    final l10n = context.l10n;
    final choice = await showDialog<_CsvExportChoice>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(l10n.exportCsvTitle),
        children: [
          SimpleDialogOption(
            onPressed: () =>
                Navigator.pop(dialogContext, _CsvExportChoice.folder),
            child: ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: Text(l10n.exportAllToFolder),
              subtitle: Text(l10n.exportAllCsvSub),
            ),
          ),
          SimpleDialogOption(
            onPressed: () =>
                Navigator.pop(dialogContext, _CsvExportChoice.transactions),
            child: ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(l10n.transactionsCsv),
            ),
          ),
          SimpleDialogOption(
            onPressed: () =>
                Navigator.pop(dialogContext, _CsvExportChoice.accounts),
            child: ListTile(
              leading: const Icon(Icons.account_balance_wallet_outlined),
              title: Text(l10n.accountsCsv),
            ),
          ),
          SimpleDialogOption(
            onPressed: () =>
                Navigator.pop(dialogContext, _CsvExportChoice.categories),
            child: ListTile(
              leading: const Icon(Icons.category_outlined),
              title: Text(l10n.categoriesCsv),
            ),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;

    final service = CsvPortabilityService(widget.db);
    if (choice == _CsvExportChoice.folder) {
      String? dir;
      try {
        dir = await (widget.pickDirectoryPath ?? getDirectoryPath)();
      } on UnimplementedError {
        if (mounted) {
          _message(l10n.folderPickerUnavailable);
        }
        return;
      }
      if (dir == null || !mounted) return;
      final selectedDir = dir;
      await _runBusy(l10n.exportingCsvFiles, () async {
        final txCsv = await service.exportTransactionsCsv();
        final accCsv = await service.exportAccountsCsv();
        final catCsv = await service.exportCategoriesCsv();
        await File(p.join(selectedDir, 'transactions.csv'))
            .writeAsString(txCsv);
        await File(p.join(selectedDir, 'accounts.csv')).writeAsString(accCsv);
        await File(p.join(selectedDir, 'categories.csv'))
            .writeAsString(catCsv);
        _notifyBackupCompleted();
        if (mounted) _message(l10n.exported3CsvFiles);
      }, errorMessage: l10n.couldNotWriteCsvFiles);
      return;
    }

    await _runBusy(l10n.preparingCsvExport, () async {
      final (name, data) = switch (choice) {
        _CsvExportChoice.transactions => (
            'transactions.csv',
            await service.exportTransactionsCsv(),
          ),
        _CsvExportChoice.accounts => (
            'accounts.csv',
            await service.exportAccountsCsv(),
          ),
        _CsvExportChoice.categories => (
            'categories.csv',
            await service.exportCategoriesCsv(),
          ),
        _CsvExportChoice.folder => throw StateError('Unreachable'),
      };
      final saved = await _save(name, data);
      if (saved && mounted) _message(l10n.csvExportSaved);
    }, errorMessage: l10n.couldNotExportCsv);
  }

  Future<void> _importCsv() async {
    final l10n = context.l10n;
    XFile? file;
    try {
      file = await (widget.pickOpenFile ?? openFile)(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'CSV', extensions: ['csv'])
        ],
      );
    } catch (e) {
      if (mounted) _message(l10n.couldNotOpenFile('$e'));
      return;
    }
    if (file == null || !mounted) return;
    final selectedFile = file;

    await _runBusy(l10n.importingCsv, () async {
      final content = await selectedFile.readAsString();
      final result =
          await CsvPortabilityService(widget.db).importTransactionsCsv(content);
      if (mounted) {
        _message(
          l10n.importedCsvResult(
            result.imported,
            result.skippedDuplicates,
          ),
        );
      }
    }, errorMessage: l10n.couldNotImportCsv);
  }

  Future<void> _backup() async {
    final l10n = context.l10n;
    final passphrase = await _passphrase(
      context,
      l10n.createBackupTitle,
      requireConfirmation: true,
    );
    if (passphrase == null || !mounted) return;

    await _runBusy(l10n.encryptingBackup, () async {
      final snapshot = await DatabaseBackupService(widget.db).snapshot();
      final encrypted = await EncryptedBackupService()
          .encrypt(snapshot, passphrase: passphrase);
      final saved = await _save('budget-ke-backup.json', encrypted);
      if (saved) {
        _notifyBackupCompleted();
        if (mounted) _message(l10n.encryptedBackupSaved);
      }
    }, errorMessage: l10n.couldNotCreateBackup);
  }

  void _notifyBackupCompleted() {
    if (widget.onBackupCompleted != null) {
      widget.onBackupCompleted!();
      return;
    }
    try {
      ProviderScope.containerOf(context, listen: false)
          .read(backupReminderProvider.notifier)
          .markBackedUp();
    } catch (_) {}
  }

  Future<void> _restore() async {
    final l10n = context.l10n;
    XFile? file;
    try {
      file = await (widget.pickOpenFile ?? openFile)(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'Backup', extensions: ['json'])
        ],
      );
    } catch (e) {
      if (mounted) _message(l10n.couldNotOpenBackupFile('$e'));
      return;
    }
    if (file == null || !mounted) return;
    final passphrase = await _passphrase(context, l10n.restoreBackupTitle);
    if (passphrase == null || !mounted) return;
    final selectedFile = file;

    await _runBusy(l10n.decryptingRestoringBackup, () async {
      final raw = await selectedFile.readAsString();
      final snapshot = await EncryptedBackupService().decrypt(
        raw,
        passphrase: passphrase,
      );
      if (!mounted || !await _confirmRestore(context)) return;
      await DatabaseBackupService(widget.db).restore(snapshot);
      if (mounted) _message(l10n.backupRestored);
    }, errorMessage: l10n.couldNotRestoreBackup);
  }

  Future<void> _connectDrive() async {
    final l10n = context.l10n;
    await _runBusy(l10n.connectingGoogleAccount, () async {
      try {
        final email = await _driveService.signIn();
        if (!mounted) return;
        if (email == null) {
          _message(l10n.googleSignInCancelled);
          return;
        }
        final prefs = _maybePrefs();
        await prefs?.setBool(kGoogleDriveConnectedKey, true);
        await prefs?.setString(kGoogleDriveAccountEmailKey, email);
        if (!mounted) return;
        setState(() => _driveEmail = email);
        await _refreshDriveBackupInfo(reportErrors: true);
      } catch (e) {
        if (mounted) {
          _message(
            l10n.couldNotConnectGoogle(GoogleDriveBackupService.formatError(e)),
          );
        }
      }
    });
  }

  Future<void> _disconnectDrive() async {
    final l10n = context.l10n;
    await _runBusy(l10n.disconnectGoogleAccount, () async {
      try {
        await _driveService.signOut();
      } catch (_) {}
      final prefs = _maybePrefs();
      await prefs?.setBool(kGoogleDriveConnectedKey, false);
      await prefs?.remove(kGoogleDriveAccountEmailKey);
      await prefs?.remove(kGoogleDriveAccountIdKey);
      final container = _maybeContainer();
      if (container != null) {
        await container.read(autoBackupProvider.notifier).disable();
      }
      if (!mounted) return;
      setState(() {
        _driveEmail = null;
        _driveBackupInfo = null;
      });
      _message(l10n.googleAccountDisconnected);
    });
  }

  Future<void> _toggleAutoDrive(bool enable) async {
    final l10n = context.l10n;
    final container = _maybeContainer();
    if (container == null) return;
    if (!enable) {
      await container.read(autoBackupProvider.notifier).disable();
      if (mounted) {
        setState(() {});
        _message(l10n.autoDriveDisabled);
      }
      return;
    }
    final passphrase = await _passphrase(
      context,
      l10n.createBackupTitle,
      requireConfirmation: true,
    );
    if (passphrase == null || !mounted) return;
    await container
        .read(autoBackupProvider.notifier)
        .enable(passphrase: passphrase);
    if (mounted) {
      setState(() {});
      _message(l10n.autoDriveEnabled);
    }
  }

  Future<void> _backupToDrive() async {
    final l10n = context.l10n;
    final passphrase = await _passphrase(
      context,
      l10n.createBackupTitle,
      requireConfirmation: true,
    );
    if (passphrase == null || !mounted) return;

    await _runBusy(l10n.uploadingToGoogleDrive, () async {
      try {
        final info = await _driveService.backup(
          widget.db,
          passphrase: passphrase,
        );
        if (mounted) setState(() => _driveBackupInfo = info);
        _notifyBackupCompleted();
        if (mounted) _message(l10n.googleDriveBackupSaved);
      } catch (e) {
        if (mounted) {
          _message(
            l10n.couldNotUploadDriveBackup(
              GoogleDriveBackupService.formatError(e),
            ),
          );
        }
      }
    });
  }

  Future<void> _restoreFromDrive() async {
    final l10n = context.l10n;
    String? encrypted;
    await _runBusy(l10n.downloadingFromGoogleDrive, () async {
      try {
        encrypted = await _driveService.downloadEncryptedBackup();
      } catch (e) {
        if (mounted) {
          _message(
            l10n.couldNotRestoreDriveBackup(
              GoogleDriveBackupService.formatError(e),
            ),
          );
        }
      }
    });
    if (!mounted) return;
    if (encrypted == null) {
      _message(l10n.cloudBackupNoneFound);
      return;
    }

    final passphrase = await _passphrase(context, l10n.restoreBackupTitle);
    if (passphrase == null || !mounted) return;

    await _runBusy(l10n.decryptingRestoringBackup, () async {
      try {
        final snapshot = await _driveService.decryptBackup(
          encrypted!,
          passphrase: passphrase,
        );
        if (!mounted || !await _confirmRestore(context)) return;
        await _driveService.applySnapshot(widget.db, snapshot);
        if (mounted) _message(l10n.backupRestored);
      } catch (e) {
        if (mounted) {
          _message(
            l10n.couldNotRestoreDriveBackup(
              GoogleDriveBackupService.formatError(e),
            ),
          );
        }
      }
    });
  }

  Future<void> _deleteDriveBackup() async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(l10n.deleteCloudBackupTitle),
            content: Text(l10n.deleteCloudBackupBody),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(dialogContext).colorScheme.error,
                  foregroundColor: Theme.of(dialogContext).colorScheme.onError,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(l10n.deleteAction),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;

    await _runBusy(l10n.deleteCloudBackup, () async {
      try {
        final deleted = await _driveService.deleteCloudBackup();
        if (!mounted) return;
        if (deleted) {
          setState(() => _driveBackupInfo = null);
          _message(l10n.cloudBackupDeleted);
        } else {
          _message(l10n.cloudBackupNoneFound);
        }
      } catch (e) {
        if (mounted) {
          _message(
            l10n.couldNotDeleteDriveBackup(
              GoogleDriveBackupService.formatError(e),
            ),
          );
        }
      }
    });
  }

  Future<bool> _save(String name, String data) async {
    final location = await (widget.pickSaveLocation ?? getSaveLocation)(
      suggestedName: name,
    );
    if (location == null) return false;
    await XFile.fromData(
      Uint8List.fromList(utf8.encode(data)),
      mimeType: 'text/plain',
      name: name,
    ).saveTo(location.path);
    return true;
  }

  Future<String?> _passphrase(
    BuildContext context,
    String title, {
    bool requireConfirmation = false,
  }) async {
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _PassphraseDialog(
        title: title,
        requireConfirmation: requireConfirmation,
      ),
    );
    return value == null || value.isEmpty ? null : value;
  }

  Future<bool> _confirmRestore(BuildContext context) async {
    final l10n = context.l10n;
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(l10n.restoreConfirmTitle),
            content: Text(l10n.restoreConfirmBody),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(l10n.restore),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

class _PassphraseDialog extends StatefulWidget {
  final String title;
  final bool requireConfirmation;

  const _PassphraseDialog({
    required this.title,
    required this.requireConfirmation,
  });

  @override
  State<_PassphraseDialog> createState() => _PassphraseDialogState();
}

class _PassphraseDialogState extends State<_PassphraseDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _controller,
              obscureText: true,
              autofocus: true,
              decoration: InputDecoration(labelText: l10n.passphrase),
              validator: (v) {
                if (v == null || v.isEmpty) {
                  return l10n.passphraseRequired;
                }
                if (widget.requireConfirmation && v.length < 8) {
                  return l10n.passphraseMinLength;
                }
                return null;
              },
            ),
            if (widget.requireConfirmation) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirmController,
                obscureText: true,
                decoration: InputDecoration(labelText: l10n.confirmPassphrase),
                validator: (v) {
                  if (v != _controller.text) {
                    return l10n.passphrasesDoNotMatch;
                  }
                  return null;
                },
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, _controller.text);
          },
          child: Text(l10n.continueLabel),
        ),
      ],
    );
  }
}
