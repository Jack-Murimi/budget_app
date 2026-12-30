import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/portability/screens/data_portability_screen.dart';
import 'package:budget_app/features/portability/services/encrypted_backup_service.dart';
import 'package:budget_app/features/portability/services/google_drive_backup_service.dart';
import 'package:budget_app/l10n/app_localizations.dart';
import 'package:budget_app/shared/providers/theme_provider.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeCloudBackend implements CloudBackupBackend {
  _FakeCloudBackend({
    String? initialEmail,
    Future<String?> Function()? onSignIn,
  })  : _email = initialEmail,
        _onSignIn = onSignIn;

  static const String _emailToSignIn = 'user@example.com';
  String? _email;
  final Future<String?> Function()? _onSignIn;
  int restoreSessionCalls = 0;
  final Map<String, String> _files = {};
  final Map<String, CloudBackupFileInfo> _meta = {};

  @override
  String? get currentUserEmail => _email;

  @override
  Future<String?> restoreSession() async {
    restoreSessionCalls++;
    return _email;
  }

  @override
  Future<String?> signIn() async {
    final onSignIn = _onSignIn;
    if (onSignIn != null) {
      _email = await onSignIn();
      return _email;
    }
    _email = _emailToSignIn;
    return _email;
  }

  @override
  Future<void> signOut() async {
    _email = null;
  }

  @override
  Future<CloudBackupFileInfo?> getLatestBackupInfo(String fileName) async {
    if (_email == null) return null;
    return _meta[fileName];
  }

  @override
  Future<CloudBackupFileInfo> uploadBackup(
    String fileName,
    String content,
  ) async {
    if (_email == null) throw StateError('Not signed in');
    _files[fileName] = content;
    final info = CloudBackupFileInfo(
      id: 'file-1',
      name: fileName,
      modifiedTime: DateTime(2026, 12, 2, 18, 30),
      sizeBytes: content.length,
    );
    _meta[fileName] = info;
    return info;
  }

  @override
  Future<String?> downloadBackup(String fileName) async {
    if (_email == null) throw StateError('Not signed in');
    return _files[fileName];
  }

  @override
  Future<bool> deleteBackup(String fileName) async {
    if (_email == null) throw StateError('Not signed in');
    final removed = _files.remove(fileName) != null;
    _meta.remove(fileName);
    return removed;
  }
}

void main() {
  late AppDatabase db;
  late AppDatabase targetDb;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    targetDb = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
    await targetDb.close();
  });

  Future<void> waitFor(
    WidgetTester tester,
    bool Function() condition,
  ) async {
    for (var i = 0; i < 400; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
      if (condition()) {
        return;
      }
    }
  }

  test('GoogleDriveBackupService encrypts before upload and restores roundtrip',
      () async {
    final backend = _FakeCloudBackend(initialEmail: 'jack@example.com');
    final service = GoogleDriveBackupService(
      backend: backend,
      crypto: EncryptedBackupService(iterations: 10000),
    );

    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Secret M-Pesa Transfer',
            amount: 2500.0,
            transactionDate: DateTime(2026, 12, 1),
          ),
        );

    final info = await service.backup(db, passphrase: 'strong-passphrase');
    expect(info.name, GoogleDriveBackupService.defaultBackupFileName);

    final rawUploaded = await service.downloadEncryptedBackup();
    expect(rawUploaded, isNotNull);
    expect(rawUploaded, contains(EncryptedBackupService.backupFormat));
    expect(rawUploaded, isNot(contains('Secret M-Pesa Transfer')));

    final snapshot = await service.decryptBackup(
      rawUploaded!,
      passphrase: 'strong-passphrase',
    );
    await service.applySnapshot(targetDb, snapshot);

    final restoredRows = await targetDb.select(targetDb.transactions).get();
    expect(restoredRows.length, 1);
    expect(restoredRows.first.header, 'Secret M-Pesa Transfer');
    expect(restoredRows.first.amount, 2500.0);
  });

  test(
      'GoogleDriveBackupService falls back to legacy backup filename, prefers SmartPesa filename, and deletes both',
      () async {
    final backend = _FakeCloudBackend(initialEmail: 'jack@example.com');
    final service = GoogleDriveBackupService(
      backend: backend,
      crypto: EncryptedBackupService(iterations: 10000),
    );

    const legacyPayload = '{"format":"budget-ke-aes-gcm-backup-v1","legacy":true}';
    await backend.uploadBackup(
      GoogleDriveBackupService.legacyBackupFileName,
      legacyPayload,
    );

    final legacyInfo = await service.getBackupInfo();
    expect(legacyInfo?.name, GoogleDriveBackupService.legacyBackupFileName);
    expect(await service.downloadEncryptedBackup(), legacyPayload);

    await service.backup(db, passphrase: 'new-passphrase');
    final currentInfo = await service.getBackupInfo();
    expect(currentInfo?.name, GoogleDriveBackupService.defaultBackupFileName);
    final downloaded = await service.downloadEncryptedBackup();
    expect(downloaded, contains(EncryptedBackupService.backupFormat));
    expect(downloaded, isNot(equals(legacyPayload)));

    expect(await service.deleteCloudBackup(), isTrue);
    expect(await service.getBackupInfo(), isNull);
    expect(await service.downloadEncryptedBackup(), isNull);
    expect(await service.deleteCloudBackup(), isFalse);
  });

  testWidgets('DataPortabilityScreen connects, backs up, restores, and disconnects Google Drive',
      (tester) async {
    final backend = _FakeCloudBackend();
    final service = GoogleDriveBackupService(
      backend: backend,
      crypto: EncryptedBackupService(iterations: 10000),
    );
    var backupCompletedCalls = 0;

    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Cloud Synced Expense',
            amount: 750.0,
            transactionDate: DateTime(2026, 12, 2),
          ),
        );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DataPortabilityScreen(
          db: db,
          driveBackupService: service,
          onBackupCompleted: () => backupCompletedCalls++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Scroll down to the Google Drive card and connect.
    await tester.scrollUntilVisible(
      find.text('Connect Google Account'),
      200,
    );
    await tester.tap(find.text('Connect Google Account'));
    await tester.pumpAndSettle();

    expect(find.text('Connected: user@example.com'), findsOneWidget);

    // Back up to Google Drive.
    await tester.scrollUntilVisible(
      find.text('Back up to Google Drive'),
      200,
    );
    await tester.tap(find.text('Back up to Google Drive'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'drive-secret-123');
    await tester.enterText(fields.at(1), 'drive-secret-123');
    await tester.tap(find.text('Continue'));
    await tester.pump();
    await waitFor(
      tester,
      () =>
          find.byType(LinearProgressIndicator).evaluate().isEmpty &&
          backupCompletedCalls == 1,
    );
    await tester.pumpAndSettle();

    expect(backupCompletedCalls, 1);
    expect(find.text('Encrypted backup uploaded to Google Drive.'), findsOneWidget);

    // Wipe local transactions, then restore from Google Drive.
    await db.delete(db.transactions).go();
    expect(await db.select(db.transactions).get(), isEmpty);

    await tester.tap(find.text('Restore from Google Drive'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'drive-secret-123');
    await tester.tap(find.text('Continue'));
    await tester.pump();
    await waitFor(
      tester,
      () => find.text('Replace current data?').evaluate().isNotEmpty,
    );
    await tester.pump(const Duration(milliseconds: 300));

    // Confirm restore dialog.
    expect(find.text('Replace current data?'), findsOneWidget);
    await tester.tap(find.text('Restore'));
    await tester.pump();
    await waitFor(
      tester,
      () =>
          find.byType(LinearProgressIndicator).evaluate().isEmpty &&
          find.text('Backup restored.').evaluate().isNotEmpty,
    );
    await tester.pumpAndSettle();

    final restored = await db.select(db.transactions).get();
    expect(restored.length, 1);
    expect(restored.first.header, 'Cloud Synced Expense');

    // Delete cloud backup via UI confirmation dialog.
    await tester.scrollUntilVisible(
      find.text('Delete cloud backup'),
      200,
    );
    await tester.tap(find.text('Delete cloud backup'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Google Drive backup?'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pump();
    await waitFor(
      tester,
      () =>
          find.byType(LinearProgressIndicator).evaluate().isEmpty &&
          find.text('Google Drive backup deleted.').evaluate().isNotEmpty,
    );
    await tester.pumpAndSettle();
    expect(await service.downloadEncryptedBackup(), isNull);

    // Disconnect Google account.
    await tester.scrollUntilVisible(
      find.text('Disconnect'),
      -200,
    );
    await tester.tap(find.text('Disconnect'));
    await tester.pumpAndSettle();
    expect(find.text('Connect Google Account'), findsOneWidget);
  });

  test('isExplicitUserCancellation distinguishes user cancel from Credential Manager errors',
      () {
    expect(
      GoogleDriveCloudBackend.isExplicitUserCancellation(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled,
          description: '[16] Account reauth failed.',
        ),
      ),
      isFalse,
    );
    expect(
      GoogleDriveCloudBackend.isExplicitUserCancellation(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled,
          description: '[28444] Developer console is not set up correctly',
        ),
      ),
      isFalse,
    );
    expect(
      GoogleDriveCloudBackend.isExplicitUserCancellation(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.interrupted,
          description: 'interrupted',
        ),
      ),
      isFalse,
    );
    expect(
      GoogleDriveCloudBackend.isExplicitUserCancellation(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled,
          description: 'activity is cancelled by the user.',
        ),
      ),
      isTrue,
    );
    expect(
      GoogleDriveCloudBackend.isExplicitUserCancellation(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled,
        ),
      ),
      isTrue,
    );
  });

  test('GoogleDriveBackupService.formatError formats GoogleSignInException and StateError cleanly',
      () {
    expect(
      GoogleDriveBackupService.formatError(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled,
          description: '[16] Account reauth failed.',
        ),
      ),
      '[16] Account reauth failed. (canceled)',
    );
    expect(
      GoogleDriveBackupService.formatError(
        StateError('Google Drive permission was not granted.'),
      ),
      'Google Drive permission was not granted.',
    );
  });

  testWidgets('DataPortabilityScreen shows feedback when signIn returns null (cancelled)',
      (tester) async {
    final backend = _FakeCloudBackend(onSignIn: () async => null);
    final service = GoogleDriveBackupService(
      backend: backend,
      crypto: EncryptedBackupService(iterations: 10000),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DataPortabilityScreen(
          db: db,
          driveBackupService: service,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Connect Google Account'),
      200,
    );
    await tester.tap(find.text('Connect Google Account'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Google sign-in was cancelled or could not complete. Please try again.',
      ),
      findsOneWidget,
    );
    expect(find.text('Connect Google Account'), findsOneWidget);
  });

  testWidgets('DataPortabilityScreen surfaces Credential Manager errors via SnackBar',
      (tester) async {
    final backend = _FakeCloudBackend(
      onSignIn: () async {
        throw const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled,
          description: '[16] Account reauth failed.',
        );
      },
    );
    final service = GoogleDriveBackupService(
      backend: backend,
      crypto: EncryptedBackupService(iterations: 10000),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DataPortabilityScreen(
          db: db,
          driveBackupService: service,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Connect Google Account'),
      200,
    );
    await tester.tap(find.text('Connect Google Account'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Could not connect Google account: [16] Account reauth failed. (canceled)',
      ),
      findsOneWidget,
    );
  });

  testWidgets('DataPortabilityScreen skips unsolicited restoreSession when Drive was not connected',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final backend = _FakeCloudBackend();
    final service = GoogleDriveBackupService(
      backend: backend,
      crypto: EncryptedBackupService(iterations: 10000),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DataPortabilityScreen(
            db: db,
            driveBackupService: service,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(backend.restoreSessionCalls, 0);
  });

  test('GoogleDriveCloudBackend restores persisted account silently without attemptLightweightAuthentication',
      () async {
    final originalPlatform = GoogleSignInPlatform.instance;
    final fakePlatform = _FakeGoogleSignInPlatform();
    GoogleSignInPlatform.instance = fakePlatform;
    GoogleDriveCloudBackend.resetSingletonForTesting();
    addTearDown(() {
      GoogleSignInPlatform.instance = originalPlatform;
      GoogleDriveCloudBackend.resetSingletonForTesting();
    });

    SharedPreferences.setMockInitialValues({
      kGoogleDriveConnectedKey: true,
      kGoogleDriveAccountEmailKey: 'saved@example.com',
      kGoogleDriveAccountIdKey: 'gid-123',
    });
    final prefs = await SharedPreferences.getInstance();

    final authCalls = <({String? email, String? userId, bool prompt})>[];
    final backend = GoogleDriveCloudBackend(
      prefs: prefs,
      authorizeForScopes: ({
        required scopes,
        required email,
        required userId,
        required promptIfUnauthorized,
      }) async {
        authCalls.add((
          email: email,
          userId: userId,
          prompt: promptIfUnauthorized,
        ));
        return 'silent-access-token';
      },
    );

    expect(backend.currentUserEmail, 'saved@example.com');
    final restored = await backend.restoreSession();
    expect(restored, 'saved@example.com');
    expect(fakePlatform.attemptLightweightCalls, 0);
    expect(authCalls, hasLength(1));
    expect(authCalls.first.email, 'saved@example.com');
    expect(authCalls.first.userId, 'gid-123');
    expect(authCalls.first.prompt, isFalse);
  });

  test('GoogleDriveCloudBackend returns null silently when persisted Drive grant is revoked',
      () async {
    final originalPlatform = GoogleSignInPlatform.instance;
    final fakePlatform = _FakeGoogleSignInPlatform();
    GoogleSignInPlatform.instance = fakePlatform;
    GoogleDriveCloudBackend.resetSingletonForTesting();
    addTearDown(() {
      GoogleSignInPlatform.instance = originalPlatform;
      GoogleDriveCloudBackend.resetSingletonForTesting();
    });

    SharedPreferences.setMockInitialValues({
      kGoogleDriveConnectedKey: true,
      kGoogleDriveAccountEmailKey: 'revoked@example.com',
    });
    final prefs = await SharedPreferences.getInstance();

    var promptCalled = false;
    final backend = GoogleDriveCloudBackend(
      prefs: prefs,
      authorizeForScopes: ({
        required scopes,
        required email,
        required userId,
        required promptIfUnauthorized,
      }) async {
        if (promptIfUnauthorized) promptCalled = true;
        return null;
      },
    );

    expect(await backend.restoreSession(), isNull);
    expect(promptCalled, isFalse);
    expect(fakePlatform.attemptLightweightCalls, 0);
  });

  test('GoogleDriveCloudBackend migrates legacy v1.0.9 connected flag silently via Drive About',
      () async {
    final originalPlatform = GoogleSignInPlatform.instance;
    final fakePlatform = _FakeGoogleSignInPlatform();
    GoogleSignInPlatform.instance = fakePlatform;
    GoogleDriveCloudBackend.resetSingletonForTesting();
    addTearDown(() {
      GoogleSignInPlatform.instance = originalPlatform;
      GoogleDriveCloudBackend.resetSingletonForTesting();
    });

    SharedPreferences.setMockInitialValues({
      kGoogleDriveConnectedKey: true,
    });
    final prefs = await SharedPreferences.getInstance();

    final backend = GoogleDriveCloudBackend(
      prefs: prefs,
      authorizeForScopes: ({
        required scopes,
        required email,
        required userId,
        required promptIfUnauthorized,
      }) async {
        expect(email, isNull);
        expect(userId, isNull);
        expect(promptIfUnauthorized, isFalse);
        return 'legacy-token';
      },
      fetchDriveUserEmail: (headers) async {
        expect(headers['Authorization'], 'Bearer legacy-token');
        return 'legacy@example.com';
      },
    );

    final email = await backend.restoreSession();
    expect(email, 'legacy@example.com');
    expect(backend.currentUserEmail, 'legacy@example.com');
    expect(prefs.getString(kGoogleDriveAccountEmailKey), 'legacy@example.com');
    expect(fakePlatform.attemptLightweightCalls, 0);
  });

  test('GoogleDriveCloudBackend.signOut clears persisted account identity',
      () async {
    final originalPlatform = GoogleSignInPlatform.instance;
    final fakePlatform = _FakeGoogleSignInPlatform();
    GoogleSignInPlatform.instance = fakePlatform;
    GoogleDriveCloudBackend.resetSingletonForTesting();
    addTearDown(() {
      GoogleSignInPlatform.instance = originalPlatform;
      GoogleDriveCloudBackend.resetSingletonForTesting();
    });

    SharedPreferences.setMockInitialValues({
      kGoogleDriveConnectedKey: true,
      kGoogleDriveAccountEmailKey: 'saved@example.com',
      kGoogleDriveAccountIdKey: 'gid-123',
    });
    final prefs = await SharedPreferences.getInstance();

    final backend = GoogleDriveCloudBackend(prefs: prefs);
    expect(backend.currentUserEmail, 'saved@example.com');

    await backend.signOut();
    expect(fakePlatform.signOutCalls, 1);
    expect(backend.currentUserEmail, isNull);
    expect(prefs.getBool(kGoogleDriveConnectedKey), isFalse);
    expect(prefs.getString(kGoogleDriveAccountEmailKey), isNull);
    expect(prefs.getString(kGoogleDriveAccountIdKey), isNull);
  });

  testWidgets('DataPortabilityScreen shows persisted Google account immediately without prompting',
      (tester) async {
    final originalPlatform = GoogleSignInPlatform.instance;
    final fakePlatform = _FakeGoogleSignInPlatform();
    GoogleSignInPlatform.instance = fakePlatform;
    GoogleDriveCloudBackend.resetSingletonForTesting();
    addTearDown(() {
      GoogleSignInPlatform.instance = originalPlatform;
      GoogleDriveCloudBackend.resetSingletonForTesting();
    });

    SharedPreferences.setMockInitialValues({
      kGoogleDriveConnectedKey: true,
      kGoogleDriveAccountEmailKey: 'saved@example.com',
    });
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DataPortabilityScreen(db: db),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Connected: saved@example.com'),
      200,
    );
    expect(find.text('Connected: saved@example.com'), findsOneWidget);
    expect(find.text('Connect Google Account'), findsNothing);
    expect(fakePlatform.attemptLightweightCalls, 0);
  });
}

class _FakeGoogleSignInPlatform extends GoogleSignInPlatform {
  int initCalls = 0;
  int attemptLightweightCalls = 0;
  int signOutCalls = 0;

  @override
  Future<void> init(InitParameters params) async {
    initCalls++;
  }

  @override
  Future<AuthenticationResults?>? attemptLightweightAuthentication(
    AttemptLightweightAuthenticationParameters params,
  ) {
    attemptLightweightCalls++;
    return Future<AuthenticationResults?>.value(null);
  }

  @override
  bool supportsAuthenticate() => true;

  @override
  Future<AuthenticationResults> authenticate(
    AuthenticateParameters params,
  ) async {
    throw UnimplementedError();
  }

  @override
  bool authorizationRequiresUserInteraction() => false;

  @override
  Future<ClientAuthorizationTokenData?> clientAuthorizationTokensForScopes(
    ClientAuthorizationTokensForScopesParameters params,
  ) async =>
      null;

  @override
  Future<ServerAuthorizationTokenData?> serverAuthorizationTokensForScopes(
    ServerAuthorizationTokensForScopesParameters params,
  ) async =>
      null;

  @override
  Future<void> clearAuthorizationToken(
    ClearAuthorizationTokenParams params,
  ) async {}

  @override
  Future<void> signOut(SignOutParams params) async {
    signOutCalls++;
  }

  @override
  Future<void> disconnect(DisconnectParams params) async {}
}
