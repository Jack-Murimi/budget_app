import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/home/screens/main_navigation_screen.dart';
import 'package:budget_app/features/legal/screens/legal_document_screen.dart';
import 'package:budget_app/features/onboarding/providers/onboarding_provider.dart';
import 'package:budget_app/features/onboarding/screens/app_tutorial_screen.dart';
import 'package:budget_app/features/onboarding/screens/onboarding_screen.dart';
import 'package:budget_app/features/settings/settings_screen.dart';
import 'package:budget_app/l10n/app_localizations.dart';
import 'package:budget_app/main.dart';
import 'package:budget_app/shared/providers/locale_provider.dart';
import 'package:budget_app/shared/providers/theme_provider.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'First-launch OnboardingScreen switches language, opens legal docs, and completes to MainNavigationScreen',
      (tester) async {
    SharedPreferences.setMockInitialValues({'bio_enabled': false});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final navKey = GlobalKey<NavigatorState>();
    addTearDown(db.close);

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
        child: BudgetApp(navigatorKey: navKey),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Take Control of Your Shillings'), findsOneWidget);

    // Switch language to Kiswahili inline and back to English.
    await tester.tap(find.text('Kiswahili'));
    await tester.pumpAndSettle();
    expect(container.read(localeProvider), const Locale('sw'));
    expect(find.text('Dhibiti Shilingi Zako'), findsOneWidget);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(container.read(localeProvider), const Locale('en'));

    // Advance through all 4 slides.
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('M-Pesa Entry Without SMS Access'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Kenyan Banks, Budgets & Smart Pacing'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Private, Encrypted & Always Yours'), findsOneWidget);

    // Open Privacy Policy from slide 4 and return.
    await tester.tap(find.text('Privacy Policy'));
    await tester.pumpAndSettle();
    expect(find.byType(LegalDocumentScreen), findsOneWidget);
    expect(find.text('2. Zero SMS Permissions'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    // Complete onboarding.
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(prefs.getBool(kOnboardingCompletedKey), isTrue);
    expect(find.byType(MainNavigationScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 700));
  });

  testWidgets('Replay OnboardingScreen pops cleanly without resetting state',
      (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_completed': true});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () => Navigator.of(ctx).push(
                  MaterialPageRoute(
                    builder: (_) => const OnboardingScreen(isReplay: true),
                  ),
                ),
                child: const Text('Open Replay'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Replay'));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Open Replay'), findsOneWidget);
    expect(prefs.getBool(kOnboardingCompletedKey), isTrue);
  });

  testWidgets('AppTutorialScreen renders all 6 chapters in English and Kiswahili',
      (tester) async {
    Widget wrap(Locale locale) {
      return MaterialApp(
        locale: locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AppTutorialScreen(),
      );
    }

    await tester.pumpWidget(wrap(const Locale('en')));
    await tester.pumpAndSettle();

    expect(find.text('Step 1 of 6'), findsOneWidget);
    expect(find.text('1. Add M-Pesa Messages in Seconds'), findsOneWidget);

    for (var step = 2; step <= 6; step++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Step $step of 6'), findsOneWidget);
    }
    expect(find.text('Done'), findsOneWidget);

    await tester.pumpWidget(wrap(const Locale('sw')));
    await tester.pumpAndSettle();
    expect(find.text('Jinsi ya Kutumia Budget KE'), findsOneWidget);
    expect(find.text('Hatua 6 kati ya 6'), findsOneWidget);
  });

  testWidgets('LegalDocumentScreen renders Privacy Policy and Terms in English and Kiswahili',
      (tester) async {
    Future<void> pumpDoc(LegalDocumentType type, Locale locale) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LegalDocumentScreen(type: type),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpDoc(LegalDocumentType.privacyPolicy, const Locale('en'));
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('1. Offline-First Local Storage'), findsOneWidget);

    await pumpDoc(LegalDocumentType.termsAndConditions, const Locale('en'));
    expect(find.text('Terms & Conditions'), findsOneWidget);
    expect(find.text('2. Personal Budgeting Disclaimer'), findsOneWidget);

    await pumpDoc(LegalDocumentType.privacyPolicy, const Locale('sw'));
    expect(find.text('Sera ya Faragha'), findsOneWidget);

    await pumpDoc(LegalDocumentType.termsAndConditions, const Locale('sw'));
    expect(find.text('Masharti na Vigezo'), findsOneWidget);
  });

  testWidgets(
      'SettingsScreen exposes Help & Legal sections and Delete All Local Data resets DB while re-seeding defaults',
      (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_completed': true});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            header: 'Temporary Test Txn',
            amount: 500.0,
            transactionDate: DateTime(2026, 12, 3),
          ),
        );
    expect(await db.select(db.transactions).get(), isNotEmpty);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dbProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('App Tutorial'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('App Tutorial'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Delete All Local Data'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Delete All Local Data'));
    await tester.pumpAndSettle();
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('Terms & Conditions'), findsOneWidget);
    expect(find.text('Open-Source Licenses'), findsOneWidget);

    await tester.tap(find.text('Delete All Local Data'));
    await tester.pumpAndSettle();
    expect(find.text('Delete all local data?'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(find.text('All local data has been deleted.'), findsOneWidget);
    expect(await db.select(db.transactions).get(), isEmpty);
    expect(await db.select(db.accounts).get(), isNotEmpty);
    expect(await db.select(db.categories).get(), isNotEmpty);
    expect(await db.select(db.exchangeRates).get(), isNotEmpty);
  });
}
