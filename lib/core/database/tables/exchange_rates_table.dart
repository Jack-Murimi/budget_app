import 'package:drift/drift.dart';

/// Stores exchange rates relative to KES using 10,000x fixed-point scaling
/// (e.g. 1 USD = 129.50 KES -> rateToKesScaled = 1295000).
class ExchangeRates extends Table {
  TextColumn get currencyCode => text().withLength(min: 3, max: 3)();
  IntColumn get rateToKesScaled => integer()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {currencyCode};
}
