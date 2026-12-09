import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/converters/cents_converter.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/providers/discreet_mode_provider.dart';
import '../../../shared/utils/currency_formatter.dart';
import '../../../shared/utils/date_formatter.dart';
import '../../categories/providers/category_providers.dart';
import '../../categories/widgets/category_picker.dart';
import '../models/transaction_model.dart';
import '../providers/payee_category_providers.dart';
import '../providers/transaction_providers.dart';

class PaybillDirectoryEntry {
  final String name;
  final String account;
  final int usageCount;
  final double totalAmount;
  final DateTime lastUsed;
  final int? learnedCategoryId;

  const PaybillDirectoryEntry({
    required this.name,
    required this.account,
    required this.usageCount,
    required this.totalAmount,
    required this.lastUsed,
    this.learnedCategoryId,
  });
}

class PaybillDirectoryScreen extends ConsumerStatefulWidget {
  const PaybillDirectoryScreen({super.key});

  @override
  ConsumerState<PaybillDirectoryScreen> createState() =>
      _PaybillDirectoryScreenState();
}

class _PaybillDirectoryScreenState
    extends ConsumerState<PaybillDirectoryScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<PaybillDirectoryEntry> _buildEntries(
    List<TransactionModel> txns,
    Map<String, int> ruleCategoryByPattern,
  ) {
    final grouped = <String, _EntryAcc>{};

    for (final t in txns) {
      final account = t.counterpartyAccount.trim();
      if (account.isEmpty) continue;
      final name = (t.counterpartyName.trim().isNotEmpty
              ? t.counterpartyName.trim()
              : t.header.trim())
          .trim();
      if (name.toLowerCase() == 'reversal') continue;

      final key = '${name.toLowerCase()}::${account.toLowerCase()}';
      final acc = grouped.putIfAbsent(
        key,
        () => _EntryAcc(
          name: name,
          account: account,
          lastUsed: t.transactionDate,
        ),
      );
      acc.usageCount++;
      acc.totalCents += CentsConverter.toCents(t.amount);
      if (t.transactionDate.isAfter(acc.lastUsed)) {
        acc.lastUsed = t.transactionDate;
      }
    }

    final entries = <PaybillDirectoryEntry>[];
    for (final entry in grouped.entries) {
      final acc = entry.value;
      final plainKey = acc.name.toLowerCase();
      final catId =
          ruleCategoryByPattern[entry.key] ?? ruleCategoryByPattern[plainKey];
      entries.add(
        PaybillDirectoryEntry(
          name: acc.name,
          account: acc.account,
          usageCount: acc.usageCount,
          totalAmount: CentsConverter.fromCents(acc.totalCents),
          lastUsed: acc.lastUsed,
          learnedCategoryId: catId,
        ),
      );
    }

    entries.sort((a, b) {
      final countCmp = b.usageCount.compareTo(a.usageCount);
      if (countCmp != 0) return countCmp;
      return b.lastUsed.compareTo(a.lastUsed);
    });
    return entries;
  }

  Future<void> _copyAccount(String account) async {
    await Clipboard.setData(ClipboardData(text: account));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(context.l10n.copiedAccountNumber(account)),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _assignCategory(PaybillDirectoryEntry entry) async {
    final picked = await showCategoryPicker(context);
    if (!mounted || picked == null) return;
    await ref.read(payeeCategoryRepositoryProvider).learn(
          entry.name,
          picked.id,
          account: entry.account,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.paybillDefaultCategorySaved(entry.name, picked.name),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final txnsAsync = ref.watch(allTransactionsProvider);
    final rules = ref.watch(payeeCategoryRulesProvider).valueOrNull ?? const [];
    final categoriesById = ref.watch(categoriesByIdProvider);
    final discreet = ref.watch(discreetModeProvider);

    final ruleMap = <String, int>{
      for (final r in rules) r.payeePattern: r.categoryId,
    };

    return Scaffold(
      appBar: AppBar(title: Text(l10n.paybillDirectoryTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SearchBar(
              controller: _searchCtrl,
              hintText: l10n.paybillDirectorySearchHint,
              leading: const Icon(Icons.search_rounded),
              trailing: [
                if (_query.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.clear_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _query = '');
                    },
                  ),
              ],
              elevation: const WidgetStatePropertyAll(0),
              backgroundColor: WidgetStatePropertyAll(
                theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
              ),
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: txnsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(l10n.errorLabel('$e'))),
              data: (txns) {
                final allEntries = _buildEntries(txns, ruleMap);
                final filtered = _query.isEmpty
                    ? allEntries
                    : allEntries
                        .where(
                          (e) =>
                              e.name.toLowerCase().contains(_query) ||
                              e.account.toLowerCase().contains(_query),
                        )
                        .toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.receipt_long_outlined,
                            size: 56,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.paybillDirectoryEmptyTitle,
                            style: theme.textTheme.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.paybillDirectoryEmptyDesc,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final entry = filtered[i];
                    final cat = entry.learnedCategoryId == null
                        ? null
                        : categoriesById[entry.learnedCategoryId!];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        title: Text(
                          entry.name,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                              l10n.paybillAccountMeta(
                                entry.account,
                                entry.usageCount,
                                CurrencyFormatter.formatAmount(
                                  entry.totalAmount,
                                  hidden: discreet,
                                ),
                              ),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                ActionChip(
                                  avatar: const Icon(
                                    Icons.category_outlined,
                                    size: 15,
                                  ),
                                  label: Text(
                                    cat?.name ?? l10n.assignCategory,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => _assignCategory(entry),
                                ),
                                Text(
                                  DateFormatter.formatDate(entry.lastUsed),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.copy_rounded),
                          tooltip: l10n.copyAccountTooltip,
                          onPressed: () => _copyAccount(entry.account),
                        ),
                        onTap: () => _assignCategory(entry),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryAcc {
  final String name;
  final String account;
  int usageCount = 0;
  int totalCents = 0;
  DateTime lastUsed;

  _EntryAcc({
    required this.name,
    required this.account,
    required this.lastUsed,
  });
}
