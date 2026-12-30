import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/database/app_database.dart';
import 'database_backup_service.dart';
import 'encrypted_backup_service.dart';

/// SharedPreferences keys tracking the user's connected Google Drive account.
const kGoogleDriveConnectedKey = 'google_drive_connected';
const kGoogleDriveAccountEmailKey = 'google_drive_account_email';
const kGoogleDriveAccountIdKey = 'google_drive_account_id';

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
    SharedPreferences? prefs,
    bool allowInteractiveAuth = true,
    Future<String?> Function({
      required List<String> scopes,
      required String? email,
      required String? userId,
      required bool promptIfUnauthorized,
    })? authorizeForScopes,
    Future<void> Function(String accessToken)? clearAuthToken,
    Future<String?> Function(Map<String, String> headers)? fetchDriveUserEmail,
  })  : _googleSignIn = googleSignIn ?? GoogleSignIn.instance,
        _serverClientId = serverClientId ?? _defaultServerClientId,
        _prefs = prefs,
        _allowInteractiveAuth = allowInteractiveAuth,
        _authorizeForScopes = authorizeForScopes,
        _clearAuthToken = clearAuthToken,
        _fetchDriveUserEmail = fetchDriveUserEmail {
    final persistedEmail = _readPersistedEmail();
    final persistedUserId = _readPersistedUserId();
    _savedEmail = persistedEmail;
    _savedUserId = persistedUserId;
    if (_usesDefaultInstance &&
        _singletonSavedEmail == null &&
        persistedEmail != null) {
      _singletonSavedEmail = persistedEmail;
      _singletonSavedUserId = persistedUserId;
    }
  }

  static const String _scope = drive.DriveApi.driveAppdataScope;
  static const String _defaultServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '911403172743-ip35j4n7mfvmoc2pgb334ri3srn9o36d.apps.googleusercontent.com',
  );

  static Future<void>? _singletonInitFuture;
  static GoogleSignInAccount? _singletonAccount;
  static String? _singletonSavedEmail;
  static String? _singletonSavedUserId;

  @visibleForTesting
  static void resetSingletonForTesting() {
    _singletonInitFuture = null;
    _singletonAccount = null;
    _singletonSavedEmail = null;
    _singletonSavedUserId = null;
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
  final SharedPreferences? _prefs;
  final bool _allowInteractiveAuth;
  final Future<String?> Function({
    required List<String> scopes,
    required String? email,
    required String? userId,
    required bool promptIfUnauthorized,
  })? _authorizeForScopes;
  final Future<void> Function(String accessToken)? _clearAuthToken;
  final Future<String?> Function(Map<String, String> headers)?
      _fetchDriveUserEmail;

  Future<void>? _initFuture;
  GoogleSignInAccount? _account;
  String? _savedEmail;
  String? _savedUserId;

  bool get _usesDefaultInstance =>
      identical(_googleSignIn, GoogleSignIn.instance);

  GoogleSignInAccount? get _currentAccount =>
      _usesDefaultInstance ? _singletonAccount : _account;

  String? _readPersistedEmail() {
    final value = _prefs?.getString(kGoogleDriveAccountEmailKey)?.trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  String? _readPersistedUserId() {
    final value = _prefs?.getString(kGoogleDriveAccountIdKey)?.trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  String? get _currentSavedEmail => _usesDefaultInstance
      ? (_singletonSavedEmail ?? _readPersistedEmail())
      : (_savedEmail ?? _readPersistedEmail());

  String? get _currentSavedUserId => _usesDefaultInstance
      ? (_singletonSavedUserId ?? _readPersistedUserId())
      : (_savedUserId ?? _readPersistedUserId());

  void _setAccount(GoogleSignInAccount? account) {
    if (_usesDefaultInstance) {
      _singletonAccount = account;
    } else {
      _account = account;
    }
  }

  Future<void> _persistAccountIdentity({
    required String email,
    String? userId,
  }) async {
    final trimmedEmail = email.trim();
    final trimmedId = userId?.trim();
    final normalizedId =
        (trimmedId == null || trimmedId.isEmpty) ? null : trimmedId;
    if (_usesDefaultInstance) {
      _singletonSavedEmail = trimmedEmail;
      _singletonSavedUserId = normalizedId;
    } else {
      _savedEmail = trimmedEmail;
      _savedUserId = normalizedId;
    }
    final prefs = _prefs;
    if (prefs != null) {
      await prefs.setBool(kGoogleDriveConnectedKey, true);
      await prefs.setString(kGoogleDriveAccountEmailKey, trimmedEmail);
      if (normalizedId != null) {
        await prefs.setString(kGoogleDriveAccountIdKey, normalizedId);
      } else {
        await prefs.remove(kGoogleDriveAccountIdKey);
      }
    }
  }

  Future<void> _clearAccountIdentity() async {
    _setAccount(null);
    if (_usesDefaultInstance) {
      _singletonSavedEmail = null;
      _singletonSavedUserId = null;
    } else {
      _savedEmail = null;
      _savedUserId = null;
    }
    final prefs = _prefs;
    if (prefs != null) {
      await prefs.setBool(kGoogleDriveConnectedKey, false);
      await prefs.remove(kGoogleDriveAccountEmailKey);
      await prefs.remove(kGoogleDriveAccountIdKey);
    }
  }

  @override
  String? get currentUserEmail =>
      _currentAccount?.email ?? _currentSavedEmail;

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

  Future<String?> _authorizeToken({
    required List<String> scopes,
    required String? email,
    required String? userId,
    required bool promptIfUnauthorized,
  }) async {
    final override = _authorizeForScopes;
    if (override != null) {
      return override(
        scopes: scopes,
        email: email,
        userId: userId,
        promptIfUnauthorized: promptIfUnauthorized,
      );
    }
    final tokens = await GoogleSignInPlatform.instance
        .clientAuthorizationTokensForScopes(
      ClientAuthorizationTokensForScopesParameters(
        request: AuthorizationRequestDetails(
          scopes: scopes,
          userId: userId,
          email: email,
          promptIfUnauthorized: promptIfUnauthorized,
        ),
      ),
    );
    return tokens?.accessToken;
  }

  Future<void> _clearToken(String token) async {
    final override = _clearAuthToken;
    if (override != null) {
      await override(token);
      return;
    }
    await GoogleSignInPlatform.instance.clearAuthorizationToken(
      ClearAuthorizationTokenParams(accessToken: token),
    );
  }

  Future<String?> _discoverEmailFromDrive(Map<String, String> headers) async {
    final override = _fetchDriveUserEmail;
    if (override != null) {
      return override(headers);
    }
    final client = _GoogleAuthClient(headers);
    try {
      final about =
          await drive.DriveApi(client).about.get($fields: 'user(emailAddress)');
      final email = about.user?.emailAddress?.trim();
      return (email == null || email.isEmpty) ? null : email;
    } finally {
      client.close();
    }
  }

  @override
  Future<String?> restoreSession() async {
    await _ensureInitialized();
    final existing = _currentAccount;
    if (existing != null) {
      await _persistAccountIdentity(email: existing.email, userId: existing.id);
      return existing.email;
    }

    // 1. Preferred path: ask Google Play Services AuthorizationClient silently
    // for a fresh Drive token pinned to the previously selected account.
    // This never triggers Credential Manager's One-Tap / account picker UI.
    final savedEmail = _currentSavedEmail;
    if (savedEmail != null) {
      final token = await _authorizeToken(
        scopes: const [_scope],
        email: savedEmail,
        userId: _currentSavedUserId,
        promptIfUnauthorized: false,
      );
      if (token != null && token.isNotEmpty) {
        return savedEmail;
      }
      return null;
    }

    // 2. Legacy upgrade path (v1.0.9 connected Drive before email was saved):
    // ask AuthorizationClient silently with Play Services' remembered default
    // account, then discover & persist the email via Drive About.
    final defaultToken = await _authorizeToken(
      scopes: const [_scope],
      email: null,
      userId: null,
      promptIfUnauthorized: false,
    );
    if (defaultToken == null || defaultToken.isEmpty) {
      return null;
    }
    try {
      final discovered = await _discoverEmailFromDrive({
        'Authorization': 'Bearer $defaultToken',
        'X-Goog-AuthUser': '0',
      });
      if (discovered != null && discovered.isNotEmpty) {
        await _persistAccountIdentity(email: discovered);
        return discovered;
      }
    } catch (_) {
      // Offline or transient Drive error — skip silently without prompting.
    }
    return null;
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
    await _persistAccountIdentity(email: account.email, userId: account.id);
    return account.email;
  }

  @override
  Future<void> signOut() async {
    await _ensureInitialized();
    try {
      await _googleSignIn.signOut();
    } finally {
      await _clearAccountIdentity();
    }
  }

  Future<T> _withDriveApi<T>(
    Future<T> Function(drive.DriveApi api) fn, {
    bool allowPrompt = true,
  }) async {
    await _ensureInitialized();
    final effectivePrompt = allowPrompt && _allowInteractiveAuth;

    Future<(Map<String, String>, String?)> acquireHeaders() async {
      final account = _currentAccount;
      if (account != null) {
        final authz = await account.authorizationClient
                .authorizationForScopes(const [_scope]) ??
            (effectivePrompt
                ? await account.authorizationClient
                    .authorizeScopes(const [_scope])
                : null);
        if (authz == null) {
          throw StateError('Google Drive permission was not granted');
        }
        return (
          <String, String>{
            'Authorization': 'Bearer ${authz.accessToken}',
            'X-Goog-AuthUser': '0',
          },
          authz.accessToken,
        );
      }

      final savedEmail = _currentSavedEmail;
      if (savedEmail != null) {
        var token = await _authorizeToken(
          scopes: const [_scope],
          email: savedEmail,
          userId: _currentSavedUserId,
          promptIfUnauthorized: false,
        );
        if ((token == null || token.isEmpty) && effectivePrompt) {
          token = await _authorizeToken(
            scopes: const [_scope],
            email: savedEmail,
            userId: _currentSavedUserId,
            promptIfUnauthorized: true,
          );
        }
        if (token == null || token.isEmpty) {
          throw StateError('Google Drive permission was not granted');
        }
        return (
          <String, String>{
            'Authorization': 'Bearer $token',
            'X-Goog-AuthUser': '0',
          },
          token,
        );
      }

      throw StateError('Google account is not connected');
    }

    Future<T> runOnce(Map<String, String> headers) async {
      final client = _GoogleAuthClient(headers);
      try {
        final api = drive.DriveApi(client);
        return await fn(api);
      } finally {
        client.close();
      }
    }

    final (headers, token) = await acquireHeaders();
    try {
      return await runOnce(headers);
    } on drive.DetailedApiRequestError catch (e) {
      if (e.status != 401 || token == null || token.isEmpty) rethrow;
      try {
        await _clearToken(token);
      } catch (_) {}
      final (freshHeaders, _) = await acquireHeaders();
      return runOnce(freshHeaders);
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
    return _withDriveApi(
      (api) async {
        final file = await _findLatestFile(api, fileName);
        return file == null ? null : _toInfo(file);
      },
      allowPrompt: false,
    );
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
    SharedPreferences? prefs,
    bool allowInteractiveAuth = true,
  })  : _backend = backend ??
            GoogleDriveCloudBackend(
              prefs: prefs,
              allowInteractiveAuth: allowInteractiveAuth,
            ),
        _crypto = crypto ?? EncryptedBackupService();

  static const String defaultBackupFileName = 'smartpesa-backup.json';
  static const String legacyBackupFileName = 'budget-ke-backup.json';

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

  Future<CloudBackupFileInfo?> getBackupInfo() async {
    final current = await _backend.getLatestBackupInfo(defaultBackupFileName);
    if (current != null) return current;
    return _backend.getLatestBackupInfo(legacyBackupFileName);
  }

  Future<CloudBackupFileInfo> backup(
    AppDatabase db, {
    required String passphrase,
  }) async {
    final snapshot = await DatabaseBackupService(db).snapshot();
    final encrypted = await _crypto.encrypt(snapshot, passphrase: passphrase);
    return _backend.uploadBackup(defaultBackupFileName, encrypted);
  }

  Future<String?> downloadEncryptedBackup() async {
    final current = await _backend.downloadBackup(defaultBackupFileName);
    if (current != null) return current;
    return _backend.downloadBackup(legacyBackupFileName);
  }

  Future<bool> deleteCloudBackup() async {
    final deletedCurrent = await _backend.deleteBackup(defaultBackupFileName);
    final deletedLegacy = await _backend.deleteBackup(legacyBackupFileName);
    return deletedCurrent || deletedLegacy;
  }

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
