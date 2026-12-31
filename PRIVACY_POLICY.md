# Privacy Policy — SmartPesa

**Effective Date:** December 3, 2026  
**App Name:** SmartPesa (`com.budgetke.app`)  
**Developer:** Jack Murimi  
**Contact Email:** [jahck31@gmail.com](mailto:jahck31@gmail.com)

---

## 1. Summary

SmartPesa is an **offline-first** personal finance and M-Pesa budget tracker designed for Kenya. We do **not** operate developer-controlled backend servers, we do **not** run third-party advertising SDKs, and we do **not** collect, sell, rent, or trade your financial or personal data.

All transactions, accounts, budgets, loans, Fuliza records, and savings goals you create stay on your device unless you explicitly choose to export them or back them up to your personal Google Drive.

---

## 2. Information Stored on Your Device

When you use SmartPesa, the following information is stored **locally on your device** in a private SQLite database (`Drift`) and local app preferences:

- **Financial records you enter or import:** account names and balances, transaction amounts, categories, split allocations, notes, budgets, recurring bills, Fuliza overdraft logs, loan/debt counterparties and repayments, savings goals, and offline exchange rates.
- **App preferences:** theme selection, language (`en` / `sw`), biometric lock state, pinned budgets, and backup reminder timestamps.
- **Passphrase storage (optional):** if you enable **Automatic Cloud Backup**, your backup encryption passphrase is stored locally in Android Keystore-backed secure storage (`flutter_secure_storage`) solely so the app can encrypt scheduled snapshots before upload.

We never receive or have access to any of this locally stored data.

---

## 3. SMS Permissions (`Play` vs `Full` Edition)

- **Play Edition (Google Play Store):** Does **not** request or hold Android `READ_SMS` or `RECEIVE_SMS` permissions and never reads your SMS inbox. M-Pesa and Airtel Money messages are parsed only when you share (`ACTION_SEND`) or paste text manually.
- **Full Edition (Direct Sideload APK):** Requests optional on-demand `READ_SMS` **only** when you open **SMS Inbox Import** and tap **Grant SMS Access & Scan**. It does **not** request `RECEIVE_SMS` and never listens for incoming SMS in the background.

In both editions, SMS parsing runs **100% on-device** in memory. No SMS content is ever transmitted to us or any third party.

---

## 4. Optional Google Sign-In & Google Drive Encrypted Backup

Connecting a Google Account is **completely optional**. SmartPesa works fully offline without a Google Account.

If you choose to connect Google Drive for encrypted cloud backups:

- **Scopes requested:** Google Sign-In identity (`email` / basic profile to display which account is connected) and `https://www.googleapis.com/auth/drive.appdata` (restricted strictly to a hidden app-private folder in **your** Google Drive). SmartPesa cannot see, read, or modify any other files in your Google Drive.
- **End-to-end encryption before upload:** Every cloud snapshot is encrypted **on your device** using **AES-256-GCM** with a key derived from your chosen passphrase via **PBKDF2-HMAC-SHA256** (600,000 iterations) before leaving your device. Google and the developer cannot decrypt your backup without your passphrase.
- **Google API Services User Data Policy (Limited Use):** SmartPesa's use and transfer to any other app of information received from Google APIs adheres to the [Google API Services User Data Policy](https://developers.google.com/workspace/terms/api-services-user-data-policy), including the Limited Use requirements. We do not use Google user data for advertising, AI/ML model training, or sale to third parties.

---

## 5. Device Permissions Used

| Permission | Purpose |
|---|---|
| `INTERNET` | Used only when you connect Google Sign-In / Google Drive encrypted backup. No background telemetry or ads. |
| `USE_BIOMETRIC` / `USE_FINGERPRINT` | Optional on-device biometric/PIN app lock via Android's `BiometricPrompt`. Biometric data never leaves your device hardware. |
| `POST_NOTIFICATIONS` | Optional local reminders on your device for recurring bills, due debts, and Fuliza reminders. |

---

## 6. Analytics, Advertising & Third-Party Sharing

- **Zero ads:** SmartPesa contains no ad networks or trackers.
- **Zero analytics:** SmartPesa collects no crash telemetry, usage analytics, or device fingerprinting.
- **Zero third-party sharing:** Your data is never shared with third parties, except encrypted backup blobs uploaded at your request directly to your own Google Drive `appDataFolder`.

---

## 7. Data Retention & How to Delete Your Data

Because we do not store your data on developer servers, you remain in full control:

1. **Delete all local app data:** Open **More → Settings → Legal & Privacy → Delete all local data** (or uninstall SmartPesa / clear app storage in Android Settings).
2. **Delete your cloud backup:** Open **More → Export & Backup → Delete cloud backup** to permanently delete `smartpesa-backup.json` (and any legacy `budget-ke-backup.json`) from your Google Drive `appDataFolder`, and optionally tap **Disconnect** to sign out.
3. **Revoke Google Account access anytime:** Visit [https://myaccount.google.com/permissions](https://myaccount.google.com/permissions) and remove **SmartPesa**.

---

## 8. Children's Privacy

SmartPesa is a personal finance management tool intended for individuals aged **13 and older** (or the applicable age of digital consent in your jurisdiction). We do not knowingly collect personal information from children.

---

## 9. Changes to This Policy

If we update this Privacy Policy, we will update the **Effective Date** above and ship the updated text in the repository and inside the app under **Settings → Legal & Privacy → Privacy Policy**.

---

## 10. Contact

Questions or privacy requests can be sent to **Jack Murimi** at [jahck31@gmail.com](mailto:jahck31@gmail.com).
