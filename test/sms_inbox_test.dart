import 'package:budget_app/core/constants/app_edition.dart';
import 'package:budget_app/core/constants/app_info.dart';
import 'package:budget_app/core/database/app_database.dart';
import 'package:budget_app/features/accounts/providers/mpesa_balance_sync_provider.dart';
import 'package:budget_app/features/legal/screens/legal_document_screen.dart';
import 'package:budget_app/features/more/screens/more_screen.dart';
import 'package:budget_app/features/settings/settings_screen.dart';
import 'package:budget_app/features/sms/repositories/sms_inbox_repository.dart';
import 'package:budget_app/features/sms/screens/sms_inbox_screen.dart';
import 'package:budget_app/features/sms/services/sms_inbox_scanner.dart';
import 'package:budget_app/features/transactions/models/mpesa_parse_result.dart';
import 'package:budget_app/features/transactions/screens/transactions_screen.dart';
import 'package:budget_app/l10n/app_localizations.dart';
import 'package:budget_app/main.dart';
import 'package:budget_app/shared/providers/theme_provider.dart';
import 'package:drift/drift.dart' show Value;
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

  final sampleMpesa = RawSms(
    id: '1',
    address: 'MPESA',
    body:
        'UK3QX11U87 Confirmed. Ksh 1,250.00 paid to NAIVAS SUPERMARKET on 3/12/26 at 10:15 AM. New M-PESA balance is Ksh 8,420.00. Transaction cost, Ksh 0.00',
    date: DateTime(2026, 12, 3, 10, 15),
  );
  final sampleAirtel = RawSms(
    id: '2',
    address: 'AIRTELMONEY',
    body:
        'TID:P3U8LGIH9EW. You have sent Ksh 500.00 to JANE DOE 0733123456. Fee: Ksh 12.00. Bal: Ksh 2,100.00.',
    date: DateTime(2026, 12, 4, 9, 30),
  );
  final sampleOneApp = RawSms(
    id: '3',
    address: 'MPESA',
    body:
        'UC8A12B3CD Confirmed. Ksh 300.00 sent to JOHN K 079***950 on 5th Dec 2026 at 1:10 PM via My OneApp. New M-PESA balance is Ksh 4,500.00. Transaction cost, Ksh 7.00.',
    date: DateTime(2026, 12, 5, 13, 10),
  );
  final sampleFulizaDraw = RawSms(
    id: '4',
    address: 'MPESA',
    body:
        'UK3QX11U87 Confirmed. Fuliza M-PESA amount is Ksh 500.00. Access Fee charged Ksh 5.00. Total Fuliza M-PESA outstanding amount is Ksh 505.00 due on 02/01/27.',
    date: DateTime(2026, 12, 3, 10, 15),
  );
  final sampleFulizaRepay = RawSms(
    id: '5',
    address: 'MPESA',
    body:
        'UK4AB99X01 Confirmed. Ksh 505.00 from your M-PESA has been used to fully pay your outstanding Fuliza M-PESA. Available Fuliza M-PESA limit is Ksh 2,000.00.',
    date: DateTime(2026, 12, 6, 8, 0),
  );
  final samplePromo = RawSms(
    id: '6',
    address: 'Safaricom',
    body: 'Your OTP code is 482910. Do not share it with anyone.',
    date: DateTime(2026, 12, 6, 9, 0),
  );

  Widget wrap(Widget child, {AppEdition edition = AppEdition.full}) {
    return ProviderScope(
      overrides: [
        dbProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        appEditionProvider.overrideWithValue(edition),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    );
  }

  group('SmsInboxScanner.scanAndParse', () {
    test('parses M-Pesa, Airtel Money, OneApp, Fuliza and skips OTP/promo', () {
      final parsed = SmsInboxScanner.scanAndParse([
        sampleMpesa,
        sampleAirtel,
        sampleOneApp,
        sampleFulizaDraw,
        sampleFulizaRepay,
        samplePromo,
      ]);

      expect(parsed[0].confidence, SmsConfidence.high);
      expect(parsed[0].result.provider, MobileMoneyProvider.mpesa);
      expect(parsed[0].result.mpesaRef, 'UK3QX11U87');

      expect(parsed[1].confidence, SmsConfidence.high);
      expect(parsed[1].result.provider, MobileMoneyProvider.airtel);
      expect(parsed[1].result.mpesaRef, 'P3U8LGIH9EW');

      expect(parsed[2].confidence, SmsConfidence.high);
      expect(parsed[2].result.provider, MobileMoneyProvider.mpesa);
      expect(parsed[2].result.mpesaRef, 'UC8A12B3CD');

      expect(parsed[3].result.type, MpesaTransactionType.fulizaDrawdown);
      expect(parsed[4].result.type, MpesaTransactionType.fulizaRepayment);

      expect(parsed[5].result.isValid, isFalse);
      expect(parsed[5].confidence, SmsConfidence.unrecognised);
    });
  });

  group('SmsInboxRepository', () {
    test('deduplicates against transactions, fuliza_records, approved and dismissed rows',
        () async {
      final repo = SmsInboxRepository(db);
      final items = SmsInboxScanner.scanAndParse([
        sampleMpesa,
        sampleAirtel,
        sampleFulizaDraw,
      ]);

      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              header: 'Naivas',
              amount: 1250.0,
              transactionDate: DateTime(2026, 12, 3),
              mpesaRef: const Value('UK3QX11U87'),
            ),
          );
      await db.into(db.fulizaRecords).insert(
            FulizaRecordsCompanion.insert(
              mpesaRef: 'UK3QX11U87',
              fulizaAmount: 500.0,
            ),
          );
      await repo.markStatusBatch([items[1]], 'dismissed');

      final state = await repo.getExistingState();
      expect(state.isAlreadyImported(items[0]), isTrue);
      expect(state.isAlreadyImported(items[2]), isTrue);
      expect(state.isAlreadyImported(items[1]), isFalse);
      expect(state.isDismissed(items[1]), isTrue);

      final restored = await repo.restoreDismissed();
      expect(restored, 1);

      final afterRestore = await repo.getExistingState();
      expect(afterRestore.isDismissed(items[1]), isFalse);
    });
  });

  Future<void> unmountTree(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  }

  group('SmsInboxScreen', () {
    testWidgets('denied state shows primer and triggers requestPermission',
        (tester) async {
      var requestCalls = 0;
      await tester.pumpWidget(
        wrap(
          SmsInboxScreen(
            checkPermission: () async => SmsPermissionStatus.denied,
            requestPermission: () async {
              requestCalls++;
              return SmsPermissionStatus.denied;
            },
            smsLoader: ({since}) async => const [],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Import M-Pesa & Airtel Money SMS'), findsOneWidget);
      await tester.tap(find.text('Grant SMS Access & Scan'));
      await tester.pumpAndSettle();
      expect(requestCalls, 1);
      await unmountTree(tester);
    });

    testWidgets(
        'permanentlyDenied state shows Restricted Settings guidance and calls openSettings',
        (tester) async {
      var settingsCalls = 0;
      await tester.pumpWidget(
        wrap(
          SmsInboxScreen(
            checkPermission: () async => SmsPermissionStatus.permanentlyDenied,
            openSettings: () async {
              settingsCalls++;
            },
            smsLoader: ({since}) async => const [],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SMS Access Needs Settings Approval'), findsOneWidget);
      expect(find.textContaining('Allow restricted settings'), findsOneWidget);
      await tester.tap(find.text('Open App Settings'));
      await tester.pumpAndSettle();
      expect(settingsCalls, 1);
      await unmountTree(tester);
    });

    testWidgets(
        'granted state starts unselected, skips non-financial SMS, filters, imports only selected items, and hides/restores',
        (tester) async {
      tester.view.physicalSize = const Size(824, 1830);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer(
        overrides: [
          dbProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
          appEditionProvider.overrideWithValue(AppEdition.full),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: SmsInboxScreen(
              checkPermission: () async => SmsPermissionStatus.granted,
              smsLoader: ({since}) async => [
                sampleMpesa,
                sampleAirtel,
                samplePromo,
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 2 new financial messages, 1 non-financial skipped, starts unselected (0).
      expect(find.text('2 new'), findsOneWidget);
      expect(find.text('1 skipped non-financial'), findsOneWidget);
      expect(find.text('Import Selected (0)'), findsOneWidget);
      expect(find.textContaining('OTP'), findsNothing);

      // Filter to Airtel Money only.
      await tester.tap(find.widgetWithText(ChoiceChip, 'Airtel Money'));
      await tester.pumpAndSettle();
      expect(find.text('P3U8LGIH9EW'), findsOneWidget);
      expect(find.text('UK3QX11U87'), findsNothing);

      // Reset filter to All, pick only NAIVAS (M-Pesa), and import.
      await tester.tap(find.widgetWithText(ChoiceChip, 'All').last);
      await tester.pumpAndSettle();

      final checkboxes = find.byType(Checkbox);
      // Sorted newest first: index 0 is Airtel (Dec 4), index 1 is M-Pesa (Dec 3).
      await tester.ensureVisible(checkboxes.at(1));
      await tester.pumpAndSettle();
      await tester.tap(checkboxes.at(1));
      await tester.pumpAndSettle();
      expect(find.text('Import Selected (1)'), findsOneWidget);

      await tester.tap(find.text('Import Selected (1)'));
      await tester.pumpAndSettle();

      final txns = await db.select(db.transactions).get();
      expect(txns.length, 1);
      expect(txns.first.mpesaRef, 'UK3QX11U87');

      final syncState = container.read(mpesaBalanceSyncProvider);
      expect(syncState.mpesaRef, 'UK3QX11U87');
      expect(syncState.parsedBalance, 8420.0);

      // Remaining new item is Airtel -> hide it, then restore via overflow menu.
      expect(find.text('1 new'), findsOneWidget);
      await tester.tap(find.byTooltip('Hide'));
      await tester.pumpAndSettle();
      expect(find.text('No matching messages'), findsOneWidget);

      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show hidden messages'));
      await tester.pumpAndSettle();
      expect(find.text('P3U8LGIH9EW'), findsOneWidget);
      await unmountTree(tester);
    });
  });

  group('Edition gating (Play vs Full)', () {
    testWidgets('TransactionsScreen hides SMS button in Play and shows in Full',
        (tester) async {
      await tester.pumpWidget(
        wrap(const TransactionsScreen(), edition: AppEdition.play),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.sms_outlined), findsNothing);
      await unmountTree(tester);

      await tester.pumpWidget(
        wrap(const TransactionsScreen(), edition: AppEdition.full),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.sms_outlined), findsAtLeastNWidgets(1));
      await unmountTree(tester);
    });

    testWidgets('MoreScreen exposes SMS Inbox Import only in Full edition',
        (tester) async {
      await tester.pumpWidget(wrap(const MoreScreen(), edition: AppEdition.play));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'SMS');
      await tester.pumpAndSettle();
      expect(find.text('SMS Inbox Import'), findsNothing);
      await unmountTree(tester);

      await tester.pumpWidget(wrap(const MoreScreen(), edition: AppEdition.full));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'SMS');
      await tester.pumpAndSettle();
      expect(find.text('SMS Inbox Import'), findsOneWidget);
      await unmountTree(tester);
    });

    testWidgets('SettingsScreen shows edition badge next to version',
        (tester) async {
      await tester.pumpWidget(
        wrap(const SettingsScreen(), edition: AppEdition.play),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('v$kAppVersion • Play'),
        200,
      );
      expect(find.text('v$kAppVersion • Play'), findsOneWidget);
      await unmountTree(tester);

      await tester.pumpWidget(
        wrap(const SettingsScreen(), edition: AppEdition.full),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('v$kAppVersion • Full'),
        200,
      );
      expect(find.text('v$kAppVersion • Full'), findsOneWidget);
      await unmountTree(tester);
    });

    testWidgets('LegalDocumentScreen shows accurate SMS disclosure per edition',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          const LegalDocumentScreen(type: LegalDocumentType.privacyPolicy),
          edition: AppEdition.play,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('2. Zero SMS Permissions'), findsOneWidget);
      await unmountTree(tester);

      await tester.pumpWidget(
        wrap(
          const LegalDocumentScreen(type: LegalDocumentType.privacyPolicy),
          edition: AppEdition.full,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('2. Optional On-Demand SMS Reading (Full Edition)'),
        findsOneWidget,
      );
      await unmountTree(tester);
    });
  });
}
