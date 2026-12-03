import 'package:flutter/material.dart';
import '../../../l10n/l10n.dart';
import '../../accounts/models/payment_provider.dart';
import '../../accounts/widgets/account_brand_badge.dart';

class _TutorialChapter {
  const _TutorialChapter({
    required this.chipLabel,
    required this.title,
    required this.summary,
    required this.steps,
    required this.proTip,
    required this.icon,
    this.showBrands = false,
    this.sampleSms,
  });

  final String chipLabel;
  final String title;
  final String summary;
  final List<String> steps;
  final String proTip;
  final IconData icon;
  final bool showBrands;
  final String? sampleSms;
}

class AppTutorialScreen extends StatefulWidget {
  const AppTutorialScreen({super.key, this.initialChapter = 0});

  final int initialChapter;

  @override
  State<AppTutorialScreen> createState() => _AppTutorialScreenState();
}

class _AppTutorialScreenState extends State<AppTutorialScreen> {
  late final PageController _controller;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialChapter.clamp(0, 5);
    _controller = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<_TutorialChapter> _chapters(BuildContext context) {
    final l10n = context.l10n;
    return [
      _TutorialChapter(
        chipLabel: l10n.tutorialCh1Chip,
        title: l10n.tutorialCh1Title,
        summary: l10n.tutorialCh1Summary,
        steps: [l10n.tutorialCh1Step1, l10n.tutorialCh1Step2, l10n.tutorialCh1Step3],
        proTip: l10n.tutorialCh1Tip,
        icon: Icons.paste_rounded,
        sampleSms: l10n.onboardingSampleSms,
      ),
      _TutorialChapter(
        chipLabel: l10n.tutorialCh2Chip,
        title: l10n.tutorialCh2Title,
        summary: l10n.tutorialCh2Summary,
        steps: [l10n.tutorialCh2Step1, l10n.tutorialCh2Step2, l10n.tutorialCh2Step3],
        proTip: l10n.tutorialCh2Tip,
        icon: Icons.account_balance_wallet_outlined,
        showBrands: true,
      ),
      _TutorialChapter(
        chipLabel: l10n.tutorialCh3Chip,
        title: l10n.tutorialCh3Title,
        summary: l10n.tutorialCh3Summary,
        steps: [l10n.tutorialCh3Step1, l10n.tutorialCh3Step2, l10n.tutorialCh3Step3],
        proTip: l10n.tutorialCh3Tip,
        icon: Icons.pie_chart_outline_rounded,
      ),
      _TutorialChapter(
        chipLabel: l10n.tutorialCh4Chip,
        title: l10n.tutorialCh4Title,
        summary: l10n.tutorialCh4Summary,
        steps: [l10n.tutorialCh4Step1, l10n.tutorialCh4Step2, l10n.tutorialCh4Step3],
        proTip: l10n.tutorialCh4Tip,
        icon: Icons.calendar_month_outlined,
      ),
      _TutorialChapter(
        chipLabel: l10n.tutorialCh5Chip,
        title: l10n.tutorialCh5Title,
        summary: l10n.tutorialCh5Summary,
        steps: [l10n.tutorialCh5Step1, l10n.tutorialCh5Step2, l10n.tutorialCh5Step3],
        proTip: l10n.tutorialCh5Tip,
        icon: Icons.handshake_outlined,
      ),
      _TutorialChapter(
        chipLabel: l10n.tutorialCh6Chip,
        title: l10n.tutorialCh6Title,
        summary: l10n.tutorialCh6Summary,
        steps: [l10n.tutorialCh6Step1, l10n.tutorialCh6Step2, l10n.tutorialCh6Step3],
        proTip: l10n.tutorialCh6Tip,
        icon: Icons.cloud_done_outlined,
      ),
    ];
  }

  void _goTo(int index) {
    _controller.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final chapters = _chapters(context);
    final isLast = _currentIndex == chapters.length - 1;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tutorialTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.tutorialStepCounter(_currentIndex + 1, chapters.length),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: (_currentIndex + 1) / chapters.length,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: chapters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                return ChoiceChip(
                  label: Text(chapters[index].chipLabel),
                  selected: index == _currentIndex,
                  onSelected: (_) => _goTo(index),
                );
              },
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: chapters.length,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              itemBuilder: (context, index) {
                final ch = chapters[index];
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            ch.icon,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            ch.title,
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      ch.summary,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (ch.showBrands) ...[
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final provider in const [
                            PaymentProviders.mpesa,
                            PaymentProviders.airtel,
                            PaymentProviders.tkash,
                            PaymentProviders.equity,
                            PaymentProviders.kcb,
                            PaymentProviders.coop,
                          ])
                            AccountBrandBadge.fromProvider(provider, size: 42),
                        ],
                      ),
                    ],
                    if (ch.sampleSms != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          ch.sampleSms!,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            for (var i = 0; i < ch.steps.length; i++) ...[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CircleAvatar(
                                    radius: 12,
                                    backgroundColor:
                                        theme.colorScheme.primaryContainer,
                                    child: Text(
                                      '${i + 1}',
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: theme.colorScheme.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      ch.steps[i],
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                  ),
                                ],
                              ),
                              if (i < ch.steps.length - 1)
                                const SizedBox(height: 12),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.secondaryContainer
                            .withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lightbulb_outline,
                            size: 20,
                            color: theme.colorScheme.secondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${l10n.tutorialProTipLabel}: ${ch.proTip}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                children: [
                  if (_currentIndex > 0) ...[
                    OutlinedButton(
                      onPressed: () => _goTo(_currentIndex - 1),
                      child: Text(l10n.tutorialPrevious),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: FilledButton(
                      onPressed: isLast
                          ? () => Navigator.of(context).pop()
                          : () => _goTo(_currentIndex + 1),
                      child: Text(
                        isLast ? l10n.onboardingDone : l10n.onboardingNext,
                      ),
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
