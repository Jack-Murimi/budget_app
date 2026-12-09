import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../../../core/database/app_database.dart';
import 'database_backup_service.dart';
import 'encrypted_backup_service.dart';

/// SharedPreferences flag tracking whether the user explicitly connected Drive.
const kGoogleDriveConnectedKey = 'google_drive_connected';

/// Metadata for an encrypted backup file stored in Google Drive.
class CloudBackupFileInfo {
  const CloudBackupFileInfo({
    required this.id,
    required this.name,
    this.modifiedTime,
    this.sizeBytes,
  });

  final String id;
  final String name;
  final DateTime? modifiedTime;
  final int? sizeBytes;
}

/// Abstraction over Google Sign-In + Drive AppData operations for testability.
abstract class CloudBackupBackend {
  String? get currentUserEmail;

  Future<String?> restoreSession();

  Future<String?> signIn();

  Future<void> signOut();

  Future<CloudBackupFileInfo?> getLatestBackupInfo(String fileName);

  Future<CloudBackupFileInfo> uploadBackup(String fileName, String content);

  Future<String?> downloadBackup(String fileName);

  Future<bool> deleteBackup(String fileName);
}

class _GoogleAuthClient extends http.BaseClient {
  _GoogleAuthClient(this._headers, [http.Client? inner])
      : _inner = inner ?? http.Client();

  final Map<String, String> _headers;
  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }

  @override
  void close() {
    _inner.close();
  }
}

/// Google Drive `appDataFolder` backend using `google_sign_in` v7 + `googleapis`.
class GoogleDriveCloudBackend implements CloudBackupBackend {
  GoogleDriveCloudBackend({
    GoogleSignIn? googleSignIn,
    String? serverClientId,
  })  : _googleSignIn = googleSignIn ?? GoogleSignIn.instance,
        _serverClientId = serverClientId ?? _defaultServerClientId;

  static const String _scope = drive.DriveApi.driveAppdataScope;
  static const String _defaultServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '911403172743-ip35j4n7mfvmoc2pgb334ri3srn9o36d.apps.googleusercontent.com',
  );

  static Future<void>? _singletonInitFuture;
  static GoogleSignInAccount? _singletonAccount;

  @visibleForTesting
  static void resetSingletonForTesting() {
    _singletonInitFuture = null;
    _singletonAccount = null;
  }

  /// Credential Manager on Android maps some configuration/reauth failures
  /// (e.g. `[16] Account reauth failed.`, `[28444] Developer console...`) to
  /// `GoogleSignInExceptionCode.canceled`. Distinguish genuine user cancels
  /// from underlying failures so configuration errors surface clearly.
  @visibleForTesting
  static bool isExplicitUserCancellation(GoogleSignInException e) {
    if (e.code != GoogleSignInExceptionCode.canceled) return false;
    final desc = (e.description ?? '').trim().toLowerCase();
    if (desc.isEmpty) return true;
    const failureIndicators = [
      'reauth',
      'failed',
      'error',
      'developer',
      'unregistered',
      'not configured',
      'not set up',
      '[16]',
      '[10]',
      '[284',
      'no credential',
      'exception',
      'pendingintent',
    ];
    for (final indicator in failureIndicators) {
      if (desc.contains(indicator)) return false;
    }
    return true;
  }

  final GoogleSignIn _googleSignIn;
  final String _serverClientId;
  Future<void>? _initFuture;
  GoogleSignInAccount? _account;

  bool get _usesDefaultInstance =>
      identical(_googleSignIn, GoogleSignIn.instance);

  GoogleSignInAccount? get _currentAccount =>
      _usesDefaultInstance ? _singletonAccount : _account;

  void _setAccount(GoogleSignInAccount? account) {
    if (_usesDefaultInstance) {
      _singletonAccount = account;
    } else {
      _account = account;
    }
  }

  @override
  String? get currentUserEmail => _currentAccount?.email;

  Future<void> _ensureInitialized() {
    if (_usesDefaultInstance) {
      return _singletonInitFuture ??= _googleSignIn
          .initialize(serverClientId: _serverClientId)
          .catchError((Object e, StackTrace st) {
        _singletonInitFuture = null;
        Error.throwWithStackTrace(e, st);
      });
    }
    return _initFuture ??= _googleSignIn
        .initialize(serverClientId: _serverClientId)
        .catchError((Object e, StackTrace st) {
      _initFuture = null;
      Error.throwWithStackTrace(e, st);
    });
  }

  @override
  Future<String?> restoreSession() async {
    await _ensureInitialized();
    final existing = _currentAccount;
    if (existing != null) return existing.email;
    final attempt = _googleSignIn.attemptLightweightAuthentication();
    if (attempt == null) return _currentAccount?.email;
    final account = await attempt;
    if (account != null) {
      _setAccount(account);
    }
    return _currentAccount?.email;
  }

  @override
  Future<String?> signIn() async {
    await _ensureInitialized();
    final GoogleSignInAccount account;
    try {
      account = await _googleSignIn.authenticate(
        scopeHint: const [_scope],
      );
    } on GoogleSignInException catch (e) {
      if (isExplicitUserCancellation(e)) {
        return null;
      }
      rethrow;
    }

    final Map<String, String>? headers;
    try {
      headers = await account.authorizationClient.authorizationHeaders(
        const [_scope],
        promptIfNecessary: true,
      );
    } on GoogleSignInException catch (e) {
      if (isExplicitUserCancellation(e)) {
        throw StateError('Google Drive permission was cancelled.');
      }
      rethrow;
    }
    if (headers == null) {
      throw StateError('Google Drive permission was not granted.');
    }
    _setAccount(account);
    return account.email;
  }

  @override
  Future<void> signOut() async {
    await _ensureInitialized();
    await _googleSignIn.signOut();
    _setAccount(null);
  }

  Future<T> _withDriveApi<T>(Future<T> Function(drive.DriveApi api) fn) async {
    final account = _currentAccount;
    if (account == null) {
      throw StateError('Google account is not connected');
    }
    final headers = await account.authorizationClient.authorizationHeaders(
      const [_scope],
      promptIfNecessary: true,
    );
    if (headers == null) {
      throw StateError('Google Drive permission was not granted');
    }
    final client = _GoogleAuthClient(headers);
    try {
      final api = drive.DriveApi(client);
      return await fn(api);
    } finally {
      client.close();
    }
  }

  Future<drive.File?> _findLatestFile(
    drive.DriveApi api,
    String fileName,
  ) async {
    final escaped = fileName.replaceAll("'", "\\'");
    final list = await api.files.list(
      spaces: 'appDataFolder',
      q: "name = '$escaped' and trashed = false",
      orderBy: 'modifiedTime desc',
      pageSize: 1,
      $fields: 'files(id, name, modifiedTime, size)',
    );
    final files = list.files;
    if (files == null || files.isEmpty) return null;
    return files.first;
  }

  CloudBackupFileInfo _toInfo(drive.File file) {
    return CloudBackupFileInfo(
      id: file.id ?? '',
      name: file.name ?? '',
      modifiedTime: file.modifiedTime?.toLocal(),
      sizeBytes: file.size != null ? int.tryParse(file.size!) : null,
    );
  }

  @override
  Future<CloudBackupFileInfo?> getLatestBackupInfo(String fileName) {
    return _withDriveApi((api) async {
      final file = await _findLatestFile(api, fileName);
      return file == null ? null : _toInfo(file);
    });
  }

  @override
  Future<CloudBackupFileInfo> uploadBackup(String fileName, String content) {
    return _withDriveApi((api) async {
      final bytes = utf8.encode(content);
      final media = drive.Media(
        Stream<List<int>>.value(bytes),
        bytes.length,
        contentType: 'application/json',
      );
      final existing = await _findLatestFile(api, fileName);
      if (existing != null && existing.id != null) {
        // Rotate up to 2 prior snapshots so a bad overwrite never destroys
        // the only cloud backup.
        final prev1Name = '$fileName.prev1';
        final prev2Name = '$fileName.prev2';
        final prev2 = await _findLatestFile(api, prev2Name);
        if (prev2 != null && prev2.id != null) {
          await api.files.delete(prev2.id!);
        }
        final prev1 = await _findLatestFile(api, prev1Name);
        if (prev1 != null && prev1.id != null) {
          await api.files.update(drive.File()..name = prev2Name, prev1.id!);
        }
        await api.files.update(drive.File()..name = prev1Name, existing.id!);
      }

      final metadata = drive.File()
        ..name = fileName
        ..parents = ['appDataFolder'];
      final saved = await api.files.create(
        metadata,
        uploadMedia: media,
        $fields: 'id, name, modifiedTime, size',
      );
      return _toInfo(saved);
    });
  }

  @override
  Future<String?> downloadBackup(String fileName) {
    return _withDriveApi((api) async {
      final existing = await _findLatestFile(api, fileName);
      if (existing == null || existing.id == null) return null;
      final response = await api.files.get(
        existing.id!,
        downloadOptions: drive.DownloadOptions.fullMedia,
      );
      if (response is! drive.Media) return null;
      final chunks = <int>[];
      await for (final chunk in response.stream) {
        chunks.addAll(chunk);
      }
      return utf8.decode(chunks);
    });
  }

  @override
  Future<bool> deleteBackup(String fileName) {
    return _withDriveApi((api) async {
      var deletedAny = false;
      for (final name in [fileName, '$fileName.prev1', '$fileName.prev2']) {
        final existing = await _findLatestFile(api, name);
        if (existing != null && existing.id != null) {
          await api.files.delete(existing.id!);
          deletedAny = true;
        }
      }
      return deletedAny;
    });
  }
}

/// Coordinates end-to-end encrypted backups to the user's Google Drive.
class GoogleDriveBackupService {
  GoogleDriveBackupService({
    CloudBackupBackend? backend,
    EncryptedBackupService? crypto,
  })  : _backend = backend ?? GoogleDriveCloudBackend(),
        _crypto = crypto ?? EncryptedBackupService();

  static const String defaultBackupFileName = 'budget-ke-backup.json';

  /// Formats Sign-In / Drive errors into readable user-facing messages.
  static String formatError(Object error) {
    if (error is GoogleSignInException) {
      final desc = error.description?.trim();
      if (desc != null && desc.isNotEmpty) {
        return '$desc (${error.code.name})';
      }
      return error.code.name;
    }
    if (error is StateError) {
      return error.message;
    }
    return '$error';
  }

  final CloudBackupBackend _backend;
  final EncryptedBackupService _crypto;

  String? get currentUserEmail => _backend.currentUserEmail;

  Future<String?> restoreSession() => _backend.restoreSession();

  Future<String?> signIn() => _backend.signIn();

  Future<void> signOut() => _backend.signOut();

  Future<CloudBackupFileInfo?> getBackupInfo() =>
      _backend.getLatestBackupInfo(defaultBackupFileName);

  Future<CloudBackupFileInfo> backup(
    AppDatabase db, {
    required String passphrase,
  }) async {
    final snapshot = await DatabaseBackupService(db).snapshot();
    final encrypted = await _crypto.encrypt(snapshot, passphrase: passphrase);
    return _backend.uploadBackup(defaultBackupFileName, encrypted);
  }

  Future<String?> downloadEncryptedBackup() =>
      _backend.downloadBackup(defaultBackupFileName);

  Future<bool> deleteCloudBackup() =>
      _backend.deleteBackup(defaultBackupFileName);

  Future<Map<String, dynamic>> decryptBackup(
    String raw, {
    required String passphrase,
  }) {
    return _crypto.decrypt(raw, passphrase: passphrase);
  }

  Future<void> applySnapshot(AppDatabase db, Map<String, dynamic> snapshot) {
    return DatabaseBackupService(db).restore(snapshot);
  }
}
