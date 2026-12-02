import '../../core/database/converters/cents_converter.dart';

/// Pure integer-cents currency conversion using 10,000x scaled rates to KES.
abstract final class CurrencyConverter {
  static const String baseCurrency = 'KES';
  static const int scale = 10000;

  static const List<String> supportedCurrencies = [
    'KES',
    'USD',
    'EUR',
    'GBP',
    'UGX',
    'TZS',
  ];

  /// Default rates: 1 unit of currency in KES * 10,000.
  static const Map<String, int> defaultRatesScaled = {
    'KES': 10000,
    'USD': 1295000, // 129.50 KES
    'EUR': 1380000, // 138.00 KES
    'GBP': 1640000, // 164.00 KES
    'UGX': 350, // 0.035 KES
    'TZS': 500, // 0.050 KES
  };

  static int convertToKesCents({
    required int amountCents,
    required String currency,
    required Map<String, int> ratesScaled,
  }) {
    final code = currency.toUpperCase();
    if (code == baseCurrency) return amountCents;
    final rate = ratesScaled[code] ?? defaultRatesScaled[code];
    if (rate == null || rate <= 0) return amountCents;
    final product = amountCents * rate;
    if (product >= 0) {
      return (product + (scale ~/ 2)) ~/ scale;
    }
    return -((-product + (scale ~/ 2)) ~/ scale);
  }

  static double convertToKes({
    required double amount,
    required String currency,
    required Map<String, int> ratesScaled,
  }) {
    final cents = CentsConverter.toCents(amount);
    return CentsConverter.fromCents(
      convertToKesCents(
        amountCents: cents,
        currency: currency,
        ratesScaled: ratesScaled,
      ),
    );
  }
}
