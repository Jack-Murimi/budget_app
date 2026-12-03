import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/providers/locale_provider.dart';
import '../../../shared/widgets/motion.dart';
import '../../accounts/models/payment_provider.dart';
import '../../accounts/widgets/account_brand_badge.dart';
import '../../legal/screens/legal_document_screen.dart';
import '../providers/onboarding_provider.dart';
import 'app_tutorial_screen.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.isReplay = false});

  final bool isReplay;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _pageIndex = 0;

  static const int _totalPages = 4;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (widget.isReplay) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    await ref.read(onboardingCompletedProvider.notifier).complete();
  }

  Future<void> _openTutorial() async {
    final nav = Navigator.of(context);
    if (!widget.isReplay) {
      await ref.read(onboardingCompletedProvider.notifier).complete();
    } else {
      nav.pop();
    }
    await nav.push(
      MaterialPageRoute(builder: (_) => const AppTutorialScreen()),
    );
  }

  void _nextPage() {
    if (_pageIndex < _totalPages - 1) {
      _pageController.nextPage(
        duration: Motion.medium,
        curve: Motion.emphasized,
      );
    } else {
      _finish();
    }
  }

  void _previousPage() {
    if (_pageIndex > 0) {
      _pageController.previousPage(
        duration: Motion.medium,
        curve: Motion.emphasized,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final isLast = _pageIndex == _totalPages - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_pageIndex + 1} / $_totalPages',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  TextButton(
                    onPressed: _finish,
                    child: Text(l10n.onboardingSkip),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) => setState(() => _pageIndex = index),
                children: [
                  _WelcomeSlide(
                    isDark: theme.brightness == Brightness.dark,
                  ),
                  const _MpesaPrivacySlide(),
                  const _BanksAndBudgetsSlide(),
                  _EncryptedAndLegalSlide(
                    onOpenTutorial: _openTutorial,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_totalPages, (i) {
                      final active = i == _pageIndex;
                      return AnimatedContainer(
                        duration: Motion.fast,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: active ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: active
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      if (_pageIndex > 0) ...[
                        OutlinedButton(
                          onPressed: _previousPage,
                          child: Text(l10n.onboardingBack),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: FilledButton(
                          onPressed: _nextPage,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                          ),
                          child: Text(
                            isLast
                                ? l10n.onboardingGetStarted
                                : l10n.onboardingNext,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeSlide extends ConsumerWidget {
  const _WelcomeSlide({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final currentLocale = ref.watch(localeProvider)?.languageCode ?? 'en';

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 112,
            height: 112,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(28),
            ),
            child: SvgPicture.asset(
              isDark ? 'assets/logo_dark.svg' : 'assets/logo.svg',
            ),
          ),
          const SizedBox(height: 28),
          Text(
            l10n.onboardingPage1Title,
            style: theme.textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.onboardingPage1Body,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 28),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    l10n.onboardingChooseLanguage,
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment<String>(
                        value: 'en',
                        label: Text(l10n.settingsLanguageEnglish),
                        icon: const Icon(Icons.translate_outlined, size: 18),
                      ),
                      ButtonSegment<String>(
                        value: 'sw',
                        label: Text(l10n.settingsLanguageSwahili),
                        icon: const Icon(Icons.translate_outlined, size: 18),
                      ),
                    ],
                    selected: {currentLocale == 'sw' ? 'sw' : 'en'},
                    onSelectionChanged: (selection) {
                      ref
                          .read(localeProvider.notifier)
                          .set(Locale(selection.first));
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MpesaPrivacySlide extends StatelessWidget {
  const _MpesaPrivacySlide();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.sms_outlined,
              size: 42,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            l10n.onboardingPage2Title,
            style: theme.textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.onboardingPage2Body,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: theme.colorScheme.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.onboardingZeroSmsBadge,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      l10n.onboardingSampleSms,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BanksAndBudgetsSlide extends StatelessWidget {
  const _BanksAndBudgetsSlide();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    const featured = [
      PaymentProviders.mpesa,
      PaymentProviders.equity,
      PaymentProviders.kcb,
      PaymentProviders.coop,
      PaymentProviders.airtel,
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final provider in featured)
                AccountBrandBadge.fromProvider(provider, size: 52),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            l10n.onboardingPage3Title,
            style: theme.textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.onboardingPage3Body,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _EncryptedAndLegalSlide extends StatelessWidget {
  const _EncryptedAndLegalSlide({required this.onOpenTutorial});

  final VoidCallback onOpenTutorial;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              color: theme.colorScheme.tertiaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.shield_outlined,
              size: 42,
              color: theme.colorScheme.tertiary,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            l10n.onboardingPage4Title,
            style: theme.textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.onboardingPage4Body,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: onOpenTutorial,
            icon: const Icon(Icons.school_outlined),
            label: Text(l10n.onboardingTutorialButton),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.onboardingLegalNote,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const LegalDocumentScreen(
                      type: LegalDocumentType.termsAndConditions,
                    ),
                  ),
                ),
                child: Text(l10n.termsConditionsTitle),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const LegalDocumentScreen(
                      type: LegalDocumentType.privacyPolicy,
                    ),
                  ),
                ),
                child: Text(l10n.privacyPolicyTitle),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
