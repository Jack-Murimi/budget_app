import 'dart:math' as math;

import '../../../core/database/app_database.dart';
import '../../../core/database/converters/cents_converter.dart';
import '../../../shared/utils/cashflow_calculator.dart';
import '../../../shared/utils/currency_converter.dart';
import '../../accounts/models/account_model.dart';
import '../../budgets/models/budget_model.dart';
import '../../transactions/models/transaction_model.dart';
import '../../transactions/models/transaction_split_allocator.dart';
import '../providers/insights_providers.dart';

enum CoachingSeverity { alert, warning, tip, positive }

enum CoachingAction {
  none,
  openGoals,
  openBudgets,
  openBudgetDetail,
  openFuliza,
  openTransactions,
}

enum CoachingInsightType {
  spendingExceedsIncome,
  overBudget,
  overCategoryCap,
  activeFuliza,
  categorySpike,
  categoryConcentration,
  noSavingsWithSurplus,
  noSavingsGoals,
  noPeriodSavingsWithSurplus,
  noPeriodSavings,
  lowSavingsRate,
  highFeeDrag,
  overallSpendSpike,
  uncategorizedSpend,
  noActiveBudgets,
  strongSavingsRate,
  spendingDown,
  healthyFinances,
}

class CoachingInsight {
  final String id;
  final CoachingInsightType type;
  final CoachingSeverity severity;
  final int priority;
  final CoachingAction action;
  final BudgetWithProgress? budget;
  final int primaryCents;
  final int secondaryCents;
  final int percentage;
  final int count;
  final String label;

  const CoachingInsight({
    required this.id,
    required this.type,
    required this.severity,
    required this.priority,
    this.action = CoachingAction.none,
    this.budget,
    this.primaryCents = 0,
    this.secondaryCents = 0,
    this.percentage = 0,
    this.count = 0,
    this.label = '',
  });

  double get primaryAmount => CentsConverter.fromCents(primaryCents);
  double get secondaryAmount => CentsConverter.fromCents(secondaryCents);
}

class SpendingCoachReport {
  final List<CoachingInsight> insights;
  final int periodSavedCents;
  final int? savingsRatePercent;
  final int alertCount;

  const SpendingCoachReport({
    required this.insights,
    required this.periodSavedCents,
    required this.savingsRatePercent,
    required this.alertCount,
  });

  bool get isEmpty => insights.isEmpty;
  double get periodSaved => CentsConverter.fromCents(periodSavedCents);
}

/// Offline integer-cents coaching engine that detects overspending, budget
/// overruns, fee drag, uncategorized spend, and savings gaps.
abstract final class SpendingCoachEngine {
  static const int _maxInsights = 6;

  static const List<String> _savingsCategoryKeywords = [
    'saving',
    'chama',
    'sacco',
    'mmf',
    'money market',
    'ziidi',
    'invest',
    'akiba',
  ];

  static const List<String> _savingsAccountKeywords = [
    'saving',
    'sacco',
    'mmf',
    'money market',
    'ziidi',
    'chama',
    'm-shwari',
    'mshwari',
    'lock',
    'akiba',
    'stash',
    'invest',
  ];

  static SpendingCoachReport analyze({
    required List<TransactionModel> allTransactions,
    required DateRange range,
    required InsightsPeriod period,
    required InsightsSummary summary,
    required FeeDragSummary feeDrag,
    required List<Category> categories,
    required List<BudgetWithProgress> activeBudgets,
    required List<SavingsGoal> savingsGoals,
    required List<GoalContribution> goalContributions,
    required List<AccountWithBalance> accounts,
    FulizaRecord? latestFuliza,
    Map<int, String>? accountCurrencies,
    Map<String, int> ratesScaled = CurrencyConverter.defaultRatesScaled,
    DateTime? now,
  }) {
    final incomeCents = CentsConverter.toCents(summary.income);
    final expensesCents = CentsConverter.toCents(summary.expenses);
    final previousExpensesCents =
        CentsConverter.toCents(summary.previousExpenses);
    final netCents = incomeCents - expensesCents;

    final categoriesById = <int, Category>{
      for (final c in categories) c.id: c,
    };
    final accountsById = <int, AccountWithBalance>{
      for (final a in accounts) a.id: a,
    };

    // 1. Compute period savings without double-counting linked goal transfers.
    var periodSavedCents = 0;
    final countedTxnIds = <int>{};
    for (final c in goalContributions) {
      if (!range.contains(c.contributionDate)) continue;
      final amtCents = CentsConverter.toCents(c.amount);
      if (amtCents > 0) {
        periodSavedCents += CashflowCalculator.toKesCents(
          amtCents,
          accountId: c.accountId,
          accountCurrencies: accountCurrencies,
          ratesScaled: ratesScaled,
        );
      }
      if (c.transactionId != null) {
        countedTxnIds.add(c.transactionId!);
      }
    }

    for (final t in allTransactions) {
      if (t.type != 'transfer' || !range.contains(t.transactionDate)) continue;
      if (countedTxnIds.contains(t.id)) continue;
      final amtCents = CentsConverter.toCents(t.amount);
      if (amtCents <= 0) continue;

      final cat = t.categoryId != null ? categoriesById[t.categoryId!] : null;
      final toAccount =
          t.toAccountId != null ? accountsById[t.toAccountId!] : null;
      if (_isSavingsTransfer(cat, toAccount)) {
        periodSavedCents += CashflowCalculator.toKesCents(
          amtCents,
          accountId: t.accountId,
          accountCurrencies: accountCurrencies,
          ratesScaled: ratesScaled,
        );
      }
    }

    if (incomeCents == 0 && expensesCents == 0 && periodSavedCents == 0) {
      return const SpendingCoachReport(
        insights: [],
        periodSavedCents: 0,
        savingsRatePercent: null,
        alertCount: 0,
      );
    }

    final savingsRatePercent = incomeCents > 0
        ? ((periodSavedCents * 100) / incomeCents).round()
        : null;

    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final isCurrentPeriod = range.contains(today);
    final prevStart = previousPeriodStart(range);

    // 2. Aggregate current & previous period expenses by top-level parent category.
    final currByParent = <int, int>{};
    final prevByParent = <int, int>{};
    final parentNames = <int, String>{};
    var uncategorizedCents = 0;
    var uncategorizedCount = 0;

    for (final t in allTransactions) {
      if (t.type != 'expense') continue;
      final inCurr = range.contains(t.transactionDate);
      final inPrev = !inCurr &&
          !t.transactionDate.isBefore(prevStart) &&
          t.transactionDate.isBefore(range.start);
      if (!inCurr && !inPrev) continue;

      var txnHasUncat = false;
      for (final alloc in TransactionSplitAllocator.allocateForTransaction(t)) {
        final kesCents = CashflowCalculator.toKesCents(
          alloc.cents,
          accountId: t.accountId,
          accountCurrencies: accountCurrencies,
          ratesScaled: ratesScaled,
        );
        if (kesCents <= 0) continue;

        final top = _resolveTopParent(alloc.categoryId, categoriesById);
        final isUncat = top == null || top.name.trim().toLowerCase() == 'uncategorized';
        if (isUncat) {
          if (inCurr) {
            uncategorizedCents += kesCents;
            txnHasUncat = true;
          }
          continue;
        }

        parentNames[top.id] = top.name;
        if (inCurr) {
          currByParent[top.id] = (currByParent[top.id] ?? 0) + kesCents;
        } else {
          prevByParent[top.id] = (prevByParent[top.id] ?? 0) + kesCents;
        }
      }
      if (txnHasUncat) {
        uncategorizedCount++;
      }
    }

    final insights = <CoachingInsight>[];

    // Rule 1: Spending exceeds income
    if (incomeCents > 0 && expensesCents > incomeCents) {
      insights.add(
        CoachingInsight(
          id: 'spending_exceeds_income',
          type: CoachingInsightType.spendingExceedsIncome,
          severity: CoachingSeverity.alert,
          priority: 10,
          action: CoachingAction.openBudgets,
          primaryCents: expensesCents - incomeCents,
          percentage: ((expensesCents * 100) / incomeCents).round(),
        ),
      );
    }

    // Rule 2: Over budget / over category cap (current period only)
    final liveBudgets = activeBudgets.where((b) => !b.isArchived).toList();
    if (isCurrentPeriod) {
      final overBudgets = liveBudgets.where((b) => b.isOverBudget).toList()
        ..sort((a, b) {
          if (a.isOverall != b.isOverall) {
            return a.isOverall ? 1 : -1;
          }
          return b.overBudgetCents.compareTo(a.overBudgetCents);
        });

      if (overBudgets.isNotEmpty) {
        final worst = overBudgets.first;
        insights.add(
          CoachingInsight(
            id: 'over_budget_${worst.id}',
            type: CoachingInsightType.overBudget,
            severity: CoachingSeverity.alert,
            priority: 15,
            action: CoachingAction.openBudgetDetail,
            budget: worst,
            label: worst.name,
            primaryCents: worst.overBudgetCents,
            percentage: worst.percentage.round(),
            count: overBudgets.length,
          ),
        );
      } else {
        BudgetWithProgress? worstCapBudget;
        BudgetCategoryBreakdown? worstCapBreakdown;
        for (final budget in liveBudgets) {
          for (final bd in budget.categoryBreakdown) {
            if (!bd.isOverCap) continue;
            if (worstCapBreakdown == null ||
                bd.overCapCents > worstCapBreakdown.overCapCents) {
              worstCapBudget = budget;
              worstCapBreakdown = bd;
            }
          }
        }
        if (worstCapBudget != null && worstCapBreakdown != null) {
          insights.add(
            CoachingInsight(
              id: 'over_cap_${worstCapBudget.id}_${worstCapBreakdown.category.id}',
              type: CoachingInsightType.overCategoryCap,
              severity: CoachingSeverity.alert,
              priority: 16,
              action: CoachingAction.openBudgetDetail,
              budget: worstCapBudget,
              label: worstCapBreakdown.category.name,
              primaryCents: worstCapBreakdown.overCapCents,
            ),
          );
        }
      }
    }

    // Rule 3: Active Fuliza overdraft
    if (isCurrentPeriod && latestFuliza != null) {
      final outstandingCents =
          CentsConverter.toCents(latestFuliza.outstandingTotal);
      if (outstandingCents > 0) {
        insights.add(
          CoachingInsight(
            id: 'active_fuliza',
            type: CoachingInsightType.activeFuliza,
            severity: CoachingSeverity.alert,
            priority: 20,
            action: CoachingAction.openFuliza,
            primaryCents: outstandingCents,
          ),
        );
      }
    }

    // Rule 4: Category spend spike vs previous period
    int? spikedCategoryId;
    var bestSpikeDelta = 0;
    var bestSpikeCurr = 0;
    var bestSpikePct = 0;
    for (final entry in currByParent.entries) {
      final catId = entry.key;
      final curr = entry.value;
      final prev = prevByParent[catId] ?? 0;
      final delta = curr - prev;
      if (prev >= 50000 &&
          delta >= 100000 &&
          delta * 100 >= prev * 25 &&
          curr * 100 >= expensesCents * 10 &&
          delta > bestSpikeDelta) {
        spikedCategoryId = catId;
        bestSpikeDelta = delta;
        bestSpikeCurr = curr;
        bestSpikePct = ((delta * 100) / prev).round();
      }
    }
    if (spikedCategoryId != null) {
      insights.add(
        CoachingInsight(
          id: 'category_spike_$spikedCategoryId',
          type: CoachingInsightType.categorySpike,
          severity: CoachingSeverity.warning,
          priority: 25,
          action: CoachingAction.openBudgets,
          label: parentNames[spikedCategoryId] ?? '',
          primaryCents: bestSpikeDelta,
          secondaryCents: bestSpikeCurr,
          percentage: bestSpikePct,
        ),
      );
    }

    // Rule 5: Single category concentration
    if (expensesCents >= 100000 && currByParent.isNotEmpty) {
      final sortedCats = currByParent.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final top = sortedCats.first;
      final topPct = ((top.value * 100) / expensesCents).round();
      final qualifies = top.value * 100 >= expensesCents * 40 &&
          (currByParent.length >= 2 ||
              (incomeCents > 0 && top.value * 100 >= incomeCents * 35));
      if (qualifies && top.key != spikedCategoryId) {
        insights.add(
          CoachingInsight(
            id: 'category_concentration_${top.key}',
            type: CoachingInsightType.categoryConcentration,
            severity: CoachingSeverity.warning,
            priority: 30,
            action: CoachingAction.openBudgets,
            label: parentNames[top.key] ?? '',
            primaryCents: top.value,
            percentage: topPct,
          ),
        );
      }
    }

    // Rule 6: Savings coaching
    if (savingsGoals.isEmpty && periodSavedCents == 0) {
      if (incomeCents > 0 && netCents > 0) {
        final twentyPct = (incomeCents * 20) ~/ 100;
        final suggestedCents =
            math.min(netCents, twentyPct > 0 ? twentyPct : netCents);
        if (suggestedCents > 0) {
          insights.add(
            CoachingInsight(
              id: 'no_savings_with_surplus',
              type: CoachingInsightType.noSavingsWithSurplus,
              severity: CoachingSeverity.warning,
              priority: 32,
              action: CoachingAction.openGoals,
              primaryCents: suggestedCents,
              secondaryCents: netCents,
            ),
          );
        } else {
          insights.add(
            const CoachingInsight(
              id: 'no_savings_goals',
              type: CoachingInsightType.noSavingsGoals,
              severity: CoachingSeverity.tip,
              priority: 32,
              action: CoachingAction.openGoals,
            ),
          );
        }
      } else {
        insights.add(
          const CoachingInsight(
            id: 'no_savings_goals',
            type: CoachingInsightType.noSavingsGoals,
            severity: CoachingSeverity.tip,
            priority: 32,
            action: CoachingAction.openGoals,
          ),
        );
      }
    } else if (savingsGoals.isNotEmpty && periodSavedCents == 0) {
      SavingsGoal? firstIncomplete;
      for (final g in savingsGoals) {
        if (CentsConverter.toCents(g.currentAmount) <
            CentsConverter.toCents(g.targetAmount)) {
          firstIncomplete = g;
          break;
        }
      }
      final goalLabel = firstIncomplete?.name ?? '';
      if (netCents > 0) {
        insights.add(
          CoachingInsight(
            id: 'no_period_savings_with_surplus',
            type: CoachingInsightType.noPeriodSavingsWithSurplus,
            severity: CoachingSeverity.tip,
            priority: 34,
            action: CoachingAction.openGoals,
            label: goalLabel,
            primaryCents: netCents,
          ),
        );
      } else {
        insights.add(
          CoachingInsight(
            id: 'no_period_savings',
            type: CoachingInsightType.noPeriodSavings,
            severity: CoachingSeverity.tip,
            priority: 34,
            action: CoachingAction.openGoals,
            label: goalLabel,
          ),
        );
      }
    } else if (incomeCents > 0 &&
        periodSavedCents > 0 &&
        periodSavedCents * 100 < incomeCents * 10) {
      insights.add(
        CoachingInsight(
          id: 'low_savings_rate',
          type: CoachingInsightType.lowSavingsRate,
          severity: CoachingSeverity.tip,
          priority: 45,
          action: CoachingAction.openGoals,
          primaryCents: periodSavedCents,
          percentage: ((periodSavedCents * 100) / incomeCents).round(),
        ),
      );
    } else if (incomeCents > 0 &&
        periodSavedCents > 0 &&
        periodSavedCents * 100 >= incomeCents * 20 &&
        netCents >= 0) {
      insights.add(
        CoachingInsight(
          id: 'strong_savings_rate',
          type: CoachingInsightType.strongSavingsRate,
          severity: CoachingSeverity.positive,
          priority: 70,
          action: CoachingAction.openGoals,
          primaryCents: periodSavedCents,
          percentage: ((periodSavedCents * 100) / incomeCents).round(),
        ),
      );
    }

    // Rule 7: High M-Pesa / Fuliza fee drag
    final totalFeesCents = CentsConverter.toCents(feeDrag.totalFees);
    if (totalFeesCents > 0 &&
        (totalFeesCents >= 50000 ||
            (expensesCents > 0 && totalFeesCents * 100 >= expensesCents * 3))) {
      insights.add(
        CoachingInsight(
          id: 'high_fee_drag',
          type: CoachingInsightType.highFeeDrag,
          severity: CoachingSeverity.warning,
          priority: 38,
          action: CoachingAction.openFuliza,
          primaryCents: totalFeesCents,
          percentage: expensesCents > 0
              ? ((totalFeesCents * 100) / expensesCents).round()
              : 0,
          count: feeDrag.feeTransactionCount,
        ),
      );
    }

    // Rule 8: Overall spend spike (when no specific category spike already surfaced)
    if (spikedCategoryId == null &&
        previousExpensesCents >= 100000 &&
        (expensesCents - previousExpensesCents) >= 100000 &&
        (expensesCents - previousExpensesCents) * 100 >=
            previousExpensesCents * 20) {
      final delta = expensesCents - previousExpensesCents;
      insights.add(
        CoachingInsight(
          id: 'overall_spend_spike',
          type: CoachingInsightType.overallSpendSpike,
          severity: CoachingSeverity.warning,
          priority: 42,
          action: CoachingAction.openBudgets,
          primaryCents: delta,
          percentage: ((delta * 100) / previousExpensesCents).round(),
        ),
      );
    }

    // Rule 9: Uncategorized expenses
    if (uncategorizedCents > 0 &&
        (uncategorizedCount >= 3 ||
            (expensesCents > 0 &&
                uncategorizedCents * 100 >= expensesCents * 15))) {
      insights.add(
        CoachingInsight(
          id: 'uncategorized_spend',
          type: CoachingInsightType.uncategorizedSpend,
          severity: CoachingSeverity.tip,
          priority: 50,
          action: CoachingAction.openTransactions,
          primaryCents: uncategorizedCents,
          percentage: expensesCents > 0
              ? ((uncategorizedCents * 100) / expensesCents).round()
              : 0,
          count: uncategorizedCount,
        ),
      );
    }

    // Rule 10: No active budgets
    if (isCurrentPeriod && liveBudgets.isEmpty && expensesCents >= 100000) {
      insights.add(
        CoachingInsight(
          id: 'no_active_budgets',
          type: CoachingInsightType.noActiveBudgets,
          severity: CoachingSeverity.tip,
          priority: 55,
          action: CoachingAction.openBudgets,
          primaryCents: expensesCents,
        ),
      );
    }

    // Rule 11: Positive spending trend (completed period or >=75% elapsed)
    final startDayUtc =
        DateTime.utc(range.start.year, range.start.month, range.start.day);
    final endDayUtc =
        DateTime.utc(range.end.year, range.end.month, range.end.day);
    final todayUtc = DateTime.utc(today.year, today.month, today.day);
    final totalDays = math.max(1, endDayUtc.difference(startDayUtc).inDays);
    final elapsedDays =
        (todayUtc.difference(startDayUtc).inDays + 1).clamp(0, totalDays);
    final isCompleted = !range.end.isAfter(today);
    final enoughElapsed = isCompleted || elapsedDays * 4 >= totalDays * 3;
    if (enoughElapsed &&
        previousExpensesCents >= 100000 &&
        expensesCents > 0 &&
        (previousExpensesCents - expensesCents) * 100 >=
            previousExpensesCents * 10) {
      final savedVsPrev = previousExpensesCents - expensesCents;
      insights.add(
        CoachingInsight(
          id: 'spending_down',
          type: CoachingInsightType.spendingDown,
          severity: CoachingSeverity.positive,
          priority: 75,
          action: CoachingAction.none,
          primaryCents: savedVsPrev,
          percentage: ((savedVsPrev * 100) / previousExpensesCents).round(),
        ),
      );
    }

    // Rule 12: Fallback when finances look healthy and nothing else fired
    if (insights.isEmpty) {
      insights.add(
        const CoachingInsight(
          id: 'healthy_finances',
          type: CoachingInsightType.healthyFinances,
          severity: CoachingSeverity.positive,
          priority: 80,
          action: CoachingAction.none,
        ),
      );
    }

    insights.sort((a, b) => a.priority.compareTo(b.priority));
    final trimmed = insights.take(_maxInsights).toList();
    final alertCount = trimmed
        .where((i) =>
            i.severity == CoachingSeverity.alert ||
            i.severity == CoachingSeverity.warning)
        .length;

    return SpendingCoachReport(
      insights: trimmed,
      periodSavedCents: periodSavedCents,
      savingsRatePercent: savingsRatePercent,
      alertCount: alertCount,
    );
  }

  static bool _isSavingsTransfer(
    Category? category,
    AccountWithBalance? toAccount,
  ) {
    if (category != null) {
      if (category.icon == 'savings') return true;
      final lowerCat = category.name.toLowerCase();
      for (final kw in _savingsCategoryKeywords) {
        if (lowerCat.contains(kw)) return true;
      }
    }
    if (toAccount != null) {
      final lowerAcc = toAccount.name.toLowerCase();
      for (final kw in _savingsAccountKeywords) {
        if (lowerAcc.contains(kw)) return true;
      }
    }
    return false;
  }

  static Category? _resolveTopParent(
    int? categoryId,
    Map<int, Category> byId,
  ) {
    if (categoryId == null) return null;
    var current = byId[categoryId];
    if (current == null) return null;
    final visited = <int>{current.id};
    while (current!.parentId != null) {
      final parent = byId[current.parentId!];
      if (parent == null || !visited.add(parent.id)) break;
      current = parent;
    }
    return current;
  }
}
