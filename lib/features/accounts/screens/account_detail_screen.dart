import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/converters/cents_converter.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/providers/discreet_mode_provider.dart';
import '../../../shared/utils/color_utils.dart';
import '../../../shared/utils/currency_formatter.dart';
import '../../../shared/widgets/motion.dart';
import '../../add_transaction/screens/add_transaction_screen.dart';
import '../../transactions/models/transaction_model.dart';
import '../models/account_model.dart';
import '../models/payment_provider.dart';
import '../providers/account_providers.dart';
import '../providers/mpesa_balance_sync_provider.dart';
import '../widgets/account_brand_badge.dart';
import '../widgets/add_account_dialog.dart';
import '../widgets/provider_picker_sheet.dart';

class AccountDetailScreen extends ConsumerWidget {
  final AccountWithBalance account;

  const AccountDetailScreen({super.key, required this.account});

  String _formatDate(DateTime dt, AppLocalizations l10n) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final txDate = DateTime(dt.year, dt.month, dt.day);
    if (txDate == today) return l10n.today;
    if (txDate == today.subtract(const Duration(days: 1))) {
      return l10n.yesterday;
    }
    return DateFormat('EEE, d MMM yyyy').format(dt);
  }

  Widget _buildLeadingIcon(ThemeData theme, String type) {
    final (IconData icon, Color bg, Color fg) = switch (type) {
      'income' => (
          Icons.arrow_downward_rounded,
          theme.colorScheme.primaryContainer,
          theme.colorScheme.primary
        ),
      'transfer' => (
          Icons.swap_horiz_rounded,
          theme.colorScheme.tertiaryContainer,
          theme.colorScheme.tertiary
        ),
      _ => (
          Icons.arrow_upward_rounded,
          theme.colorScheme.errorContainer,
          theme.colorScheme.error
        ),
    };
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: fg, size: 20),
    );
  }

  Future<void> _showEditDialog(
    BuildContext context,
    AccountWithBalance currentAccount,
  ) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => _EditAccountDialog(
        account: currentAccount,
        colorOptions: accountColorOptions,
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    AccountWithBalance currentAccount,
  ) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteAccountTitle),
        content: Text(l10n.deleteAccountConfirm(currentAccount.name)),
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
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      try {
        await ref.read(accountRepositoryProvider).deleteAccount(currentAccount.id);
        if (!context.mounted) return;
        Navigator.of(context).pop();
      } on StateError catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _adjustBalance(
    BuildContext context,
    AccountWithBalance currentAccount,
    double currentBalance, {
    double? initialTargetBalance,
  }) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => _AdjustBalanceDialog(
        accountId: currentAccount.id,
        currentBalance: currentBalance,
        initialTargetBalance: initialTargetBalance,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final allAccounts =
        ref.watch(allAccountsWithBalanceProvider).asData?.value ?? const [];
    final currentAccount =
        allAccounts.where((a) => a.id == account.id).firstOrNull ?? account;
    final txnsAsync = ref.watch(accountTransactionsProvider(currentAccount.id));
    final discreet = ref.watch(discreetModeProvider);
    final gradientColors = accountCardGradientColors(currentAccount);
    final provider = PaymentProviders.resolve(
      icon: currentAccount.icon,
      name: currentAccount.name,
      type: currentAccount.type,
    );
    final isMpesaAccount = provider?.id == PaymentProviders.mpesa.id ||
        currentAccount.type == 'mpesa';
    final isAirtelAccount = provider?.id == PaymentProviders.airtel.id ||
        currentAccount.type == 'airtel';
    final syncState = isAirtelAccount
        ? ref.watch(airtelBalanceSyncProvider)
        : (isMpesaAccount ? ref.watch(mpesaBalanceSyncProvider) : null);
    final subtitle = provider?.subtitle ?? currentAccount.type.toUpperCase();

    return Scaffold(
      appBar: AppBar(
        title: Text(currentAccount.name),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              switch (v) {
                case 'edit':
                  await _showEditDialog(context, currentAccount);
                case 'default':
                  await ref
                      .read(accountRepositoryProvider)
                      .setDefault(currentAccount.id);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        l10n.accountSetAsDefault(currentAccount.name),
                      ),
                    ),
                  );
                case 'archive':
                  final nextArchived = !currentAccount.isArchived;
                  await ref
                      .read(accountRepositoryProvider)
                      .archiveAccount(currentAccount.id, archive: nextArchived);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        nextArchived
                            ? l10n.accountArchived(currentAccount.name)
                            : l10n.accountUnarchived(currentAccount.name),
                      ),
                    ),
                  );
                  if (nextArchived) {
                    Navigator.pop(context);
                  }
                case 'delete':
                  await _confirmDelete(context, ref, currentAccount);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: Text(l10n.edit),
                  dense: true,
                ),
              ),
              if (!currentAccount.isDefault)
                PopupMenuItem(
                  value: 'default',
                  child: ListTile(
                    leading: const Icon(Icons.star_outline),
                    title: Text(l10n.setAsDefault),
                    dense: true,
                  ),
                ),
              PopupMenuItem(
                value: 'archive',
                child: ListTile(
                  leading: Icon(
                    currentAccount.isArchived
                        ? Icons.unarchive_outlined
                        : Icons.archive_outlined,
                  ),
                  title: Text(
                    currentAccount.isArchived ? l10n.unarchive : l10n.archive,
                  ),
                  dense: true,
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: ListTile(
                  leading: Icon(
                    Icons.delete_outline,
                    color: theme.colorScheme.error,
                  ),
                  title: Text(
                    l10n.delete,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  dense: true,
                ),
              ),
            ],
          ),
        ],
      ),
      body: txnsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(l10n.errorLabel('$e'))),
        data: (rawTxns) {
          final balance = currentAccount.balance;
          final txns = rawTxns.map((t) => t.toModel()).toList();

          final Map<String, List<TransactionModel>> grouped = {};
          for (final t in txns) {
            grouped.putIfAbsent(_formatDate(t.transactionDate, l10n), () => []).add(t);
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              // Header hero card
              FadeSlideIn(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: gradientColors,
                        ),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            right: -30,
                            top: -30,
                            child: Container(
                              width: 140,
                              height: 140,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(22),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: Colors.white24,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: AccountBrandBadge.fromAccount(
                                        currentAccount,
                                        size: 44,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          currentAccount.name,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 18,
                                          ),
                                        ),
                                        Text(
                                          subtitle,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11,
                                            letterSpacing: 0.4,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const Spacer(),
                                    if (currentAccount.isDefault)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white24,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          l10n.defaultLabel,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  l10n.balanceLabel.toUpperCase(),
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.75),
                                    fontSize: 11,
                                    letterSpacing: 1.0,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: discreet
                                      ? Text(
                                          CurrencyFormatter.formatAmount(
                                            balance,
                                            hidden: true,
                                            currency: account.currency,
                                          ),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 32,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: -0.5,
                                          ),
                                        )
                                      : AnimatedAmount(
                                          value: balance,
                                          format: (v) =>
                                              CurrencyFormatter.format(
                                            v,
                                            currency: account.currency,
                                          ),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 32,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: -0.5,
                                          ),
                                        ),
                                ),
                                const SizedBox(height: 14),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    style: TextButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.16),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 8),
                                    ),
                                    onPressed: () => _adjustBalance(
                                        context, currentAccount, balance),
                                    icon:
                                        const Icon(Icons.tune_rounded, size: 16),
                                    label: Text(l10n.adjustBalance),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              if (syncState != null &&
                  syncState.driftCentsFor(balance) != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Card(
                    color: theme.colorScheme.tertiaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.sync_problem_outlined,
                                color: theme.colorScheme.onTertiaryContainer,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isAirtelAccount
                                      ? l10n.airtelDriftTitle
                                      : l10n.mpesaDriftTitle,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color:
                                        theme.colorScheme.onTertiaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isAirtelAccount
                                ? l10n.airtelDriftBody(
                                    CurrencyFormatter.formatAmount(
                                      syncState.parsedBalance!,
                                      hidden: discreet,
                                    ),
                                    CurrencyFormatter.formatAmount(
                                      balance,
                                      hidden: discreet,
                                    ),
                                    CurrencyFormatter.formatAmount(
                                      CentsConverter.fromCents(
                                        syncState.driftCentsFor(balance)!.abs(),
                                      ),
                                      hidden: discreet,
                                    ),
                                  )
                                : l10n.mpesaDriftBody(
                                    CurrencyFormatter.formatAmount(
                                      syncState.parsedBalance!,
                                      hidden: discreet,
                                    ),
                                    CurrencyFormatter.formatAmount(
                                      balance,
                                      hidden: discreet,
                                    ),
                                    CurrencyFormatter.formatAmount(
                                      CentsConverter.fromCents(
                                        syncState.driftCentsFor(balance)!.abs(),
                                      ),
                                      hidden: discreet,
                                    ),
                                  ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onTertiaryContainer,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: () => (isAirtelAccount
                                        ? ref.read(
                                            airtelBalanceSyncProvider.notifier,
                                          )
                                        : ref.read(
                                            mpesaBalanceSyncProvider.notifier,
                                          ))
                                    .dismissCurrentDrift(),
                                child: Text(l10n.dismiss),
                              ),
                              const SizedBox(width: 8),
                              FilledButton.tonal(
                                onPressed: () => _adjustBalance(
                                  context,
                                  currentAccount,
                                  balance,
                                  initialTargetBalance: syncState.parsedBalance,
                                ),
                                child: Text(l10n.mpesaDriftReconcile),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // Transactions header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(
                  children: [
                    Text(l10n.transactionsTitle,
                        style: theme.textTheme.titleMedium),
                    const Spacer(),
                    Text(
                      l10n.totalCount(txns.length),
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),

              if (txns.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(48),
                  child: Column(
                    children: [
                      Icon(
                        Icons.receipt_long_outlined,
                        size: 48,
                        color: theme.colorScheme.outline,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.noTransactionsYet,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                )
              else
                for (final entry in grouped.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: Text(
                      entry.key,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  for (final txn in entry.value)
                    Builder(
                      builder: (context) {
                        final isIncoming = txn.type == 'income' ||
                            (txn.type == 'transfer' &&
                                txn.toAccountId == currentAccount.id);
                        return ListTile(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  AddTransactionScreen(transactionToEdit: txn),
                            ),
                          ),
                          leading: _buildLeadingIcon(theme, txn.type),
                          title: Text(
                            txn.header,
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            txn.description.isNotEmpty
                                ? txn.description
                                : (txn.mpesaRef ?? ''),
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Text(
                            '${isIncoming ? '+' : '-'}${CurrencyFormatter.format(txn.amount, currency: account.currency)}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: isIncoming
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.error,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _EditAccountDialog extends ConsumerStatefulWidget {
  final AccountWithBalance account;
  final Map<String, String> colorOptions;

  const _EditAccountDialog({
    required this.account,
    required this.colorOptions,
  });

  @override
  ConsumerState<_EditAccountDialog> createState() => _EditAccountDialogState();
}

class _EditAccountDialogState extends ConsumerState<_EditAccountDialog> {
  static const _validTypes = accountTypeOptions;

  late final TextEditingController _nameCtrl =
      TextEditingController(text: widget.account.name);
  late PaymentProvider? _selectedProvider = PaymentProviders.resolve(
    icon: widget.account.icon,
    name: widget.account.name,
    type: widget.account.type,
  );
  late String _selectedIcon = widget.account.icon;
  late String _selectedType =
      _validTypes.contains(widget.account.type.toLowerCase())
          ? widget.account.type.toLowerCase()
          : 'other';
  late String _selectedColor = widget.account.colorHex.isNotEmpty
      ? widget.account.colorHex
      : widget.colorOptions.keys.first;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _changeProvider() async {
    final picked = await showProviderPickerSheet(
      context,
      initialGroup: PaymentProviderGroup.bank,
    );
    if (!mounted || picked == null) return;
    final prevName = _selectedProvider?.name;
    setState(() {
      switch (picked) {
        case PickedProvider(:final provider):
          _selectedProvider = provider;
          if (_nameCtrl.text.trim().isEmpty ||
              _nameCtrl.text == prevName ||
              _nameCtrl.text.trim().toLowerCase() == 'bank') {
            _nameCtrl.text = provider.name;
          }
          _selectedType = provider.type;
          _selectedColor = provider.primaryColorHex;
          _selectedIcon = provider.id;
        case PickedCustom():
          _selectedProvider = null;
          _selectedIcon = 'account_balance_wallet';
          if (!widget.colorOptions.containsKey(_selectedColor)) {
            _selectedColor = widget.colorOptions.keys.first;
          }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorMap = <String, String>{
      ...widget.colorOptions,
      if (!widget.colorOptions.containsKey(_selectedColor))
        _selectedColor: _selectedProvider?.name ?? _selectedColor,
    };

    return AlertDialog(
      title: Text(l10n.editAccount),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _changeProvider,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: l10n.accountProviderLabel,
                  border: const OutlineInputBorder(),
                  isDense: true,
                  suffixIcon: const Icon(Icons.expand_more_rounded),
                ),
                child: Row(
                  children: [
                    AccountBrandBadge(
                      icon: _selectedIcon,
                      name: _nameCtrl.text.trim(),
                      type: _selectedType,
                      colorHex: _selectedColor,
                      size: 24,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _selectedProvider?.name ?? l10n.customAccount,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: l10n.name,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              decoration: InputDecoration(
                labelText: l10n.type,
                border: const OutlineInputBorder(),
              ),
              initialValue: _selectedType,
              items: _validTypes
                  .map(
                    (t) => DropdownMenuItem(
                      value: t,
                      child: Text(t.toUpperCase()),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedType = v);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              decoration: InputDecoration(
                labelText: l10n.colorLabel,
                border: const OutlineInputBorder(),
              ),
              initialValue: _selectedColor,
              items: colorMap.entries
                  .map(
                    (e) => DropdownMenuItem(
                      value: e.key,
                      child: Row(
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              color: parseHexColor(e.key),
                              shape: BoxShape.circle,
                            ),
                          ),
                          Text(e.value),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedColor = v);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _submit,
          child: Text(l10n.save),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    if (_nameCtrl.text.trim().isEmpty) return;
    setState(() => _isSaving = true);
    await ref.read(accountRepositoryProvider).updateAccount(
          AccountsCompanion(
            id: Value(widget.account.id),
            name: Value(_nameCtrl.text.trim()),
            type: Value(_selectedType),
            colorHex: Value(_selectedColor),
            icon: Value(_selectedIcon),
          ),
        );
    if (mounted) Navigator.pop(context, true);
  }
}

class _AdjustBalanceDialog extends ConsumerStatefulWidget {
  final int accountId;
  final double currentBalance;
  final double? initialTargetBalance;

  const _AdjustBalanceDialog({
    required this.accountId,
    required this.currentBalance,
    this.initialTargetBalance,
  });

  @override
  ConsumerState<_AdjustBalanceDialog> createState() =>
      _AdjustBalanceDialogState();
}

class _AdjustBalanceDialogState extends ConsumerState<_AdjustBalanceDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _ctrl = TextEditingController(
    text: (widget.initialTargetBalance ?? widget.currentBalance)
        .toStringAsFixed(2),
  );
  bool _isSaving = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.adjustBalance),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: l10n.newBalance,
            border: const OutlineInputBorder(),
          ),
          validator: (v) {
            final parsed =
                double.tryParse((v ?? '').replaceAll(',', '').trim());
            if (parsed == null || !parsed.isFinite) {
              return l10n.errorValidNumberShort;
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _submit,
          child: Text(l10n.update),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final newBal = double.parse(_ctrl.text.replaceAll(',', '').trim());
    setState(() => _isSaving = true);
    await ref.read(accountRepositoryProvider).correctBalance(
          accountId: widget.accountId,
          currentBalance: widget.currentBalance,
          targetBalance: newBal,
        );
    if (mounted) Navigator.pop(context, true);
  }
}
