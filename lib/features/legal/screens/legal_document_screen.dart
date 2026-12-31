import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_edition.dart';
import '../../../core/constants/app_info.dart';
import '../../../l10n/l10n.dart';

enum LegalDocumentType { privacyPolicy, termsAndConditions }

class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({super.key, required this.type});

  final LegalDocumentType type;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    AppEdition edition = kDefaultAppEdition;
    try {
      edition = ProviderScope.containerOf(context, listen: false)
          .read(appEditionProvider);
    } catch (_) {}
    final editionLabel =
        edition.isFull ? l10n.editionFullBadge : l10n.editionPlayBadge;
    final isPrivacy = type == LegalDocumentType.privacyPolicy;
    final title =
        isPrivacy ? l10n.privacyPolicyTitle : l10n.termsConditionsTitle;

    final sections = isPrivacy
        ? <(String, String)>[
            (l10n.privacySection1Title, l10n.privacySection1Body),
            if (edition.isFull)
              (l10n.privacySection2TitleFull, l10n.privacySection2BodyFull)
            else
              (l10n.privacySection2Title, l10n.privacySection2Body),
            (l10n.privacySection3Title, l10n.privacySection3Body),
            (l10n.privacySection4Title, l10n.privacySection4Body),
          ]
        : <(String, String)>[
            (l10n.termsSection1Title, l10n.termsSection1Body),
            (l10n.termsSection2Title, l10n.termsSection2Body),
            (l10n.termsSection3Title, l10n.termsSection3Body),
            (l10n.termsSection4Title, l10n.termsSection4Body),
          ];

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l10n.appTitle} • v$kAppVersion ($editionLabel)',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.legalEffectiveDate,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.legalContactLabel,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final (heading, body) in sections) ...[
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      heading,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      body,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
