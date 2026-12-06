import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/converters/cents_converter.dart';
import '../../../main.dart';
import '../../../shared/utils/currency_converter.dart';
import '../repositories/account_repository.dart';
import '../repositories/exchange_rate_repository.dart';
import '../models/account_model.dart';

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  return AccountRepository(ref.watch(dbProvider));
});

final exchangeRateRepositoryProvider = Provider<ExchangeRateRepository>((ref) {
  return ExchangeRateRepository(ref.watch(dbProvider));
});

final exchangeRatesProvider = StreamProvider<List<ExchangeRate>>((ref) {
  return ref.watch(exchangeRateRepositoryProvider).watchRates();
});

final exchangeRateMapProvider = Provider<Map<String, int>>((ref) {
  final rates = ref.watch(exchangeRatesProvider).valueOrNull ?? const [];
  if (rates.isEmpty) return CurrencyConverter.defaultRatesScaled;
  return {
    ...CurrencyConverter.defaultRatesScaled,
    for (final r in rates) r.currencyCode: r.rateToKesScaled,
  };
});

final accountCurrencyMapProvider = Provider<Map<int, String>>((ref) {
  final accounts =
      ref.watch(allAccountsWithBalanceProvider).valueOrNull ?? const [];
  return {
    for (final a in accounts) a.id: a.currency,
  };
});

final accountsWithBalanceProvider = StreamProvider<List<AccountWithBalance>>((ref) {
  return ref.watch(accountRepositoryProvider).watchAccountsWithBalance();
});

final allAccountsWithBalanceProvider =
    StreamProvider<List<AccountWithBalance>>((ref) {
  return ref
      .watch(accountRepositoryProvider)
      .watchAccountsWithBalance(includeArchived: true);
});

final totalNetWorthProvider = Provider<AsyncValue<double>>((ref) {
  final accountsAsync = ref.watch(accountsWithBalanceProvider);
  final rates = ref.watch(exchangeRateMapProvider);
  return accountsAsync.whenData((accounts) {
    var totalKesCents = 0;
    for (final a in accounts) {
      if (a.isArchived) continue;
      totalKesCents += CurrencyConverter.convertToKesCents(
        amountCents: CentsConverter.toCents(a.balance),
        currency: a.currency,
        ratesScaled: rates,
      );
    }
    return CentsConverter.fromCents(totalKesCents);
  });
});

final accountTransactionsProvider = StreamProvider.autoDispose.family<List<Transaction>, int>((ref, accountId) {
  return ref.watch(accountRepositoryProvider).watchTransactionsByAccount(accountId);
});
