import '../../core/database/converters/cents_converter.dart';
import '../../features/transactions/models/transaction_model.dart';
import 'currency_converter.dart';

/// Shared integer-cents cashflow helpers to prevent floating-point drift
/// and ensure transfers and transaction fees are handled uniformly.
class CashflowCalculator {
  const CashflowCalculator._();

  /// Total outflow in integer cents for a single transaction,
  /// including transaction cost and Fuliza access fee.
  static int expenseTotalCents(TransactionModel t) =>
      CentsConverter.toCents(t.amount) +
      CentsConverter.toCents(t.transactionCost) +
      CentsConverter.toCents(t.fulizaFee);

  /// Total outflow in KES for a single transaction.
  static double expenseTotal(TransactionModel t) =>
      CentsConverter.fromCents(expenseTotalCents(t));

  /// Converts [amountCents] from [accountId]'s currency into KES cents.
  static int toKesCents(
    int amountCents, {
    required int? accountId,
    Map<int, String>? accountCurrencies,
    Map<String, int> ratesScaled = CurrencyConverter.defaultRatesScaled,
  }) {
    if (accountId == null || accountCurrencies == null) return amountCents;
    final currency = accountCurrencies[accountId];
    if (currency == null || currency == CurrencyConverter.baseCurrency) {
      return amountCents;
    }
    return CurrencyConverter.convertToKesCents(
      amountCents: amountCents,
      currency: currency,
      ratesScaled: ratesScaled,
    );
  }

  /// Summarizes income, expenses (including fees), and net cashflow.
  /// Transfers are explicitly excluded from income and expenses.
  static ({double income, double expenses, double net}) summarize(
    Iterable<TransactionModel> transactions, {
    Map<int, String>? accountCurrencies,
    Map<String, int> ratesScaled = CurrencyConverter.defaultRatesScaled,
  }) {
    var incomeCents = 0;
    var expenseCents = 0;
    for (final t in transactions) {
      if (t.type == 'income') {
        incomeCents += toKesCents(
          CentsConverter.toCents(t.amount),
          accountId: t.accountId,
          accountCurrencies: accountCurrencies,
          ratesScaled: ratesScaled,
        );
      } else if (t.type == 'expense') {
        expenseCents += toKesCents(
          expenseTotalCents(t),
          accountId: t.accountId,
          accountCurrencies: accountCurrencies,
          ratesScaled: ratesScaled,
        );
      }
    }
    return (
      income: CentsConverter.fromCents(incomeCents),
      expenses: CentsConverter.fromCents(expenseCents),
      net: CentsConverter.fromCents(incomeCents - expenseCents),
    );
  }
}
