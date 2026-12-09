import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/home/providers/navigation_providers.dart';
import 'package:budget_app/features/home/screens/main_navigation_screen.dart';
import 'package:budget_app/features/more/screens/more_screen.dart';
import 'package:budget_app/features/settings/daily_reminder_provider.dart';
import 'package:budget_app/main.dart';
import 'package:budget_app/shared/providers/theme_provider.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppDatabase db;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildApp(ProviderContainer container) {
    return UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        home: MainNavigationScreen(),
      ),
    );
  }

  Widget buildMoreOnly(ProviderContainer container) {
    return UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        home: MoreScreen(),
      ),
    );
  }

  Finder moreScrollable() => find
      .descendant(
        of: find.byType(MoreScreen),
        matching: find.byType(Scrollable),
      )
      .last;

  testWidgets(
      'More tab renders Core grid, Daily Reminder card, tabs, and Money accordion open by default',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        dbProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(buildApp(container));
    await tester.pumpAndSettle();

    final moreTab = find.text('More');
    expect(moreTab, findsOneWidget);
    await tester.tap(moreTab);
    await tester.pumpAndSettle();

    expect(container.read(selectedTabProvider), 3);

    // Core grid & reminder strip at top
    expect(find.text('CORE'), findsOneWidget);
    expect(find.text('Accounts'), findsAtLeastNWidgets(1));
    expect(find.text('Insights & Analytics'), findsOneWidget);
    expect(find.text('Export & Backup'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Daily Transaction Reminder'), findsOneWidget);

    // Category tabs
    await tester.scrollUntilVisible(
      find.text('All'),
      150,
      scrollable: moreScrollable(),
    );
    expect(find.text('CATEGORIES'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Finance'), findsOneWidget);
    expect(find.text('Tools & App'), findsOneWidget);

    // Money accordion expanded by default
    await tester.scrollUntilVisible(
      find.text('Loans & Debts'),
      200,
      scrollable: moreScrollable(),
    );
    expect(find.text('Loans & Debts'), findsOneWidget);

    // Other accordions start folded
    expect(find.text('Savings Goals'), findsNothing);
    expect(find.text('Paybill & Till Directory'), findsNothing);
    expect(find.text('App Guide & Tutorial'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets(
      'Accordions expand and fold individually and via Expand all / Fold all',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        dbProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(buildMoreOnly(container));
    await tester.pumpAndSettle();

    // Expand Planning accordion
    final planningHeader = find.byKey(const ValueKey('more_accordion_planning'));
    await tester.scrollUntilVisible(
      planningHeader,
      200,
      scrollable: moreScrollable(),
    );
    await tester.tap(planningHeader);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Savings Goals'),
      150,
      scrollable: moreScrollable(),
    );
    expect(find.text('Savings Goals'), findsOneWidget);
    expect(find.text('Recurring & Bills'), findsOneWidget);

    // Fold Money accordion
    final moneyHeader = find.byKey(const ValueKey('more_accordion_money'));
    await tester.scrollUntilVisible(
      moneyHeader,
      -200,
      scrollable: moreScrollable(),
    );
    await Scrollable.ensureVisible(
      tester.element(moneyHeader),
      alignment: 0.4,
    );
    await tester.pumpAndSettle();
    await tester.tap(moneyHeader);
    await tester.pumpAndSettle();
    expect(find.text('Loans & Debts'), findsNothing);

    // Tap Expand all to open all accordions
    await tester.scrollUntilVisible(
      find.text('Expand all'),
      -200,
      scrollable: moreScrollable(),
    );
    await Scrollable.ensureVisible(
      tester.element(find.text('Expand all')),
      alignment: 0.4,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expand all'));
    await tester.pumpAndSettle();
    expect(find.text('Fold all'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('App Guide & Tutorial'),
      200,
      scrollable: moreScrollable(),
    );
    expect(find.text('App Guide & Tutorial'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Paybill & Till Directory'),
      -200,
      scrollable: moreScrollable(),
    );
    expect(find.text('Paybill & Till Directory'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets('Category tabs filter visible sections cleanly', (tester) async {
    final container = ProviderContainer(
      overrides: [
        dbProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(buildMoreOnly(container));
    await tester.pumpAndSettle();

    // Switch to Finance tab
    await tester.scrollUntilVisible(
      find.text('Finance'),
      150,
      scrollable: moreScrollable(),
    );
    await tester.tap(find.text('Finance'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('more_accordion_money')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('more_accordion_planning')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('more_accordion_organize')), findsNothing);
    expect(find.byKey(const ValueKey('more_accordion_app')), findsNothing);

    // Switch to Tools & App tab — auto-expands first section ('organize')
    await tester.tap(find.text('Tools & App'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('more_accordion_money')), findsNothing);
    expect(find.byKey(const ValueKey('more_accordion_planning')), findsNothing);
    expect(
      find.byKey(const ValueKey('more_accordion_organize')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('more_accordion_app')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Categories'),
      150,
      scrollable: moreScrollable(),
    );
    expect(find.text('Categories'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets(
      'Daily reminder toggle updates state and tapping card opens setup sheet',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        dbProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(buildMoreOnly(container));
    await tester.pumpAndSettle();

    final toggle = find.byType(Switch).first;
    await tester.scrollUntilVisible(
      toggle,
      150,
      scrollable: moreScrollable(),
    );
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(container.read(dailyReminderProvider).enabled, isTrue);
    expect(prefs.getBool(kDailyReminderEnabledKey), isTrue);

    await tester.tap(find.text('Daily Transaction Reminder'));
    await tester.pumpAndSettle();

    expect(find.text('Remind me daily'), findsOneWidget);
    expect(find.text('Skip if already logged today'), findsOneWidget);
    expect(find.text('Send test notification'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets(
      'MoreScreen search filters across collapsed accordions and all tabs',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        dbProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(buildMoreOnly(container));
    await tester.pumpAndSettle();

    // Switch to Finance tab first so App section is hidden under tab filter
    await tester.scrollUntilVisible(
      find.text('Finance'),
      150,
      scrollable: moreScrollable(),
    );
    await tester.tap(find.text('Finance'));
    await tester.pumpAndSettle();

    final searchField = find.byType(SearchBar);
    expect(searchField, findsOneWidget);

    // Search for "debt" -> Money matches, other sections hidden
    await tester.enterText(searchField, 'debt');
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('more_accordion_money')), findsOneWidget);
    expect(find.text('Loans & Debts'), findsOneWidget);
    expect(find.byKey(const ValueKey('more_accordion_app')), findsNothing);
    expect(find.text('CORE'), findsNothing);

    // Search for item from folded App section while Finance tab was selected
    await tester.enterText(searchField, 'tutorial');
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('more_accordion_app')), findsOneWidget);
    expect(find.text('App Guide & Tutorial'), findsOneWidget);

    // Non-matching query
    await tester.enterText(searchField, 'xyzunknown');
    await tester.pumpAndSettle();
    expect(find.text('No matching features found'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });
}
