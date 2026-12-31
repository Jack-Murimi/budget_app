import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/utils/currency_formatter.dart';
import '../../../shared/utils/date_formatter.dart';
import '../../accounts/providers/mpesa_balance_sync_provider.dart';
import '../../add_transaction/screens/add_transaction_screen.dart';
import '../../categories/providers/category_providers.dart';
import '../../categories/widgets/category_picker.dart';
import '../../settings/daily_reminder_provider.dart';
import '../../transactions/models/mpesa_parse_result.dart';
import '../../transactions/services/mpesa_result_handler.dart';
import '../repositories/sms_inbox_repository.dart';
import '../services/sms_inbox_scanner.dart';

enum _SmsWindow { days7, days30, days90, all }

enum _SmsProviderFilter { all, mpesa, airtel }

class _SmsCandidate {
  final SmsParseItem item;
  final BatchPreviewItem preview;
  final bool isImported;
  final bool isDismissed;

  const _SmsCandidate({
    required this.item,
    required this.preview,
    required this.isImported,
    required this.isDismissed,
  });

  String get stableKey => item.stableKey;
  bool get isFulizaEvent => preview.isFulizaEvent;
}

class SmsInboxScreen extends ConsumerStatefulWidget {
  final Future<SmsPermissionStatus> Function()? checkPermission;
  final Future<SmsPermissionStatus> Function()? requestPermission;
  final Future<void> Function()? openSettings;
  final Future<List<RawSms>> Function({DateTime? since})? smsLoader;

  const SmsInboxScreen({
    super.key,
    this.checkPermission,
    this.requestPermission,
    this.openSettings,
    this.smsLoader,
  });

  @override
  ConsumerState<SmsInboxScreen> createState() => _SmsInboxScreenState();
}

class _SmsInboxScreenState extends ConsumerState<SmsInboxScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  SmsPermissionStatus? _permissionStatus;
  bool _checking = true;
  bool _scanning = false;
  bool _importing = false;
  String? _error;

  _SmsWindow _window = _SmsWindow.days30;
  _SmsProviderFilter _providerFilter = _SmsProviderFilter.all;
  bool _showImported = false;
  String _searchQuery = '';

  List<_SmsCandidate> _candidates = const [];
  int _skippedUnparsedCount = 0;

  final Set<String> _selectedKeys = {};
  final Map<String, int?> _categoryOverrides = {};
  final Set<String> _expandedKeys = {};

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      final q = _searchCtrl.text.trim().toLowerCase();
      if (q != _searchQuery) {
        setState(() => _searchQuery = q);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _initialize();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<SmsPermissionStatus> _checkPerm() =>
      widget.checkPermission?.call() ?? SmsInboxScanner.checkPermission();

  Future<SmsPermissionStatus> _requestPerm() =>
      widget.requestPermission?.call() ?? SmsInboxScanner.requestPermission();

  Future<void> _openSettings() =>
      widget.openSettings?.call() ?? SmsInboxScanner.openAppSettings();

  DateTime? _windowStart() {
    final now = DateTime.now();
    return switch (_window) {
      _SmsWindow.days7 => now.subtract(const Duration(days: 7)),
      _SmsWindow.days30 => now.subtract(const Duration(days: 30)),
      _SmsWindow.days90 => now.subtract(const Duration(days: 90)),
      _SmsWindow.all => null,
    };
  }

  Future<void> _initialize() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    final status = await _checkPerm();
    if (!mounted) return;
    setState(() {
      _permissionStatus = status;
      _checking = false;
    });
    if (status == SmsPermissionStatus.granted) {
      await _scan();
    }
  }

  Future<void> _onGrantAndScan() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    final status = await _requestPerm();
    if (!mounted) return;
    setState(() {
      _permissionStatus = status;
      _checking = false;
    });
    if (status == SmsPermissionStatus.granted) {
      await _scan();
    }
  }

  Future<void> _scan({bool clearSelection = false}) async {
    final l10n = context.l10n;
    setState(() {
      _scanning = true;
      _error = null;
      if (clearSelection) {
        _selectedKeys.clear();
      }
    });

    try {
      final since = _windowStart();
      final raw = widget.smsLoader != null
          ? await widget.smsLoader!(since: since)
          : await SmsInboxScanner.readFinancialSms(since: since);
      if (!mounted) return;

      final parsed = SmsInboxScanner.scanAndParse(raw);
      final validItems = <SmsParseItem>[];
      var unparsedCount = 0;
      for (final item in parsed) {
        if (item.result.isValid) {
          validItems.add(item);
        } else {
          unparsedCount++;
        }
      }

      final handler = ref.read(mpesaResultHandlerProvider);
      final smsRepo = ref.read(smsInboxRepositoryProvider);
      final previews = await handler.prepareBatchPreview(
        validItems.map((e) => e.result).toList(),
      );
      final existingState = await smsRepo.getExistingState();
      if (!mounted) return;

      final built = <_SmsCandidate>[];
      for (var i = 0; i < validItems.length; i++) {
        final item = validItems[i];
        final preview = previews[i];
        final alreadyImported =
            preview.isDuplicate || existingState.isAlreadyImported(item);
        final dismissed = !alreadyImported && existingState.isDismissed(item);

        _categoryOverrides.putIfAbsent(
          item.stableKey,
          () => preview.suggestedCategoryId,
        );
        if (alreadyImported) {
          _selectedKeys.remove(item.stableKey);
        }
        built.add(
          _SmsCandidate(
            item: item,
            preview: preview,
            isImported: alreadyImported,
            isDismissed: dismissed,
          ),
        );
      }

      built.sort((a, b) {
        final dtCmp = b.item.result.transactionDate
            .compareTo(a.item.result.transactionDate);
        if (dtCmp != 0) return dtCmp;
        return a.item.confidence.index.compareTo(b.item.confidence.index);
      });

      setState(() {
        _candidates = built;
        _skippedUnparsedCount = unparsedCount;
        _scanning = false;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      if (e.code == 'PERMISSION_DENIED') {
        setState(() {
          _scanning = false;
          _permissionStatus = SmsPermissionStatus.denied;
        });
        return;
      }
      setState(() {
        _scanning = false;
        _error = l10n.smsInboxErrorRead(e.message ?? e.code);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _error = l10n.smsInboxErrorRead('$e');
      });
    }
  }

  List<_SmsCandidate> _visibleCandidates() {
    return _candidates.where((c) {
      if (c.isDismissed) return false;
      if (!_showImported && c.isImported) return false;
      if (_providerFilter == _SmsProviderFilter.mpesa &&
          c.item.result.provider != MobileMoneyProvider.mpesa) {
        return false;
      }
      if (_providerFilter == _SmsProviderFilter.airtel &&
          c.item.result.provider != MobileMoneyProvider.airtel) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final r = c.item.result;
        final matches = r.autoDescription.toLowerCase().contains(_searchQuery) ||
            r.counterpartyName.toLowerCase().contains(_searchQuery) ||
            r.mpesaRef.toLowerCase().contains(_searchQuery) ||
            c.item.raw.body.toLowerCase().contains(_searchQuery) ||
            c.item.raw.address.toLowerCase().contains(_searchQuery);
        if (!matches) return false;
      }
      return true;
    }).toList();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _syncBalancesFromImported(List<MpesaParseResult> results) async {
    for (final provider in MobileMoneyProvider.values) {
      final withBalance = results
          .where((r) => r.provider == provider && r.newBalance > 0)
          .toList()
        ..sort((a, b) => a.transactionDate.compareTo(b.transactionDate));
      if (withBalance.isEmpty) continue;
      final latest = withBalance.last;
      final notifier = provider == MobileMoneyProvider.airtel
          ? ref.read(airtelBalanceSyncProvider.notifier)
          : ref.read(mpesaBalanceSyncProvider.notifier);
      await notifier.recordParsedBalance(
        balance: latest.newBalance,
        at: latest.transactionDate,
        refCode: latest.mpesaRef,
      );
    }
  }

  Future<void> _pickCategory(_SmsCandidate candidate) async {
    final picked = await showCategoryPicker(
      context,
      initialType: candidate.item.result.resolvedTransactionType,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _categoryOverrides[candidate.stableKey] = picked.id;
    });
  }

  Future<void> _importSelected() async {
    if (_importing || _selectedKeys.isEmpty) return;
    final l10n = context.l10n;
    final chosen = _candidates
        .where((c) => !c.isImported && !c.isDismissed && _selectedKeys.contains(c.stableKey))
        .toList();
    if (chosen.isEmpty) return;

    setState(() => _importing = true);
    try {
      final payload = chosen
          .map(
            (c) => (
              result: c.item.result,
              categoryId: _categoryOverrides[c.stableKey],
            ),
          )
          .toList();
      final summary = await ref
          .read(mpesaResultHandlerProvider)
          .bulkImportWithOverrides(payload);
      if (summary.totalImported > 0) {
        await _syncBalancesFromImported(
          chosen.map((c) => c.item.result).toList(),
        );
        await ref
            .read(smsInboxRepositoryProvider)
            .markStatusBatch(chosen.map((c) => c.item).toList(), 'approved');
        await syncDailyReminderNow(ref, l10n);
      }
      if (!mounted) return;
      _selectedKeys.clear();
      _toast(
        summary.totalImported == 0
            ? l10n.batchImportNothingNew
            : l10n.smsInboxImportResult(
                summary.totalImported,
                summary.skippedDuplicates,
              ),
      );
      await _scan();
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _editAndSave(_SmsCandidate candidate) async {
    final l10n = context.l10n;
    final r = candidate.item.result;
    final handler = ref.read(mpesaResultHandlerProvider);
    final smsRepo = ref.read(smsInboxRepositoryProvider);

    if (candidate.isFulizaEvent) {
      final outcome = await handler.handleNonFormResult(r);
      await smsRepo.markStatus(
        ref: r.mpesaRef,
        rawBody: candidate.item.raw.body,
        status: 'approved',
        parsed: r,
        parsedDate: candidate.item.raw.date,
      );
      if (!mounted) return;
      if (outcome.isDuplicate) {
        _toast(
          r.type == MpesaTransactionType.fulizaRepayment
              ? l10n.fulizaRepayAlreadyRecorded
              : l10n.fulizaAlreadyRecorded,
        );
      } else if (r.type == MpesaTransactionType.fulizaRepayment) {
        _toast(l10n.fulizaRepaymentRecorded(CurrencyFormatter.format(r.amount)));
      } else {
        _toast(
          outcome.linkedExisting
              ? l10n.fulizaLinkedToast
              : l10n.fulizaRecordedToast,
        );
      }
      await _scan();
      return;
    }

    final prep = await handler.prepareForForm(r);
    if (!mounted) return;
    if (prep.duplicate != null) {
      await smsRepo.markStatus(
        ref: r.mpesaRef,
        rawBody: candidate.item.raw.body,
        status: 'approved',
        parsed: r,
        parsedDate: candidate.item.raw.date,
      );
      if (!mounted) return;
      _toast(
        l10n.alreadyRecordedWithDate(
          r.mpesaRef,
          DateFormatter.formatDate(prep.duplicate!.transactionDate),
        ),
      );
      await _scan();
      return;
    }

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddTransactionScreen(parseResult: prep.enriched!),
      ),
    );
    if (saved == true && mounted) {
      await smsRepo.markStatus(
        ref: r.mpesaRef,
        rawBody: candidate.item.raw.body,
        status: 'approved',
        parsed: r,
        parsedDate: candidate.item.raw.date,
      );
      await _syncBalancesFromImported([r]);
      await syncDailyReminderNow(ref, l10n);
      if (!mounted) return;
      _selectedKeys.remove(candidate.stableKey);
      await _scan();
    }
  }

  Future<void> _hideCandidate(_SmsCandidate candidate) async {
    await ref.read(smsInboxRepositoryProvider).markStatus(
          ref: candidate.item.result.mpesaRef,
          rawBody: candidate.item.raw.body,
          status: 'dismissed',
          parsed: candidate.item.result,
          parsedDate: candidate.item.raw.date,
        );
    if (!mounted) return;
    setState(() {
      _selectedKeys.remove(candidate.stableKey);
      _candidates = _candidates
          .map(
            (c) => c.stableKey == candidate.stableKey
                ? _SmsCandidate(
                    item: c.item,
                    preview: c.preview,
                    isImported: c.isImported,
                    isDismissed: true,
                  )
                : c,
          )
          .toList();
    });
    _toast(context.l10n.smsInboxHiddenToast);
  }

  Future<void> _restoreHidden() async {
    final l10n = context.l10n;
    final count = await ref.read(smsInboxRepositoryProvider).restoreDismissed();
    if (!mounted) return;
    _toast(l10n.smsInboxRestoredHidden(count));
    if (count > 0 && _permissionStatus == SmsPermissionStatus.granted) {
      await _scan();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final canRefresh = _permissionStatus == SmsPermissionStatus.granted && !_scanning;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.smsInboxTitle),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'refresh' && canRefresh) {
                _scan();
              } else if (value == 'restore_hidden') {
                _restoreHidden();
              }
            },
            itemBuilder: (_) => [
              if (_permissionStatus == SmsPermissionStatus.granted)
                PopupMenuItem(
                  value: 'refresh',
                  child: Row(
                    children: [
                      const Icon(Icons.refresh_rounded, size: 20),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          l10n.smsInboxRefresh,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              PopupMenuItem(
                value: 'restore_hidden',
                child: Row(
                  children: [
                    const Icon(Icons.visibility_outlined, size: 20),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        l10n.smsInboxShowHidden,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _buildBody(context),
      bottomNavigationBar: _permissionStatus == SmsPermissionStatus.granted
          ? _buildBottomBar(context)
          : null,
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = context.l10n;

    if (_checking) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_permissionStatus == SmsPermissionStatus.unsupported) {
      return _buildInfoPanel(
        context,
        icon: Icons.phonelink_lock_outlined,
        title: l10n.smsInboxUnsupportedTitle,
        body: l10n.smsInboxUnsupportedBody,
      );
    }

    if (_permissionStatus == SmsPermissionStatus.denied) {
      return _buildInfoPanel(
        context,
        icon: Icons.sms_outlined,
        title: l10n.smsInboxPermissionTitle,
        body: l10n.smsInboxPermissionBody,
        primaryLabel: l10n.smsInboxGrantAndScan,
        primaryIcon: Icons.lock_open_rounded,
        onPrimary: _onGrantAndScan,
      );
    }

    if (_permissionStatus == SmsPermissionStatus.permanentlyDenied) {
      return _buildInfoPanel(
        context,
        icon: Icons.settings_suggest_outlined,
        title: l10n.smsInboxRestrictedTitle,
        body: l10n.smsInboxRestrictedBody,
        primaryLabel: l10n.smsInboxOpenSettings,
        primaryIcon: Icons.settings_outlined,
        onPrimary: _openSettings,
        secondaryLabel: l10n.smsInboxScanAgain,
        onSecondary: _initialize,
      );
    }

    if (_scanning) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(l10n.smsInboxScanning),
          ],
        ),
      );
    }

    if (_error != null) {
      return _buildInfoPanel(
        context,
        icon: Icons.error_outline_rounded,
        title: l10n.smsInboxTitle,
        body: _error!,
        primaryLabel: l10n.smsInboxScanAgain,
        primaryIcon: Icons.refresh_rounded,
        onPrimary: _scan,
      );
    }

    final visible = _visibleCandidates();
    final newCount =
        _candidates.where((c) => !c.isImported && !c.isDismissed).length;
    final importedCount =
        _candidates.where((c) => c.isImported && !c.isDismissed).length;
    final hiddenCount = _candidates.where((c) => c.isDismissed).length;
    final visibleSelectable =
        visible.where((c) => !c.isImported && !c.isDismissed).toList();
    final allVisibleSelected = visibleSelectable.isNotEmpty &&
        visibleSelectable.every((c) => _selectedKeys.contains(c.stableKey));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: l10n.smsInboxSearchHint,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => _searchCtrl.clear(),
                    ),
              isDense: true,
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              for (final w in _SmsWindow.values) ...[
                ChoiceChip(
                  label: Text(_windowLabel(w, l10n)),
                  selected: _window == w,
                  onSelected: (selected) {
                    if (selected && _window != w) {
                      setState(() => _window = w);
                      _scan();
                    }
                  },
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Row(
            children: [
              ChoiceChip(
                label: Text(l10n.all),
                selected: _providerFilter == _SmsProviderFilter.all,
                onSelected: (sel) {
                  if (sel) setState(() => _providerFilter = _SmsProviderFilter.all);
                },
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text(l10n.smsInboxProviderMpesa),
                selected: _providerFilter == _SmsProviderFilter.mpesa,
                onSelected: (sel) {
                  if (sel) {
                    setState(() => _providerFilter = _SmsProviderFilter.mpesa);
                  }
                },
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text(l10n.smsInboxProviderAirtel),
                selected: _providerFilter == _SmsProviderFilter.airtel,
                onSelected: (sel) {
                  if (sel) {
                    setState(() => _providerFilter = _SmsProviderFilter.airtel);
                  }
                },
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Chip(
                label: Text(l10n.smsInboxNewCount(newCount)),
                visualDensity: VisualDensity.compact,
              ),
              FilterChip(
                label: Text(l10n.smsInboxImportedCount(importedCount)),
                selected: _showImported,
                visualDensity: VisualDensity.compact,
                onSelected: (val) => setState(() => _showImported = val),
              ),
              if (hiddenCount > 0)
                Chip(
                  label: Text(l10n.smsInboxHiddenCount(hiddenCount)),
                  visualDensity: VisualDensity.compact,
                ),
              if (_skippedUnparsedCount > 0)
                Chip(
                  label: Text(l10n.smsInboxSkippedCount(_skippedUnparsedCount)),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ),
        if (visibleSelectable.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      if (allVisibleSelected) {
                        for (final c in visibleSelectable) {
                          _selectedKeys.remove(c.stableKey);
                        }
                      } else {
                        for (final c in visibleSelectable) {
                          _selectedKeys.add(c.stableKey);
                        }
                      }
                    });
                  },
                  icon: Icon(
                    allVisibleSelected
                        ? Icons.deselect_rounded
                        : Icons.select_all_rounded,
                    size: 18,
                  ),
                  label: Text(
                    allVisibleSelected
                        ? l10n.smsInboxClearSelection
                        : l10n.smsInboxSelectAll(visibleSelectable.length),
                  ),
                ),
              ],
            ),
          ),
        const Divider(height: 1),
        Expanded(
          child: visible.isEmpty
              ? _buildInfoPanel(
                  context,
                  icon: Icons.inbox_outlined,
                  title: l10n.smsInboxEmptyTitle,
                  body: l10n.smsInboxEmptyBody,
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                  itemCount: visible.length,
                  itemBuilder: (ctx, i) => _buildCandidateCard(ctx, visible[i]),
                ),
        ),
      ],
    );
  }

  Widget _buildCandidateCard(BuildContext context, _SmsCandidate candidate) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final r = candidate.item.result;
    final categoriesById = ref.watch(categoriesByIdProvider);
    final catId = _categoryOverrides[candidate.stableKey];
    final catName = catId != null
        ? (categoriesById[catId]?.name ?? l10n.uncategorized)
        : l10n.uncategorized;
    final isSelected = _selectedKeys.contains(candidate.stableKey);
    final isExpanded = _expandedKeys.contains(candidate.stableKey);
    final isAirtel = r.provider == MobileMoneyProvider.airtel;
    final isIncome = r.resolvedTransactionType == 'income';

    final amountColor = candidate.isFulizaEvent
        ? cs.tertiary
        : (isIncome ? cs.primary : cs.error);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: candidate.isImported ? cs.surfaceContainerLow : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: candidate.isImported ? false : isSelected,
                  onChanged: candidate.isImported || _importing
                      ? null
                      : (val) {
                          setState(() {
                            if (val == true) {
                              _selectedKeys.add(candidate.stableKey);
                            } else {
                              _selectedKeys.remove(candidate.stableKey);
                            }
                          });
                        },
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            candidate.isFulizaEvent
                                ? Icons.sync_problem_rounded
                                : (isIncome
                                    ? Icons.south_west_rounded
                                    : Icons.north_east_rounded),
                            size: 16,
                            color: amountColor,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              r.autoDescription,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            CurrencyFormatter.format(r.amount),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: amountColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            DateFormatter.formatDateTime(r.transactionDate),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          if (r.transactionCost > 0)
                            Text(
                              l10n.smsInboxFeeLabel(
                                CurrencyFormatter.format(r.transactionCost),
                              ),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          _badge(
                            context,
                            label: isAirtel
                                ? l10n.smsInboxProviderAirtel
                                : l10n.smsInboxProviderMpesa,
                            color: isAirtel ? Colors.red.shade700 : cs.primary,
                          ),
                          if (r.mpesaRef.isNotEmpty)
                            _badge(
                              context,
                              label: r.mpesaRef,
                              color: cs.outline,
                            ),
                          if (candidate.isFulizaEvent)
                            _badge(
                              context,
                              label: l10n.fulizaBadge,
                              color: cs.tertiary,
                            ),
                          if (candidate.isImported)
                            _badge(
                              context,
                              label: l10n.smsInboxImportedBadge,
                              color: cs.secondary,
                            ),
                          if (!candidate.isImported &&
                              candidate.preview.isPossibleManualDuplicate)
                            _badge(
                              context,
                              label: l10n.possibleManualDuplicateBadge,
                              color: cs.error,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (!candidate.isFulizaEvent && !candidate.isImported)
                            ActionChip(
                              avatar: const Icon(Icons.label_outline, size: 16),
                              label: Text(catName),
                              visualDensity: VisualDensity.compact,
                              onPressed: _importing
                                  ? null
                                  : () => _pickCategory(candidate),
                            ),
                          if (!candidate.isImported)
                            TextButton.icon(
                              onPressed: _importing
                                  ? null
                                  : () => _editAndSave(candidate),
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: Text(l10n.smsInboxEditAndSave),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                            ),
                          if (!candidate.isImported)
                            IconButton(
                              icon: const Icon(Icons.visibility_off_outlined,
                                  size: 18),
                              tooltip: l10n.smsInboxHide,
                              onPressed: _importing
                                  ? null
                                  : () => _hideCandidate(candidate),
                              visualDensity: VisualDensity.compact,
                            ),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                if (!_expandedKeys.remove(candidate.stableKey)) {
                                  _expandedKeys.add(candidate.stableKey);
                                }
                              });
                            },
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            child: Text(
                              isExpanded
                                  ? l10n.close
                                  : l10n.smsInboxRawMessage,
                            ),
                          ),
                        ],
                      ),
                      if (isExpanded) ...[
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHighest
                                .withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (candidate.item.raw.address.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text(
                                    candidate.item.raw.address,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              SelectableText(
                                candidate.item.raw.body,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(
    BuildContext context, {
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final l10n = context.l10n;
    final count = _candidates
        .where((c) => !c.isImported && !c.isDismissed && _selectedKeys.contains(c.stableKey))
        .length;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
        child: FilledButton.icon(
          onPressed: count == 0 || _importing ? null : _importSelected,
          icon: _importing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download_done_rounded),
          label: Text(l10n.smsInboxImportSelected(count)),
        ),
      ),
    );
  }

  Widget _buildInfoPanel(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String body,
    String? primaryLabel,
    IconData? primaryIcon,
    VoidCallback? onPrimary,
    String? secondaryLabel,
    VoidCallback? onSecondary,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: cs.primaryContainer,
                    child: Icon(icon, size: 28, color: cs.onPrimaryContainer),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    body,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (primaryLabel != null && onPrimary != null) ...[
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: onPrimary,
                        icon: Icon(primaryIcon ?? Icons.check_rounded),
                        label: Text(primaryLabel),
                      ),
                    ),
                  ],
                  if (secondaryLabel != null && onSecondary != null) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: onSecondary,
                      child: Text(secondaryLabel),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _windowLabel(_SmsWindow w, AppLocalizations l10n) => switch (w) {
        _SmsWindow.days7 => l10n.smsInboxWindow7d,
        _SmsWindow.days30 => l10n.smsInboxWindow30d,
        _SmsWindow.days90 => l10n.smsInboxWindow90d,
        _SmsWindow.all => l10n.smsInboxWindowAll,
      };
}
