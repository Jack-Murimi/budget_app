import 'dart:async';

import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/add_transaction/screens/add_transaction_screen.dart';
import 'package:budget_app/features/settings/auth_gate.dart';
import 'package:budget_app/features/settings/auth_service.dart';
import 'package:budget_app/features/transactions/widgets/batch_mpesa_paste_sheet.dart';
import 'package:budget_app/main.dart';
import 'package:budget_app/shared/providers/theme_provider.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthService extends AuthService {
  bool nextAvailable = true;
  bool nextAuthenticate = true;
  Completer<bool>? nextAuthCompleter;
  final List<bool> secureFlags = [];
  int authenticateCalls = 0;

  @override
  Future<void> setSecureFlag(bool enable) async {
    secureFlags.add(enable);
  }

  @override
  Future<bool> biometricAvailable() async => nextAvailable;

  @override
  Future<bool> authenticate({String? localizedReason}) async {
    authenticateCalls++;
    final completer = nextAuthCompleter;
    if (completer != null) {
      nextAuthCompleter = null;
      return completer.future;
    }
    return nextAuthenticate;
  }
}

void main() {

  testWidgets('locks immediately on first frame and auto-prompts biometrics on launch',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'bio_enabled': true,
      'auto_lock_seconds': 0,
      'onboarding_completed': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final fakeAuth = _FakeAuthService();
    final authCompleter = Completer<bool>();
    fakeAuth.nextAuthCompleter = authCompleter;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authServiceProvider.overrideWithValue(fakeAuth),
        ],
        child: const MaterialApp(
          home: AuthGate(child: Scaffold(body: Text('SECRET_BALANCE'))),
        ),
      ),
    );

    // Frame 1 must never render protected child content, and auto-prompt starts
    // without needing to tap Unlock.
    expect(find.text('App Locked'), findsOneWidget);
    expect(find.text('SECRET_BALANCE'), findsNothing);
    expect(fakeAuth.secureFlags, contains(true));
    expect(fakeAuth.authenticateCalls, 1);

    authCompleter.complete(true);
    await tester.pumpAndSettle();

    expect(fakeAuth.authenticateCalls, 1);
    expect(find.text('SECRET_BALANCE'), findsOneWidget);
    expect(find.text('App Locked'), findsNothing);
    expect(fakeAuth.secureFlags.last, isFalse);
  });

  testWidgets('stays locked without looping when auto-prompt is cancelled and allows manual retry',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'bio_enabled': true,
      'auto_lock_seconds': 0,
      'onboarding_completed': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final fakeAuth = _FakeAuthService()..nextAuthenticate = false;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authServiceProvider.overrideWithValue(fakeAuth),
        ],
        child: const MaterialApp(
          home: AuthGate(child: Scaffold(body: Text('SECRET_BALANCE'))),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Auto-prompt fired once and failed/cancelled.
    expect(fakeAuth.authenticateCalls, 1);
    expect(find.text('App Locked'), findsOneWidget);
    expect(find.text('SECRET_BALANCE'), findsNothing);

    // Dismissing Android BiometricPrompt triggers inactive -> resumed; must not re-loop.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(fakeAuth.authenticateCalls, 1);
    expect(find.text('App Locked'), findsOneWidget);

    // Manual retry via Unlock button succeeds.
    fakeAuth.nextAuthenticate = true;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();

    expect(fakeAuth.authenticateCalls, 2);
    expect(find.text('SECRET_BALANCE'), findsOneWidget);
    expect(find.text('App Locked'), findsNothing);
  });

  testWidgets('does not re-lock on inactive lifecycle state, but locks and auto-prompts on paused',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'bio_enabled': true,
      'auto_lock_seconds': 0,
      'onboarding_completed': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final fakeAuth = _FakeAuthService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authServiceProvider.overrideWithValue(fakeAuth),
        ],
        child: const MaterialApp(
          home: AuthGate(child: Scaffold(body: Text('SECRET_BALANCE'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(fakeAuth.authenticateCalls, 1);
    expect(find.text('SECRET_BALANCE'), findsOneWidget);

    // Transient inactive (e.g. system prompt) should keep app unlocked on resume.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(fakeAuth.authenticateCalls, 1);
    expect(find.text('SECRET_BALANCE'), findsOneWidget);
    expect(find.text('App Locked'), findsNothing);

    // Genuine background pause should lock and auto-prompt on resume when autoLock == 0.
    final resumeCompleter = Completer<bool>();
    fakeAuth.nextAuthCompleter = resumeCompleter;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('App Locked'), findsOneWidget);
    expect(find.text('SECRET_BALANCE'), findsNothing);
    expect(fakeAuth.authenticateCalls, 2);

    resumeCompleter.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('SECRET_BALANCE'), findsOneWidget);
    expect(find.text('App Locked'), findsNothing);
  });

  testWidgets('queues deep links while locked and opens target after unlock',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'bio_enabled': true,
      'auto_lock_seconds': 0,
      'onboarding_completed': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final authCompleter = Completer<bool>();
    final fakeAuth = _FakeAuthService()..nextAuthCompleter = authCompleter;
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final linkCtrl = StreamController<String>();
    final navKey = GlobalKey<NavigatorState>();
    addTearDown(db.close);
    addTearDown(linkCtrl.close);
    final container = ProviderContainer(
      overrides: [
        dbProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        authServiceProvider.overrideWithValue(fakeAuth),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: BudgetApp(
          navigatorKey: navKey,
          deepLinkStream: linkCtrl.stream,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('App Locked'), findsOneWidget);

    linkCtrl.add('smartpesa://add_transaction');
    await tester.pump();
    expect(find.byType(AddTransactionScreen), findsNothing);
    expect(find.text('App Locked'), findsOneWidget);

    authCompleter.complete(true);
    await tester.pumpAndSettle();

    expect(find.byType(AddTransactionScreen), findsOneWidget);
  });

  testWidgets('debug add_transaction deep link opens AddTransactionScreen when unlocked',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'bio_enabled': false,
      'onboarding_completed': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final linkCtrl = StreamController<String>();
    final navKey = GlobalKey<NavigatorState>();
    addTearDown(db.close);
    addTearDown(linkCtrl.close);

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
        child: BudgetApp(
          navigatorKey: navKey,
          deepLinkStream: linkCtrl.stream,
        ),
      ),
    );
    await tester.pump();

    linkCtrl.add('smartpesa-debug://add_transaction');
    await tester.pumpAndSettle();

    expect(find.byType(AddTransactionScreen), findsOneWidget);
  });

  testWidgets('legacy budgetke add_transaction deep link still opens AddTransactionScreen',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'bio_enabled': false,
      'onboarding_completed': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final linkCtrl = StreamController<String>();
    final navKey = GlobalKey<NavigatorState>();
    addTearDown(db.close);
    addTearDown(linkCtrl.close);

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
        child: BudgetApp(
          navigatorKey: navKey,
          deepLinkStream: linkCtrl.stream,
        ),
      ),
    );
    await tester.pump();

    linkCtrl.add('budgetke://add_transaction');
    await tester.pumpAndSettle();

    expect(find.byType(AddTransactionScreen), findsOneWidget);
  });

  testWidgets('queues share_text link while locked and opens pre-filled AddTransactionScreen on unlock',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'bio_enabled': true,
      'auto_lock_seconds': 0,
      'onboarding_completed': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final authCompleter = Completer<bool>();
    final fakeAuth = _FakeAuthService()..nextAuthCompleter = authCompleter;
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final linkCtrl = StreamController<String>();
    final navKey = GlobalKey<NavigatorState>();
    addTearDown(db.close);
    addTearDown(linkCtrl.close);

    final container = ProviderContainer(
      overrides: [
        dbProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        authServiceProvider.overrideWithValue(fakeAuth),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: BudgetApp(
          navigatorKey: navKey,
          deepLinkStream: linkCtrl.stream,
        ),
      ),
    );
    await tester.pump();

    const sms =
        'UK3QX11U87 Confirmed. Ksh70.00 sent to JOHN DOE 0712345678 on 3/12/26 at 10:41 PM. New M-PESA balance is Ksh500.00. Transaction cost, Ksh0.00';
    final shareLink = Uri(
      scheme: 'smartpesa',
      host: 'share_text',
      queryParameters: {'text': sms},
    ).toString();

    linkCtrl.add(shareLink);
    await tester.pump();
    expect(find.byType(AddTransactionScreen), findsNothing);
    expect(find.text('App Locked'), findsOneWidget);

    authCompleter.complete(true);
    await tester.pumpAndSettle();

    expect(find.byType(AddTransactionScreen), findsOneWidget);
    expect(find.text('Complete Transaction'), findsOneWidget);
    expect(find.textContaining('JOHN DOE'), findsWidgets);
  });

  testWidgets('unlocked share_text with 2 M-Pesa messages opens BatchMpesaPasteSheet',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'bio_enabled': false,
      'onboarding_completed': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final linkCtrl = StreamController<String>();
    final navKey = GlobalKey<NavigatorState>();
    addTearDown(db.close);
    addTearDown(linkCtrl.close);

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
        child: BudgetApp(
          navigatorKey: navKey,
          deepLinkStream: linkCtrl.stream,
        ),
      ),
    );
    await tester.pump();

    const batchSms = '''
UK3QX11U87 Confirmed. Ksh70.00 sent to JOHN DOE 0712345678 on 3/12/26 at 10:41 PM. New M-PESA balance is Ksh500.00.
VK4QX22V99 Confirmed. Ksh500.00 paid to KPLC PREPAID. on 15/10/26 at 8:00 PM. New M-PESA balance is Ksh2,000.00.
''';
    final shareLink = Uri(
      scheme: 'smartpesa',
      host: 'share_text',
      queryParameters: {'text': batchSms},
    ).toString();

    linkCtrl.add(shareLink);
    await tester.pumpAndSettle();

    expect(find.byType(BatchMpesaPasteSheet), findsOneWidget);
    expect(find.text('2 ready'), findsOneWidget);
  });
}
