# Google Play Store Submission Checklist — SmartPesa

Use this checklist when preparing **SmartPesa** (`com.budgetke.app`) for review and publication on **Google Play Console**.

---

## 1. Build & Technical Compliance

- [x] **Package ID:** `com.budgetke.app` (`android/app/build.gradle.kts`, preserved for in-place upgrades and existing Google Sign-In OAuth)
- [x] **Target SDK:** `targetSdk = 36` (`compileSdk = 37`)
- [x] **Signed App Bundle (`.aab`):** Generated automatically in `.github/workflows/release.yml` as `smartpesa-vX.Y.Z-play.aab` (or locally via `flutter build appbundle --release --flavor play --dart-define=SMARTPESA_EDITION=play`)
- [x] **Play Protect / SMS Policy Safe:** Zero `READ_SMS` or `RECEIVE_SMS` permissions; M-Pesa messages are entered only via user-initiated Share (`ACTION_SEND`) or Paste.
- [x] **Internet Permission:** `<uses-permission android:name="android.permission.INTERNET"/>` declared in `android/app/src/main/AndroidManifest.xml` for optional Google Sign-In / Drive `appDataFolder` backup.
- [x] **ProGuard / R8:** Release shrinking enabled with `android/app/proguard-rules.pro`.
- [x] **In-App Legal & Data Deletion:** Privacy Policy, Terms & Conditions, MIT/OSS Licenses, **Delete all local data**, and **Delete cloud backup** are accessible inside the app.
- [x] **Play Protect Sideloading Scan Note:** Sideloaded APKs downloaded from GitHub Releases still trigger Google Play Protect's **"App scan recommended"** prompt on first install of each new release build. This is **not** a malware flag or permission issue — Play Protect checks every APK's SHA-256 hash and signing certificate reputation outside Google Play. To clear it: (1) tap **Scan app** once per release so Google indexes the build hash, (2) always sign releases with the same release keystore so certificate reputation carries over, and (3) publish the signed `.aab` via Google Play Console for zero-prompt installs.

---

## 2. Store Listing Copy (Ready to Paste)

### App Name (≤ 30 chars)
`SmartPesa`

### Short Description (≤ 80 chars — currently 77 chars)
`Offline-first M-Pesa & Kenyan bank budget tracker with encrypted Drive backup`

### Full Description (≤ 4,000 chars)
```text
Take control of your money in Kenya with SmartPesa — an offline-first personal finance, M-Pesa, and multi-currency budget tracker built for privacy and speed.

EFFORTLESS M-PESA TRACKING (NO SMS PERMISSIONS)
• Share-to-SmartPesa: Long-press any M-Pesa SMS and tap Share → SmartPesa to pre-fill your transaction instantly.
• Batch M-Pesa Paste: Paste multiple M-Pesa messages at once with automatic splitting, reference deduplication, Fuliza fee linking, and payee auto-categorization.
• Zero READ_SMS or RECEIVE_SMS permissions — your SMS inbox stays 100% private.

BUILT FOR KENYAN BANKS & WALLETS
• Visual brand badges for M-Pesa, Airtel Money, T-Kash, Cash, Equity, KCB, Co-op, NCBA, Absa, Standard Chartered, I&M, Stanbic, DTB, Family Bank, and Sidian Bank.
• Multi-currency support (KES, USD, EUR, GBP, UGX, TZS) with offline exchange rates and accurate integer-cents net worth calculation.

SMART BUDGETS, SPLITS & BILL ALERTS
• Overall and multi-category budgets with per-category spending caps and daily safe-to-spend pacing.
• Pin up to 3 priority budgets directly to your Home screen.
• Split a single receipt or M-Pesa payment across multiple categories with proportional transaction fee allocation.
• Instant 80% & 100% budget threshold alerts plus local reminders for recurring bills, debts, and Fuliza balances.
• Monthly Calendar View for spotting spending days and upcoming recurring bills.

FULIZA, LOANS & SAVINGS GOALS
• Automatic Fuliza drawdown and repayment tracking.
• Track money you lent or borrowed (including partial repayments and excess credits) plus bridge charges.
• Visual savings goals and cashflow insights.

PRIVATE, ENCRYPTED & AVAILABLE IN ENGLISH + KISWAHILI
• Works 100% offline with local SQLite storage and optional biometric app lock.
• Export CSVs or create AES-256-GCM passphrase-encrypted backups locally or in your personal Google Drive app folder.
• Full English and Kiswahili support.
```

---

## 3. Google Play Console Declarations

### A. Privacy Policy & Terms URLs
Host/point to the public raw or GitHub blob URLs (or enable GitHub Pages on `docs/`):
- **Privacy Policy URL:** `https://github.com/Jack-Murimi/budget_app/blob/main/PRIVACY_POLICY.md`
- **Terms & Conditions URL:** `https://github.com/Jack-Murimi/budget_app/blob/main/TERMS_AND_CONDITIONS.md`

### B. Data Safety Form Answers
- **Does your app collect or share any of the required user data types?**  
  - If users never use Google Sign-In, everything is local; however, because optional **Google Sign-In / Google Drive backup** transmits the user's Google email/OAuth token and encrypted backup file to Google Drive (`appDataFolder`), declare:
    - **Collected:** *Personal info → Email address* (Optional; used solely for Account Management / displaying connected Google account for Drive backup; ephemeral/user-controlled, encrypted in transit).
    - **Not collected / not shared:** Financial info stays strictly on-device or inside an **end-to-end encrypted (`AES-256-GCM`)** file in the user's own Google Drive `appDataFolder` (zero developer server access).
    - **Is all data encrypted in transit?** Yes (HTTPS / TLS).
    - **Do you provide a way for users to request that their data is deleted?** Yes — users can delete all local data in **Settings → Delete all local data** and delete their Google Drive backup in **Export & Backup → Delete cloud backup** (or revoke access at `myaccount.google.com/permissions`).

### C. App Access (Play Console → App Content → App access)
Select **"All functionality is available without special access"** and add reviewer note:
> "SmartPesa is an offline-first app with no account or login wall. All core budgeting features work immediately after the optional 4-step welcome tour. Google Sign-In is completely optional and used solely for user-initiated encrypted backups to the user's own Google Drive appDataFolder."

### D. Financial Features Declaration (Play Console → App Content)
- Select **"My app doesn't provide any financial features"** (or personal budgeting/expense tracking category where applicable — SmartPesa is a personal ledger and does not offer loans, banking, crypto, investments, or money transmission).

### E. Ads & Content Rating
- **Ads:** Select **"No, my app does not contain ads."**
- **Target Audience:** **13+** (avoid selecting under-13 children to prevent Families Policy requirements).
- **Content Rating (IARC):** Complete questionnaire (Finance utility, no violence/UGC/location sharing → Everyone / PEGI 3).

---

## 4. Google OAuth & Cloud Console Checklist (For Play Store Signing Key)

1. In **Google Cloud Console → Google Auth Platform → Branding / Audience**:
   - Set **Privacy Policy link** and **Terms of Service link** to the URLs above.
   - Switch Publishing Status from **Testing** to **In production** (the `drive.appdata` scope is non-sensitive).
2. In **Google Cloud Console → Credentials → Android OAuth Clients**:
   - Register the **Release keystore SHA-1** (for `com.budgetke.app`) **AND** the **Google Play App Signing SHA-1** (found in *Play Console → Setup → App integrity → App signing* once enrolled in Play App Signing).

---

## 5. Graphic Assets Needed in Play Console

- **App Icon:** `512 × 512` PNG (32-bit, no alpha transparency — source: `assets/icon.png`).
- **Feature Graphic:** `1024 × 500` PNG/JPEG banner showcasing SmartPesa branding.
- **Phone Screenshots:** Minimum 2–8 screenshots (`16:9` or `9:16`, min 320px, max 3840px). The 6 screenshots in `docs/screenshots/` (`824 × 1830`) can be uploaded directly!
