import 'dart:math' as math;

import '../../../core/database/app_database.dart';
import '../../../core/database/converters/cents_converter.dart';
import '../../../shared/utils/currency_converter.dart';

class BudgetCategoryBreakdown {
  final Category category;
  final double spent;
  final int transactionCount;
  final double? capAmount;

  const BudgetCategoryBreakdown({
    required this.category,
    required this.spent,
    required this.transactionCount,
    this.capAmount,
  });

  int get spentCents => CentsConverter.toCents(spent);
  int? get capAmountCents =>
      capAmount != null ? CentsConverter.toCents(capAmount!) : null;

  bool get hasCap => capAmountCents != null && capAmountCents! > 0;
  bool get isOverCap => hasCap && spentCents > capAmountCents!;
  int get overCapCents => hasCap ? math.max(0, spentCents - capAmountCents!) : 0;
  double get overCapAmount => CentsConverter.fromCents(overCapCents);
  double get capProgress =>
      hasCap ? (spentCents / capAmountCents!).clamp(0.0, 1.0) : 0.0;
}

class BudgetWithProgress {
  final Budget budget;
  final double spent;
  final double rolloverAmount;
  final List<Category> categories;
  final List<BudgetCategoryBreakdown> categoryBreakdown;
  final String? categoryName;
  final String? categoryColorHex;
  final String? categoryIcon;

  const BudgetWithProgress({
    required this.budget,
    required this.spent,
    this.rolloverAmount = 0.0,
    this.categories = const [],
    this.categoryBreakdown = const [],
    this.categoryName,
    this.categoryColorHex,
    this.categoryIcon,
  });

  int get id => budget.id;
  String get name => budget.name;
  double get baseAmount => budget.amount;
  int get spentCents => CentsConverter.toCents(spent);
  int get baseAmountCents => CentsConverter.toCents(budget.amount);
  int get rolloverCents => CentsConverter.toCents(rolloverAmount);
  int get amountCents => baseAmountCents + rolloverCents;
  double get amount => CentsConverter.fromCents(amountCents);
  String get period => budget.period;
  int? get categoryId =>
      categories.isNotEmpty ? categories.first.id : budget.categoryId;
  List<int> get categoryIds => categories.isNotEmpty
      ? categories.map((c) => c.id).toList()
      : (budget.categoryId != null ? [budget.categoryId!] : const []);
  bool get isOverall => categories.isEmpty && budget.categoryId == null;
  bool get isMultiCategory => categories.length > 1;
  String get categorySummary => categories.isNotEmpty
      ? categories.map((c) => c.name).join(' · ')
      : (categoryName ?? '');
  int get remainingCents => amountCents - spentCents;
  double get remaining => CentsConverter.fromCents(remainingCents);
  int get overBudgetCents => math.max(0, spentCents - amountCents);
  double get overBudgetAmount => CentsConverter.fromCents(overBudgetCents);
  double get progress =>
      amountCents > 0 ? (spentCents / amountCents).clamp(0.0, 1.0) : 0.0;
  double get percentage =>
      amountCents > 0 ? (spentCents / amountCents * 100) : 0.0;
  bool get isOverBudget => spentCents > amountCents;
  bool get isAtOrAboveWarning =>
      amountCents > 0 && spentCents * 100 >= amountCents * 80;
  bool get isArchived => budget.isArchived;
}

class BudgetFormResult {
  final BudgetsCompanion companion;
  final List<int> categoryIds;
  final Map<int, double?> categoryCaps;

  const BudgetFormResult({
    required this.companion,
    required this.categoryIds,
    this.categoryCaps = const {},
  });
}

class BudgetPeriodSnapshot {
  final DateTime start;
  final DateTime end;
  final double budgeted;
  final double spent;

  const BudgetPeriodSnapshot({
    required this.start,
    required this.end,
    required this.budgeted,
    required this.spent,
  });

  int get budgetedCents => CentsConverter.toCents(budgeted);
  int get spentCents => CentsConverter.toCents(spent);
  bool get isOverBudget => spentCents > budgetedCents;
  double get progress =>
      budgetedCents > 0 ? (spentCents / budgetedCents).clamp(0.0, 1.0) : 0.0;
}

class BudgetTransactionContribution {
  final Transaction transaction;
  final int contributedKesCents;
  final int fullTxnKesCents;
  final String currency;
  final int originalTotalCents;
  final bool isSplit;

  const BudgetTransactionContribution({
    required this.transaction,
    required this.contributedKesCents,
    required this.fullTxnKesCents,
    required this.currency,
    required this.originalTotalCents,
    required this.isSplit,
  });

  double get contributedKes => CentsConverter.fromCents(contributedKesCents);
  double get fullTxnKes => CentsConverter.fromCents(fullTxnKesCents);
  double get originalTotal => CentsConverter.fromCents(originalTotalCents);
  bool get isPartialSplit => isSplit && contributedKesCents < fullTxnKesCents;
  bool get isForeignCurrency =>
      currency.toUpperCase() != CurrencyConverter.baseCurrency;
}

/// Period-grouped overview combining manual overall caps (if any) with all
/// active category budgets in the same [period] (`monthly`, `weekly`, `custom`).
class BudgetPeriodOverview {
  final String period;
  final DateTime? windowStart;
  final DateTime? windowEnd;
  final List<BudgetWithProgress> manualOverallBudgets;
  final List<BudgetWithProgress> categoryBudgets;
  final int manualOverallCents;
  final int allocatedCents;
  final int allPeriodSpentCents;
  final int coveredSpentCents;
  final bool hasOverlappingCategories;

  const BudgetPeriodOverview({
    required this.period,
    required this.windowStart,
    required this.windowEnd,
    required this.manualOverallBudgets,
    required this.categoryBudgets,
    required this.manualOverallCents,
    required this.allocatedCents,
    required this.allPeriodSpentCents,
    required this.coveredSpentCents,
    required this.hasOverlappingCategories,
  });

  bool get hasManualOverall => manualOverallBudgets.isNotEmpty;
  bool get hasSingleManualOverall => manualOverallBudgets.length == 1;
  bool get hasMultipleManualOveralls => manualOverallBudgets.length > 1;
  int get budgetCount => manualOverallBudgets.length + categoryBudgets.length;
  int get categoryBudgetCount => categoryBudgets.length;

  int get effectiveLimitCents =>
      hasManualOverall ? manualOverallCents : allocatedCents;
  int get effectiveSpentCents =>
      hasManualOverall ? allPeriodSpentCents : coveredSpentCents;
  int get remainingCents => effectiveLimitCents - effectiveSpentCents;
  int get overBudgetCents =>
      math.max(0, effectiveSpentCents - effectiveLimitCents);
  int get unbudgetedSpentCents =>
      math.max(0, allPeriodSpentCents - coveredSpentCents);

  int get allocationDeltaCents => manualOverallCents - allocatedCents;
  bool get isOverAllocated =>
      hasManualOverall && allocatedCents > manualOverallCents;
  int get overAllocatedCents =>
      isOverAllocated ? allocatedCents - manualOverallCents : 0;
  int get unallocatedCents =>
      hasManualOverall && manualOverallCents > allocatedCents
          ? manualOverallCents - allocatedCents
          : 0;

  bool get isOverBudget => effectiveSpentCents > effectiveLimitCents;
  bool get isAtOrAboveWarning =>
      effectiveLimitCents > 0 &&
      effectiveSpentCents * 100 >= effectiveLimitCents * 80;

  double get effectiveLimit => CentsConverter.fromCents(effectiveLimitCents);
  double get effectiveSpent => CentsConverter.fromCents(effectiveSpentCents);
  double get remaining => CentsConverter.fromCents(remainingCents);
  double get overBudgetAmount => CentsConverter.fromCents(overBudgetCents);
  double get allocatedAmount => CentsConverter.fromCents(allocatedCents);
  double get manualOverallAmount => CentsConverter.fromCents(manualOverallCents);
  double get allPeriodSpent => CentsConverter.fromCents(allPeriodSpentCents);
  double get coveredSpent => CentsConverter.fromCents(coveredSpentCents);
  double get unbudgetedSpent => CentsConverter.fromCents(unbudgetedSpentCents);
  double get overAllocatedAmount => CentsConverter.fromCents(overAllocatedCents);
  double get unallocatedAmount => CentsConverter.fromCents(unallocatedCents);

  double get progress => effectiveLimitCents > 0
      ? (effectiveSpentCents / effectiveLimitCents).clamp(0.0, 1.0)
      : 0.0;
  double get percentage => effectiveLimitCents > 0
      ? (effectiveSpentCents / effectiveLimitCents * 100)
      : 0.0;

  BudgetWithProgress? toSyntheticBudgetWithProgress() {
    if (windowStart == null) return null;
    if (hasSingleManualOverall) {
      return manualOverallBudgets.first;
    }
    final endExclusive = windowEnd;
    final inclusiveEnd = (period == 'custom' && endExclusive != null)
        ? DateTime(endExclusive.year, endExclusive.month, endExclusive.day - 1)
        : null;
    return BudgetWithProgress(
      budget: Budget(
        id: -1,
        name: 'Overall Budget',
        amount: effectiveLimit,
        period: period,
        categoryId: null,
        startDate: windowStart!,
        endDate: inclusiveEnd,
        rollover: false,
        isArchived: false,
        createdAt: windowStart!,
      ),
      spent: effectiveSpent,
    );
  }
}

class BudgetsDashboardData {
  final List<BudgetWithProgress> allBudgets;
  final List<BudgetWithProgress> activeBudgets;
  final List<BudgetWithProgress> archivedBudgets;
  final List<BudgetPeriodOverview> activeOverviews;

  const BudgetsDashboardData({
    required this.allBudgets,
    required this.activeBudgets,
    required this.archivedBudgets,
    required this.activeOverviews,
  });

  BudgetPeriodOverview? get primaryOverview {
    for (final o in activeOverviews) {
      if (o.hasManualOverall && o.period == 'monthly') return o;
    }
    for (final o in activeOverviews) {
      if (o.hasManualOverall) return o;
    }
    return activeOverviews.isNotEmpty ? activeOverviews.first : null;
  }

  BudgetPeriodOverview? overviewForPeriod(String period) {
    for (final o in activeOverviews) {
      if (o.period == period) return o;
    }
    return null;
  }
}
