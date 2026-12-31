<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/logo_dark.svg">
  <img src="assets/logo.svg" alt="SmartPesa Logo" width="88" height="88">
</picture>

<h1>SmartPesa</h1>

<p><strong>Offline-first M-Pesa, Kenyan banks & multi-currency personal budget tracker built for privacy.</strong></p>

<p>
  <a href="https://github.com/Jack-Murimi/budget_app/releases/latest">
    <img src="https://img.shields.io/github/v/release/Jack-Murimi/budget_app?style=flat-square&color=1F9D55" alt="Latest Release">
  </a>
  <a href="https://github.com/Jack-Murimi/budget_app/actions/workflows/release.yml">
    <img src="https://img.shields.io/github/actions/workflow/status/Jack-Murimi/budget_app/release.yml?style=flat-square&label=release%20CI" alt="Release CI">
  </a>
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/license-MIT-blue.svg?style=flat-square" alt="MIT License">
  </a>
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/SMS%20Permissions-Zero-1F9D55?style=flat-square" alt="Zero SMS Permissions">
  <img src="https://img.shields.io/badge/Languages-English%20%7C%20Kiswahili-informational?style=flat-square" alt="Languages">
</p>

<p>
  <a href="#screenshots">Screenshots</a> •
  <a href="#features">Features</a> •
  <a href="#download--installation">Download</a> •
  <a href="#developer-setup">Developer Setup</a> •
  <a href="#privacy-security--legal">Privacy & Legal</a>
</p>

</div>

---

## Screenshots

<div align="center">
  <table>
    <tr>
      <td align="center">
        <img src="docs/screenshots/home_light.png" width="220" alt="Home Dashboard (Light)"><br>
        <sub><b>Home Dashboard (Light)</b></sub>
      </td>
      <td align="center">
        <img src="docs/screenshots/home_dark.png" width="220" alt="Home Dashboard (Dark)"><br>
        <sub><b>Home Dashboard (Dark)</b></sub>
      </td>
      <td align="center">
        <img src="docs/screenshots/accounts.png" width="220" alt="Kenyan Banks & Multi-Currency Accounts"><br>
        <sub><b>Banks & Multi-Currency</b></sub>
      </td>
    </tr>
    <tr>
      <td align="center">
        <img src="docs/screenshots/budgets.png" width="220" alt="Multi-Category Budgets & Pacing"><br>
        <sub><b>Budgets & Safe Pacing</b></sub>
      </td>
      <td align="center">
        <img src="docs/screenshots/onboarding.png" width="220" alt="First-Launch Onboarding & Language Picker"><br>
        <sub><b>Onboarding & Language</b></sub>
      </td>
      <td align="center">
        <img src="docs/screenshots/tutorial.png" width="220" alt="Interactive 6-Step App Tutorial"><br>
        <sub><b>In-App Tutorial</b></sub>
      </td>
    </tr>
  </table>
</div>

---

## Features

### Two Editions: Play & Full (Shared `com.budgetke.app`)
Both editions share the same package ID so you can switch or upgrade in-place with your local database and Google Drive backup intact.
- **Play Edition:** Zero SMS permissions — 100% Google Play Store & Play Protect compliant. Uses **Share-to-SmartPesa** and **Batch Paste**.
- **Full Edition (Direct Sideload):** Adds an optional, on-demand **SMS Inbox Import** (`READ_SMS` only — zero `RECEIVE_SMS` background listener) to scan M-Pesa & Airtel Money messages and pick exactly which ones to import on-device.

### Effortless M-Pesa Entry
- **Share-to-SmartPesa (`ACTION_SEND`):** Long-press any M-Pesa SMS in Messages → tap **Share** → select **SmartPesa** to jump straight into a pre-filled transaction (or batch review for multiple messages).
- **Batch M-Pesa Paste:** Paste multiple M-Pesa confirmations at once with automatic splitting, reference deduplication, Fuliza drawdown/repayment linking, and payee auto-categorization.
- **On-Demand SMS Inbox Import *(Full Edition only)*:** Filter by date window (`7d` / `30d` / `90d` / `All`) and provider (`M-Pesa` / `Airtel Money`), override categories, hide ignored messages, and import only the entries you select.

### Built for Kenyan Wallets, Banks & Currencies
- **15 Official Kenyan Brand Badges:** M-Pesa, Airtel Money, T-Kash, Cash, Equity Bank, KCB Bank, Co-op Bank, NCBA, Absa, Standard Chartered, I&M Bank, Stanbic Bank, DTB, Family Bank, and Sidian Bank.
- **Multi-Currency Net Worth:** Assign `KES`, `USD`, `EUR`, `GBP`, `UGX`, or `TZS` per account with offline exchange rates and exact integer-cents conversion.

### Smart Budgets, Splits & Calendar
- **Multi-Category Budgets & Caps:** Track overall or multi-category budgets with optional per-category spending caps, completed period history, and daily safe-to-spend pacing badges.
- **Pin Priority Budgets:** Pin up to 3 budgets directly to the Home screen and receive 80% / 100% threshold alerts.
- **Split Transactions:** Divide one receipt or M-Pesa payment across multiple categories with exact proportional fee allocation.
- **Monthly Calendar & Reminders:** Toggle Transactions between list and calendar views to inspect spending days and upcoming recurring bills.

### Fuliza, Loans, Goals & Insights
- **Fuliza Overdraft Tracking:** Automatic Fuliza drawdown and repayment tracking plus Bridge Charges fee audits.
- **Loans & Debts:** Track money lent or borrowed, partial repayments, and excess overpayment credits.
- **Savings Goals & Analytics:** Interactive category/subcategory pie charts and cashflow insights.

### Security, Backups & Bilingual Support
- **Biometric App Lock:** Optional fingerprint/PIN gate with configurable auto-lock timers.
- **End-to-End Encrypted Backups:** Export CSVs, create local AES-256-GCM passphrase-encrypted backups, or enable optional automatic encrypted sync to your personal Google Drive `appDataFolder`.
- **English & Kiswahili:** Complete localization (`en` / `sw`) switchable on onboarding or in Settings.
- **Guided Onboarding & Tutorial:** Built-in 4-slide welcome tour and 6-chapter interactive tutorial.

---

## Download & Installation

Download signed Android builds directly from [**GitHub Releases**](https://github.com/Jack-Murimi/budget_app/releases/latest):

#### Play Edition (Zero SMS permissions — Play Store compatible)
| File | Recommended For |
|---|---|
| `smartpesa-vX.Y.Z-play-arm64-v8a.apk` | Most modern Android phones (64-bit ARM) |
| `smartpesa-vX.Y.Z-play-armeabi-v7a.apk` | Older 32-bit Android devices |
| `smartpesa-vX.Y.Z-play-x86_64.apk` | Android emulators / `x86_64` tablets |
| `smartpesa-vX.Y.Z-play-universal.apk` | Any Android device (if unsure which ABI) |
| `smartpesa-vX.Y.Z-play.aab` | Google Play Console distribution bundle |

#### Full Edition (Includes on-demand `READ_SMS` Inbox Import)
| File | Recommended For |
|---|---|
| `smartpesa-vX.Y.Z-full-arm64-v8a.apk` | Most modern Android phones (64-bit ARM) |
| `smartpesa-vX.Y.Z-full-armeabi-v7a.apk` | Older 32-bit Android devices |
| `smartpesa-vX.Y.Z-full-x86_64.apk` | Android emulators / `x86_64` tablets |
| `smartpesa-vX.Y.Z-full-universal.apk` | Any Android device (if unsure which ABI) |

Checksums for all binaries are published in `SHA256SUMS.txt`. On Android 13+, if SMS permission is blocked on the sideloaded Full APK, open **App Info → ⋮ → Allow restricted settings → Permissions → SMS → Allow**.

---

## Developer Setup

### Prerequisites
- Flutter SDK (`3.x`, Dart SDK `>=3.0.0 <4.0.0`)
- Android Studio / Android SDK (`compileSdk 37`, `targetSdk 36`)

### Quickstart

```bash
# 1. Clone the repository
git clone https://github.com/Jack-Murimi/budget_app.git
cd budget_app

# 2. Install dependencies & generate localizations
flutter pub get
flutter gen-l10n

# 3. Generate Drift database code (when modifying tables/schema)
dart run build_runner build --delete-conflicting-outputs

# 4. Run checks & tests
flutter analyze --no-fatal-infos
flutter test

# 5. Run either edition on a connected device or emulator
flutter run --flavor play --dart-define=SMARTPESA_EDITION=play
flutter run --flavor full --dart-define=SMARTPESA_EDITION=full
```

### Automated Releases (GitHub Actions)

Pushing a `v*` tag (or dispatching [`.github/workflows/release.yml`](.github/workflows/release.yml)) verifies Play Protect safety (`READ_SMS`/`RECEIVE_SMS`), checks `pubspec.yaml` version matching, runs `flutter gen-l10n`, `flutter analyze --no-fatal-infos`, and `flutter test`, builds signed split/universal APKs + Play Store `.aab` + `SHA256SUMS.txt`, and publishes the GitHub Release.

Configure these 4 repository secrets under **Settings → Secrets and variables → Actions**:
- `RELEASE_KEYSTORE_BASE64`: Base64-encoded release `.jks` file (`base64 -w 0 android/app/release-keystore.jks`)
- `KEYSTORE_PASSWORD`: Release keystore store password
- `KEY_ALIAS`: Release key alias
- `KEY_PASSWORD`: Release key password

### Project Structure

```text
lib/
├── core/
│   ├── constants/        # App version & constants
│   ├── database/         # Drift SQLite schema (v24), tables & migrations
│   └── services/         # Deep links & local reminder notifications
├── features/
│   ├── accounts/         # Kenyan bank/wallet providers, badges & multi-currency rates
│   ├── add_transaction/  # Calculator keypad, form, split editor & loan fields
│   ├── budgets/          # Multi-category budgets, caps, pacing & alerts
│   ├── categories/       # Category hierarchy & pickers
│   ├── debts/            # Lent/borrowed loans & bridge charges
│   ├── fuliza/           # Fuliza drawdown & repayment tracking
│   ├── goals/            # Savings goals & contributions
│   ├── home/             # Dashboard, pie charts, pinned budgets & navigation
│   ├── insights/         # Cashflow & spending analytics
│   ├── legal/            # In-app Privacy Policy & Terms reader
│   ├── more/             # Feature hub & search
│   ├── onboarding/       # First-launch onboarding & 6-chapter tutorial
│   ├── portability/      # CSV export/import, AES-256 backups & Google Drive sync
│   ├── recurring/        # Recurring bills & auto-recording engine
│   ├── settings/         # Theme, language, biometric AuthGate, rates & data deletion
│   └── transactions/     # M-Pesa SMS parser, batch paste & calendar view
└── shared/               # Material 3 theme, formatters, currency converter & motion
```

---

## Privacy, Security & Legal

- **Privacy Policy:** [PRIVACY_POLICY.md](PRIVACY_POLICY.md)
- **Terms & Conditions:** [TERMS_AND_CONDITIONS.md](TERMS_AND_CONDITIONS.md)
- **Google Play Store Checklist:** [PLAY_STORE_CHECKLIST.md](PLAY_STORE_CHECKLIST.md)
- **License:** Released under the [MIT License](LICENSE).
