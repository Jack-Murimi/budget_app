import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../l10n/l10n.dart';
import '../../../shared/utils/currency_formatter.dart';
import '../../home/widgets/transaction_list_item.dart';
import '../models/calendar_day_summary.dart';
import '../models/transaction_model.dart';
import '../providers/transaction_providers.dart';

class TransactionsCalendarView extends ConsumerStatefulWidget {
  const TransactionsCalendarView({
    super.key,
    required this.onDeleteTransaction,
  });

  final Future<void> Function(TransactionModel txn) onDeleteTransaction;

  @override
  ConsumerState<TransactionsCalendarView> createState() =>
      _TransactionsCalendarViewState();
}

class _TransactionsCalendarViewState
    extends ConsumerState<TransactionsCalendarView> {
  late DateTime _selectedDay = CalendarAggregator.dayKey(DateTime.now());

  void _shiftMonth(int delta) {
    final current = ref.read(calendarMonthProvider);
    final next = DateTime(current.year, current.month + delta, 1);
    ref.read(calendarMonthProvider.notifier).state = next;
    final now = DateTime.now();
    setState(() {
      if (next.year == now.year && next.month == now.month) {
        _selectedDay = CalendarAggregator.dayKey(now);
      } else {
        _selectedDay = next;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final month = ref.watch(calendarMonthProvider);
    final dataAsync = ref.watch(calendarMonthDataProvider);

    return dataAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (monthData) {
        final daysInMonth =
            DateUtils.getDaysInMonth(month.year, month.month);
        final firstWeekday = DateTime(month.year, month.month, 1).weekday;
        final leadingBlanks = firstWeekday - 1; // Mon = 1 -> 0 blanks
        final totalCells = leadingBlanks + daysInMonth;
        final rowCount = (totalCells / 7).ceil();
        final todayKey = CalendarAggregator.dayKey(DateTime.now());
        final selectedSummary = monthData.days[_selectedDay];

        return Column(
          children: [
            // Month selector + totals strip
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: () => _shiftMonth(-1),
                  ),
                  Expanded(
                    child: Text(
                      DateFormat.yMMMM().format(month),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: () => _shiftMonth(1),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  _MiniStat(
                    label: l10n.income,
                    amount: monthData.totalIncome,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  _MiniStat(
                    label: l10n.expense,
                    amount: monthData.totalExpense,
                    color: theme.colorScheme.error,
                  ),
                  const SizedBox(width: 8),
                  _MiniStat(
                    label: l10n.net,
                    amount: monthData.net,
                    color: monthData.net >= 0
                        ? theme.colorScheme.primary
                        : theme.colorScheme.error,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            // Weekday headers (Mon..Sun, localized)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Builder(
                builder: (context) {
                  final localeTag =
                      Localizations.localeOf(context).toLanguageTag();
                  final weekdayFmt = DateFormat.E(localeTag);
                  return Row(
                    children: [
                      for (var i = 0; i < 7; i++)
                        Expanded(
                          child: Center(
                            child: Text(
                              weekdayFmt
                                  .format(DateTime(2026, 1, 5 + i))
                                  .characters
                                  .first
                                  .toUpperCase(),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 4),
            // Month grid
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                children: [
                  for (var r = 0; r < rowCount; r++)
                    Row(
                      children: [
                        for (var c = 0; c < 7; c++)
                          Expanded(
                            child: Builder(
                              builder: (context) {
                                final idx = r * 7 + c;
                                final dayNum = idx - leadingBlanks + 1;
                                if (dayNum < 1 || dayNum > daysInMonth) {
                                  return const SizedBox(height: 46);
                                }
                                final dayDate = DateTime(
                                  month.year,
                                  month.month,
                                  dayNum,
                                );
                                final summary = monthData.days[dayDate];
                                final isSelected = dayDate == _selectedDay;
                                final isToday = dayDate == todayKey;

                                return InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () =>
                                      setState(() => _selectedDay = dayDate),
                                  child: Container(
                                    height: 46,
                                    margin: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? theme.colorScheme.primaryContainer
                                          : isToday
                                              ? theme.colorScheme
                                                  .surfaceContainerHighest
                                                  .withValues(alpha: 0.6)
                                              : null,
                                      borderRadius: BorderRadius.circular(10),
                                      border: isSelected
                                          ? Border.all(
                                              color: theme.colorScheme.primary,
                                              width: 1.5,
                                            )
                                          : null,
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          '$dayNum',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            fontWeight: isSelected || isToday
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: isSelected
                                                ? theme.colorScheme
                                                    .onPrimaryContainer
                                                : null,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            if ((summary?.incomeCents ?? 0) > 0)
                                              _Dot(
                                                color:
                                                    theme.colorScheme.primary,
                                              ),
                                            if ((summary?.expenseCents ?? 0) >
                                                0)
                                              _Dot(
                                                color: theme.colorScheme.error,
                                              ),
                                            if (summary?.upcomingBills
                                                    .isNotEmpty ==
                                                true)
                                              _Dot(
                                                color:
                                                    theme.colorScheme.tertiary,
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            const Divider(height: 16),
            // Selected day detail header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      DateFormat('EEE, d MMM yyyy').format(_selectedDay),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (selectedSummary != null &&
                      selectedSummary.expenseCents > 0)
                    Text(
                      '-${CurrencyFormatter.formatCompact(selectedSummary.expense)}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: selectedSummary == null || !selectedSummary.hasActivity
                  ? Center(
                      child: Text(
                        l10n.calendarNoActivityForDay,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.only(bottom: 88),
                      children: [
                        if (selectedSummary.upcomingBills.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                            child: Text(
                              l10n.calendarUpcomingBillsSection,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.tertiary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          for (final bill in selectedSummary.upcomingBills)
                            Card(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 3,
                              ),
                              child: ListTile(
                                dense: true,
                                leading: Icon(
                                  Icons.event_repeat_rounded,
                                  color: theme.colorScheme.tertiary,
                                ),
                                title: Text(bill.payee),
                                subtitle: Text(l10n.calendarDueBillBadge),
                                trailing: Text(
                                  CurrencyFormatter.format(bill.amount),
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                        ],
                        if (selectedSummary.transactions.isNotEmpty) ...[
                          if (selectedSummary.upcomingBills.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                              child: Text(
                                l10n.calendarTransactionsSection,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          for (final txn in selectedSummary.transactions)
                            TransactionListItem(
                              transaction: txn,
                              onDelete: () => widget.onDeleteTransaction(txn),
                            ),
                        ],
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final double amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              CurrencyFormatter.formatCompact(amount),
              style: theme.textTheme.labelMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 5,
      height: 5,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
