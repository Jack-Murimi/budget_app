import 'dart:math' as math;

import 'transaction_model.dart';
import '../../../core/database/converters/cents_converter.dart';

/// Distributes an expense transaction's base amount + fees across its splits in
/// exact integer cents so budgets and charts never suffer rounding drift or
/// double-counting.
abstract final class TransactionSplitAllocator {
  /// Distributes [totalCents] across items with [weights] using largest-remainder
  /// integer-cents allocation so the returned slices sum exactly to [totalCents].
  static List<int> distributeProportionally(
    int totalCents,
    List<int> weights,
  ) {
    if (weights.isEmpty) return const [];
    final totalWeight = weights.fold<int>(0, (sum, w) => sum + math.max(0, w));
    if (totalWeight <= 0 || totalCents <= 0) {
      return List<int>.filled(weights.length, 0);
    }

    final floors = <int>[];
    final remainders = <({int index, int rem, int weight})>[];
    var floorSum = 0;

    for (var i = 0; i < weights.length; i++) {
      final w = math.max(0, weights[i]);
      final numer = totalCents * w;
      final floorVal = numer ~/ totalWeight;
      final rem = numer % totalWeight;
      floors.add(floorVal);
      floorSum += floorVal;
      remainders.add((index: i, rem: rem, weight: w));
    }

    final leftover = totalCents - floorSum;
    remainders.sort((a, b) {
      final rCmp = b.rem.compareTo(a.rem);
      if (rCmp != 0) return rCmp;
      final wCmp = b.weight.compareTo(a.weight);
      if (wCmp != 0) return wCmp;
      return a.index.compareTo(b.index);
    });

    for (var i = 0; i < leftover; i++) {
      floors[remainders[i].index] += 1;
    }
    return floors;
  }

  static List<({int? categoryId, int cents})> allocateExpenseCents({
    required int? fallbackCategoryId,
    required int amountCents,
    required int feeCents,
    required List<({int categoryId, int amountCents})> splits,
  }) {
    final safeFeeCents = feeCents > 0 ? feeCents : 0;
    final validSplits = [
      for (final s in splits)
        if (s.amountCents > 0) s,
    ];
    if (validSplits.isEmpty || amountCents <= 0) {
      final total = math.max(0, amountCents + safeFeeCents);
      return [(categoryId: fallbackCategoryId, cents: total)];
    }

    final rawTotalSplitCents =
        validSplits.fold<int>(0, (sum, s) => sum + s.amountCents);

    final List<({int? categoryId, int amountCents})> workingSplits;
    if (rawTotalSplitCents > amountCents) {
      // Scale over-allocated drifted rows proportionally so slices still sum to amountCents.
      final scaled = distributeProportionally(
        amountCents,
        [for (final s in validSplits) s.amountCents],
      );
      workingSplits = [
        for (var i = 0; i < validSplits.length; i++)
          if (scaled[i] > 0)
            (categoryId: validSplits[i].categoryId, amountCents: scaled[i]),
      ];
    } else {
      // Guard against underflow rows where split sum is less than amountCents
      // so allocated slices always sum to amountCents + safeFeeCents.
      workingSplits = [
        for (final s in validSplits)
          (categoryId: s.categoryId, amountCents: s.amountCents),
        if (rawTotalSplitCents < amountCents)
          (
            categoryId: fallbackCategoryId,
            amountCents: amountCents - rawTotalSplitCents,
          ),
      ];
    }

    if (workingSplits.isEmpty) {
      return [(categoryId: fallbackCategoryId, cents: amountCents + safeFeeCents)];
    }

    if (safeFeeCents <= 0) {
      return [
        for (final s in workingSplits)
          (categoryId: s.categoryId, cents: s.amountCents),
      ];
    }

    final allocatedFees = distributeProportionally(
      safeFeeCents,
      [for (final s in workingSplits) s.amountCents],
    );
    return [
      for (var i = 0; i < workingSplits.length; i++)
        (
          categoryId: workingSplits[i].categoryId,
          cents: workingSplits[i].amountCents + allocatedFees[i],
        ),
    ];
  }

  static List<({int? categoryId, int cents})> allocateForTransaction(
    TransactionModel txn,
  ) {
    final amountCents = CentsConverter.toCents(txn.amount);
    final feeCents = CentsConverter.toCents(txn.transactionCost) +
        CentsConverter.toCents(txn.fulizaFee);
    return allocateExpenseCents(
      fallbackCategoryId: txn.categoryId,
      amountCents: amountCents,
      feeCents: feeCents,
      splits: [
        for (final s in txn.splits)
          (categoryId: s.categoryId, amountCents: CentsConverter.toCents(s.amount)),
      ],
    );
  }
}
