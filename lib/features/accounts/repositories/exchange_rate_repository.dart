import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../shared/utils/currency_converter.dart';

class ExchangeRateRepository {
  ExchangeRateRepository(this._db);

  final AppDatabase _db;

  Stream<List<ExchangeRate>> watchRates() {
    return (_db.select(_db.exchangeRates)
          ..orderBy([(r) => OrderingTerm.asc(r.currencyCode)]))
        .watch();
  }

  Future<void> upsertRate({
    required String currencyCode,
    required double rateToKes,
  }) async {
    final code = currencyCode.trim().toUpperCase();
    if (code.length != 3 || rateToKes <= 0) {
      throw ArgumentError('Invalid currency code or rate');
    }
    final scaled = (rateToKes * CurrencyConverter.scale).round();
    await _db.into(_db.exchangeRates).insertOnConflictUpdate(
          ExchangeRatesCompanion.insert(
            currencyCode: code,
            rateToKesScaled: scaled,
            updatedAt: Value(DateTime.now()),
          ),
        );
  }
}
