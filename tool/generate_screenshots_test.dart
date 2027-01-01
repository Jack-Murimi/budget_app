import 'dart:convert';
import 'dart:io';

import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/accounts/screens/accounts_screen.dart';
import 'package:budget_app/features/budgets/screens/budgets_screen.dart';
import 'package:budget_app/features/home/screens/main_navigation_screen.dart';
import 'package:budget_app/features/onboarding/screens/app_tutorial_screen.dart';
import 'package:budget_app/features/onboarding/screens/onboarding_screen.dart';
import 'package:budget_app/l10n/app_localizations.dart';
import 'package:budget_app/main.dart';
import 'package:budget_app/shared/providers/theme_provider.dart';
import 'package:budget_app/shared/theme/app_theme.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadRealFonts() async {
  final poppinsLoader = FontLoader('Poppins');
  for (final file in const [
    'assets/fonts/Poppins-Light.ttf',
    'assets/fonts/Poppins-Regular.ttf',
    'assets/fonts/Poppins-Italic.ttf',
    'assets/fonts/Poppins-Medium.ttf',
    'assets/fonts/Poppins-SemiBold.ttf',
    'assets/fonts/Poppins-Bold.ttf',
    'assets/fonts/Poppins-BoldItalic.ttf',
  ]) {
    final bytes = File(file).readAsBytesSync();
    poppinsLoader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await poppinsLoader.load();

  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/home/jack/development/flutter';
  final iconsFile = File(
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (iconsFile.existsSync()) {
    final iconLoader = FontLoader('MaterialIcons');
    iconLoader.addFont(
      Future.value(ByteData.sublistView(iconsFile.readAsBytesSync())),
    );
    await iconLoader.load();
  }

  // Load Phosphor icon fonts so golden screenshots render crisp glyphs.
  final pkgConfigFile = File('.dart_tool/package_config.json');
  if (pkgConfigFile.existsSync()) {
    final decoded =
        jsonDecode(pkgConfigFile.readAsStringSync()) as Map<String, dynamic>;
    final packages = decoded['packages'] as List<dynamic>;
    for (final entry in packages) {
      final map = entry as Map<String, dynamic>;
      if (map['name'] == 'phosphoricons_flutter') {
        final rootUri = Uri.parse(map['rootUri'] as String);
        final pkgDir = Directory.fromUri(rootUri);
        final fontMap = <String, String>{
          'packages/phosphoricons_flutter/Phosphor': 'Phosphor.ttf',
          'packages/phosphoricons_flutter/PhosphorRegular': 'Phosphor.ttf',
          'packages/phosphoricons_flutter/PhosphorFill': 'Phosphor-Fill.ttf',
          'packages/phosphoricons_flutter/PhosphorBold': 'Phosphor-Bold.ttf',
          'packages/phosphoricons_flutter/PhosphorLight': 'Phosphor-Light.ttf',
          'packages/phosphoricons_flutter/PhosphorThin': 'Phosphor-Thin.ttf',
          'packages/phosphoricons_flutter/PhosphorDuotone':
              'Phosphor-Duotone.ttf',
          'Phosphor': 'Phosphor.ttf',
          'PhosphorFill': 'Phosphor-Fill.ttf',
          'PhosphorBold': 'Phosphor-Bold.ttf',
        };
        for (final e in fontMap.entries) {
          final f = File('${pkgDir.path}/lib/fonts/${e.value}');
          if (f.existsSync()) {
            final loader = FontLoader(e.key);
            loader.addFont(
              Future.value(ByteData.sublistView(f.readAsBytesSync())),
            );
            await loader.load();
          }
        }
        break;
      }
    }
  }
}

Future<AppDatabase> _seedDemoDatabase() async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final now = DateTime.now();
  final monthStart = DateTime(now.year, now.month, 1);

  // Query seeded accounts (M-Pesa, Cash) & add Kenyan bank + USD accounts.
  final existingAccounts = await db.select(db.accounts).get();
  final mpesaId = existingAccounts.firstWhere((a) => a.type == 'mpesa').id;
  final cashId = existingAccounts.firstWhere((a) => a.type == 'cash').id;

  final equityId = await db.into(db.accounts).insert(
        AccountsCompanion.insert(
          name: 'Equity Bank',
          type: const Value('bank'),
          initialBalance: const Value(38500.0),
          colorHex: const Value('#A32A29'),
          icon: const Value('brand_equity'),
        ),
      );
  final kcbId = await db.into(db.accounts).insert(
        AccountsCompanion.insert(
          name: 'KCB Bank',
          type: const Value('bank'),
          initialBalance: const Value(14200.0),
          colorHex: const Value('#003D4C'),
          icon: const Value('brand_kcb'),
        ),
      );
  final usdId = await db.into(db.accounts).insert(
        AccountsCompanion.insert(
          name: 'USD Freelance',
          type: const Value('bank'),
          currency: const Value('USD'),
          initialBalance: const Value(240.0),
          colorHex: const Value('#164679'),
          icon: const Value('brand_ncba'),
        ),
      );

  // Set realistic initial balances for M-Pesa & Cash.
  await (db.update(db.accounts)..where((a) => a.id.equals(mpesaId))).write(
    const AccountsCompanion(initialBalance: Value(12450.0)),
  );
  await (db.update(db.accounts)..where((a) => a.id.equals(cashId))).write(
    const AccountsCompanion(initialBalance: Value(3200.0)),
  );

  // Find seeded categories.
  final cats = await db.select(db.categories).get();
  int catId(String name, {String? type}) {
    return cats
        .firstWhere(
          (c) =>
              c.name.toLowerCase() == name.toLowerCase() &&
              (type == null || c.transactionType == type),
        )
        .id;
  }

  final groceriesId = catId('Supermarket');
  final utilitiesId = catId('Electricity (KPLC tokens)');
  final diningId = catId('Eating Out');
  final transportId = catId('Matatu / Bus');
  final salaryId = catId('Salary', type: 'income');

  // Seed realistic demo transactions in the current month.
  await db.batch((b) {
    b.insertAll(db.transactions, [
      TransactionsCompanion.insert(
        header: 'Monthly Salary',
        description: const Value('Demo employer payroll'),
        amount: 65000.0,
        type: const Value('income'),
        categoryId: Value(salaryId),
        accountId: Value(equityId),
        transactionDate: monthStart.add(const Duration(days: 1, hours: 9)),
      ),
      TransactionsCompanion.insert(
        header: 'Naivas Supermarket',
        description: const Value('Weekly groceries'),
        amount: 3450.0,
        transactionCost: const Value(22.0),
        type: const Value('expense'),
        categoryId: Value(groceriesId),
        accountId: Value(mpesaId),
        mpesaRef: const Value('DEMOREF001'),
        counterpartyName: const Value('NAIVAS SUPERMARKET'),
        isParsed: const Value(true),
        transactionDate: now.subtract(const Duration(hours: 4)),
      ),
      TransactionsCompanion.insert(
        header: 'KPLC Prepaid Tokens',
        description: const Value('Home electricity tokens'),
        amount: 1800.0,
        transactionCost: const Value(15.0),
        type: const Value('expense'),
        categoryId: Value(utilitiesId),
        accountId: Value(mpesaId),
        mpesaRef: const Value('DEMOREF002'),
        counterpartyName: const Value('KPLC PREPAID'),
        isParsed: const Value(true),
        transactionDate: now.subtract(const Duration(days: 1, hours: 2)),
      ),
      TransactionsCompanion.insert(
        header: 'Java House Westlands',
        description: const Value('Coffee & lunch'),
        amount: 950.0,
        type: const Value('expense'),
        categoryId: Value(diningId),
        accountId: Value(kcbId),
        transactionDate: now.subtract(const Duration(days: 2, hours: 5)),
      ),
      TransactionsCompanion.insert(
        header: 'CBD Matatu Fare',
        description: const Value('Daily commute'),
        amount: 150.0,
        type: const Value('expense'),
        categoryId: Value(transportId),
        accountId: Value(cashId),
        transactionDate: now.subtract(const Duration(days: 2, hours: 8)),
      ),
      TransactionsCompanion.insert(
        header: 'Client Retainer',
        description: const Value('Design invoice #104'),
        amount: 120.0,
        type: const Value('income'),
        categoryId: Value(salaryId),
        accountId: Value(usdId),
        transactionDate: now.subtract(const Duration(days: 3)),
      ),
    ]);
  });

  // Seed Overall + Multi-category Budgets.
  await db.into(db.budgets).insert(
        BudgetsCompanion.insert(
          name: 'Monthly Overall',
          amount: 45000.0,
          period: const Value('monthly'),
          startDate: monthStart,
        ),
      );
  final essentialsBudgetId = await db.into(db.budgets).insert(
        BudgetsCompanion.insert(
          name: 'Food & Utilities',
          amount: 18000.0,
          period: const Value('monthly'),
          categoryId: Value(groceriesId),
          startDate: monthStart,
        ),
      );
  await db.batch((b) {
    b.insertAll(db.budgetCategories, [
      BudgetCategoriesCompanion.insert(
        budgetId: essentialsBudgetId,
        categoryId: groceriesId,
        capAmount: const Value(10000.0),
      ),
      BudgetCategoriesCompanion.insert(
        budgetId: essentialsBudgetId,
        categoryId: utilitiesId,
        capAmount: const Value(4500.0),
      ),
      BudgetCategoriesCompanion.insert(
        budgetId: essentialsBudgetId,
        categoryId: diningId,
      ),
    ]);
  });

  final prefs = await SharedPreferences.getInstance();
  await prefs.setStringList('pinned_budget_ids', ['$essentialsBudgetId']);
  await prefs.setInt(
    'last_backup_at',
    now.subtract(const Duration(days: 3)).millisecondsSinceEpoch,
  );
  return db;
}

Widget _wrapScreen({
  required AppDatabase db,
  required SharedPreferences prefs,
  required Widget home,
  ThemeMode themeMode = ThemeMode.light,
}) {
  return ProviderScope(
    overrides: [
      dbProvider.overrideWithValue(db),
      sharedPreferencesProvider.overrideWithValue(prefs),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: home,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadRealFonts();
  });

  Future<void> configurePhoneViewport(WidgetTester tester) async {
    tester.view.physicalSize = const Size(824, 1830);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  testWidgets('generate app screenshots for README and Play Store',
      (tester) async {
    await configurePhoneViewport(tester);
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({
      'onboarding_completed': true,
      'bio_enabled': false,
    });
    final prefs = await SharedPreferences.getInstance();
    final db = await _seedDemoDatabase();
    addTearDown(db.close);

    // 1. Onboarding screen (slide 1)
    await tester.pumpWidget(
      _wrapScreen(
        db: db,
        prefs: prefs,
        home: const OnboardingScreen(isReplay: true),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../docs/screenshots/onboarding.png'),
    );

    // 2. Home screen (Light)
    await tester.pumpWidget(
      _wrapScreen(
        db: db,
        prefs: prefs,
        home: const MainNavigationScreen(),
        themeMode: ThemeMode.light,
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(MainNavigationScreen));
      await precacheImage(const AssetImage('assets/brands/mpesa.png'), ctx);
      await precacheImage(const AssetImage('assets/brands/equity.png'), ctx);
    });
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../docs/screenshots/home_light.png'),
    );

    // 3. Home screen (Dark)
    await tester.pumpWidget(
      _wrapScreen(
        db: db,
        prefs: prefs,
        home: const MainNavigationScreen(),
        themeMode: ThemeMode.dark,
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../docs/screenshots/home_dark.png'),
    );

    // 4. Accounts screen (Kenyan banks & multi-currency, Breeze Dark)
    await tester.pumpWidget(
      _wrapScreen(
        db: db,
        prefs: prefs,
        home: const AccountsScreen(),
        themeMode: ThemeMode.dark,
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../docs/screenshots/accounts.png'),
    );

    // 5. Budgets screen (Stitch Breeze Dark Mode & Phosphor icons)
    await tester.pumpWidget(
      _wrapScreen(
        db: db,
        prefs: prefs,
        home: const BudgetsScreen(),
        themeMode: ThemeMode.dark,
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../docs/screenshots/budgets.png'),
    );

    // 6. Interactive App Tutorial screen
    await tester.pumpWidget(
      _wrapScreen(
        db: db,
        prefs: prefs,
        home: const AppTutorialScreen(),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../docs/screenshots/tutorial.png'),
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 700));
  });
}
