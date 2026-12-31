import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_edition.dart';
import '../../core/constants/app_info.dart';
import '../../l10n/l10n.dart';
import '../../main.dart';
import '../../shared/providers/locale_provider.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/utils/currency_converter.dart';
import '../../shared/widgets/motion.dart';
import '../accounts/providers/account_providers.dart';
import '../legal/screens/legal_document_screen.dart';
import '../onboarding/screens/app_tutorial_screen.dart';
import '../onboarding/screens/onboarding_screen.dart';
import '../portability/providers/auto_backup_provider.dart';
import '../portability/providers/backup_reminder_provider.dart';
import 'auth_service.dart';
import 'daily_reminder_provider.dart';
import 'daily_reminder_sheet.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    final localeCode = locale?.languageCode ?? 'system';
    final oled = ref.watch(oledDarkProvider);
    final dynColor = ref.watch(dynamicColorProvider);
    final bioEnabled = ref.watch(biometricEnabledProvider);
    final autoLock = ref.watch(autoLockSecondsProvider);
    final dailyReminder = ref.watch(dailyReminderProvider);

    final reduced = Motion.reduced(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          FadeSlideIn(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(context, l10n.settingsAppearance),
                Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  child: RadioGroup<ThemeMode>(
                    groupValue: themeMode,
                    onChanged: (v) {
                      if (v != null) {
                        HapticFeedback.selectionClick();
                        ref.read(themeModeProvider.notifier).set(v);
                      }
                    },
                    child: Column(
                      children: [
                        RadioListTile<ThemeMode>(
                          value: ThemeMode.system,
                          title: Text(l10n.settingsThemeSystem),
                          secondary:
                              const Icon(Icons.brightness_auto_outlined),
                        ),
                        RadioListTile<ThemeMode>(
                          value: ThemeMode.light,
                          title: Text(l10n.settingsThemeLight),
                          secondary: const Icon(Icons.light_mode_outlined),
                        ),
                        RadioListTile<ThemeMode>(
                          value: ThemeMode.dark,
                          title: Text(l10n.settingsThemeDark),
                          secondary: const Icon(Icons.dark_mode_outlined),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      SwitchListTile(
                        value: oled,
                        onChanged: (v) {
                          HapticFeedback.selectionClick();
                          ref.read(oledDarkProvider.notifier).set(v);
                        },
                        title: Text(l10n.settingsThemePureDark),
                        subtitle: Text(l10n.settingsOledSubtitle),
                        secondary: const Icon(Icons.contrast),
                      ),
                      SwitchListTile(
                        value: dynColor,
                        onChanged: (v) {
                          HapticFeedback.selectionClick();
                          ref.read(dynamicColorProvider.notifier).set(v);
                        },
                        title: Text(l10n.settingsDynamicColor),
                        subtitle: Text(l10n.settingsDynamicColorDesc),
                        secondary: const Icon(Icons.palette_outlined),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          FadeSlideIn(
            index: 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(context, l10n.settingsLanguage),
                Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  child: RadioGroup<String>(
                    groupValue: localeCode,
                    onChanged: (v) {
                      if (v == null) return;
                      HapticFeedback.selectionClick();
                      ref
                          .read(localeProvider.notifier)
                          .set(v == 'system' ? null : Locale(v));
                    },
                    child: Column(
                      children: [
                        RadioListTile<String>(
                          value: 'system',
                          title: Text(l10n.settingsLanguageSystem),
                          secondary: const Icon(Icons.language_outlined),
                        ),
                        RadioListTile<String>(
                          value: 'en',
                          title: Text(l10n.settingsLanguageEnglish),
                          secondary: const Icon(Icons.translate_outlined),
                        ),
                        RadioListTile<String>(
                          value: 'sw',
                          title: Text(l10n.settingsLanguageSwahili),
                          secondary: const Icon(Icons.translate_outlined),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          FadeSlideIn(
            index: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(context, l10n.settingsSecurity),
                Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      SwitchListTile(
                        value: bioEnabled,
                        onChanged: (v) async {
                          HapticFeedback.selectionClick();
                          final auth = ref.read(authServiceProvider);
                          if (v) {
                            final available = await auth.biometricAvailable();
                            if (!available) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content:
                                        Text(l10n.settingsBiometricUnavailable),
                                  ),
                                );
                              }
                              return;
                            }
                            final ok = await auth.authenticate(
                              localizedReason: l10n.biometricPrompt,
                            );
                            if (!ok) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content:
                                        Text(l10n.settingsBiometricRequired),
                                  ),
                                );
                              }
                              return;
                            }
                            await ref
                                .read(biometricEnabledProvider.notifier)
                                .set(true);
                          } else {
                            await ref
                                .read(biometricEnabledProvider.notifier)
                                .set(false);
                            ref.read(appLockedProvider.notifier).unlock();
                            await auth.setSecureFlag(false);
                          }
                        },
                        title: Text(l10n.settingsBiometric),
                        subtitle: Text(l10n.settingsBiometricDesc),
                        secondary: const Icon(Icons.fingerprint),
                      ),
                      AnimatedSize(
                        duration: reduced ? Duration.zero : Motion.fast,
                        curve: Motion.emphasized,
                        child: bioEnabled
                            ? Column(
                                children: [
                                  const Divider(height: 1),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 8),
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        l10n.settingsAutoLock,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                                color: theme.colorScheme
                                                    .onSurfaceVariant),
                                      ),
                                    ),
                                  ),
                                  RadioGroup<int>(
                                    groupValue: autoLock,
                                    onChanged: (v) {
                                      if (v != null) {
                                        HapticFeedback.selectionClick();
                                        ref
                                            .read(autoLockSecondsProvider
                                                .notifier)
                                            .set(v);
                                      }
                                    },
                                    child: Column(
                                      children: [
                                        RadioListTile<int>(
                                          value: 0,
                                          title: Text(
                                              l10n.settingsAutoLockImmediate),
                                        ),
                                        RadioListTile<int>(
                                          value: 60,
                                          title:
                                              Text(l10n.settingsAutoLock1min),
                                        ),
                                        RadioListTile<int>(
                                          value: 300,
                                          title:
                                              Text(l10n.settingsAutoLock5min),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          FadeSlideIn(
            index: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(context, l10n.settingsNotifications),
                Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  child: ListTile(
                    leading: const Icon(Icons.notifications_active_outlined),
                    title: Text(l10n.dailyReminderTitle),
                    subtitle: Text(
                      formatDailyReminderSubtitle(
                        context,
                        dailyReminder,
                        l10n,
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => showDailyReminderSheet(context, ref),
                  ),
                ),
              ],
            ),
          ),
          FadeSlideIn(
            index: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(context, l10n.currenciesAndRatesTitle),
                Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  child: ListTile(
                    leading: const Icon(Icons.currency_exchange_rounded),
                    title: Text(l10n.currenciesAndRatesTitle),
                    subtitle: Text(l10n.currenciesAndRatesSubtitle),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _openRatesSheet(context, ref),
                  ),
                ),
              ],
            ),
          ),
          FadeSlideIn(
            index: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(context, l10n.settingsHelpSection),
                Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.school_outlined),
                        title: Text(l10n.settingsTutorialTitle),
                        subtitle: Text(l10n.settingsTutorialSubtitle),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AppTutorialScreen(),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.waving_hand_outlined),
                        title: Text(l10n.settingsReplayOnboardingTitle),
                        subtitle: Text(l10n.settingsReplayOnboardingSubtitle),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                const OnboardingScreen(isReplay: true),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          FadeSlideIn(
            index: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(context, l10n.settingsLegalSection),
                Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.privacy_tip_outlined),
                        title: Text(l10n.settingsPrivacyPolicy),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const LegalDocumentScreen(
                              type: LegalDocumentType.privacyPolicy,
                            ),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.description_outlined),
                        title: Text(l10n.settingsTermsConditions),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const LegalDocumentScreen(
                              type: LegalDocumentType.termsAndConditions,
                            ),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.gavel_outlined),
                        title: Text(l10n.settingsOpenSourceLicenses),
                        subtitle: Text(l10n.settingsOpenSourceLicensesSub),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => showLicensePage(
                          context: context,
                          applicationName: l10n.appTitle,
                          applicationVersion: 'v$kAppVersion',
                          applicationLegalese:
                              '© 2026 Jack Murimi • MIT License',
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.delete_forever_outlined,
                          color: theme.colorScheme.error,
                        ),
                        title: Text(
                          l10n.settingsDeleteAllData,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                        subtitle: Text(l10n.settingsDeleteAllDataSub),
                        onTap: () => _confirmDeleteAllLocalData(context, ref),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          FadeSlideIn(
            index: 7,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(context, l10n.settingsAbout),
                Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  child: ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(l10n.appTitle),
                    subtitle: Text(l10n.settingsAboutSubtitle),
                    trailing: Text(
                      'v$kAppVersion • ${ref.watch(appEditionProvider).isFull ? l10n.editionFullBadge : l10n.editionPlayBadge}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openRatesSheet(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => Consumer(
        builder: (ctx, ref, _) {
          final rates = ref.watch(exchangeRateMapProvider);
          final foreign = CurrencyConverter.supportedCurrencies
              .where((c) => c != CurrencyConverter.baseCurrency)
              .toList();
          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(
                l10n.currenciesAndRatesTitle,
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              for (final code in foreign)
                ListTile(
                  title: Text(code),
                  subtitle: Text(
                    '1 $code = ${((rates[code] ?? 0) / CurrencyConverter.scale).toStringAsFixed(2)} KES',
                  ),
                  trailing: const Icon(Icons.edit_outlined, size: 18),
                  onTap: () => _editRateDialog(
                    ctx,
                    ref,
                    code,
                    (rates[code] ?? 0) / CurrencyConverter.scale,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _editRateDialog(
    BuildContext context,
    WidgetRef ref,
    String code,
    double currentRate,
  ) async {
    final l10n = context.l10n;
    final ctrl = TextEditingController(text: currentRate.toStringAsFixed(2));
    final saved = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.rateToKesLabel(code)),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            prefixText: 'KES ',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              final val =
                  double.tryParse(ctrl.text.replaceAll(',', '').trim());
              if (val != null && val > 0) Navigator.pop(ctx, val);
            },
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved == null) return;
    await ref.read(exchangeRateRepositoryProvider).upsertRate(
          currencyCode: code,
          rateToKes: saved,
        );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.rateUpdated(code))),
      );
    }
  }

  Future<void> _confirmDeleteAllLocalData(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l10n.settingsDeleteAllDataConfirmTitle),
            content: Text(l10n.settingsDeleteAllDataConfirmBody),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.error,
                  foregroundColor: Theme.of(ctx).colorScheme.onError,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l10n.deleteAction),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;

    await ref.read(dbProvider).resetAllData();
    await ref.read(autoBackupProvider.notifier).disable();
    await ref.read(backupReminderProvider.notifier).clear();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.settingsAllLocalDataDeleted)),
      );
    }
  }

  Widget _header(BuildContext context, String label) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 16, 4),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
