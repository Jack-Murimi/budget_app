import 'package:flutter_test/flutter_test.dart';
import 'package:budget_app/features/transactions/services/mpesa_parser.dart';
import 'package:budget_app/features/transactions/models/mpesa_parse_result.dart';

void main() {
  group('sendMoney', () {
    test('with phone number', () {
      const msg = 'UK3QX11U87 Confirmed. Ksh70.00 sent to JOHN DOE 0712345678 on 3/12/26 at 10:41 PM. New M-PESA balance is Ksh500.00. Transaction cost, Ksh0.00';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, true);
      expect(result.mpesaRef, 'UK3QX11U87');
      expect(result.amount, 70.00);
      expect(result.transactionCost, 0.00);
      expect(result.counterpartyName, 'JOHN DOE');
      expect(result.counterpartyAccount, '0712345678');
      expect(result.type, MpesaTransactionType.sendMoney);
      expect(result.newBalance, 500.00);
      expect(result.transactionDate.day, 3);
      expect(result.transactionDate.month, 12);
      expect(result.transactionDate.year, 2026);
      expect(result.transactionDate.hour, 22);
      expect(result.transactionDate.minute, 41);
    });

    test('without phone number', () {
      const msg = 'UJVQX0LSN2 Confirmed. Ksh100.00 sent to JANE SMITH on 4/11/26 at 2:15 PM. New M-PESA balance is Ksh1,200.50. Transaction cost, Ksh5.00';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, true);
      expect(result.mpesaRef, 'UJVQX0LSN2');
      expect(result.amount, 100.00);
      expect(result.transactionCost, 5.00);
      expect(result.counterpartyName, 'JANE SMITH');
      expect(result.counterpartyAccount, '');
      expect(result.type, MpesaTransactionType.sendMoney);
      expect(result.newBalance, 1200.50);
    });

    test('name with multiple spaces', () {
      const msg = 'UK1140IRT2 Confirmed. Ksh250.00 sent to JOSEPHAT  RORI 0722111222 on 1/11/26 at 9:30 AM. New M-PESA balance is Ksh800.00. Transaction cost, Ksh10.00';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, true);
      expect(result.counterpartyName, 'JOSEPHAT RORI'); // cleaned up
      expect(result.counterpartyAccount, '0722111222');
      expect(result.type, MpesaTransactionType.sendMoney);
    });

    test('Bridge repayment sent with trailing dot', () {
      const msg = 'UKAQX1V4NX Confirmed. You have sent Ksh603.68 to Bridge. on 10/11/2026 at 12:02 PM. New MPESA balance is Ksh8,567.08.';
      final result = MpesaParser.parse(msg);

      expect(result.isValid, true);
      expect(result.mpesaRef, 'UKAQX1V4NX');
      expect(result.amount, 603.68);
      expect(result.counterpartyName, 'Bridge');
      expect(result.type, MpesaTransactionType.sendMoney);
      expect(result.newBalance, 8567.08);
    });
  });

  group('paybill', () {
    test('paid to MERCHANT format (buyGoods/till)', () {
      const msg = 'VK4QX22V99 Confirmed. Ksh500.00 paid to KPLC PREPAID. on 15/10/26 at 8:00 PM. New M-PESA balance is Ksh2,000.00. Transaction cost, Ksh0.00';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, true);
      expect(result.mpesaRef, 'VK4QX22V99');
      expect(result.amount, 500.00);
      expect(result.counterpartyName, 'KPLC PREPAID');
      expect(result.counterpartyAccount, '');
      // M-Pesa "paid to X" without an account number is classified as buyGoods
      expect(result.type, MpesaTransactionType.buyGoods);
      expect(result.newBalance, 2000.00);
    });

    test('sent to PAYBILL for account format', () {
      const msg = 'WL5RY33W88 Confirmed. Ksh1,200.00 sent to EQUITY BANK for account 1234567890 on 20/9/26 at 3:45 PM. New M-PESA balance is Ksh5,500.00. Transaction cost, Ksh30.00';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, true);
      expect(result.mpesaRef, 'WL5RY33W88');
      expect(result.amount, 1200.00);
      expect(result.counterpartyName, 'EQUITY BANK');
      expect(result.counterpartyAccount, '1234567890');
      expect(result.type, MpesaTransactionType.paybill);
      expect(result.newBalance, 5500.00);
      expect(result.transactionCost, 30.00);
    });
  });

  group('receiveMoney', () {
    test('standard receive', () {
      const msg = 'XM6SZ44X77 Confirmed. You have received Ksh1,500.00 from ALICE MWANGI 0733222333 on 5/11/26 at 11:20 AM. New M-PESA balance is Ksh3,200.00. Transaction cost, Ksh0.00';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, true);
      expect(result.mpesaRef, 'XM6SZ44X77');
      expect(result.amount, 1500.00);
      expect(result.counterpartyName, 'ALICE MWANGI');
      expect(result.counterpartyAccount, '0733222333');
      expect(result.type, MpesaTransactionType.receiveMoney);
      expect(result.newBalance, 3200.00);
    });

    test('with masked phone number', () {
      const msg = 'YN7TZ55Y66 Confirmed.You have received Ksh800.00 from BOB KIMANI 0758***343 on 6/11/26 at 4:10 PM. New M-PESA balance is Ksh2,100.00. Transaction cost, Ksh0.00';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, true);
      expect(result.mpesaRef, 'YN7TZ55Y66');
      expect(result.amount, 800.00);
      expect(result.counterpartyName, 'BOB KIMANI');
      expect(result.counterpartyAccount, '0758***343');
      expect(result.type, MpesaTransactionType.receiveMoney);
    });

    test('Bridge loan received message with trailing dot', () {
      const msg = 'UKBQX21TEG Confirmed. You have received Ksh600.00 from Bridge. on 11/11/2026 at 07:00 PM. New MPESA balance is Ksh774.08.';
      final result = MpesaParser.parse(msg);

      expect(result.isValid, true);
      expect(result.mpesaRef, 'UKBQX21TEG');
      expect(result.amount, 600.00);
      expect(result.counterpartyName, 'Bridge');
      expect(result.type, MpesaTransactionType.receiveMoney);
      expect(result.newBalance, 774.08);
    });
  });

  group('agentCashout', () {
    test('give cash to agent', () {
      const msg = 'ZO8UZ66Z55 Confirmed. Give Ksh2,000.00 cash to JOHN KARIUKI NAIROBI New M-PESA balance is Ksh100.00. Transaction cost, Ksh30.00';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, true);
      expect(result.mpesaRef, 'ZO8UZ66Z55');
      expect(result.amount, 2000.00);
      expect(result.counterpartyName, 'JOHN KARIUKI NAIROBI');
      expect(result.type, MpesaTransactionType.agentCashout);
      expect(result.newBalance, 100.00);
      expect(result.transactionCost, 30.00);
    });
  });

  group('withdraw', () {
    test('withdrawn from agent', () {
      const msg = 'AP9VZ77A44 Confirmed. Ksh3,000.00 withdrawn from agent 12345 MARY KAMAU on 7/11/26 at 1:30 PM. New M-PESA balance is Ksh500.00. Transaction cost, Ksh33.00';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, true);
      expect(result.mpesaRef, 'AP9VZ77A44');
      expect(result.amount, 3000.00);
      expect(result.counterpartyName, 'MARY KAMAU');
      expect(result.counterpartyAccount, '12345');
      expect(result.type, MpesaTransactionType.withdraw);
      expect(result.newBalance, 500.00);
      expect(result.transactionCost, 33.00);
    });
  });

  group('fulizaDrawdown', () {
    test('complete fuliza message', () {
      const msg = 'BQ0WZ88B33 Confirmed. Fuliza M-PESA amount is Ksh70.00. Access Fee charged Ksh0.70. Total Fuliza M-PESA outstanding amount is Ksh102.68 due on 3/12/26.';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, true);
      expect(result.mpesaRef, 'BQ0WZ88B33');
      expect(result.type, MpesaTransactionType.fulizaDrawdown);
      expect(result.fulizaAmount, 70.00);
      expect(result.fulizaAccessFee, 0.70);
      expect(result.outstandingTotal, 102.68);
      expect(result.fulizaDueDate, isNotNull);
      expect(result.fulizaDueDate!.day, 3);
      expect(result.fulizaDueDate!.month, 12);
      expect(result.fulizaDueDate!.year, 2026);
    });

    test('fuliza without due date', () {
      const msg = 'CR1XZ99C22 Confirmed. Fuliza M-PESA amount is Ksh150.00. Access Fee charged Ksh1.50. Total Fuliza M-PESA outstanding amount is Ksh200.00.';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, true);
      expect(result.type, MpesaTransactionType.fulizaDrawdown);
      expect(result.fulizaAmount, 150.00);
      expect(result.fulizaAccessFee, 1.50);
      expect(result.outstandingTotal, 200.00);
      expect(result.fulizaDueDate, isNull);
    });
  });

  group('fulizaRepayment', () {
    test('full repayment', () {
      const msg = 'DS2YZ00D11 Confirmed. Ksh102.68 used to fully pay your outstanding fuliza M-PESA balance on 10/11/26 at 5:00 PM. New M-PESA balance is Ksh500.00. Transaction cost, Ksh0.00';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, true);
      expect(result.mpesaRef, 'DS2YZ00D11');
      expect(result.amount, 102.68);
      expect(result.type, MpesaTransactionType.fulizaRepayment);
      expect(result.counterpartyName, 'Fuliza M-PESA Repayment');
      expect(result.newBalance, 500.00);
    });
  });

  group('airtime', () {
    test('airtime purchase', () {
      const msg = 'ET3ZA11E00 Confirmed. Ksh50.00 Airtime purchase on 8/11/26 at 6:45 PM. New M-PESA balance is Ksh450.00. Transaction cost, Ksh0.00';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, true);
      expect(result.mpesaRef, 'ET3ZA11E00');
      expect(result.amount, 50.00);
      expect(result.type, MpesaTransactionType.airtime);
      expect(result.counterpartyName, 'Safaricom Airtime');
      expect(result.newBalance, 450.00);
    });
  });

  group('invalid messages', () {
    test('empty string', () {
      final result = MpesaParser.parse('');
      
      expect(result.isValid, false);
      expect(result.errorMessage, 'Empty message');
    });

    test('failed transaction', () {
      const msg = 'Failed. Ksh100.00 sent to JOHN DOE 0712345678';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, false);
      expect(result.errorMessage, 'Not a confirmed transaction');
    });

    test('non-confirmed message', () {
      const msg = 'Pending. Ksh200.00 to MERCHANT';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, false);
      expect(result.errorMessage, 'Not a confirmed transaction');
    });

    test('confirmed but missing amount', () {
      const msg = 'FU4AB22F99 Confirmed. Sent to JOHN DOE on 1/11/26';
      final result = MpesaParser.parse(msg);
      
      expect(result.isValid, false);
      expect(result.errorMessage, 'No amount found');
    });
  });

  group('specialized parsers', () {
    test('buyGoods till number extraction', () {
      const msg = 'QR7XY88Z01 Confirmed. Ksh350.00 paid to QUICKMART RUIRU Till 123456 on 3/11/26 at 11:30 AM. New M-PESA balance is Ksh1,650.00. Transaction cost, Ksh0.00';
      final result = MpesaParser.parse(msg);
      expect(result.isValid, true);
      expect(result.type, MpesaTransactionType.buyGoods);
      expect(result.amount, 350.00);
      expect(result.counterpartyAccount, '123456');
    });

    test('Pochi la Biashara inflow', () {
      const msg = 'PB3QX11U87 Confirmed. You have received Ksh200.00 from MARY WANJIKU 0712345678 via Pochi La Biashara on 2/11/26 at 10:00 AM. New M-PESA balance is Ksh800.00.';
      final result = MpesaParser.parse(msg);
      expect(result.isValid, true);
      expect(result.type, MpesaTransactionType.pochiLaBiashara);
      expect(result.amount, 200.00);
    });

    test('M-Shwari loan disbursement', () {
      const msg = 'MS1AB22C33 Confirmed. M-Shwari Loan of Ksh5,000.00 has been disbursed to your M-PESA account on 1/11/26 at 9:00 AM. New M-PESA balance is Ksh5,500.00.';
      final result = MpesaParser.parse(msg);
      expect(result.isValid, true);
      expect(result.type, MpesaTransactionType.mShwariLoan);
      expect(result.amount, 5000.00);
      expect(result.type.transactionType, 'income');
    });

    test('M-Shwari loan repayment', () {
      const msg = 'MS2CD44E55 Confirmed. Ksh5,150.00 M-Shwari Loan repayment made on 15/11/26 at 2:00 PM. New M-PESA balance is Ksh350.00.';
      final result = MpesaParser.parse(msg);
      expect(result.isValid, true);
      expect(result.type, MpesaTransactionType.mShwariRepayment);
      expect(result.amount, 5150.00);
    });

    test('Safaricom reversal', () {
      const msg = 'RV9ZZ00A11 Confirmed. Transaction UK3QX11U87 of Ksh500.00 has been reversed on 5/11/26 at 3:00 PM. New M-PESA balance is Ksh2,500.00.';
      final result = MpesaParser.parse(msg);
      expect(result.isValid, true);
      expect(result.type, MpesaTransactionType.reversal);
      expect(result.amount, 500.00);
      expect(result.counterpartyName, 'Reversal');
      expect(result.counterpartyAccount, 'UK3QX11U87'); // linked original ref
      expect(result.type.transactionType, 'income');
    });
  });

  group('Phase 3 parser hardening', () {
    test('Pochi la Biashara differentiates inflow vs outflow and extracts counterparty', () {
      const inflowMsg =
          'PB3QX11U87 Confirmed. You have received Ksh200.00 from MARY WANJIKU 0712345678 via Pochi La Biashara on 2/11/26 at 10:00 AM. New M-PESA balance is Ksh800.00.';
      final inflow = MpesaParser.parse(inflowMsg);
      expect(inflow.isValid, isTrue);
      expect(inflow.type, MpesaTransactionType.pochiLaBiashara);
      expect(inflow.resolvedTransactionType, 'income');
      expect(inflow.counterpartyName, 'MARY WANJIKU');
      expect(inflow.counterpartyAccount, '0712345678');

      const outflowMsg =
          "PO4CD55E66 Confirmed. Ksh450.00 paid to MAMA MBOGA O'CONNOR 0722334455 via Pochi La Biashara on 2/11/26 at 1:15 PM. New M-PESA balance is Ksh350.00.";
      final outflow = MpesaParser.parse(outflowMsg);
      expect(outflow.isValid, isTrue);
      expect(outflow.type, MpesaTransactionType.pochiLaBiashara);
      expect(outflow.resolvedTransactionType, 'expense');
      expect(outflow.counterpartyName, "MAMA MBOGA O'CONNOR");
      expect(outflow.counterpartyAccount, '0722334455');
    });

    test('M-Shwari savings differentiates deposit transfer vs withdrawal income', () {
      const depositMsg =
          'MW1AA22B33 Confirmed. Ksh1,000.00 transferred to M-Shwari account on 5/11/26 at 9:00 AM. New M-PESA balance is Ksh2,000.00.';
      final deposit = MpesaParser.parse(depositMsg);
      expect(deposit.isValid, isTrue);
      expect(deposit.type, MpesaTransactionType.mShwariSavings);
      expect(deposit.resolvedTransactionType, 'transfer');

      const withdrawMsg =
          'MW2CC33D44 Confirmed. Ksh500.00 transferred from M-Shwari account on 6/11/26 at 4:00 PM. New M-PESA balance is Ksh2,500.00.';
      final withdraw = MpesaParser.parse(withdrawMsg);
      expect(withdraw.isValid, isTrue);
      expect(withdraw.type, MpesaTransactionType.mShwariSavings);
      expect(withdraw.resolvedTransactionType, 'income');
    });

    test('Fuliza repayment matches both full and partial phrasing', () {
      const partialMsg =
          'FP1XY22Z33 Confirmed. Ksh50.00 from your M-PESA has been used to partially pay your outstanding Fuliza M-PESA balance on 12/11/26 at 3:00 PM. Your Fuliza M-PESA outstanding amount is Ksh150.00. New M-PESA balance is Ksh0.00.';
      final partial = MpesaParser.parse(partialMsg);
      expect(partial.isValid, isTrue);
      expect(partial.type, MpesaTransactionType.fulizaRepayment);
      expect(partial.amount, 50.00);
      expect(partial.isFullFulizaRepayment, isFalse);
      expect(partial.hasExplicitFulizaOutstanding, isTrue);
      expect(partial.outstandingTotal, 150.00);

      const fullMsg =
          'DS2YZ00D11 Confirmed. Ksh102.68 used to fully pay your outstanding fuliza M-PESA balance on 10/11/26 at 5:00 PM. New M-PESA balance is Ksh500.00.';
      final full = MpesaParser.parse(fullMsg);
      expect(full.isValid, isTrue);
      expect(full.type, MpesaTransactionType.fulizaRepayment);
      expect(full.isFullFulizaRepayment, isTrue);
      expect(full.outstandingTotal, 0.0);
    });

    test('Fuliza drawdown uses SMS date/fallbackDate instead of due date or DateTime.now()', () {
      final fallback = DateTime(2026, 11, 3, 18, 20);
      const noTxnDateMsg =
          'BQ0WZ88B33 Confirmed. Fuliza M-PESA amount is Ksh70.00. Access Fee charged Ksh0.70. Total Fuliza M-PESA outstanding amount is Ksh102.68 due on 3/12/26.';
      final withFallback = MpesaParser.parse(noTxnDateMsg, fallbackDate: fallback);
      expect(withFallback.transactionDate, fallback);
      expect(withFallback.fulizaDueDate, DateTime(2026, 12, 3));

      const explicitDateMsg =
          'BQ1WZ88B44 Confirmed. Fuliza M-PESA amount is Ksh70.00 on 4/11/26 at 8:15 AM. Access Fee charged Ksh0.70. Total Fuliza M-PESA outstanding amount is Ksh102.68 due on 4/12/26.';
      final withExplicit = MpesaParser.parse(explicitDateMsg, fallbackDate: fallback);
      expect(withExplicit.transactionDate, DateTime(2026, 11, 4, 8, 15));
      expect(withExplicit.fulizaDueDate, DateTime(2026, 12, 4));
    });

    test('extracts Kenyan counterparties with hyphens, apostrophes, ampersands, digits, and +254', () {
      const coop =
          'CP1AA22B33 Confirmed. Ksh2,000.00 sent to CO-OP BANK for account 0110012345 on 1/11/26 at 9:00 AM. New M-PESA balance is Ksh3,000.00. Transaction cost, Ksh23.00';
      final rCoop = MpesaParser.parse(coop);
      expect(rCoop.type, MpesaTransactionType.paybill);
      expect(rCoop.counterpartyName, 'CO-OP BANK');
      expect(rCoop.counterpartyAccount, '0110012345');

      const imBank =
          'IM1AA22B33 Confirmed. Ksh1,500.00 sent to I&M BANK for account 400-123 on 1/11/26 at 9:05 AM. New M-PESA balance is Ksh1,500.00.';
      final rIm = MpesaParser.parse(imBank);
      expect(rIm.type, MpesaTransactionType.paybill);
      expect(rIm.counterpartyName, 'I&M BANK');
      expect(rIm.counterpartyAccount, '400-123');

      const oConnor =
          "OC1AA22B33 Confirmed. Ksh300.00 sent to PATRICK O'CONNOR +254712345678 on 1/11/26 at 9:10 AM. New M-PESA balance is Ksh1,200.00.";
      final rOc = MpesaParser.parse(oConnor);
      expect(rOc.type, MpesaTransactionType.sendMoney);
      expect(rOc.counterpartyName, "PATRICK O'CONNOR");
      expect(rOc.counterpartyAccount, '+254712345678');

      const till =
          'AR1AA22B33 Confirmed. Ksh850.00 paid to ARTCAFFE - WESTGATE. on 1/11/26 at 1:00 PM. New M-PESA balance is Ksh350.00.';
      final rTill = MpesaParser.parse(till);
      expect(rTill.type, MpesaTransactionType.buyGoods);
      expect(rTill.counterpartyName, 'ARTCAFFE - WESTGATE');
    });

    test('never parses daily transaction limit as M-Pesa balance when balance clause is absent', () {
      const limitMsg =
          'DL1AA22B33 Confirmed. Ksh500.00 paid to NAIVAS. on 1/11/26 at 2:00 PM. Amount you can transact within the day is 499,500.00. Transaction cost, Ksh0.00. Daily limit Ksh499,500.00.';
      final res = MpesaParser.parse(limitMsg);
      expect(res.isValid, isTrue);
      expect(res.amount, 500.00);
      expect(res.newBalance, 0.0);
    });
  });

  group('MpesaParser.parseBatch', () {
    test('splits newline-separated multi-message block', () {
      const block = '''
UK3QX11U87 Confirmed. Ksh70.00 sent to JOHN DOE 0712345678 on 3/12/26 at 10:41 PM. New M-PESA balance is Ksh500.00. Transaction cost, Ksh0.00
VK4QX22V99 Confirmed. Ksh500.00 paid to KPLC PREPAID. on 15/10/26 at 8:00 PM. New M-PESA balance is Ksh2,000.00. Transaction cost, Ksh0.00
XM6SZ44X77 Confirmed. You have received Ksh1,500.00 from ALICE MWANGI 0733222333 on 5/11/26 at 11:20 AM. New M-PESA balance is Ksh3,200.00. Transaction cost, Ksh0.00
''';
      final split = MpesaParser.parseBatch(block);
      expect(split.valid, hasLength(3));
      expect(split.unparsedSegments, isEmpty);
      expect(split.valid[0].mpesaRef, 'UK3QX11U87');
      expect(split.valid[1].mpesaRef, 'VK4QX22V99');
      expect(split.valid[2].mpesaRef, 'XM6SZ44X77');
    });

    test('splits single-line space-separated messages', () {
      const block =
          'UK3QX11U87 Confirmed. Ksh70.00 sent to JOHN DOE 0712345678 on 3/12/26 at 10:41 PM. New M-PESA balance is Ksh500.00. '
          'VK4QX22V99 Confirmed. Ksh500.00 paid to KPLC PREPAID. on 15/10/26 at 8:00 PM. New M-PESA balance is Ksh2,000.00.';
      final split = MpesaParser.parseBatch(block);
      expect(split.valid, hasLength(2));
      expect(split.unparsedSegments, isEmpty);
      expect(split.valid[0].counterpartyName, 'JOHN DOE');
      expect(split.valid[1].counterpartyName, 'KPLC PREPAID');
    });

    test('strips WhatsApp/SMS sender headers cleanly', () {
      const block = '''
[12/11, 14:30] MPESA:
UK3QX11U87 Confirmed. Ksh70.00 sent to JOHN DOE 0712345678 on 3/12/26 at 10:41 PM. New M-PESA balance is Ksh500.00.
[12/11, 15:10] M-PESA: VK4QX22V99 Confirmed. Ksh500.00 paid to KPLC PREPAID. on 15/10/26 at 8:00 PM. New M-PESA balance is Ksh2,000.00.
''';
      final split = MpesaParser.parseBatch(block);
      expect(split.valid, hasLength(2));
      expect(split.unparsedSegments, isEmpty);
      expect(split.valid[0].mpesaRef, 'UK3QX11U87');
      expect(split.valid[1].mpesaRef, 'VK4QX22V99');
    });

    test('preserves paired Send Money and Fuliza Drawdown sharing same mpesaRef', () {
      const block = '''
FZ1AA22B33 Confirmed. Ksh1,000.00 sent to MARY WANJIKU 0712345678 on 10/11/26 at 1:00 PM. New M-PESA balance is Ksh0.00. Transaction cost, Ksh13.00
FZ1AA22B33 Confirmed. Fuliza M-PESA amount is Ksh400.00. Access Fee charged Ksh4.00. Total Fuliza M-PESA outstanding amount is Ksh404.00 due on 10/12/26.
''';
      final split = MpesaParser.parseBatch(block);
      expect(split.valid, hasLength(2));
      expect(split.valid[0].mpesaRef, 'FZ1AA22B33');
      expect(split.valid[0].type, MpesaTransactionType.sendMoney);
      expect(split.valid[1].mpesaRef, 'FZ1AA22B33');
      expect(split.valid[1].type, MpesaTransactionType.fulizaDrawdown);
    });

    test('records unparsed noise segments alongside valid messages', () {
      const block = '''
Hello, here are my receipts for today:
UK3QX11U87 Confirmed. Ksh70.00 sent to JOHN DOE 0712345678 on 3/12/26 at 10:41 PM. New M-PESA balance is Ksh500.00.
ZZ99999999 Confirmed. This message has no amount at all.
''';
      final split = MpesaParser.parseBatch(block);
      expect(split.valid, hasLength(1));
      expect(split.valid.first.mpesaRef, 'UK3QX11U87');
      expect(split.unparsedSegments, hasLength(2));
    });
  });

  group('international remittance receiveMoney', () {
    test('parses Remitly receipt with country and provider metadata', () {
      const msg =
          'RM1TX6SWI7 Confirmed. You have received Ksh4,145.00 from Alex Example in US via Remitly on 18/12/26 at 2:54 AM. New M-PESA balance is Ksh17,737.87.';
      final result = MpesaParser.parse(msg);

      expect(result.isValid, isTrue);
      expect(result.mpesaRef, 'RM1TX6SWI7');
      expect(result.amount, 4145.00);
      expect(result.type, MpesaTransactionType.receiveMoney);
      expect(result.counterpartyName, 'Alex Example');
      expect(result.counterpartyAccount, isEmpty);
      expect(result.newBalance, 17737.87);
      expect(result.transactionDate, DateTime(2026, 12, 18, 2, 54));
    });

    test('parses Remitly receipt in a pasted batch', () {
      const msg =
          'RM1TX6SWI7 Confirmed. You have received Ksh4,145.00 from Alex Example in US via Remitly on 18/12/26 at 2:54 AM. New M-PESA balance is Ksh17,737.87.';
      final result = MpesaParser.parseBatch(msg);

      expect(result.valid, hasLength(1));
      expect(result.unparsedSegments, isEmpty);
      expect(result.valid.single.counterpartyName, 'Alex Example');
      expect(result.valid.single.amount, 4145.00);
    });

    test('parses Remitly receipt with lowercase confirmed keyword', () {
      const msg =
          'ULIQX6SWI7 confirmed. You have received Ksh4,145.00 from Alex Example in US via Remitly on 18/12/26 at 2:54 AM. New M-PESA balance is Ksh17,737.87.';
      final result = MpesaParser.parse(msg);

      expect(result.isValid, isTrue);
      expect(result.mpesaRef, 'ULIQX6SWI7');
      expect(result.amount, 4145.00);
      expect(result.type, MpesaTransactionType.receiveMoney);
      expect(result.counterpartyName, 'Alex Example');
      expect(result.counterpartyAccount, isEmpty);
      expect(result.newBalance, 17737.87);
      expect(result.transactionDate, DateTime(2026, 12, 18, 2, 54));
    });

    test('parses lowercase confirmed Remitly receipt in a multi-message batch', () {
      const block = '''
ULIQX6SWI7 confirmed. You have received Ksh4,145.00 from Alex Example in US via Remitly on 18/12/26 at 2:54 AM. New M-PESA balance is Ksh17,737.87.
UK3QX11U87 Confirmed. Ksh70.00 sent to JOHN DOE 0712345678 on 3/12/26 at 10:41 PM. New M-PESA balance is Ksh500.00. Transaction cost, Ksh0.00
''';
      final result = MpesaParser.parseBatch(block);

      expect(result.valid, hasLength(2));
      expect(result.unparsedSegments, isEmpty);
      expect(result.valid[0].mpesaRef, 'ULIQX6SWI7');
      expect(result.valid[0].type, MpesaTransactionType.receiveMoney);
      expect(result.valid[0].counterpartyName, 'Alex Example');
      expect(result.valid[0].amount, 4145.00);
      expect(result.valid[0].newBalance, 17737.87);
      expect(result.valid[1].mpesaRef, 'UK3QX11U87');
    });

    test('parses remittance with via provider and no country clause', () {
      const msg =
          'ULIQX6SWI8 confirmed. You have received Ksh2,500.00 from Alex Example via WorldRemit on 18/12/26 at 5:10 PM. New M-PESA balance is Ksh20,237.87.';
      final result = MpesaParser.parse(msg);

      expect(result.isValid, isTrue);
      expect(result.mpesaRef, 'ULIQX6SWI8');
      expect(result.counterpartyName, 'Alex Example');
      expect(result.amount, 2500.00);
      expect(result.newBalance, 20237.87);
    });

    test('rejects Unconfirmed messages even with case-insensitive check', () {
      const msg =
          'ULIQX6SWI9 Unconfirmed. You have received Ksh4,145.00 from Alex Example in US via Remitly on 18/12/26 at 2:54 AM.';
      final result = MpesaParser.parse(msg);

      expect(result.isValid, isFalse);
      expect(result.errorMessage, 'Not a confirmed transaction');
    });
  });

}
