---
type: note
status: active
project: Budget KE
created: 2026-11-26
tags:
  - progress
  - budget
  - flutter
---

# Budget KE — Engineering Progress & Status

Authoritative engineering status for **Budget KE** (`com.budgetke.app`). See [ROADMAP.md](./ROADMAP.md) for detailed technical designs for upcoming phases.

## Current Snapshot (2026-12-20)

- **App ID:** `com.budgetke.app` (debug builds: `com.budgetke.app.debug`)
- **Version:** `1.0.9+10`
- **Latest Git Tag:** `v1.0.9`
- **Database Schema:** Drift SQLite **v24** (`PRAGMA foreign_keys = ON`, integer-cents `CentsConverter`)
- **Working Tree State:** Clean release `v1.0.9`

---

## Completed Work

### Shipped Releases & Audit Remediation
- [x] **Audit & Remediation Phases 1–4 (`4934791`, `a7d62a9`, `3b6d0eb`, `d27a941`, `afe3a91`):** Unified `CashflowCalculator` integer-cents math, biometric `AuthGate` & queued `budgetke://` deep links, Drift schema v18 + FK enforcement + 12-table encrypted/CSV backup hardening, M-Pesa parser & Fuliza lifecycle hardening, archived budgets/accounts, custom rollover budgets, `RecurrenceEngine` `autoRecord`, and dark/OLED theme polish.
- [x] **Audit & Remediation Phase 5 (`544f961`):** Complete `en` + `sw` l10n wiring across the app, SQLite-level balance/summary perf optimizations, `TransactionForm` refactor, release build config, and widget/repository test suite.
- [x] **`v1.0.0` (`01978cf`, `6e61ef0`):** Redesigned UI typography (bundled local `Poppins`), cards, and Material 3 motion; added R8 `dontwarn` rule for unused Play Core deferred components.
- [x] **`v1.0.1` (`5f1010c`):** Cold-start performance optimizations.
- [x] **`v1.0.2` (`7b0d404`):** Removed `READ_SMS` permission for Google Play Protect sideloading safety, added release signing configuration, and enabled side-by-side debug builds (`com.budgetke.app.debug`).

### Uncommitted Working Tree (Targeting `v1.0.3`)
- [x] **Multi-Category Budgets (DB v20):** Added `budget_categories` join table (`lib/core/database/tables/budget_categories_table.dart`), `MultiCategoryPicker` (`lib/features/categories/widgets/multi_category_picker.dart`), and updated `BudgetModel`, `BudgetRepository`, `BudgetsScreen`, `BudgetDetailScreen`, `DatabaseBackupService`, `en`/`sw` l10n, and budget/backup/migration tests.
- [x] **Branded Kenyan Banks & Wallets (DB v21):** Added `PaymentProvider` / `PaymentProviders` (`lib/features/accounts/models/payment_provider.dart`), `AccountBrandBadge` supporting SVG + raster logos and `fullBleedBadge` (`lib/features/accounts/widgets/account_brand_badge.dart`), `ProviderPickerSheet`, `AddAccountDialog`, and updated `AccountsScreen`, `AccountDetailScreen`, `HomeScreen`, and `TransactionAccountSection`.
- [x] **Official Brand Logos (`assets/brands/`):** Bundled and verified all 15 static logos (`mpesa.png`, `airtel.svg`, `tkash.jpg`, `cash.svg`, `equity.png`, `kcb.png`, `coop.webp`, `ncba.png`, `absa.svg`, `scb.svg`, `im.png`, `stanbic.png`, `dtb.jpg`, `family.jpg`, `sidian.jpg`) with widget test coverage rendering all 15 `PaymentProviders.all` badges.
- [x] **Splash & Home FAB Polish:** Added `android/app/src/main/res/drawable/splash_logo.xml`, updated launch backgrounds / Android 12+ splash styles, and updated `HomeFloatingActionButtons`.

### Post-`v1.0.3` Features
- [x] **Lent Loan Excess & Unrecorded Repayments:** Allowed `Loan Repayment Received` transactions and `DebtsScreen` / `LoanDetailScreen` repayments to accept payments without a prior recorded loan or above the current outstanding balance, storing negative `outstanding` cents as an excess credit (`DebtWithRepayments.hasExcess` / `excessAmount`) that automatically reduces the next loan given to that person; updated `DebtRepository`, `TransactionRepository`, `HomeScreen` / `ReminderNotificationService`, `BorrowerDropdownField`, `TransactionForm`, `RecordRepaymentDialog`, `RecordLentRepaymentDialog`, `DebtsScreen`, `LoanDetailScreen`, `en`/`sw` l10n, and unit/widget tests.

---

## Known Open Issues

- [x] Fix pre-existing test assertion mismatch in `test/account_detail_screen_test.dart:186` (`'Bank archived'` → `'KCB Bank archived'`).
- [x] Run full `flutter test` suite and commit the current working tree (`v1.0.3`).

---

## Unfinished / Upcoming Work

Detailed technical specs for each item live in [ROADMAP.md](./ROADMAP.md).

### 1. Frictionless M-Pesa Entry (without `READ_SMS`)
- [x] **Share-to-Budget KE (`ACTION_SEND`):** Added `text/plain` `ACTION_SEND` intent filter in `AndroidManifest.xml`, handled cold + warm intents in `MainActivity.kt`, queued behind `AuthGate`, and routed parsed SMS text straight to pre-filled `AddTransactionScreen` (or `BatchMpesaPasteSheet` when 2+ messages are shared).
- [x] **Batch M-Pesa Paste:** Added `MpesaParser.parseBatch`, `prepareBatchPreview` / atomic `bulkImportWithOverrides` deduplicating against `transactions.mpesa_ref` and `fuliza_records.mpesa_ref`, and `BatchMpesaPasteSheet` (reachable from clipboard paste, Paste dialog, and `TransactionsScreen`).

### 2. Multi-Category Budget Upgrades & Alerts
- [x] **Per-Category Breakdown in `BudgetDetailScreen`:** Added `BudgetCategoryBreakdown` in `BudgetModel`, single-pass integer-cents per-category aggregation (with unselected subcategory roll-up) in `BudgetRepository`, and stacked bar + category progress list in `BudgetDetailScreen`.
- [x] **Pin Key Budgets to `HomeScreen`:** Added `SharedPreferences`-backed `PinnedBudgetsNotifier` (up to 3 non-overall budgets), pin toggles on `BudgetDetailScreen` & `BudgetsScreen`, and the Pinned Budgets section on `HomeScreen`.
- [x] **Budget & Bill Alerts:** Added `BudgetAlertEvaluator` (80%/100% threshold crossing snackbars + notifications on expense save in `TransactionForm`), `ReminderNotificationService` (`flutter_local_notifications` + `POST_NOTIFICATIONS` + core library desugaring), `notify` switch in `AddEditRecurringScreen`, debt/Fuliza due banner on `HomeScreen`, and startup reminder sync in `main.dart`.

### 3. Split Transactions
- [x] **Schema & Backup:** Added `transaction_splits` table (`CentsConverter`, `ON DELETE CASCADE` on `transaction_id`, indexes) in schema `v22` with `v21 -> v22` migration and `DatabaseBackupService` / `EncryptedBackupService` snapshot & restore support.
- [x] **Split Editor & Aggregation:** Added `TransactionSplitAllocator` (exact proportional integer-cents fee allocation), split-aware `TransactionRepository`, `BudgetRepository`, `CategoryPieChartSection`, `InsightsScreen`, `filteredTransactionsProvider`, `TransactionListItem`, and `TransactionSplitSection` in `TransactionForm` with live integer-cents sum validation (`en`/`sw`).

### 4. Automated GitHub Releases (CI/CD)
- [x] **Release Workflow:** Added [`.github/workflows/release.yml`](.github/workflows/release.yml) triggered on `v*` tags (and manual `workflow_dispatch`) to check Play Protect safety (`READ_SMS`/`RECEIVE_SMS`), verify tag vs `pubspec.yaml` version, run `flutter gen-l10n`, `flutter analyze --no-fatal-infos`, and `flutter test`, decode keystore secrets from GitHub Secrets, build all 4 signed APKs + `SHA256SUMS.txt`, and publish the GitHub Release (upgraded actions to Node 24, configured signing secrets, and fixed keystore path in `README.md`).

### 5. Backup Safety Net & Quick Housekeeping
- [x] **Monthly Backup Reminder Nudge:** Added `BackupReminderNotifier` (`backup_reminder_provider.dart`), `BackupReminderBanner` (`HomeScreen` & `MoreScreen`), `last_backup_at` / `backup_reminder_dismissed_at` tracking in `SharedPreferences` via `DataPortabilityScreen`, `en`/`sw` l10n, and 30-day dismissal/reminder tests.
- [x] **Drift / Analyzer Upgrade & FK Audit:** Upgraded `drift` (`^2.35.4`), `drift_flutter` (`^0.3.1`), `drift_dev` (`^2.35.3`), `build_runner` (`^2.17.1`), and `sqlite3` (`^3.9.2`), removed obsolete Linux `open.overrideFor` test shims, copied read-only `QueryRow.data` maps in `DatabaseBackupService`, migrated `BudgetCategories` & `TransactionSplits` to native Drift `.references(..., onDelete: KeyAction.cascade)`, and verified cascade/repository FK integrity (`PRAGMA foreign_key_check`).
- [x] **Optional Encrypted Cloud Sync (Google Drive):** Added `GoogleDriveBackupService` & `GoogleDriveCloudBackend` (`google_sign_in`, `googleapis` Drive v3 `appDataFolder` scope, `http`, configured `GOOGLE_SERVER_CLIENT_ID` / `_defaultServerClientId`), wired Connect/Disconnect, encrypted upload, passphrase-decrypted restore, and optional automatic Daily/Weekly Drive backups (`flutter_secure_storage` + `AutoDriveBackupCoordinator`) into `DataPortabilityScreen` & `main.dart`.
- [x] **Cashew-Inspired Analytics, Caps & Multi-Currency (DB v23–v24):** Added `BudgetPacingHelper` & `BudgetPacingBadge` (daily safe-to-spend + pace status on `HomeScreen`, `BudgetsScreen`, `BudgetDetailScreen`), `TransactionsCalendarView` (monthly calendar + upcoming recurring bills in `TransactionsScreen`), `BudgetRepository.getPeriodHistory` & `BudgetPeriodHistoryCard`, per-category `capAmount` in `BudgetCategories` (v23), and multi-currency accounts + `ExchangeRates` table (v24) with integer-cents `CurrencyConverter` net worth and offline rate editor in `SettingsScreen`.
- [x] **Onboarding, In-App Tutorial, Play Store Compliance & Visual README:** Added workspace skill `.agents/skills/github-readme-writer/SKILL.md`, generated 6 privacy-safe app screenshots in `docs/screenshots/` via `tool/generate_screenshots_test.dart`, upgraded `README.md`, added `LICENSE` (MIT), `PRIVACY_POLICY.md`, `TERMS_AND_CONDITIONS.md`, and `PLAY_STORE_CHECKLIST.md`, declared `INTERNET` permission in `AndroidManifest.xml`, bumped `targetSdk = 36`, added `.aab` output to `.github/workflows/release.yml`, built localized 4-slide `OnboardingScreen` + 6-chapter `AppTutorialScreen` + `LegalDocumentScreen`, and added `AppDatabase.resetAllData()` & `GoogleDriveBackupService.deleteCloudBackup()` data deletion controls in `SettingsScreen` and `DataPortabilityScreen`.
- [x] **Home Net Worth Hero & Multi-Currency Cashflow Alignment:** Switched `HomeScreen` / `SpendingSummaryCard` hero figure from monthly expenses to converted `totalNetWorthProvider` (with `Net worth` / `Thamani halisi` l10n and tap-to-`AccountsScreen`), added `accountCurrencyMapProvider` & KES conversion in `CashflowCalculator.summarize`, `monthSummaryProvider`, `calendarMonthDataProvider`, `TransactionsScreen`, `CategoryPieChartSection`, `insightsSummaryProvider`, and `InsightsScreen`, and aligned `netWorthTrendProvider` with `totalNetWorthProvider` (excluding archived accounts, converting multi-currency accounts per day, and applying Fuliza-adjusted account outflows).
- [x] **Google Drive Sign-In v7 Hardening:** Updated `GoogleDriveCloudBackend` and `DataPortabilityScreen` so `GoogleSignIn.instance.initialize()` runs once per process with cached session reuse, stopped unsolicited One-Tap session prompts before Drive is connected (`kGoogleDriveConnectedKey`), added busy progress & error/cancellation feedback (`connectingGoogleAccount`, `googleSignInCancelled`), and surfaced Android Credential Manager configuration/reauth failures (e.g. `[16] Account reauth failed.`, `interrupted`) instead of silently returning `null`.
- [x] **Auto Biometric Unlock Prompt:** Updated `AuthGate` (`lib/features/settings/auth_gate.dart`) to automatically launch the system biometric prompt on cold start and when resuming into a locked state from background (while preserving manual `Unlock` fallback without looping on cancel), and updated `test/auth_gate_test.dart`.
- [x] **Kenyan Audit Remediation & UX Upgrades:**
  - **Parser & Fuliza Hardening:** Fixed combined Receive Money + Fuliza auto-deduction SMS parsing (`MpesaParseResult.fulizaRepaymentAmount`), added Hustler Fund / KCB M-PESA / Ziidi MMF + expanded reversal regexes in `MpesaParser`, sorted `MpesaResultHandler.bulkImportWithOverrides` chronologically with paired `mpesaRef` timestamps for Fuliza drawdowns, subtracted `fuliza_amount` from income in `AccountRepository` and `buildNetWorthTrend`, added `TransactionRepository.findPossibleManualDuplicate` warning chips in `BatchMpesaPasteSheet`, and computed implied daily Fuliza maintenance fees in `FulizaRepository.computeCostSummary` / `FulizaScreen`.
  - **Multi-Currency, Splits & Backup Safety:** Added KES FX conversion to `BudgetRepository` (`watchBudgetsWithProgress` & `getPeriodHistory`), cross-currency transfer conversion in `AccountRepository`, underflow split protection in `TransactionSplitAllocator`, `schemaVersion` + live `PRAGMA table_info` column filtering in `DatabaseBackupService`, 3-slot `.prev1`/`.prev2` rotation in `GoogleDriveCloudBackend`, and empty-DB overwrite protection in `AutoDriveBackupCoordinator`.
  - **Paybill Directory & Kenyan UX Features:** Scoped `PayeeCategoryRepository` rules by `(payee, account)` with `>= 5`-char substring guard, built `PaybillDirectoryScreen` (wired into `MoreScreen`), added `DiscreetModeNotifier` eye-toggle masking across Home/Accounts/Insights, added `MpesaBalanceSyncNotifier` balance drift reconciliation banner on `AccountDetailScreen`, added `FeeDragSummary` / `_FeeDragCard` in `InsightsScreen`, added `termly` (4-month) recurrence cadence, Kenyan goal templates + monthly pace hints in `GoalsScreen`, empty-state `"Try sample M-Pesa SMS"` button in `TransactionsScreen`, `en`/`sw` localizations, and comprehensive tests in `test/audit_remediation_features_test.dart`.
- [x] **Home UI/UX Polish:** Added subtle grid texture + refined net-worth/cashflow hierarchy on `SpendingSummaryCard`, time-of-day localized greeting in `HomeScreen` AppBar, gradient `AnimatedProgressBar` + formatted spent/total contrast on Overall Budget, `Accounts` section header with `See all` and vertical fintech account cards, and Discreet Mode masking in `CategoryPieChartSection` (`test/home_screen_net_worth_test.dart`).
- [x] **Smart Daily Transaction Reminders & Redesigned More Page:** Fixed `tz.local` initialization (`Africa/Nairobi` / offset lookup) and added Android scheduled/boot receivers, built persistent `DailyReminderNotifier`, rolling smart-skip scheduling when a transaction has already been logged today, actionable `Add Entry` / `Paste M-Pesa` notification buttons (`budgetke://add_transaction` & `budgetke://batch_paste`), and `DailyReminderSheet` (`SettingsScreen` + `MoreScreen`); redesigned `MoreScreen` with a 2×2 **Core** bento hub + inline **Daily Transaction Reminder** toggle strip at the top, **All / Finance / Tools & App** segmented category tabs, collapsible labeled accordions with **Expand all / Fold all**, and cross-category search (`test/more_screen_test.dart`, `test/budget_alerts_and_reminders_test.dart`).
- [x] **Budget Screen Reactivity, Overall Summary & Math Hardening:** Added `AppDatabase.watchTables` so Drift's `StreamQueryStore` never collides on shared `SELECT 1` watchers across `BudgetRepository`, `TransactionRepository`, and `DebtRepository` (fixing missing live updates when creating/editing/archiving/deleting budgets); grouped `BudgetPeriodOverview` cleanly by period (`monthly`, `weekly`, `custom`) in `BudgetsDashboardData` so auto-computed Overall summaries sum all active category budgets with strictly deduplicated spend while manual Overall caps reconcile allocated budgets and warn on over-allocation across `BudgetsScreen`, `BudgetDetailScreen`, and `HomeScreen`; removed duplicate `BudgetPacingBadge`, fixed split-transaction & foreign-currency contributing transaction rows (with conservative KES allocation and zero fallback-category leakage), made `budgetPeriodHistoryProvider` reactive with rollover carry-in, hardened DST-safe/upcoming period pacing and `BudgetFormDialog` validation/decimal caps, added `en`/`sw` localizations, and expanded unit/widget test coverage.
- [x] **International Remittance & Lowercase `confirmed` M-Pesa Parsing (`v1.0.9`):** Updated `MpesaParser` (`_refRe`, `_batchAnchorRe`, `_confirmedRe`, and `receiveMoney` remittance counterparty extraction) to parse Remitly and other international remittance SMS receipts with lowercase `confirmed.` and `in <Country> via <Provider>` / `via <Provider>` metadata in both single and batch paste flows, aligned `kAppVersion` (`1.0.9`), and added regression tests in `test/mpesa_parser_test.dart`.
