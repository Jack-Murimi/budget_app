import '../models/mpesa_parse_result.dart';

/// Result of splitting and parsing a multi-message M-Pesa text block.
class MpesaBatchSplit {
  final List<MpesaParseResult> valid;
  final List<String> unparsedSegments;

  const MpesaBatchSplit({
    required this.valid,
    required this.unparsedSegments,
  });
}

/// Parses M-Pesa and Airtel Money SMS messages into structured data.
/// Auto-fills: ref, amount, cost, date/time, counterparty, type, balance.
/// Never fills: header, category — user must set those.
class MpesaParser {
  // Ref: 8-14 alphanumeric chars at message start (before "Confirmed")
  static final _refRe = RegExp(
    r'^([A-Z0-9]{8,14})\s+(?:[Cc]onfirmed|CONFIRMED)\b',
    multiLine: false,
  );

  // Leading Airtel Money TID ref (e.g. "TID:P3U8LGIH9EW.")
  static final _leadingTidRe = RegExp(
    r'^(?:[Tt][Ii][Dd])\s*:\s*([A-Z0-9]{8,14})\b\.?',
  );
  static final _senderTidClauseRe = RegExp(
    r'\bSender[\s\n]+(?:[Tt][Ii][Dd])\s*:\s*[A-Z0-9]{8,14}\b\.?',
    caseSensitive: false,
  );
  static final _anyTidRe = RegExp(
    r'\b(?:[Tt][Ii][Dd])\s*:\s*([A-Z0-9]{8,14})\b',
  );

  // Confirmed keyword check (case-insensitive, word-bounded so "Unconfirmed" fails)
  static final _confirmedRe = RegExp(r'\bconfirmed\b', caseSensitive: false);

  // Failure keyword guard for non-"Confirmed" (TID-only) messages
  static final _failedRe = RegExp(
    r'\b(?:unconfirmed|failed|unsuccessful|declined|cancelled|insufficient\s+(?:funds|balance))\b',
    caseSensitive: false,
  );

  // Batch anchor: transaction reference followed by "Confirmed" OR Airtel "TID:<ref>"
  static final _batchAnchorRe = RegExp(
    r'(?:^|[\s\n])((?:[A-Z0-9]{8,14}\s+(?:[Cc]onfirmed|CONFIRMED)\b|(?:[Tt][Ii][Dd])\s*:\s*[A-Z0-9]{8,14}\b\.?))',
    multiLine: true,
  );
  static final _senderTidPrefixRe = RegExp(
    r'\bSender\s*$',
    caseSensitive: false,
  );

  // Pure sender/timestamp prefix lines like "[12/11, 14:30] MPESA:" or "Airtel Money:"
  static final _senderPrefixLineRe = RegExp(
    r'^\s*(?:\[?\d{1,2}/\d{1,2}(?:/\d{2,4})?(?:[,\s]+\d{1,2}:\d{2}(?:\s*(?:AM|PM))?)?\]?\s*)?(?:M-?PESA|Airtel(?:\s*Money)?)\s*:?\s*$',
    caseSensitive: false,
  );
  static final _trailingSenderPrefixRe = RegExp(
    r'(?:^|\n)\s*(?:\[?\d{1,2}/\d{1,2}(?:/\d{2,4})?(?:[,\s]+\d{1,2}:\d{2}(?:\s*(?:AM|PM))?)?\]?\s*)?(?:M-?PESA|Airtel(?:\s*Money)?)\s*:?\s*$',
    caseSensitive: false,
  );
  static final _inlineSenderPrefixRe = RegExp(
    r'^\s*(?:\[?\d{1,2}/\d{1,2}(?:/\d{2,4})?(?:[,\s]+\d{1,2}:\d{2}(?:\s*(?:AM|PM))?)?\]?\s*)?(?:M-?PESA|Airtel(?:\s*Money)?)\s*:?\s*$',
    caseSensitive: false,
  );

  // Amount: "Ksh 70.00" or "Ksh1000" or "KSH100.00" (never swallows trailing sentence dot)
  static final _amountRe = RegExp(r'[Kk][Ss][Hh]\s*([\d,]+(?:\.\d+)?)');

  // Date: d/m/yy or d/m/yyyy
  static final _dateRe = RegExp(r'\b(\d{1,2})/(\d{1,2})/(\d{2,4})\b');

  // Named/ordinal date: e.g. "30th Dec 2026", "22nd Sept, 2026", "5 December 26"
  static const _monthNamesPattern =
      r'jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?';
  static final _namedDateRe = RegExp(
    r'\b(\d{1,2})(?:st|nd|rd|th)?[\s\-]+(' +
        _monthNamesPattern +
        r')\.?,?[\s\-]+(\d{4}|\d{2})\b',
    caseSensitive: false,
  );

  // Time: 10:41 PM or 10:41PM
  static final _timeRe =
      RegExp(r'(\d{1,2}):(\d{2})\s*(AM|PM)', caseSensitive: false);

  // Transaction cost (M-Pesa)
  static final _costRe =
      RegExp(r'[Tt]ransaction cost,\s*[Kk][Ss][Hh]\s*([\d,]+(?:\.\d+)?)');

  // Transaction fee (Airtel Money — requires colon so Fuliza "Access Fee charged" never matches)
  static final _airtelFeeRe = RegExp(
    r'\b(?:Transaction\s+)?(?:Fee|Charge|Charges)\s*:\s*(?:[Kk][Ss][Hh]\s*)?([\d,]+(?:\.\d+)?)',
    caseSensitive: false,
  );

  // New balance — handles "New M-PESA balance is Ksh...", "New MPESA balance is...", "M-PESA balance is..."
  static final _balRe = RegExp(
    r'(?:New\s+)?M-?PESA\s+balance\s+is\s+(?:[Kk][Ss][Hh]\s*)?([\d,]+(?:\.\d+)?)',
    caseSensitive: false,
  );

  // Airtel Money balance — requires colon on Bal:/Balance: so M-Shwari balance never falsely matches
  static final _airtelBalRe = RegExp(
    r'(?:(?:New\s+)?Airtel\s*Money\s+balance\s+is|\b(?:New\s+)?Bal(?:ance)?\s*:)\s*(?:[Kk][Ss][Hh]\s*)?([\d,]+(?:\.\d+)?)',
    caseSensitive: false,
  );

  static final _fulizaAmountRe =
      RegExp(r'Fuliza M-PESA amount is [Kk][Ss][Hh]\s*([\d,]+\.?\d*)');
  static final _fulizaFeeRe =
      RegExp(r'Access Fee charged [Kk][Ss][Hh]\s*([\d,]+\.?\d*)');
  static final _fulizaOutstandingRe = RegExp(
    r'(?:Total\s+)?Fuliza\s+M-PESA\s+outstanding\s+amount\s+is\s+[Kk][Ss][Hh]\s*([\d,]+\.?\d*)',
    caseSensitive: false,
  );
  static final _fulizaDueDateRe =
      RegExp(r'due on (\d{1,2})/(\d{1,2})/(\d{2,4})', caseSensitive: false);
  static final _fulizaNamedDueDateRe = RegExp(
    r'due\s+on\s+(\d{1,2})(?:st|nd|rd|th)?[\s\-]+(' +
        _monthNamesPattern +
        r')\.?,?[\s\-]+(\d{4}|\d{2})\b',
    caseSensitive: false,
  );
  static final _fulizaRepayRe = RegExp(
    r'used to (?:fully|partially) pay your outstanding fuliza',
    caseSensitive: false,
  );
  static final _fulizaRepayAmountRe = RegExp(
    r'[Kk][Ss][Hh]\s*([\d,]+\.?\d*)\s+has\s+been\s+used\s+to\s+(?:fully|partially)\s+pay\s+your\s+outstanding\s+fuliza',
    caseSensitive: false,
  );

  // Supports Kenyan names/merchants with letters, digits, spaces, hyphens,
  // apostrophes, dots, ampersands, and slashes.
  static const _nameChars = r"[A-Za-z0-9][A-Za-z0-9\s\-'.&/]+?";
  static const _phoneChars = r'(?:\+?\d{10,13}|\+?\d{1,6}\*{2,6}\d{2,4})';
  static const _viaClause = r",?\s+via\s+[A-Za-z0-9][A-Za-z0-9 .'\-&/]*?";

  /// Splits a clipboard/shared text block containing one or more M-Pesa or
  /// Airtel Money SMS messages and parses each segment individually.
  static MpesaBatchSplit parseBatch(String rawBlock, {DateTime? fallbackDate}) {
    final normalized = rawBlock.replaceAll('\r\n', '\n').trim();
    if (normalized.isEmpty) {
      return const MpesaBatchSplit(valid: [], unparsedSegments: []);
    }

    final valid = <MpesaParseResult>[];
    final unparsed = <String>[];

    int group1Start(RegExpMatch m) {
      final full = m.group(0)!;
      final g1 = m.group(1)!;
      return m.start + full.indexOf(g1);
    }

    final matches = <RegExpMatch>[];
    for (final m in _batchAnchorRe.allMatches(normalized)) {
      final g1 = m.group(1)!;
      if (g1.toUpperCase().startsWith('TID')) {
        final start = group1Start(m);
        final before = normalized.substring(0, start).trimRight();
        if (_senderTidPrefixRe.hasMatch(before)) {
          // Skip "Sender TID:..." and "Sender \nTID:..." so cross-network
          // Airtel receipts stay intact.
          continue;
        }
      }
      matches.add(m);
    }

    if (matches.isEmpty) {
      final chunks = normalized
          .split(RegExp(r'\n\s*\n+'))
          .map((c) => c.trim())
          .where((c) => c.isNotEmpty);
      for (final chunk in chunks) {
        final parsed = parse(chunk, fallbackDate: fallbackDate);
        if (parsed.isValid) {
          valid.add(parsed);
        } else {
          unparsed.add(chunk);
        }
      }
      return MpesaBatchSplit(valid: valid, unparsedSegments: unparsed);
    }

    final firstStart = group1Start(matches.first);
    if (firstStart > 0) {
      final leading = normalized.substring(0, firstStart).trim();
      if (leading.isNotEmpty &&
          !_senderPrefixLineRe.hasMatch(leading) &&
          !_inlineSenderPrefixRe.hasMatch(leading)) {
        final parsedLeading = parse(leading, fallbackDate: fallbackDate);
        if (parsedLeading.isValid) {
          valid.add(parsedLeading);
        } else {
          unparsed.add(leading);
        }
      }
    }

    for (var i = 0; i < matches.length; i++) {
      final start = group1Start(matches[i]);
      final end = (i + 1 < matches.length)
          ? group1Start(matches[i + 1])
          : normalized.length;
      var slice = normalized.substring(start, end).trim();
      if (i + 1 < matches.length) {
        slice = slice.replaceFirst(_trailingSenderPrefixRe, '').trim();
      }
      if (slice.isEmpty) continue;
      final parsed = parse(slice, fallbackDate: fallbackDate);
      if (parsed.isValid) {
        valid.add(parsed);
      } else {
        unparsed.add(slice);
      }
    }

    return MpesaBatchSplit(valid: valid, unparsedSegments: unparsed);
  }

  static MobileMoneyProvider _detectProvider(
    String msg, {
    required bool hasLeadingTid,
  }) {
    if (hasLeadingTid) return MobileMoneyProvider.airtel;
    final lower = msg.toLowerCase();
    final hasExplicitMpesa = lower.contains('m-pesa') ||
        lower.contains('mpesa') ||
        lower.contains('fuliza') ||
        lower.contains('m-shwari') ||
        lower.contains('pochi la biashara') ||
        lower.contains('safaricom') ||
        lower.contains('my oneapp');
    if (hasExplicitMpesa) return MobileMoneyProvider.mpesa;
    if (lower.contains('airtel networks') ||
        lower.contains('airtel money') ||
        lower.contains('airtelmoney') ||
        _airtelBalRe.hasMatch(msg) ||
        _airtelFeeRe.hasMatch(msg)) {
      return MobileMoneyProvider.airtel;
    }
    return MobileMoneyProvider.mpesa;
  }

  static MpesaParseResult parse(String message, {DateTime? fallbackDate}) {
    final msg = message.trim();
    if (msg.isEmpty) return MpesaParseResult.invalid('Empty message');

    // Must contain "Confirmed" (case-insensitive) OR start with an Airtel "TID:<ref>"
    final hasConfirmed = _confirmedRe.hasMatch(msg);
    final leadingTidMatch = _leadingTidRe.firstMatch(msg);
    if (!hasConfirmed && leadingTidMatch == null) {
      return MpesaParseResult.invalid('Not a confirmed transaction');
    }
    if (!hasConfirmed && _failedRe.hasMatch(msg)) {
      return MpesaParseResult.invalid('Not a confirmed transaction');
    }

    final refMatch = _refRe.firstMatch(msg);
    String ref = refMatch?.group(1) ?? leadingTidMatch?.group(1) ?? '';
    if (ref.isEmpty) {
      final withoutSenderTid = msg.replaceAll(_senderTidClauseRe, '');
      ref = _anyTidRe.firstMatch(withoutSenderTid)?.group(1) ?? '';
    }

    final provider = _detectProvider(
      msg,
      hasLeadingTid: leadingTidMatch != null,
    );
    final coreBody = _transactionBody(msg);
    final type = _detectType(coreBody, fullMsg: msg);

    if (type == MpesaTransactionType.fulizaDrawdown) {
      return _parseFulizaDrawdown(msg, ref, fallbackDate: fallbackDate);
    }

    if (type == MpesaTransactionType.reversal) {
      return _parseReversal(
        msg,
        ref,
        provider: provider,
        fallbackDate: fallbackDate,
      );
    }

    final allAmounts = _amountRe
        .allMatches(msg)
        .map((m) => _parseAmount(m.group(1)!))
        .where((a) => a > 0)
        .toList();

    if (allAmounts.isEmpty) return MpesaParseResult.invalid('No amount found');

    // First Ksh amount is the transaction amount (or explicit repayment amount for standalone Fuliza repayment).
    double amount = allAmounts.first;
    if (type == MpesaTransactionType.fulizaRepayment) {
      final repayMatch = _fulizaRepayAmountRe.firstMatch(msg);
      if (repayMatch != null) {
        final parsedRepay = _parseAmount(repayMatch.group(1)!);
        if (parsedRepay > 0) amount = parsedRepay;
      }
    }

    // Extract balance strictly from explicit balance text (never guess allAmounts.last,
    // which could capture daily transaction limits like Ksh499,500.00).
    final balMatch = _balRe.firstMatch(msg) ?? _airtelBalRe.firstMatch(msg);
    final balance =
        balMatch != null ? _parseAmount(balMatch.group(1) ?? '0') : 0.0;

    final costMatch = _costRe.firstMatch(msg) ?? _airtelFeeRe.firstMatch(msg);
    final cost = costMatch != null ? _parseAmount(costMatch.group(1)!) : 0.0;

    final parsedDate = _extractDate(msg);
    final timeMatch = _timeRe.firstMatch(msg);
    final transactionDate =
        _buildDateTime(parsedDate, timeMatch, fallbackDate: fallbackDate);

    final (counterpartyName, counterpartyAccount) =
        _extractCounterparty(msg, type, provider);

    final typeOverride = _resolveDirectionOverride(coreBody, type);

    var isFullFulizaRepay = false;
    var hasExplicitOutstanding = false;
    var outstandingTotal = 0.0;
    var fulizaRepayAmount = 0.0;
    final hasFulizaRepayClause = _fulizaRepayRe.hasMatch(msg);
    if (type == MpesaTransactionType.fulizaRepayment ||
        (type == MpesaTransactionType.receiveMoney && hasFulizaRepayClause)) {
      final lower = msg.toLowerCase();
      isFullFulizaRepay = lower.contains('fully pay');
      final repayMatch = _fulizaRepayAmountRe.firstMatch(msg);
      if (repayMatch != null) {
        fulizaRepayAmount = _parseAmount(repayMatch.group(1)!);
      } else if (type == MpesaTransactionType.fulizaRepayment) {
        fulizaRepayAmount = amount;
      }
      final outMatch = _fulizaOutstandingRe.firstMatch(msg);
      if (outMatch != null) {
        outstandingTotal = _parseAmount(outMatch.group(1)!);
        hasExplicitOutstanding = true;
      } else if (isFullFulizaRepay) {
        outstandingTotal = 0.0;
        hasExplicitOutstanding = true;
      }
    }

    return MpesaParseResult(
      mpesaRef: ref,
      amount: amount,
      transactionCost: cost,
      transactionDate: transactionDate,
      counterpartyName: counterpartyName,
      counterpartyAccount: counterpartyAccount,
      type: type,
      provider: provider,
      transactionTypeOverride: typeOverride,
      newBalance: balance,
      isValid: true,
      outstandingTotal: outstandingTotal,
      fulizaRepaymentAmount:
          type == MpesaTransactionType.receiveMoney ? fulizaRepayAmount : 0.0,
      isFullFulizaRepayment: isFullFulizaRepay,
      hasExplicitFulizaOutstanding: hasExplicitOutstanding,
    );
  }

  /// Returns the core transaction clause before balance/fee/promo trailers so
  /// appended marketing footers (e.g. "Invest & earn daily interest with ZIIDI...")
  /// cannot trigger false transaction-type or direction matches.
  static String _transactionBody(String msg) {
    var cut = msg.length;
    for (final re in [_balRe, _airtelBalRe, _costRe, _airtelFeeRe]) {
      final m = re.firstMatch(msg);
      if (m != null && m.start < cut) {
        cut = m.start;
      }
    }
    return msg.substring(0, cut).trim();
  }

  static MpesaTransactionType _detectType(String body, {String? fullMsg}) {
    final lower = body.toLowerCase();

    // Most specific first
    if (lower.contains('fuliza m-pesa amount is')) {
      return MpesaTransactionType.fulizaDrawdown;
    }

    if (lower.contains('has been reversed') || lower.contains('reversal of')) {
      return MpesaTransactionType.reversal;
    }

    // Pochi la Biashara — check BEFORE receiveMoney/paid/sent
    if (lower.contains('pochi la biashara')) {
      return MpesaTransactionType.pochiLaBiashara;
    }

    // Hustler Fund, KCB M-PESA, and Ziidi MMF — check BEFORE receiveMoney
    if (lower.contains('hustler fund')) {
      if (lower.contains('repay') ||
          lower.contains('repayment') ||
          lower.contains('paid to hustler fund')) {
        return MpesaTransactionType.hustlerFundRepayment;
      }
      if (lower.contains('received') ||
          lower.contains('disbursed') ||
          lower.contains('credited') ||
          lower.contains('loan')) {
        return MpesaTransactionType.hustlerFundLoan;
      }
      return MpesaTransactionType.hustlerFundRepayment;
    }

    if (lower.contains('kcb m-pesa') || lower.contains('kcb mpesa')) {
      return MpesaTransactionType.kcbMpesa;
    }

    if (lower.contains('ziidi')) {
      return MpesaTransactionType.ziidiMmf;
    }

    // Combined Receive Money + Fuliza auto-deduction must classify as receiveMoney
    // so the incoming amount is not lost; standalone Fuliza repayment follows below.
    if (lower.contains('you have received') ||
        lower.contains('confirmed.you have received') ||
        (!lower.contains('m-shwari') &&
            RegExp(r'\breceived\s+[Kk][Ss][Hh]\b', caseSensitive: false)
                .hasMatch(body))) {
      return MpesaTransactionType.receiveMoney;
    }

    if (_fulizaRepayRe.hasMatch(fullMsg ?? body)) {
      return MpesaTransactionType.fulizaRepayment;
    }
    if (RegExp(
      r'\b(?:bundle\s+purchase|purchased\s+(?:a\s+)?bundle|bought\s+(?:a\s+)?bundle|data\s+bundle|voice\s+bundle)\b',
      caseSensitive: false,
    ).hasMatch(body)) {
      return MpesaTransactionType.bundle;
    }
    if (lower.contains('airtime purchase') ||
        RegExp(
          r'\b(?:purchased|bought)\s+(?:[Kk][Ss][Hh]\s*[\d,]+(?:\.\d+)?\s+(?:of\s+)?)?airtime\b|\bairtime\s+of\s+[Kk][Ss][Hh]\b',
          caseSensitive: false,
        ).hasMatch(body)) {
      return MpesaTransactionType.airtime;
    }
    if (lower.contains('withdrawn from agent') ||
        (!lower.contains('m-shwari') &&
            RegExp(r'\bwithdrawn\s+[Kk][Ss][Hh]\b', caseSensitive: false)
                .hasMatch(body))) {
      return MpesaTransactionType.withdraw;
    }
    if (lower.contains('give') && lower.contains('cash to')) {
      return MpesaTransactionType.agentCashout;
    }

    // M-Shwari
    if (lower.contains('m-shwari loan') && lower.contains('disbursed')) {
      return MpesaTransactionType.mShwariLoan;
    }
    if (lower.contains('m-shwari loan') && lower.contains('repayment')) {
      return MpesaTransactionType.mShwariRepayment;
    }
    if (lower.contains('m-shwari lock savings') ||
        lower.contains('m-shwari savings') ||
        lower.contains('transferred to m-shwari') ||
        lower.contains('transferred from m-shwari') ||
        lower.contains('deposited to m-shwari') ||
        lower.contains('withdrawn from m-shwari')) {
      return MpesaTransactionType.mShwariSavings;
    }

    // Airtel cash deposit (after M-Shwari/KCB/Ziidi)
    if (lower.contains('cash deposit') ||
        RegExp(r'\bdeposited\s+[Kk][Ss][Hh]\b', caseSensitive: false)
            .hasMatch(body)) {
      return MpesaTransactionType.receiveMoney;
    }

    final hasAccountRef = lower.contains('for account') ||
        RegExp(
          '\\b(?:account|acc|ref)\\s*:?\\s*[A-Za-z0-9\\-/]+(?:$_viaClause)?\\s+on\\b',
          caseSensitive: false,
        ).hasMatch(body);
    final isPaidTo = lower.contains('paid to') ||
        RegExp(
          r'\b(?:paid|payment\s+of)\s+[Kk][Ss][Hh]\s*[\d,]+(?:\.\d+)?\s+to\b',
          caseSensitive: false,
        ).hasMatch(body);

    // Buy Goods (Till) — "paid to <MERCHANT>" without an account reference
    if (isPaidTo && !hasAccountRef) {
      return MpesaTransactionType.buyGoods;
    }

    if (hasAccountRef) return MpesaTransactionType.paybill;
    if (lower.contains('sent to') ||
        (lower.contains('sent ') && lower.contains(' to ')) ||
        (lower.contains('transfer of') && lower.contains(' to '))) {
      return MpesaTransactionType.sendMoney;
    }
    if (isPaidTo) return MpesaTransactionType.paybill;

    return MpesaTransactionType.unknown;
  }

  static String? _resolveDirectionOverride(
      String msg, MpesaTransactionType type) {
    final lower = msg.toLowerCase();
    if (type == MpesaTransactionType.pochiLaBiashara) {
      final isInflow = lower.contains('received') &&
          !lower.contains('paid to') &&
          !lower.contains('sent to') &&
          !lower.contains('paid ksh');
      return isInflow ? 'income' : 'expense';
    }
    if (type == MpesaTransactionType.mShwariSavings) {
      final isWithdrawal = lower.contains('from m-shwari') ||
          lower.contains('withdrawn') ||
          lower.contains('unlocked') ||
          lower.contains('received');
      return isWithdrawal ? 'income' : 'transfer';
    }
    if (type == MpesaTransactionType.kcbMpesa) {
      if (lower.contains('repay') || lower.contains('repayment')) {
        return 'expense';
      }
      final isWithdrawalOrLoan = lower.contains('from kcb') ||
          lower.contains('withdrawn') ||
          lower.contains('disbursed') ||
          lower.contains('received');
      return isWithdrawalOrLoan ? 'income' : 'transfer';
    }
    if (type == MpesaTransactionType.ziidiMmf) {
      final isWithdrawal = lower.contains('from ziidi') ||
          lower.contains('withdrawn') ||
          lower.contains('redeemed') ||
          lower.contains('received');
      return isWithdrawal ? 'income' : 'transfer';
    }
    return null;
  }

  static (String name, String account) _extractCounterparty(
      String msg, MpesaTransactionType type, MobileMoneyProvider provider) {
    final body = _transactionBody(msg);
    switch (type) {
      case MpesaTransactionType.sendMoney:
        var m = RegExp(
          'sent\\s+(?:[Kk][Ss][Hh]\\s*[\\d,]+\\.?\\d*\\s+)?to\\s+($_nameChars)(?:\\s*,\\s*|\\s+)($_phoneChars)(?:$_viaClause)?(?:\\s*\\.\\s*|\\s+)on\\b',
          caseSensitive: false,
        ).firstMatch(body);
        if (m != null) return (_cleanName(m.group(1)!), m.group(2)!);
        m = RegExp(
          'sent\\s+(?:[Kk][Ss][Hh]\\s*[\\d,]+\\.?\\d*\\s+)?to\\s+($_nameChars)(?:$_viaClause)?(?:\\s*\\.\\s*|\\s+)on\\s+\\d',
          caseSensitive: false,
        ).firstMatch(body);
        if (m != null) return (_cleanName(m.group(1)!), '');
        final transfer = RegExp(
          'transfer\\s+of\\s+[Kk][Ss][Hh]\\s*[\\d,]+(?:\\.\\d+)?\\s+to\\s+($_nameChars)(?:(?:\\s*,\\s*|\\s+)($_phoneChars))?(?:$_viaClause)?(?:\\s*\\.\\s*|\\s+)on\\s+\\d',
          caseSensitive: false,
        ).firstMatch(body);
        return (_cleanName(transfer?.group(1) ?? ''), transfer?.group(2) ?? '');

      case MpesaTransactionType.paybill:
        var m2 = RegExp(
          '(?:sent|paid|payment\\s+of)\\s+(?:[Kk][Ss][Hh]\\s*[\\d,]+(?:\\.\\d+)?\\s+)?to\\s+($_nameChars)(?:\\s*,\\s*|\\s+)(?:for\\s+account|account|acc|ref)\\s*:?\\s*([^\\s.,]+)(?:$_viaClause)?(?:\\s*\\.\\s*|\\s+)on\\b',
          caseSensitive: false,
        ).firstMatch(body);
        if (m2 != null) return (_cleanName(m2.group(1)!), m2.group(2) ?? '');
        m2 = RegExp(
          'paid\\s+to\\s+($_nameChars)(?:$_viaClause)?(?:\\s*\\.\\s*|\\s+)on\\s',
          caseSensitive: false,
        ).firstMatch(body);
        return (_cleanName(m2?.group(1) ?? ''), '');

      case MpesaTransactionType.buyGoods:
        final mg = RegExp(
          '(?:paid|payment\\s+of)\\s+(?:[Kk][Ss][Hh]\\s*[\\d,]+(?:\\.\\d+)?\\s+)?to\\s+($_nameChars)(?:(?:\\s*,\\s*|\\s+)[Tt]ill\\s+\\d+)?(?:$_viaClause)?(?:\\s*\\.\\s*|\\s+)on\\s',
          caseSensitive: false,
        ).firstMatch(body);
        final till = RegExp(r'[Tt]ill\s+(\d+)').firstMatch(body);
        return (_cleanName(mg?.group(1) ?? ''), till?.group(1) ?? '');

      case MpesaTransactionType.receiveMoney:
        // International remittances (e.g. Remitly) and channel receipts (e.g. My OneApp)
        // insert origin and/or provider metadata between the sender's name and transaction date.
        final remittance = RegExp(
          'from\\s+($_nameChars)(?:(?:\\s*,\\s*|\\s+)($_phoneChars))?(?:\\s+in\\s+[A-Za-z][A-Za-z .\'\\-]*?)?$_viaClause(?:\\s*\\.\\s*|\\s+)on\\s+\\d',
          caseSensitive: false,
        ).firstMatch(body);
        if (remittance != null) {
          return (
            _cleanName(remittance.group(1)!),
            remittance.group(2) ?? '',
          );
        }

        final m3 = RegExp(
          'from\\s+($_nameChars)(?:\\s*,\\s*|\\s+)($_phoneChars)(?:\\s*\\.\\s*|\\s+)on\\b',
          caseSensitive: false,
        ).firstMatch(body);
        if (m3 != null) return (_cleanName(m3.group(1)!), m3.group(2)!);
        final m4 = RegExp(
          'from\\s+($_nameChars)(?:\\s*\\.\\s*|\\s+)on\\s+\\d',
          caseSensitive: false,
        ).firstMatch(body);
        if (m4 != null) return (_cleanName(m4.group(1)!), '');
        final dep = RegExp(
          '(?:at|from)\\s+($_nameChars)(?:$_viaClause)?(?:\\s*\\.\\s*|\\s+)on\\s+\\d',
          caseSensitive: false,
        ).firstMatch(body);
        return (_cleanName(dep?.group(1) ?? ''), '');

      case MpesaTransactionType.agentCashout:
        final m5 = RegExp(
          'cash\\s+to\\s+($_nameChars)(?:\\s+New\\s+M-?PESA|\\s+You\\s+can)',
          caseSensitive: false,
        ).firstMatch(msg);
        final raw = m5?.group(1)?.trim() ?? '';
        return (_firstWords(raw, 4), '');

      case MpesaTransactionType.withdraw:
        final m6 = RegExp(
          'agent\\s+(\\d+)\\s+($_nameChars)(?:$_viaClause)?(?:\\s+on\\s|\\s+\\d)',
          caseSensitive: false,
        ).firstMatch(body);
        if (m6 != null) return (_cleanName(m6.group(2)!), m6.group(1)!);
        final w1 = RegExp(
          'from\\s+(?:agent\\s+)?(\\d+)\\s*(?:-\\s*)?($_nameChars)(?:$_viaClause)?(?:\\s+on\\s|\\s+\\d)',
          caseSensitive: false,
        ).firstMatch(body);
        if (w1 != null) return (_cleanName(w1.group(2)!), w1.group(1)!);
        final w2 = RegExp(
          'from\\s+($_nameChars)(?:\\s*,\\s*|\\s+)(\\d{4,8})(?:$_viaClause)?\\s+on\\s',
          caseSensitive: false,
        ).firstMatch(body);
        if (w2 != null) return (_cleanName(w2.group(1)!), w2.group(2)!);
        final w3 = RegExp(
          'from\\s+($_nameChars)(?:$_viaClause)?(?:\\s*\\.\\s*|\\s+)on\\s+\\d',
          caseSensitive: false,
        ).firstMatch(body);
        return (_cleanName(w3?.group(1) ?? ''), '');

      case MpesaTransactionType.pochiLaBiashara:
        final dir = _resolveDirectionOverride(body, type);
        if (dir == 'income') {
          final inflow = RegExp(
            'received\\s+[Kk][Ss][Hh]\\s*[\\d,]+\\.?\\d*\\s+from\\s+($_nameChars)(?:(?:\\s*,\\s*|\\s+)($_phoneChars))?(?:,?\\s+via|\\s+on\\s|\\.)',
            caseSensitive: false,
          ).firstMatch(body);
          if (inflow != null) {
            return (_cleanName(inflow.group(1)!), inflow.group(2) ?? '');
          }
        }
        final outflow = RegExp(
          '(?:sent|paid)\\s+(?:[Kk][Ss][Hh]\\s*[\\d,]+\\.?\\d*\\s+)?to\\s+($_nameChars)(?:(?:\\s*,\\s*|\\s+)($_phoneChars))?(?:,?\\s+via|\\s+on\\s|\\.)',
          caseSensitive: false,
        ).firstMatch(body);
        if (outflow != null) {
          return (_cleanName(outflow.group(1)!), outflow.group(2) ?? '');
        }
        return ('Pochi la Biashara', '');

      case MpesaTransactionType.mShwariLoan:
        return ('M-Shwari Loan', '');

      case MpesaTransactionType.mShwariRepayment:
        return ('M-Shwari Repayment', '');

      case MpesaTransactionType.mShwariSavings:
        final dir = _resolveDirectionOverride(body, type);
        return (
          dir == 'income'
              ? 'M-Shwari Savings Withdrawal'
              : 'M-Shwari Savings Deposit',
          '',
        );

      case MpesaTransactionType.hustlerFundLoan:
        return ('Hustler Fund Loan', 'Hustler Fund');

      case MpesaTransactionType.hustlerFundRepayment:
        return ('Hustler Fund Repayment', 'Hustler Fund');

      case MpesaTransactionType.kcbMpesa:
        final lower = body.toLowerCase();
        if (lower.contains('repay') || lower.contains('repayment')) {
          return ('KCB M-PESA Repayment', '522522');
        }
        if (lower.contains('loan') || lower.contains('disbursed')) {
          return ('KCB M-PESA Loan', '522522');
        }
        final dir = _resolveDirectionOverride(body, type);
        return (
          dir == 'income' ? 'KCB M-PESA Withdrawal' : 'KCB M-PESA Deposit',
          '522522',
        );

      case MpesaTransactionType.ziidiMmf:
        final dir = _resolveDirectionOverride(body, type);
        return (
          dir == 'income' ? 'Ziidi Withdrawal' : 'Ziidi Deposit',
          'Ziidi',
        );

      case MpesaTransactionType.reversal:
        final origRef = _extractReversalOriginalRef(msg);
        return ('Reversal', origRef);

      case MpesaTransactionType.fulizaRepayment:
        return ('Fuliza M-PESA Repayment', '');

      case MpesaTransactionType.airtime:
        return provider == MobileMoneyProvider.airtel
            ? ('Airtel Airtime', '')
            : ('Safaricom Airtime', '');

      case MpesaTransactionType.bundle:
        if (provider == MobileMoneyProvider.airtel) {
          final viaMatch = RegExp(
            'via\\s+($_nameChars)(?:\\s*\\.\\s*|\\s+)on\\s+\\d',
            caseSensitive: false,
          ).firstMatch(body);
          final vendor = _cleanName(viaMatch?.group(1) ?? '');
          if (vendor.isNotEmpty && !vendor.toLowerCase().contains('airtel')) {
            return (vendor, '');
          }
          return ('Airtel Bundles', '');
        }
        return ('Safaricom Bundles', '');

      default:
        return ('', '');
    }
  }

  static String _cleanName(String s) => s
      .trim()
      .replaceAll(RegExp(r'[.,]+$'), '')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
  static String _firstWords(String s, int n) =>
      s.trim().split(RegExp(r'\s+')).take(n).join(' ');

  static double _parseAmount(String s) =>
      double.tryParse(s.replaceAll(',', '')) ?? 0.0;

  static int? _parseMonth(String raw) {
    final lower = raw.toLowerCase();
    final prefix = lower.length >= 3 ? lower.substring(0, 3) : lower;
    return switch (prefix) {
      'jan' => 1,
      'feb' => 2,
      'mar' => 3,
      'apr' => 4,
      'may' => 5,
      'jun' => 6,
      'jul' => 7,
      'aug' => 8,
      'sep' => 9,
      'oct' => 10,
      'nov' => 11,
      'dec' => 12,
      _ => null,
    };
  }

  static ({int year, int month, int day})? _extractDate(String text) {
    final numericMatch = _dateRe.firstMatch(text);
    if (numericMatch != null) {
      final day = int.parse(numericMatch.group(1)!);
      final month = int.parse(numericMatch.group(2)!);
      final rawYear = int.parse(numericMatch.group(3)!);
      if (month >= 1 && month <= 12 && day >= 1 && day <= 31) {
        return (
          year: rawYear < 100 ? 2000 + rawYear : rawYear,
          month: month,
          day: day,
        );
      }
    }

    final namedMatch = _namedDateRe.firstMatch(text);
    if (namedMatch != null) {
      final day = int.parse(namedMatch.group(1)!);
      final month = _parseMonth(namedMatch.group(2)!);
      final rawYear = int.parse(namedMatch.group(3)!);
      if (month != null && day >= 1 && day <= 31) {
        return (
          year: rawYear < 100 ? 2000 + rawYear : rawYear,
          month: month,
          day: day,
        );
      }
    }

    return null;
  }

  static DateTime _buildDateTime(
    ({int year, int month, int day})? parsedDate,
    RegExpMatch? timeMatch, {
    DateTime? fallbackDate,
  }) {
    if (parsedDate == null && timeMatch == null && fallbackDate != null) {
      return fallbackDate;
    }

    final base = fallbackDate ?? DateTime.now();
    int day = base.day, month = base.month, year = base.year;
    int hour = 0, minute = 0;

    if (parsedDate != null) {
      day = parsedDate.day;
      month = parsedDate.month;
      year = parsedDate.year;
    } else if (fallbackDate != null) {
      hour = fallbackDate.hour;
      minute = fallbackDate.minute;
    }

    if (timeMatch != null) {
      hour = int.parse(timeMatch.group(1)!);
      minute = int.parse(timeMatch.group(2)!);
      final ampm = timeMatch.group(3)!.toUpperCase();
      if (ampm == 'PM' && hour != 12) hour += 12;
      if (ampm == 'AM' && hour == 12) hour = 0;
    }

    return DateTime(year, month, day, hour, minute);
  }

  static MpesaParseResult _parseFulizaDrawdown(
    String msg,
    String ref, {
    DateTime? fallbackDate,
  }) {
    final amountMatch = _fulizaAmountRe.firstMatch(msg);
    final feeMatch = _fulizaFeeRe.firstMatch(msg);
    final outstandingMatch = _fulizaOutstandingRe.firstMatch(msg);
    final dueDateMatch = _fulizaDueDateRe.firstMatch(msg);
    final namedDueDateMatch =
        dueDateMatch == null ? _fulizaNamedDueDateRe.firstMatch(msg) : null;

    final fulizaAmount =
        amountMatch != null ? _parseAmount(amountMatch.group(1)!) : 0.0;
    final accessFee =
        feeMatch != null ? _parseAmount(feeMatch.group(1)!) : 0.0;
    final outstanding = outstandingMatch != null
        ? _parseAmount(outstandingMatch.group(1)!)
        : 0.0;

    DateTime? dueDate;
    if (dueDateMatch != null) {
      final d = int.parse(dueDateMatch.group(1)!);
      final mo = int.parse(dueDateMatch.group(2)!);
      final rawY = int.parse(dueDateMatch.group(3)!);
      final y = rawY < 100 ? 2000 + rawY : rawY;
      dueDate = DateTime(y, mo, d);
    } else if (namedDueDateMatch != null) {
      final d = int.parse(namedDueDateMatch.group(1)!);
      final mo = _parseMonth(namedDueDateMatch.group(2)!);
      final rawY = int.parse(namedDueDateMatch.group(3)!);
      if (mo != null && d >= 1 && d <= 31) {
        final y = rawY < 100 ? 2000 + rawY : rawY;
        dueDate = DateTime(y, mo, d);
      }
    }

    // Strip the "due on ..." clause before scanning for transaction date
    // so the due date is never misread as the transaction date.
    final msgWithoutDue = msg
        .replaceAll(_fulizaDueDateRe, '')
        .replaceAll(_fulizaNamedDueDateRe, '');
    final parsedDate = _extractDate(msgWithoutDue);
    final timeMatch = _timeRe.firstMatch(msgWithoutDue);
    final transactionDate =
        _buildDateTime(parsedDate, timeMatch, fallbackDate: fallbackDate);

    return MpesaParseResult(
      mpesaRef: ref,
      amount: fulizaAmount,
      transactionCost: 0,
      transactionDate: transactionDate,
      counterpartyName: '',
      counterpartyAccount: '',
      type: MpesaTransactionType.fulizaDrawdown,
      newBalance: 0,
      isValid: true,
      fulizaAmount: fulizaAmount,
      fulizaAccessFee: accessFee,
      outstandingTotal: outstanding,
      fulizaDueDate: dueDate,
    );
  }

  static String _extractReversalOriginalRef(String msg) {
    final patterns = [
      RegExp(r'[Tt]ransaction\s+([A-Z0-9]{8,14})\s+of\b'),
      RegExp(r'[Rr]eversal\s+of\s+[Tt]ransaction\s+([A-Z0-9]{8,14})\b'),
      RegExp(r'[Tt]ransaction\s+([A-Z0-9]{8,14})\s+has\s+been\s+reversed\b'),
      RegExp(r'[Rr]eversal\s+of\s+([A-Z0-9]{8,14})\b'),
    ];
    for (final re in patterns) {
      final m = re.firstMatch(msg);
      if (m != null) return m.group(1)!;
    }
    return '';
  }

  static MpesaParseResult _parseReversal(
    String msg,
    String ref, {
    MobileMoneyProvider provider = MobileMoneyProvider.mpesa,
    DateTime? fallbackDate,
  }) {
    final allAmounts = _amountRe
        .allMatches(msg)
        .map((m) => _parseAmount(m.group(1)!))
        .where((a) => a > 0)
        .toList();
    final amount = allAmounts.isNotEmpty ? allAmounts.first : 0.0;
    final parsedDate = _extractDate(msg);
    final timeMatch = _timeRe.firstMatch(msg);
    final origRef = _extractReversalOriginalRef(msg);
    final balMatch = _balRe.firstMatch(msg) ?? _airtelBalRe.firstMatch(msg);
    final balance =
        balMatch != null ? _parseAmount(balMatch.group(1) ?? '0') : 0.0;

    return MpesaParseResult(
      mpesaRef: ref,
      amount: amount,
      transactionCost: 0,
      transactionDate:
          _buildDateTime(parsedDate, timeMatch, fallbackDate: fallbackDate),
      counterpartyName: 'Reversal',
      counterpartyAccount: origRef,
      type: MpesaTransactionType.reversal,
      provider: provider,
      newBalance: balance,
      isValid: true,
    );
  }
}
