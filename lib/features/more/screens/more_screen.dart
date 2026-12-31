import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_edition.dart';
import '../../../l10n/l10n.dart';
import '../../../main.dart';
import '../../../shared/widgets/motion.dart';
import '../../accounts/screens/accounts_screen.dart';
import '../../categories/screens/categories_screen.dart';
import '../../debts/screens/bridge_charges_screen.dart';
import '../../debts/screens/debts_screen.dart';
import '../../fuliza/screens/fuliza_screen.dart';
import '../../goals/screens/goals_screen.dart';
import '../../insights/screens/insights_screen.dart';
import '../../onboarding/screens/app_tutorial_screen.dart';
import '../../portability/providers/backup_reminder_provider.dart';
import '../../portability/screens/data_portability_screen.dart';
import '../../portability/widgets/backup_reminder_banner.dart';
import '../../recurring/screens/recurring_screen.dart';
import '../../settings/daily_reminder_provider.dart';
import '../../settings/daily_reminder_sheet.dart';
import '../../settings/settings_screen.dart';
import '../../sms/screens/sms_inbox_screen.dart';
import '../../transactions/screens/paybill_directory_screen.dart';
import '../models/more_item_config.dart';

List<MoreSectionConfig> buildMoreSections(
  BuildContext context,
  WidgetRef ref,
  AppLocalizations l10n,
  DailyReminderSettings dailyReminder, {
  AppEdition edition = AppEdition.play,
}) {
  final reminderBadge = dailyReminder.enabled
      ? MaterialLocalizations.of(context).formatTimeOfDay(
          dailyReminder.timeOfDay,
        )
      : l10n.dailyReminderOffBadge;

  return [
    MoreSectionConfig(
      id: 'money',
      header: l10n.sectionMoney,
      description: l10n.moreMoneyDesc,
      icon: Icons.account_balance_wallet_outlined,
      tabCategory: MoreTabCategory.finance,
      items: [
        MoreItemConfig(
          title: l10n.moreAccounts,
          subtitle: l10n.moreCoreAccountsSub,
          icon: Icons.account_balance_wallet_outlined,
          destination: (_) => const AccountsScreen(),
        ),
        MoreItemConfig(
          title: l10n.moreLoansAndDebts,
          icon: Icons.handshake_outlined,
          destination: (_) => const DebtsScreen(),
        ),
        MoreItemConfig(
          title: l10n.moreFulizaOverdraft,
          icon: Icons.sync_problem_rounded,
          destination: (_) => const FulizaScreen(),
        ),
        MoreItemConfig(
          title: l10n.moreBridgeCharges,
          subtitle: l10n.moreBridgeChargesSub,
          icon: Icons.account_balance_outlined,
          destination: (_) => const BridgeChargesScreen(),
        ),
      ],
    ),
    MoreSectionConfig(
      id: 'planning',
      header: l10n.moreSectionPlanning,
      description: l10n.morePlanningDesc,
      icon: Icons.auto_graph_rounded,
      tabCategory: MoreTabCategory.finance,
      items: [
        MoreItemConfig(
          title: l10n.moreRecurringBills,
          icon: Icons.repeat,
          destination: (_) => const RecurringScreen(),
        ),
        MoreItemConfig(
          title: l10n.moreSavingsGoals,
          icon: Icons.savings_outlined,
          destination: (_) => const GoalsScreen(),
        ),
        MoreItemConfig(
          title: l10n.moreInsights,
          subtitle: l10n.moreCoreInsightsSub,
          icon: Icons.insights_outlined,
          destination: (_) => const InsightsScreen(),
        ),
      ],
    ),
    MoreSectionConfig(
      id: 'organize',
      header: l10n.sectionOrganize,
      description: l10n.moreOrganizeDesc,
      icon: Icons.tune_rounded,
      tabCategory: MoreTabCategory.system,
      items: [
        MoreItemConfig(
          title: l10n.moreCategories,
          icon: Icons.category_outlined,
          destination: (_) => const CategoriesScreen(),
        ),
        MoreItemConfig(
          title: l10n.paybillDirectoryTitle,
          subtitle: l10n.morePaybillDirectorySub,
          icon: Icons.storefront_outlined,
          destination: (_) => const PaybillDirectoryScreen(),
        ),
        if (edition.supportsSmsInbox)
          MoreItemConfig(
            title: l10n.smsInboxTitle,
            subtitle: l10n.moreSmsInboxSub,
            icon: Icons.sms_outlined,
            badge: l10n.editionFullBadge,
            destination: (_) => const SmsInboxScreen(),
          ),
      ],
    ),
    MoreSectionConfig(
      id: 'app',
      header: l10n.sectionApp,
      description: l10n.moreAppDesc,
      icon: Icons.shield_outlined,
      tabCategory: MoreTabCategory.system,
      items: [
        MoreItemConfig(
          title: l10n.dailyReminderTitle,
          subtitle: formatDailyReminderSubtitle(context, dailyReminder, l10n),
          badge: reminderBadge,
          icon: Icons.notifications_active_outlined,
          onTap: () => showDailyReminderSheet(context, ref),
        ),
        MoreItemConfig(
          title: l10n.moreExportBackup,
          subtitle: l10n.moreCoreBackupSub,
          icon: Icons.import_export_outlined,
          destination: (_) => DataPortabilityScreen(
            db: ref.read(dbProvider),
            onBackupCompleted: () =>
                ref.read(backupReminderProvider.notifier).markBackedUp(),
          ),
        ),
        MoreItemConfig(
          title: l10n.moreSettings,
          subtitle: l10n.moreCoreSettingsSub,
          icon: Icons.settings_outlined,
          destination: (_) => const SettingsScreen(),
        ),
        MoreItemConfig(
          title: l10n.moreAppTutorial,
          subtitle: l10n.moreAppTutorialSub,
          icon: Icons.school_outlined,
          destination: (_) => const AppTutorialScreen(),
        ),
      ],
    ),
  ];
}

class MoreScreen extends ConsumerStatefulWidget {
  const MoreScreen({super.key});

  @override
  ConsumerState<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends ConsumerState<MoreScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  MoreTabCategory _selectedTab = MoreTabCategory.all;
  final Set<String> _expandedSectionIds = {'money'};

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      final text = _searchCtrl.text.trim().toLowerCase();
      if (text != _query) {
        setState(() => _query = text);
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _push(WidgetBuilder builder) {
    HapticFeedback.selectionClick();
    Navigator.push(context, MaterialPageRoute(builder: builder));
  }

  void _selectTab(MoreTabCategory tab, List<MoreSectionConfig> allSections) {
    if (tab == _selectedTab) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selectedTab = tab;
      final tabSections = tab == MoreTabCategory.all
          ? allSections
          : allSections.where((s) => s.tabCategory == tab).toList();
      final anyExpanded =
          tabSections.any((s) => _expandedSectionIds.contains(s.id));
      if (!anyExpanded && tabSections.isNotEmpty) {
        _expandedSectionIds.add(tabSections.first.id);
      }
    });
  }

  void _toggleSection(String sectionId) {
    HapticFeedback.selectionClick();
    setState(() {
      if (!_expandedSectionIds.remove(sectionId)) {
        _expandedSectionIds.add(sectionId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final dailyReminder = ref.watch(dailyReminderProvider);
    final edition = ref.watch(appEditionProvider);
    final allSections = buildMoreSections(
      context,
      ref,
      l10n,
      dailyReminder,
      edition: edition,
    );
    final isSearching = _query.isNotEmpty;

    final List<MoreSectionConfig> visibleSections;
    if (isSearching) {
      visibleSections = allSections
          .map((section) {
            final headerMatch = section.header.toLowerCase().contains(_query);
            final matchingItems = headerMatch
                ? section.items
                : section.items.where((item) {
                    final titleMatch =
                        item.title.toLowerCase().contains(_query);
                    final subMatch =
                        item.subtitle?.toLowerCase().contains(_query) ?? false;
                    return titleMatch || subMatch;
                  }).toList();
            return MoreSectionConfig(
              id: section.id,
              header: section.header,
              description: section.description,
              icon: section.icon,
              tabCategory: section.tabCategory,
              items: matchingItems,
            );
          })
          .where((section) => section.items.isNotEmpty)
          .toList();
    } else if (_selectedTab == MoreTabCategory.all) {
      visibleSections = allSections;
    } else {
      visibleSections = allSections
          .where((section) => section.tabCategory == _selectedTab)
          .toList();
    }

    final allVisibleExpanded = visibleSections.isNotEmpty &&
        visibleSections.every((s) => _expandedSectionIds.contains(s.id));

    final coreItems = <MoreCoreItemConfig>[
      MoreCoreItemConfig(
        title: l10n.moreAccounts,
        subtitle: l10n.moreCoreAccountsSub,
        icon: Icons.account_balance_wallet_outlined,
        accentColor: theme.colorScheme.primary,
        onTap: () => _push((_) => const AccountsScreen()),
      ),
      MoreCoreItemConfig(
        title: l10n.moreInsights,
        subtitle: l10n.moreCoreInsightsSub,
        icon: Icons.insights_outlined,
        accentColor: theme.colorScheme.secondary,
        onTap: () => _push((_) => const InsightsScreen()),
      ),
      MoreCoreItemConfig(
        title: l10n.moreExportBackup,
        subtitle: l10n.moreCoreBackupSub,
        icon: Icons.import_export_outlined,
        accentColor: theme.colorScheme.tertiary,
        onTap: () => _push(
          (_) => DataPortabilityScreen(
            db: ref.read(dbProvider),
            onBackupCompleted: () =>
                ref.read(backupReminderProvider.notifier).markBackedUp(),
          ),
        ),
      ),
      MoreCoreItemConfig(
        title: l10n.moreSettings,
        subtitle: l10n.moreCoreSettingsSub,
        icon: Icons.settings_outlined,
        accentColor: theme.colorScheme.primary,
        onTap: () => _push((_) => const SettingsScreen()),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.moreTitle),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SearchBar(
              controller: _searchCtrl,
              hintText: l10n.searchFeaturesHint,
              leading: const Icon(Icons.search),
              trailing: [
                if (isSearching)
                  IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => _searchCtrl.clear(),
                  ),
              ],
              elevation: const WidgetStatePropertyAll(0),
              backgroundColor: WidgetStatePropertyAll(
                theme.colorScheme.surfaceContainerHighest,
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                if (!isSearching) ...[
                  const BackupReminderBanner(
                    padding: EdgeInsets.only(bottom: 10),
                  ),
                  _SectionLabelRow(label: l10n.moreSectionCore.toUpperCase()),
                  const SizedBox(height: 8),
                  _CoreBentoGrid(items: coreItems),
                  const SizedBox(height: 12),
                  _DailyReminderQuickCard(
                    settings: dailyReminder,
                    onTap: () => showDailyReminderSheet(context, ref),
                    onToggle: (value) async {
                      HapticFeedback.selectionClick();
                      await ref
                          .read(dailyReminderProvider.notifier)
                          .setEnabled(value);
                      await syncDailyReminderNow(
                        ref,
                        l10n,
                        requestPermission: value,
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _SectionLabelRow(
                          label: l10n.moreSectionCategories.toUpperCase(),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                        ),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            if (allVisibleExpanded) {
                              for (final s in visibleSections) {
                                _expandedSectionIds.remove(s.id);
                              }
                            } else {
                              for (final s in visibleSections) {
                                _expandedSectionIds.add(s.id);
                              }
                            }
                          });
                        },
                        icon: Icon(
                          allVisibleExpanded
                              ? Icons.unfold_less_rounded
                              : Icons.unfold_more_rounded,
                          size: 18,
                        ),
                        label: Text(
                          allVisibleExpanded
                              ? l10n.moreFoldAll
                              : l10n.moreExpandAll,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _CategoryTabBar(
                    selected: _selectedTab,
                    onSelected: (tab) => _selectTab(tab, allSections),
                    labels: {
                      MoreTabCategory.all: l10n.moreTabAll,
                      MoreTabCategory.finance: l10n.moreTabFinance,
                      MoreTabCategory.system: l10n.moreTabToolsApp,
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                if (visibleSections.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Center(
                      child: Text(
                        l10n.noMatchingFeatures,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                else
                  for (final section in visibleSections) ...[
                    _AccordionCategoryCard(
                      section: section,
                      isExpanded: isSearching ||
                          _expandedSectionIds.contains(section.id),
                      onToggleHeader: () => _toggleSection(section.id),
                      onTapItem: (item) {
                        HapticFeedback.selectionClick();
                        if (item.onTap != null) {
                          item.onTap!();
                        } else if (item.destination != null) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (ctx) => item.destination!(ctx),
                            ),
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabelRow extends StatelessWidget {
  final String label;

  const _SectionLabelRow({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _CoreBentoGrid extends StatelessWidget {
  final List<MoreCoreItemConfig> items;

  const _CoreBentoGrid({required this.items});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _CoreBentoCard(item: items[0])),
            const SizedBox(width: 10),
            Expanded(child: _CoreBentoCard(item: items[1])),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _CoreBentoCard(item: items[2])),
            const SizedBox(width: 10),
            Expanded(child: _CoreBentoCard(item: items[3])),
          ],
        ),
      ],
    );
  }
}

class _CoreBentoCard extends StatelessWidget {
  final MoreCoreItemConfig item;

  const _CoreBentoCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: item.onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: item.accentColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      item.icon,
                      size: 19,
                      color: item.accentColor,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 13,
                    color: theme.colorScheme.onSurfaceVariant
                        .withValues(alpha: 0.7),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyReminderQuickCard extends StatelessWidget {
  final DailyReminderSettings settings;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;

  const _DailyReminderQuickCard({
    required this.settings,
    required this.onTap,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final subtitle = formatDailyReminderSubtitle(context, settings, l10n);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: settings.enabled
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.28)
          : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: settings.enabled
                      ? theme.colorScheme.primary.withValues(alpha: 0.16)
                      : theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  settings.enabled
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_none_rounded,
                  size: 20,
                  color: settings.enabled
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.dailyReminderTitle,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: settings.enabled,
                onChanged: onToggle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryTabBar extends StatelessWidget {
  final MoreTabCategory selected;
  final ValueChanged<MoreTabCategory> onSelected;
  final Map<MoreTabCategory, String> labels;

  const _CategoryTabBar({
    required this.selected,
    required this.onSelected,
    required this.labels,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final category in MoreTabCategory.values)
            Expanded(
              child: _CategoryTabChip(
                label: labels[category]!,
                selected: selected == category,
                onTap: () => onSelected(category),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryTabChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryTabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected ? theme.colorScheme.surface : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      elevation: selected ? 0.5 : 0,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccordionCategoryCard extends StatelessWidget {
  final MoreSectionConfig section;
  final bool isExpanded;
  final VoidCallback onToggleHeader;
  final ValueChanged<MoreItemConfig> onTapItem;

  const _AccordionCategoryCard({
    required this.section,
    required this.isExpanded,
    required this.onToggleHeader,
    required this.onTapItem,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduced = Motion.reduced(context);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            key: ValueKey('more_accordion_${section.id}'),
            onTap: onToggleHeader,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer
                          .withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      section.icon,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                section.header,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${section.items.length}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          section.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: reduced ? Duration.zero : Motion.fast,
                    curve: Motion.emphasized,
                    child: Icon(
                      Icons.expand_more_rounded,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: reduced ? Duration.zero : Motion.fast,
            curve: Motion.emphasized,
            alignment: Alignment.topCenter,
            child: isExpanded
                ? Column(
                    children: [
                      const Divider(height: 1),
                      for (final (idx, item) in section.items.indexed) ...[
                        if (idx > 0)
                          const Divider(
                            height: 1,
                            indent: 64,
                            endIndent: 16,
                          ),
                        ListTile(
                          dense: item.subtitle == null,
                          minVerticalPadding: 8,
                          leading: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer
                                  .withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              item.icon,
                              size: 18,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          title: Text(
                            item.title,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: item.subtitle != null
                              ? Text(
                                  item.subtitle!,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                )
                              : null,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (item.badge != null) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        theme.colorScheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    item.badge!,
                                    style:
                                        theme.textTheme.labelSmall?.copyWith(
                                      color:
                                          theme.colorScheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              Icon(
                                Icons.chevron_right_rounded,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                          onTap: () => onTapItem(item),
                        ),
                      ],
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
