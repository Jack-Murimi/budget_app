import '../../../core/database/app_database.dart';
import '../../../core/database/converters/cents_converter.dart';

class DebtWithRepayments {
  final Debt debt;
  final List<DebtRepayment> repayments;
  final List<Transaction> disbursements;
  const DebtWithRepayments({required this.debt, required this.repayments, this.disbursements = const []});
  int get outstandingCents => CentsConverter.toCents(debt.outstanding);
  double get repaid => CentsConverter.fromCents(
      CentsConverter.toCents(debt.principal) +
          CentsConverter.toCents(debt.interest) -
          outstandingCents);
  bool get hasExcess => debt.direction == 'lent' && outstandingCents < 0;
  double get excessAmount =>
      hasExcess ? CentsConverter.fromCents(-outstandingCents) : 0.0;
  bool get isSettled =>
      debt.direction == 'lent' ? outstandingCents == 0 : outstandingCents <= 0;
}
