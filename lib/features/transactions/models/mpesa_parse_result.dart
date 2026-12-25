enum MobileMoneyProvider {
  mpesa,
  airtel;

  String get displayName => switch (this) {
        MobileMoneyProvider.mpesa => 'M-Pesa',
        MobileMoneyProvider.airtel => 'Airtel Money',
      };

  String get accountType => switch (this) {
        MobileMoneyProvider.mpesa => 'mpesa',
        MobileMoneyProvider.airtel => 'airtel',
      };
}

/// Result of parsing an M-Pesa or Airtel Money SMS message.
/// Fields that MUST be manually set by user: header, categoryId.
/// Fields auto-filled: transactionDate, amount, transactionCost,
///                     counterpartyName, counterpartyAccount, mpesaRef, type.
class MpesaParseResult {
  final String mpesaRef;
  final double amount;
  final double transactionCost;
  final DateTime transactionDate;
  final String counterpartyName;
  final String counterpartyAccount;
  final MpesaTransactionType type;
  final MobileMoneyProvider provider;
  final String? transactionTypeOverride;
  final double newBalance;
  final bool isValid;
  final String? errorMessage;

  // Fuliza fields — populated when parsing a fulizaDrawdown or fulizaRepayment message
  final double fulizaAmount; // how much Fuliza credited
  final double fulizaAccessFee; // Fuliza's daily access fee
  final double outstandingTotal; // total Fuliza outstanding after drawdown/repayment
  final DateTime? fulizaDueDate; // repayment due date
  final double fulizaRepaymentAmount; // portion of a received txn auto-used to repay Fuliza
  final bool isFullFulizaRepayment;
  final bool hasExplicitFulizaOutstanding;

  const MpesaParseResult({
    required this.mpesaRef,
    required this.amount,
    required this.transactionCost,
    required this.transactionDate,
    required this.counterpartyName,
    required this.counterpartyAccount,
    required this.type,
    this.provider = MobileMoneyProvider.mpesa,
    this.transactionTypeOverride,
    required this.newBalance,
    required this.isValid,
    this.errorMessage,
    this.fulizaAmount = 0.0,
    this.fulizaAccessFee = 0.0,
    this.outstandingTotal = 0.0,
    this.fulizaDueDate,
    this.fulizaRepaymentAmount = 0.0,
    this.isFullFulizaRepayment = false,
    this.hasExplicitFulizaOutstanding = false,
  });

  bool get hasFulizaRepayment => fulizaRepaymentAmount > 0;

  /// Effective ledger transaction type ('income' | 'expense' | 'transfer'),
  /// respecting per-message direction overrides for Pochi & M-Shwari savings.
  String get resolvedTransactionType =>
      transactionTypeOverride ?? type.transactionType;

  MpesaParseResult copyWith({
    DateTime? transactionDate,
    MobileMoneyProvider? provider,
    double? fulizaAmount,
    double? fulizaAccessFee,
    double? fulizaRepaymentAmount,
    String? transactionTypeOverride,
    bool? isFullFulizaRepayment,
    bool? hasExplicitFulizaOutstanding,
  }) =>
      MpesaParseResult(
        mpesaRef: mpesaRef,
        amount: amount,
        transactionCost: transactionCost,
        transactionDate: transactionDate ?? this.transactionDate,
        counterpartyName: counterpartyName,
        counterpartyAccount: counterpartyAccount,
        type: type,
        provider: provider ?? this.provider,
        transactionTypeOverride:
            transactionTypeOverride ?? this.transactionTypeOverride,
        newBalance: newBalance,
        isValid: isValid,
        errorMessage: errorMessage,
        fulizaAmount: fulizaAmount ?? this.fulizaAmount,
        fulizaAccessFee: fulizaAccessFee ?? this.fulizaAccessFee,
        outstandingTotal: outstandingTotal,
        fulizaDueDate: fulizaDueDate,
        fulizaRepaymentAmount:
            fulizaRepaymentAmount ?? this.fulizaRepaymentAmount,
        isFullFulizaRepayment:
            isFullFulizaRepayment ?? this.isFullFulizaRepayment,
        hasExplicitFulizaOutstanding:
            hasExplicitFulizaOutstanding ?? this.hasExplicitFulizaOutstanding,
      );

  /// Auto-generated description from counterparty name.
  String get autoDescription {
    if (counterpartyName.isNotEmpty) return counterpartyName;
    if (type == MpesaTransactionType.unknown &&
        provider == MobileMoneyProvider.airtel) {
      return 'Airtel Money Transaction';
    }
    return type.defaultDescription;
  }

  static MpesaParseResult invalid(String error) => MpesaParseResult(
        mpesaRef: '',
        amount: 0,
        transactionCost: 0,
        transactionDate: DateTime.now(),
        counterpartyName: '',
        counterpartyAccount: '',
        type: MpesaTransactionType.unknown,
        newBalance: 0,
        isValid: false,
        errorMessage: error,
      );
}

enum MpesaTransactionType {
  sendMoney,
  receiveMoney,
  paybill,
  buyGoods,
  withdraw,
  agentCashout, // "Give Ksh... cash to NAME"
  fulizaDrawdown, // Fuliza credit — paired with send, skip saving
  fulizaRepayment, // Paying back Fuliza
  airtime,
  bundle, // Data / voice bundle purchase
  pochiLaBiashara, // Pochi la Biashara inflow/outflow
  mShwariLoan, // M-Shwari loan disbursement
  mShwariRepayment, // M-Shwari loan repayment
  mShwariSavings, // M-Shwari lock/unlock/deposit/withdraw savings
  hustlerFundLoan, // Hustler Fund loan disbursement
  hustlerFundRepayment, // Hustler Fund loan repayment
  kcbMpesa, // KCB M-PESA deposit/withdraw/loan
  ziidiMmf, // Safaricom Ziidi MMF transfer/withdrawal
  reversal, // Safaricom / Airtel transaction reversal
  unknown;

  String get defaultDescription => switch (this) {
        MpesaTransactionType.sendMoney => 'Send Money',
        MpesaTransactionType.receiveMoney => 'Received Money',
        MpesaTransactionType.paybill => 'Paybill Payment',
        MpesaTransactionType.buyGoods => 'Buy Goods',
        MpesaTransactionType.withdraw => 'Withdrawal',
        MpesaTransactionType.agentCashout => 'Agent Cashout',
        MpesaTransactionType.fulizaDrawdown => 'Fuliza Drawdown',
        MpesaTransactionType.fulizaRepayment => 'Fuliza Repayment',
        MpesaTransactionType.airtime => 'Airtime',
        MpesaTransactionType.bundle => 'Data / Voice Bundle',
        MpesaTransactionType.pochiLaBiashara => 'Pochi la Biashara',
        MpesaTransactionType.mShwariLoan => 'M-Shwari Loan',
        MpesaTransactionType.mShwariRepayment => 'M-Shwari Repayment',
        MpesaTransactionType.mShwariSavings => 'M-Shwari Savings',
        MpesaTransactionType.hustlerFundLoan => 'Hustler Fund Loan',
        MpesaTransactionType.hustlerFundRepayment => 'Hustler Fund Repayment',
        MpesaTransactionType.kcbMpesa => 'KCB M-PESA',
        MpesaTransactionType.ziidiMmf => 'Ziidi MMF',
        MpesaTransactionType.reversal => 'Reversal',
        MpesaTransactionType.unknown => 'M-Pesa Transaction',
      };

  String get transactionType => switch (this) {
        MpesaTransactionType.receiveMoney => 'income',
        MpesaTransactionType.pochiLaBiashara => 'income', // default; overridden per SMS
        MpesaTransactionType.mShwariLoan => 'income',
        MpesaTransactionType.hustlerFundLoan => 'income',
        MpesaTransactionType.mShwariSavings => 'transfer', // default; overridden per SMS
        MpesaTransactionType.kcbMpesa => 'transfer', // default; overridden per SMS
        MpesaTransactionType.ziidiMmf => 'transfer', // default; overridden per SMS
        MpesaTransactionType.reversal => 'income', // money comes back
        _ => 'expense',
      };
}
