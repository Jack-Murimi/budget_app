import 'dart:math' as math;

import 'package:drift/drift.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/converters/cents_converter.dart';
import '../../../shared/utils/cashflow_calculator.dart';
import '../../../shared/utils/currency_converter.dart';
import '../../transactions/models/transaction_split_allocator.dart';
import '../models/budget_model.dart';
import '../utils/budget_period_helper.dart';

class BudgetRepository {
  final AppDatabase _db;

  BudgetRepository(this._db);

  Set<ResultSetImplementation> get _watchedTables => {
        _db.budgets,
        _db.budgetCategories,
        _db.transactions,
        _db.transactionSplits,
        _db.categories,
        _db.accounts,
        _db.exchangeRates,
      };

  Stream<BudgetsDashboardData> watchDashboard({DateTime? asOf}) {
    return _db.watchTables(
      _watchedTables,
      () => _computeDashboard(now: asOf ?? DateTime.now()),
    );
  }

  Stream<List<BudgetWithProgress>> watchBudgetsWithProgress({
    DateTime? asOf,
    bool includeArchived = false,
  }) {
    return watchDashboard(asOf: asOf).map(
      (dashboard) =>
          includeArchived ? dashboard.allBudgets : dashboard.activeBudgets,
    );
  }

  Future<BudgetsDashboardData> _computeDashboard({
    required DateTime now,
  }) async {
    final budgets = await _db.select(_db.budgets).get();
    if (budgets.isEmpty) {
      return const BudgetsDashboardData(
        allBudgets: [],
        activeBudgets: [],
        archivedBudgets: [],
        activeOverviews: [],
      );
    }

    final allCategories = await _db.select(_db.categories).get();
    final categoriesById = <int, Category>{
      for (final c in allCategories) c.id: c,
    };
    final childrenByParentId = <int, List<int>>{};
    for (final c in allCategories) {
      if (c.parentId != null) {
        childrenByParentId.putIfAbsent(c.parentId!, () => []).add(c.id);
      }
    }

    final budgetCategoryRows = await _db.select(_db.budgetCategories).get();
    final linkedCatIdsByBudgetId = <int, List<int>>{};
    final capByBudgetCat = <(int, int), double?>{};
    for (final row in budgetCategoryRows) {
      linkedCatIdsByBudgetId
          .putIfAbsent(row.budgetId, () => [])
          .add(row.categoryId);
      capByBudgetCat[(row.budgetId, row.categoryId)] = row.capAmount;
    }

    final windows = <({
      Budget budget,
      (DateTime, DateTime) current,
      (DateTime, DateTime)? previous,
      List<Category> selectedCategories,
      Set<int>? categoryIds,
    })>[];
    DateTime? minStart;
    DateTime? maxEnd;

    for (final budget in budgets) {
      final current = BudgetPeriodHelper.getPeriodWindow(budget, now);
      final prevCandidate =
          BudgetPeriodHelper.getPreviousPeriodWindow(budget, now);
      final budgetStartDay = DateTime(
        budget.startDate.year,
        budget.startDate.month,
        budget.startDate.day,
      );
      final previous = (budget.rollover &&
              prevCandidate != null &&
              budgetStartDay.isBefore(current.$1))
          ? prevCandidate
          : null;

      if (minStart == null || current.$1.isBefore(minStart)) {
        minStart = current.$1;
      }
      if (maxEnd == null || current.$2.isAfter(maxEnd)) {
        maxEnd = current.$2;
      }
      if (previous != null) {
        if (previous.$1.isBefore(minStart)) minStart = previous.$1;
        if (previous.$2.isAfter(maxEnd)) maxEnd = previous.$2;
      }

      final linkedIds = linkedCatIdsByBudgetId[budget.id];
      final rawSelectedIds = (linkedIds != null && linkedIds.isNotEmpty)
          ? linkedIds
          : (budget.categoryId != null ? [budget.categoryId!] : const <int>[]);

      final selectedCategories = [
        for (final cid in rawSelectedIds.toSet())
          if (categoriesById[cid] != null) categoriesById[cid]!,
      ]..sort((a, b) {
          final so = a.sortOrder.compareTo(b.sortOrder);
          return so != 0 ? so : a.name.compareTo(b.name);
        });

      final categoryIds = rawSelectedIds.isEmpty
          ? null
          : _expandDescendantIds(rawSelectedIds, childrenByParentId);

      windows.add((
        budget: budget,
        current: current,
        previous: previous,
        selectedCategories: selectedCategories,
        categoryIds: categoryIds,
      ));
    }

    final txns = await (_db.select(_db.transactions)
          ..where((t) => t.type.equals('expense'))
          ..where((t) => t.excludeFromBudget.equals(false))
          ..where((t) => t.transactionDate.isBiggerOrEqualValue(minStart!))
          ..where((t) => t.transactionDate.isSmallerThanValue(maxEnd!)))
        .get();

    final txnIds = [for (final t in txns) t.id];
    final splitsByTxnId = <int, List<TransactionSplit>>{};
    if (txnIds.isNotEmpty) {
      final splitRows = await (_db.select(_db.transactionSplits)
            ..where((s) => s.transactionId.isIn(txnIds)))
          .get();
      for (final s in splitRows) {
        splitsByTxnId.putIfAbsent(s.transactionId, () => []).add(s);
      }
    }

    final (accountCurrencies, ratesScaled) = await _loadCurrencyContext();

    final allocationsByTxnId =
        <int, List<({int? categoryId, int kesCents})>>{};
    for (final t in txns) {
      allocationsByTxnId[t.id] = _allocateKesCentsForTransaction(
        txn: t,
        rawSplits: splitsByTxnId[t.id] ?? const <TransactionSplit>[],
        accountCurrencies: accountCurrencies,
        ratesScaled: ratesScaled,
      );
    }

    final allBudgets = <BudgetWithProgress>[];
    final metaByBudgetId =
        <int, ({(DateTime, DateTime) current, Set<int>? categoryIds})>{};

    for (final entry in windows) {
      final budget = entry.budget;
      final categoryIds = entry.categoryIds;
      metaByBudgetId[budget.id] = (
        current: entry.current,
        categoryIds: categoryIds,
      );

      final bucketByCatId = _buildCategoryBuckets(
        entry.selectedCategories,
        childrenByParentId,
      );

      int spentCents = 0;
      int prevSpentCents = 0;
      final spentCentsByCat = <int, int>{};
      final countByCat = <int, int>{};
      for (final t in txns) {
        final dt = t.transactionDate;
        final inCurrent =
            !dt.isBefore(entry.current.$1) && dt.isBefore(entry.current.$2);
        final prev = entry.previous;
        final inPrev =
            prev != null && !dt.isBefore(prev.$1) && dt.isBefore(prev.$2);
        if (!inCurrent && !inPrev) continue;

        final allocations = allocationsByTxnId[t.id]!;
        final seenBucketsInTxn = <int>{};
        for (final alloc in allocations) {
          if (categoryIds != null &&
              (alloc.categoryId == null ||
                  !categoryIds.contains(alloc.categoryId))) {
            continue;
          }
          if (inCurrent) {
            spentCents += alloc.kesCents;
            if (bucketByCatId.isNotEmpty && alloc.categoryId != null) {
              final bucketId = bucketByCatId[alloc.categoryId!];
              if (bucketId != null) {
                spentCentsByCat[bucketId] =
                    (spentCentsByCat[bucketId] ?? 0) + alloc.kesCents;
                if (seenBucketsInTxn.add(bucketId)) {
                  countByCat[bucketId] = (countByCat[bucketId] ?? 0) + 1;
                }
              }
            }
          }
          if (inPrev) {
            prevSpentCents += alloc.kesCents;
          }
        }
      }

      final rolloverCents = entry.previous == null
          ? 0
          : math.max(0, CentsConverter.toCents(budget.amount) - prevSpentCents);

      final selected = entry.selectedCategories;
      final breakdown = selected.length <= 1
          ? const <BudgetCategoryBreakdown>[]
          : ([
              for (final cat in selected)
                BudgetCategoryBreakdown(
                  category: cat,
                  spent: CentsConverter.fromCents(
                    spentCentsByCat[cat.id] ?? 0,
                  ),
                  transactionCount: countByCat[cat.id] ?? 0,
                  capAmount: capByBudgetCat[(budget.id, cat.id)],
                ),
            ]..sort((a, b) {
              final cmp = b.spentCents.compareTo(a.spentCents);
              return cmp != 0
                  ? cmp
                  : a.category.name.compareTo(b.category.name);
            }));

      final String? categoryName;
      if (selected.isEmpty) {
        categoryName = null;
      } else if (selected.length == 1) {
        categoryName = selected.first.name;
      } else {
        categoryName = selected.map((c) => c.name).join(' · ');
      }

      allBudgets.add(
        BudgetWithProgress(
          budget: budget,
          spent: CentsConverter.fromCents(spentCents),
          rolloverAmount: CentsConverter.fromCents(rolloverCents),
          categories: selected,
          categoryBreakdown: breakdown,
          categoryName: categoryName,
          categoryColorHex:
              selected.isNotEmpty ? selected.first.colorHex : null,
          categoryIcon: selected.length == 1 ? selected.first.icon : null,
        ),
      );
    }

    // Sort: overall budgets first, then alphabetically, then by id.
    allBudgets.sort((a, b) {
      if (a.isOverall && !b.isOverall) return -1;
      if (!a.isOverall && b.isOverall) return 1;
      final nameCmp = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      if (nameCmp != 0) return nameCmp;
      return a.id.compareTo(b.id);
    });

    final activeBudgets = [
      for (final b in allBudgets)
        if (!b.isArchived) b,
    ];
    final archivedBudgets = [
      for (final b in allBudgets)
        if (b.isArchived) b,
    ];

    final activeOverviews = _buildPeriodOverviews(
      activeBudgets: activeBudgets,
      metaByBudgetId: metaByBudgetId,
      txns: txns,
      allocationsByTxnId: allocationsByTxnId,
    );

    return BudgetsDashboardData(
      allBudgets: allBudgets,
      activeBudgets: activeBudgets,
      archivedBudgets: archivedBudgets,
      activeOverviews: activeOverviews,
    );
  }

  List<BudgetPeriodOverview> _buildPeriodOverviews({
    required List<BudgetWithProgress> activeBudgets,
    required Map<int, ({(DateTime, DateTime) current, Set<int>? categoryIds})>
        metaByBudgetId,
    required List<Transaction> txns,
    required Map<int, List<({int? categoryId, int kesCents})>>
        allocationsByTxnId,
  }) {
    if (activeBudgets.isEmpty) return const [];

    const periodOrder = ['monthly', 'weekly', 'custom'];
    final byPeriod = <String, List<BudgetWithProgress>>{};
    for (final b in activeBudgets) {
      final key = (b.period == 'monthly' || b.period == 'weekly')
          ? b.period
          : 'custom';
      byPeriod.putIfAbsent(key, () => []).add(b);
    }

    final overviews = <BudgetPeriodOverview>[];
    for (final period in periodOrder) {
      final group = byPeriod[period];
      if (group == null || group.isEmpty) continue;

      final manualOveralls = [
        for (final b in group)
          if (b.isOverall) b,
      ];
      final categoryBudgets = [
        for (final b in group)
          if (!b.isOverall) b,
      ];

      final manualOverallCents =
          manualOveralls.fold<int>(0, (sum, b) => sum + b.amountCents);
      final allocatedCents =
          categoryBudgets.fold<int>(0, (sum, b) => sum + b.amountCents);

      bool hasOverlappingCategories = false;
      if (period != 'custom') {
        final seenCats = <int>{};
        for (final b in categoryBudgets) {
          final cats = metaByBudgetId[b.id]?.categoryIds ?? const <int>{};
          for (final cid in cats) {
            if (!seenCats.add(cid)) {
              hasOverlappingCategories = true;
              break;
            }
          }
          if (hasOverlappingCategories) break;
        }
      } else {
        for (var i = 0; i < categoryBudgets.length; i++) {
          final metaA = metaByBudgetId[categoryBudgets[i].id]!;
          final catsA = metaA.categoryIds ?? const <int>{};
          for (var j = i + 1; j < categoryBudgets.length; j++) {
            final metaB = metaByBudgetId[categoryBudgets[j].id]!;
            final windowsOverlap = metaA.current.$1.isBefore(metaB.current.$2) &&
                metaB.current.$1.isBefore(metaA.current.$2);
            if (!windowsOverlap) continue;
            final catsB = metaB.categoryIds ?? const <int>{};
            if (catsA.any(catsB.contains)) {
              hasOverlappingCategories = true;
              break;
            }
          }
          if (hasOverlappingCategories) break;
        }
      }

      int allPeriodSpentCents = 0;
      int coveredSpentCents = 0;
      final DateTime? windowStart;
      final DateTime? windowEnd;

      if (period != 'custom') {
        final win = metaByBudgetId[group.first.id]!.current;
        windowStart = win.$1;
        windowEnd = win.$2;
        final unionCategoryIds = <int>{
          for (final b in categoryBudgets)
            ...?metaByBudgetId[b.id]?.categoryIds,
        };

        for (final t in txns) {
          final dt = t.transactionDate;
          if (dt.isBefore(win.$1) || !dt.isBefore(win.$2)) continue;
          for (final alloc in allocationsByTxnId[t.id]!) {
            allPeriodSpentCents += alloc.kesCents;
            if (alloc.categoryId != null &&
                unionCategoryIds.contains(alloc.categoryId)) {
              coveredSpentCents += alloc.kesCents;
            }
          }
        }
      } else {
        final firstWin = metaByBudgetId[group.first.id]!.current;
        final allSameWindow =
            group.every((b) => metaByBudgetId[b.id]!.current == firstWin);
        windowStart = allSameWindow ? firstWin.$1 : null;
        windowEnd = allSameWindow ? firstWin.$2 : null;

        for (final t in txns) {
          final dt = t.transactionDate;
          final activeCustom = group.any((b) {
            final win = metaByBudgetId[b.id]!.current;
            return !dt.isBefore(win.$1) && dt.isBefore(win.$2);
          });
          if (!activeCustom) continue;

          final activeCatSets = [
            for (final b in categoryBudgets)
              if (!dt.isBefore(metaByBudgetId[b.id]!.current.$1) &&
                  dt.isBefore(metaByBudgetId[b.id]!.current.$2))
                metaByBudgetId[b.id]!.categoryIds!,
          ];
          final activeOverallMatch = manualOveralls.any((b) {
            final win = metaByBudgetId[b.id]!.current;
            return !dt.isBefore(win.$1) && dt.isBefore(win.$2);
          });

          for (final alloc in allocationsByTxnId[t.id]!) {
            if (activeOverallMatch || manualOveralls.isEmpty || allSameWindow) {
              allPeriodSpentCents += alloc.kesCents;
            }
            if (alloc.categoryId != null &&
                activeCatSets.any((set) => set.contains(alloc.categoryId))) {
              coveredSpentCents += alloc.kesCents;
            }
          }
        }
      }

      overviews.add(
        BudgetPeriodOverview(
          period: period,
          windowStart: windowStart,
          windowEnd: windowEnd,
          manualOverallBudgets: manualOveralls,
          categoryBudgets: categoryBudgets,
          manualOverallCents: manualOverallCents,
          allocatedCents: allocatedCents,
          allPeriodSpentCents: allPeriodSpentCents,
          coveredSpentCents: coveredSpentCents,
          hasOverlappingCategories: hasOverlappingCategories,
        ),
      );
    }

    return overviews;
  }

  Stream<List<BudgetTransactionContribution>> watchBudgetContributions(
    Budget budget, {
    DateTime? asOf,
  }) {
    return _db.watchTables(_watchedTables, () async {
      final now = asOf ?? DateTime.now();
      final liveBudget = await (_db.select(_db.budgets)
                ..where((b) => b.id.equals(budget.id)))
              .getSingleOrNull() ??
          budget;
      final (start, end) = BudgetPeriodHelper.getPeriodWindow(liveBudget, now);

      final allCategories = await _db.select(_db.categories).get();
      final childrenByParentId = <int, List<int>>{};
      for (final c in allCategories) {
        if (c.parentId != null) {
          childrenByParentId.putIfAbsent(c.parentId!, () => []).add(c.id);
        }
      }

      final linkedRows = await (_db.select(_db.budgetCategories)
            ..where((bc) => bc.budgetId.equals(liveBudget.id)))
          .get();
      final rawIds = linkedRows.isNotEmpty
          ? linkedRows.map((r) => r.categoryId).toList()
          : (liveBudget.categoryId != null
              ? [liveBudget.categoryId!]
              : const <int>[]);

      final expandedIds = rawIds.isEmpty
          ? null
          : _expandDescendantIds(rawIds, childrenByParentId);

      final query = _db.select(_db.transactions)
        ..where((t) => t.type.equals('expense'))
        ..where((t) => t.excludeFromBudget.equals(false))
        ..where((t) => t.transactionDate.isBiggerOrEqualValue(start))
        ..where((t) => t.transactionDate.isSmallerThanValue(end))
        ..orderBy([(t) => OrderingTerm.desc(t.transactionDate)]);

      if (expandedIds != null) {
        final expList = expandedIds.toList();
        final splitRows = await (_db.select(_db.transactionSplits)
              ..where((s) => s.categoryId.isIn(expList)))
            .get();
        final splitTxnIds = {for (final s in splitRows) s.transactionId}.toList();
        if (splitTxnIds.isEmpty) {
          query.where((t) => t.categoryId.isIn(expList));
        } else {
          query.where(
            (t) => t.categoryId.isIn(expList) | t.id.isIn(splitTxnIds),
          );
        }
      }

      final txns = await query.get();
      if (txns.isEmpty) return const <BudgetTransactionContribution>[];

      final txnIds = [for (final t in txns) t.id];
      final splitRows = await (_db.select(_db.transactionSplits)
            ..where((s) => s.transactionId.isIn(txnIds)))
          .get();
      final splitsByTxnId = <int, List<TransactionSplit>>{};
      for (final s in splitRows) {
        splitsByTxnId.putIfAbsent(s.transactionId, () => []).add(s);
      }

      final (accountCurrencies, ratesScaled) = await _loadCurrencyContext();

      final contributions = <BudgetTransactionContribution>[];
      for (final t in txns) {
        final rawSplits = splitsByTxnId[t.id] ?? const <TransactionSplit>[];
        final kesAllocations = _allocateKesCentsForTransaction(
          txn: t,
          rawSplits: rawSplits,
          accountCurrencies: accountCurrencies,
          ratesScaled: ratesScaled,
        );

        var contributedKesCents = 0;
        var fullTxnKesCents = 0;
        for (final alloc in kesAllocations) {
          fullTxnKesCents += alloc.kesCents;
          if (expandedIds == null ||
              (alloc.categoryId != null &&
                  expandedIds.contains(alloc.categoryId))) {
            contributedKesCents += alloc.kesCents;
          }
        }
        if (contributedKesCents <= 0) continue;

        final currency = t.accountId != null
            ? (accountCurrencies[t.accountId!] ??
                CurrencyConverter.baseCurrency)
            : CurrencyConverter.baseCurrency;
        final originalTotalCents = CentsConverter.toCents(t.amount) +
            CentsConverter.toCents(t.transactionCost) +
            CentsConverter.toCents(t.fulizaFee);

        contributions.add(
          BudgetTransactionContribution(
            transaction: t,
            contributedKesCents: contributedKesCents,
            fullTxnKesCents: fullTxnKesCents,
            currency: currency,
            originalTotalCents: originalTotalCents,
            isSplit: rawSplits.isNotEmpty,
          ),
        );
      }
      return contributions;
    });
  }

  Stream<List<Transaction>> watchBudgetTransactions(
    Budget budget, {
    DateTime? asOf,
  }) {
    return watchBudgetContributions(budget, asOf: asOf).map(
      (list) => [for (final c in list) c.transaction],
    );
  }

  Future<int> insertBudget(
    BudgetsCompanion budget, {
    List<int>? categoryIds,
    Map<int, double?> categoryCaps = const {},
  }) {
    return _db.transaction(() async {
      if (categoryIds != null) {
        final ids = categoryIds.toSet().toList();
        final id = await _db.into(_db.budgets).insert(
              budget.copyWith(
                categoryId: Value(ids.isEmpty ? null : ids.first),
              ),
            );
        if (ids.isNotEmpty) {
          await _db.batch((b) {
            b.insertAll(
              _db.budgetCategories,
              [
                for (final cid in ids)
                  BudgetCategoriesCompanion.insert(
                    budgetId: id,
                    categoryId: cid,
                    capAmount: Value(categoryCaps[cid]),
                  ),
              ],
            );
          });
        }
        return id;
      }

      final id = await _db.into(_db.budgets).insert(budget);
      if (budget.categoryId.present && budget.categoryId.value != null) {
        await _db.into(_db.budgetCategories).insert(
              BudgetCategoriesCompanion.insert(
                budgetId: id,
                categoryId: budget.categoryId.value!,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
      return id;
    });
  }

  Future<bool> updateBudget(
    BudgetsCompanion budget, {
    List<int>? categoryIds,
    Map<int, double?> categoryCaps = const {},
  }) {
    return _db.transaction(() async {
      final budgetId = budget.id.value;
      if (categoryIds != null) {
        final ids = categoryIds.toSet().toList();
        final count = await (_db.update(_db.budgets)
              ..where((b) => b.id.equals(budgetId)))
            .write(
          budget.copyWith(
            categoryId: Value(ids.isEmpty ? null : ids.first),
          ),
        );
        await (_db.delete(_db.budgetCategories)
              ..where((bc) => bc.budgetId.equals(budgetId)))
            .go();
        if (ids.isNotEmpty) {
          await _db.batch((b) {
            b.insertAll(
              _db.budgetCategories,
              [
                for (final cid in ids)
                  BudgetCategoriesCompanion.insert(
                    budgetId: budgetId,
                    categoryId: cid,
                    capAmount: Value(categoryCaps[cid]),
                  ),
              ],
            );
          });
        }
        return count > 0;
      }

      final count = await (_db.update(_db.budgets)
            ..where((b) => b.id.equals(budgetId)))
          .write(budget);
      if (budget.categoryId.present) {
        await (_db.delete(_db.budgetCategories)
              ..where((bc) => bc.budgetId.equals(budgetId)))
            .go();
        if (budget.categoryId.value != null) {
          await _db.into(_db.budgetCategories).insert(
                BudgetCategoriesCompanion.insert(
                  budgetId: budgetId,
                  categoryId: budget.categoryId.value!,
                ),
                mode: InsertMode.insertOrIgnore,
              );
        }
      }
      return count > 0;
    });
  }

  Future<List<int>> getBudgetCategoryIds(int budgetId) async {
    final rows = await (_db.select(_db.budgetCategories)
          ..where((bc) => bc.budgetId.equals(budgetId)))
        .get();
    return rows.map((r) => r.categoryId).toList();
  }

  Future<void> deleteBudget(int id) {
    return _db.transaction(() async {
      await (_db.delete(_db.budgetCategories)
            ..where((bc) => bc.budgetId.equals(id)))
          .go();
      await (_db.delete(_db.budgets)..where((b) => b.id.equals(id))).go();
    });
  }

  Future<void> archiveBudget(int id, {bool archive = true}) {
    return (_db.update(_db.budgets)..where((b) => b.id.equals(id)))
        .write(BudgetsCompanion(isArchived: Value(archive)));
  }

  Stream<List<BudgetPeriodSnapshot>> watchPeriodHistory(
    Budget budget, {
    int periods = 6,
    DateTime? asOf,
  }) {
    return _db.watchTables(_watchedTables, () async {
      final liveBudget = await (_db.select(_db.budgets)
                ..where((b) => b.id.equals(budget.id)))
              .getSingleOrNull() ??
          budget;
      return getPeriodHistory(
        liveBudget,
        periods: periods,
        asOf: asOf ?? DateTime.now(),
      );
    });
  }

  /// Returns up to [periods] completed historical periods prior to [asOf],
  /// ordered newest-first, using integer-cents split-aware aggregation.
  Future<List<BudgetPeriodSnapshot>> getPeriodHistory(
    Budget budget, {
    int periods = 6,
    DateTime? asOf,
  }) async {
    final now = asOf ?? DateTime.now();
    final budgetStartDay = DateTime(
      budget.startDate.year,
      budget.startDate.month,
      budget.startDate.day,
    );

    final windows = <(DateTime, DateTime)>[];
    var cursor = now;
    for (var i = 0; i < periods; i++) {
      final prev = BudgetPeriodHelper.getPreviousPeriodWindow(budget, cursor);
      if (prev == null) break;
      if (!prev.$2.isAfter(budgetStartDay)) break;
      windows.add(prev);
      cursor = prev.$1;
    }
    if (windows.isEmpty) return const [];

    (DateTime, DateTime)? historyRolloverWindow;
    if (budget.rollover) {
      final extra =
          BudgetPeriodHelper.getPreviousPeriodWindow(budget, windows.last.$1);
      if (extra != null && extra.$2.isAfter(budgetStartDay)) {
        historyRolloverWindow = extra;
      }
    }

    final oldestStart = (historyRolloverWindow ?? windows.last).$1;
    final newestEnd = windows.first.$2;

    final allCategories = await _db.select(_db.categories).get();
    final childrenByParentId = <int, List<int>>{};
    for (final c in allCategories) {
      if (c.parentId != null) {
        childrenByParentId.putIfAbsent(c.parentId!, () => []).add(c.id);
      }
    }

    final linkedRows = await (_db.select(_db.budgetCategories)
          ..where((bc) => bc.budgetId.equals(budget.id)))
        .get();
    final rawIds = linkedRows.isNotEmpty
        ? linkedRows.map((r) => r.categoryId).toList()
        : (budget.categoryId != null ? [budget.categoryId!] : const <int>[]);
    final expandedIds = rawIds.isEmpty
        ? null
        : _expandDescendantIds(rawIds, childrenByParentId);

    final txns = await (_db.select(_db.transactions)
          ..where((t) => t.type.equals('expense'))
          ..where((t) => t.excludeFromBudget.equals(false))
          ..where((t) => t.transactionDate.isBiggerOrEqualValue(oldestStart))
          ..where((t) => t.transactionDate.isSmallerThanValue(newestEnd)))
        .get();

    final txnIds = txns.map((t) => t.id).toList();
    final splitsByTxnId = <int, List<TransactionSplit>>{};
    if (txnIds.isNotEmpty) {
      final splits = await (_db.select(_db.transactionSplits)
            ..where((s) => s.transactionId.isIn(txnIds)))
          .get();
      for (final s in splits) {
        splitsByTxnId.putIfAbsent(s.transactionId, () => []).add(s);
      }
    }

    final (accountCurrencies, ratesScaled) = await _loadCurrencyContext();

    final spentByWindow = List<int>.filled(windows.length, 0);
    var extraPrevSpentCents = 0;

    for (final t in txns) {
      final dt = t.transactionDate;
      int? windowIndex;
      for (var i = 0; i < windows.length; i++) {
        if (!dt.isBefore(windows[i].$1) && dt.isBefore(windows[i].$2)) {
          windowIndex = i;
          break;
        }
      }
      final inExtra = windowIndex == null &&
          historyRolloverWindow != null &&
          !dt.isBefore(historyRolloverWindow.$1) &&
          dt.isBefore(historyRolloverWindow.$2);
      if (windowIndex == null && !inExtra) continue;

      final rawSplits = splitsByTxnId[t.id] ?? const <TransactionSplit>[];
      final kesAllocations = _allocateKesCentsForTransaction(
        txn: t,
        rawSplits: rawSplits,
        accountCurrencies: accountCurrencies,
        ratesScaled: ratesScaled,
      );
      for (final alloc in kesAllocations) {
        if (expandedIds != null &&
            (alloc.categoryId == null ||
                !expandedIds.contains(alloc.categoryId))) {
          continue;
        }
        if (windowIndex != null) {
          spentByWindow[windowIndex] += alloc.kesCents;
        } else {
          extraPrevSpentCents += alloc.kesCents;
        }
      }
    }

    final baseCents = CentsConverter.toCents(budget.amount);
    return [
      for (var i = 0; i < windows.length; i++)
        BudgetPeriodSnapshot(
          start: windows[i].$1,
          end: windows[i].$2,
          budgeted: () {
            if (!budget.rollover || !budgetStartDay.isBefore(windows[i].$1)) {
              return budget.amount;
            }
            int? prevSpentCents;
            if (i + 1 < windows.length) {
              prevSpentCents = spentByWindow[i + 1];
            } else if (historyRolloverWindow != null) {
              prevSpentCents = extraPrevSpentCents;
            }
            if (prevSpentCents == null) return budget.amount;
            final carryCents = math.max(0, baseCents - prevSpentCents);
            return CentsConverter.fromCents(baseCents + carryCents);
          }(),
          spent: CentsConverter.fromCents(spentByWindow[i]),
        ),
    ];
  }

  static (DateTime, DateTime) getPeriodWindow(Budget budget, DateTime now) =>
      BudgetPeriodHelper.getPeriodWindow(budget, now);

  static (DateTime, DateTime)? getPreviousPeriodWindow(
    Budget budget,
    DateTime now,
  ) =>
      BudgetPeriodHelper.getPreviousPeriodWindow(budget, now);

  Set<int> _expandDescendantIds(
    Iterable<int> roots,
    Map<int, List<int>> childrenByParentId,
  ) {
    final result = <int>{};
    final queue = <int>[...roots];
    while (queue.isNotEmpty) {
      final id = queue.removeLast();
      if (result.add(id)) {
        final children = childrenByParentId[id];
        if (children != null) {
          queue.addAll(children);
        }
      }
    }
    return result;
  }

  Map<int, int> _buildCategoryBuckets(
    List<Category> selectedCategories,
    Map<int, List<int>> childrenByParentId,
  ) {
    final bucketByCatId = <int, int>{};
    if (selectedCategories.length <= 1) return bucketByCatId;
    final queue = <(int catId, int bucketId)>[];
    for (final cat in selectedCategories) {
      bucketByCatId[cat.id] = cat.id;
      queue.add((cat.id, cat.id));
    }
    while (queue.isNotEmpty) {
      final (catId, bucketId) = queue.removeAt(0);
      for (final childId in childrenByParentId[catId] ?? const <int>[]) {
        if (!bucketByCatId.containsKey(childId)) {
          bucketByCatId[childId] = bucketId;
          queue.add((childId, bucketId));
        }
      }
    }
    return bucketByCatId;
  }

  List<({int? categoryId, int kesCents})> _allocateKesCentsForTransaction({
    required Transaction txn,
    required List<TransactionSplit> rawSplits,
    required Map<int, String> accountCurrencies,
    required Map<String, int> ratesScaled,
  }) {
    final amountCents = CentsConverter.toCents(txn.amount);
    final feeCents = CentsConverter.toCents(txn.transactionCost) +
        CentsConverter.toCents(txn.fulizaFee);
    final allocations = TransactionSplitAllocator.allocateExpenseCents(
      fallbackCategoryId: txn.categoryId,
      amountCents: amountCents,
      feeCents: feeCents,
      splits: [
        for (final s in rawSplits)
          (
            categoryId: s.categoryId,
            amountCents: CentsConverter.toCents(s.amount),
          ),
      ],
    );
    if (allocations.length <= 1) {
      return [
        for (final a in allocations)
          (
            categoryId: a.categoryId,
            kesCents: CashflowCalculator.toKesCents(
              a.cents,
              accountId: txn.accountId,
              accountCurrencies: accountCurrencies,
              ratesScaled: ratesScaled,
            ),
          ),
      ];
    }

    final currency = txn.accountId != null
        ? (accountCurrencies[txn.accountId!] ?? CurrencyConverter.baseCurrency)
        : CurrencyConverter.baseCurrency;
    if (currency.toUpperCase() == CurrencyConverter.baseCurrency) {
      return [
        for (final a in allocations)
          (categoryId: a.categoryId, kesCents: a.cents),
      ];
    }

    final totalRawCents = allocations.fold<int>(0, (sum, a) => sum + a.cents);
    final totalKesCents = CashflowCalculator.toKesCents(
      totalRawCents,
      accountId: txn.accountId,
      accountCurrencies: accountCurrencies,
      ratesScaled: ratesScaled,
    );
    final distributed = TransactionSplitAllocator.distributeProportionally(
      totalKesCents,
      [for (final a in allocations) a.cents],
    );
    return [
      for (var i = 0; i < allocations.length; i++)
        (categoryId: allocations[i].categoryId, kesCents: distributed[i]),
    ];
  }

  Future<(Map<int, String>, Map<String, int>)> _loadCurrencyContext() async {
    final accounts = await _db.select(_db.accounts).get();
    final rates = await _db.select(_db.exchangeRates).get();
    return (
      <int, String>{for (final a in accounts) a.id: a.currency},
      <String, int>{
        ...CurrencyConverter.defaultRatesScaled,
        for (final r in rates) r.currencyCode: r.rateToKesScaled,
      },
    );
  }
}
