import 'dart:async';
import 'dart:convert';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../../../core/database/app_database.dart';
import 'database_backup_service.dart';
import 'encrypted_backup_service.dart';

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
        '911403172743-0qmdrerf9g601itqg3dn8prte3m1omum.apps.googleusercontent.com',
  );

  final GoogleSignIn _googleSignIn;
  final String _serverClientId;
  Future<void>? _initFuture;
  GoogleSignInAccount? _account;

  @override
  String? get currentUserEmail => _account?.email;

  Future<void> _ensureInitialized() {
    return _initFuture ??= _googleSignIn.initialize(
      serverClientId: _serverClientId,
    );
  }

  @override
  Future<String?> restoreSession() async {
    await _ensureInitialized();
    final attempt = _googleSignIn.attemptLightweightAuthentication();
    if (attempt == null) return _account?.email;
    _account = await attempt;
    return _account?.email;
  }

  @override
  Future<String?> signIn() async {
    await _ensureInitialized();
    try {
      final account = await _googleSignIn.authenticate(
        scopeHint: const [_scope],
      );
      final headers = await account.authorizationClient.authorizationHeaders(
        const [_scope],
        promptIfNecessary: true,
      );
      if (headers == null) {
        return null;
      }
      _account = account;
      return account.email;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    await _ensureInitialized();
    await _googleSignIn.signOut();
    _account = null;
  }

  Future<T> _withDriveApi<T>(Future<T> Function(drive.DriveApi api) fn) async {
    final account = _account;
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
      final drive.File saved;
      if (existing != null && existing.id != null) {
        saved = await api.files.update(
          drive.File(),
          existing.id!,
          uploadMedia: media,
          $fields: 'id, name, modifiedTime, size',
        );
      } else {
        final metadata = drive.File()
          ..name = fileName
          ..parents = ['appDataFolder'];
        saved = await api.files.create(
          metadata,
          uploadMedia: media,
          $fields: 'id, name, modifiedTime, size',
        );
      }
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
      final existing = await _findLatestFile(api, fileName);
      if (existing == null || existing.id == null) return false;
      await api.files.delete(existing.id!);
      return true;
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
