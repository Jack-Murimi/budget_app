import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/reminder_notification_service.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets/motion.dart';
import 'daily_reminder_provider.dart';

String formatDailyReminderSubtitle(
  BuildContext context,
  DailyReminderSettings settings,
  AppLocalizations l10n,
) {
  if (!settings.enabled) return l10n.dailyReminderStatusOff;
  final formatted = MaterialLocalizations.of(context).formatTimeOfDay(
    settings.timeOfDay,
  );
  return settings.smartSkipIfLoggedToday
      ? l10n.dailyReminderStatusOnSmart(formatted)
      : l10n.dailyReminderStatusOn(formatted);
}

Future<void> showDailyReminderSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _DailyReminderSheetBody(),
  );
}

class _DailyReminderSheetBody extends ConsumerStatefulWidget {
  const _DailyReminderSheetBody();

  @override
  ConsumerState<_DailyReminderSheetBody> createState() =>
      _DailyReminderSheetBodyState();
}

class _DailyReminderSheetBodyState
    extends ConsumerState<_DailyReminderSheetBody> {
  static const _presets = <(int, int)>[
    (13, 0),
    (18, 0),
    (20, 0),
    (21, 30),
  ];

  bool _testSent = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final settings = ref.watch(dailyReminderProvider);
    final matL10n = MaterialLocalizations.of(context);
    final reduced = Motion.reduced(context);
    final timeText = matL10n.formatTimeOfDay(settings.timeOfDay);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer
                        .withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.notifications_active_outlined,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.dailyReminderTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.dailyReminderSheetDesc,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              margin: EdgeInsets.zero,
              child: SwitchListTile(
                value: settings.enabled,
                secondary: Icon(
                  settings.enabled
                      ? Icons.alarm_on_rounded
                      : Icons.alarm_off_rounded,
                  color: settings.enabled
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                title: Text(
                  l10n.dailyReminderEnableLabel,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onChanged: (value) async {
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
            ),
            AnimatedSize(
              duration: reduced ? Duration.zero : Motion.fast,
              curve: Motion.emphasized,
              child: settings.enabled
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 12),
                        Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.schedule_rounded,
                                      size: 20,
                                      color: theme.colorScheme.primary,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            l10n.dailyReminderTimeLabel,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: theme
                                                  .colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                          Text(
                                            timeText,
                                            style: theme.textTheme.titleMedium
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    FilledButton.tonal(
                                      onPressed: () async {
                                        final picked = await showTimePicker(
                                          context: context,
                                          initialTime: settings.timeOfDay,
                                        );
                                        if (picked == null || !mounted) return;
                                        HapticFeedback.selectionClick();
                                        await ref
                                            .read(
                                                dailyReminderProvider.notifier)
                                            .setTime(
                                              picked.hour,
                                              picked.minute,
                                            );
                                        await syncDailyReminderNow(
                                          ref,
                                          l10n,
                                        );
                                      },
                                      child: Text(l10n.dailyReminderChangeTime),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final (h, m) in _presets)
                                      ChoiceChip(
                                        label: Text(
                                          matL10n.formatTimeOfDay(
                                            TimeOfDay(hour: h, minute: m),
                                          ),
                                        ),
                                        selected: settings.hour == h &&
                                            settings.minute == m,
                                        onSelected: (_) async {
                                          HapticFeedback.selectionClick();
                                          await ref
                                              .read(dailyReminderProvider
                                                  .notifier)
                                              .setTime(h, m);
                                          await syncDailyReminderNow(
                                            ref,
                                            l10n,
                                          );
                                        },
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Card(
                          margin: EdgeInsets.zero,
                          child: SwitchListTile(
                            value: settings.smartSkipIfLoggedToday,
                            secondary: Icon(
                              Icons.auto_awesome_outlined,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(l10n.dailyReminderSmartSkipTitle),
                            subtitle: Text(l10n.dailyReminderSmartSkipSub),
                            onChanged: (value) async {
                              HapticFeedback.selectionClick();
                              await ref
                                  .read(dailyReminderProvider.notifier)
                                  .setSmartSkip(value);
                              await syncDailyReminderNow(ref, l10n);
                            },
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.bolt_rounded,
                                size: 18,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  l10n.dailyReminderActionHint,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              HapticFeedback.selectionClick();
                              await ref
                                  .read(reminderNotificationServiceProvider)
                                  .sendTestDailyReminder(
                                    title: l10n.dailyReminderNotifTitle,
                                    body: l10n.dailyReminderNotifBody,
                                    addActionLabel: l10n.dailyReminderActionAdd,
                                    pasteActionLabel:
                                        l10n.dailyReminderActionPaste,
                                  );
                              if (!mounted) return;
                              setState(() => _testSent = true);
                              ScaffoldMessenger.of(this.context)
                                ..clearSnackBars()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(l10n.dailyReminderTestSent),
                                  ),
                                );
                            },
                            icon: const Icon(Icons.send_outlined, size: 18),
                            label: Text(
                              _testSent
                                  ? l10n.dailyReminderTestSent
                                  : l10n.dailyReminderSendTest,
                            ),
                          ),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
