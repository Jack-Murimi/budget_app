import 'package:intl/intl.dart';

class CurrencyFormatter {
  static final _fmt = NumberFormat('#,##0.00', 'en_KE');

  static String format(double amount, {String currency = 'KES'}) =>
      '$currency ${_fmt.format(amount)}';

  static String formatAmount(
    double amount, {
    bool hidden = false,
    String currency = 'KES',
  }) {
    if (hidden) {
      final label = currency == 'KES' ? 'Ksh' : currency;
      return '$label •••••';
    }
    return format(amount, currency: currency);
  }

  static String formatCompact(double amount, {String currency = 'KES'}) {
    final sign = amount < 0 ? '-' : '';
    final abs = amount.abs();
    if (abs >= 1000000) {
      return '$sign$currency ${(abs / 1000000).toStringAsFixed(1)}M';
    }
    if (abs >= 1000) {
      return '$sign$currency ${(abs / 1000).toStringAsFixed(1)}K';
    }
    return '$sign$currency ${_fmt.format(abs)}';
  }
}
