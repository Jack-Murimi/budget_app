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

  group('Airtel Money', () {
    test('parses all 9 real user-provided Airtel Money messages individually', () {
      const m1 =
          '83V47Y1A1SF Confirmed. Bundle purchase successful of Ksh 250 via Airtel Networks Kenya Ltd on 22/12/26 at 04:51 PM. Bal: Ksh 11.0.';
      final r1 = MpesaParser.parse(m1);
      expect(r1.isValid, isTrue);
      expect(r1.provider, MobileMoneyProvider.airtel);
      expect(r1.mpesaRef, '83V47Y1A1SF');
      expect(r1.type, MpesaTransactionType.bundle);
      expect(r1.resolvedTransactionType, 'expense');
      expect(r1.amount, 250.0);
      expect(r1.transactionCost, 0.0);
      expect(r1.newBalance, 11.0);
      expect(r1.counterpartyName, 'Airtel Bundles');
      expect(r1.transactionDate, DateTime(2026, 12, 22, 16, 51));

      const m2 =
          'TID:P3U8LGIH9EW. Received Ksh 100 from VIRGINIA WAITHIRA KUNGU 254725723230 on 30/11/26 10:32 AM. Bal:Ksh 261.0 Sender TID:UKUGV3J47Q.';
      final r2 = MpesaParser.parse(m2);
      expect(r2.isValid, isTrue);
      expect(r2.provider, MobileMoneyProvider.airtel);
      expect(r2.mpesaRef, 'P3U8LGIH9EW');
      expect(r2.type, MpesaTransactionType.receiveMoney);
      expect(r2.resolvedTransactionType, 'income');
      expect(r2.amount, 100.0);
      expect(r2.newBalance, 261.0);
      expect(r2.counterpartyName, 'VIRGINIA WAITHIRA KUNGU');
      expect(r2.counterpartyAccount, '254725723230');
      expect(r2.transactionDate, DateTime(2026, 11, 30, 10, 32));

      const m3 =
          'TID:A3TSZMH62KS. Received Ksh 150 from VIRGINIA WAITHIRA KUNGU 254725723230 on 19/11/26 07:48 PM. Bal:Ksh 161.0 Sender TID:UKJGV27I97.';
      final r3 = MpesaParser.parse(m3);
      expect(r3.isValid, isTrue);
      expect(r3.provider, MobileMoneyProvider.airtel);
      expect(r3.mpesaRef, 'A3TSZMH62KS');
      expect(r3.type, MpesaTransactionType.receiveMoney);
      expect(r3.amount, 150.0);
      expect(r3.newBalance, 161.0);
      expect(r3.counterpartyName, 'VIRGINIA WAITHIRA KUNGU');
      expect(r3.counterpartyAccount, '254725723230');
      expect(r3.transactionDate, DateTime(2026, 11, 19, 19, 48));

      const m4 =
          'W3ITTXZUPH1 Confirmed. You have successfully purchased a bundle of Ksh 250 via Airtel Networks Kenya Ltd on 13/02/26 at 10:58 AM. Fee: Ksh 0. Bal: Ksh 11.0.';
      final r4 = MpesaParser.parse(m4);
      expect(r4.isValid, isTrue);
      expect(r4.provider, MobileMoneyProvider.airtel);
      expect(r4.mpesaRef, 'W3ITTXZUPH1');
      expect(r4.type, MpesaTransactionType.bundle);
      expect(r4.amount, 250.0);
      expect(r4.transactionCost, 0.0);
      expect(r4.newBalance, 11.0);
      expect(r4.counterpartyName, 'Airtel Bundles');
      expect(r4.transactionDate, DateTime(2026, 2, 13, 10, 58));

      const m5 =
          'TID:N3ITTLMZ9EK. Received Ksh 50 from Jack Murimi Kavita 254715485059 on 13/02/26 10:47 AM. Bal:Ksh 261.0 Sender TID:UBDQX6NACV.';
      final r5 = MpesaParser.parse(m5);
      expect(r5.isValid, isTrue);
      expect(r5.provider, MobileMoneyProvider.airtel);
      expect(r5.mpesaRef, 'N3ITTLMZ9EK');
      expect(r5.type, MpesaTransactionType.receiveMoney);
      expect(r5.amount, 50.0);
      expect(r5.newBalance, 261.0);
      expect(r5.counterpartyName, 'Jack Murimi Kavita');
      expect(r5.counterpartyAccount, '254715485059');
      expect(r5.transactionDate, DateTime(2026, 2, 13, 10, 47));

      const m6 =
          'TID:23ITTKHQE26. Received Ksh 100 from Jack Murimi Kavita 254715485059 on 13/02/26 10:46 AM. Bal:Ksh 211.0 Sender TID:UBDQX6N55G.';
      final r6 = MpesaParser.parse(m6);
      expect(r6.isValid, isTrue);
      expect(r6.provider, MobileMoneyProvider.airtel);
      expect(r6.mpesaRef, '23ITTKHQE26');
      expect(r6.type, MpesaTransactionType.receiveMoney);
      expect(r6.amount, 100.0);
      expect(r6.newBalance, 211.0);
      expect(r6.counterpartyName, 'Jack Murimi Kavita');
      expect(r6.counterpartyAccount, '254715485059');
      expect(r6.transactionDate, DateTime(2026, 2, 13, 10, 46));

      const m7 =
          'TID:E3ITT9WSGH3. Received Ksh 100 from Jack Murimi Kavita 254715485059 on 13/02/26 10:37 AM. Bal:Ksh 111.0 Sender \nTID:UBDQX6N3JN.';
      final r7 = MpesaParser.parse(m7);
      expect(r7.isValid, isTrue);
      expect(r7.provider, MobileMoneyProvider.airtel);
      expect(r7.mpesaRef, 'E3ITT9WSGH3');
      expect(r7.type, MpesaTransactionType.receiveMoney);
      expect(r7.amount, 100.0);
      expect(r7.newBalance, 111.0);
      expect(r7.counterpartyName, 'Jack Murimi Kavita');
      expect(r7.counterpartyAccount, '254715485059');
      expect(r7.transactionDate, DateTime(2026, 2, 13, 10, 37));

      const m8 =
          '54334142659 Confirmed. You have successfully purchased a bundle of Ksh 50 via Airtel Networks Kenya Ltd on 05/02/26 at 02:11 PM. Fee: Ksh 0. Bal: Ksh 11.0.';
      final r8 = MpesaParser.parse(m8);
      expect(r8.isValid, isTrue);
      expect(r8.provider, MobileMoneyProvider.airtel);
      expect(r8.mpesaRef, '54334142659');
      expect(r8.type, MpesaTransactionType.bundle);
      expect(r8.amount, 50.0);
      expect(r8.transactionCost, 0.0);
      expect(r8.newBalance, 11.0);
      expect(r8.counterpartyName, 'Airtel Bundles');
      expect(r8.transactionDate, DateTime(2026, 2, 5, 14, 11));

      const m9 =
          'TID:D3IJ1CXP5B9. Received Ksh 60 from Jack Murimi Kavita 254715485059 on 05/02/26 02:10 PM. Bal:Ksh 61.0 Sender TID:UB5QX5VYBL.';
      final r9 = MpesaParser.parse(m9);
      expect(r9.isValid, isTrue);
      expect(r9.provider, MobileMoneyProvider.airtel);
      expect(r9.mpesaRef, 'D3IJ1CXP5B9');
      expect(r9.type, MpesaTransactionType.receiveMoney);
      expect(r9.amount, 60.0);
      expect(r9.newBalance, 61.0);
      expect(r9.counterpartyName, 'Jack Murimi Kavita');
      expect(r9.counterpartyAccount, '254715485059');
      expect(r9.transactionDate, DateTime(2026, 2, 5, 14, 10));
    });

    test('parseBatch keeps all 9 real Airtel messages intact including Sender newline TID', () {
      const block = '''
83V47Y1A1SF Confirmed. Bundle purchase successful of Ksh 250 via Airtel Networks Kenya Ltd on 22/12/26 at 04:51 PM. Bal: Ksh 11.0.

TID:P3U8LGIH9EW. Received Ksh 100 from VIRGINIA WAITHIRA KUNGU 254725723230 on 30/11/26 10:32 AM. Bal:Ksh 261.0 Sender TID:UKUGV3J47Q.

TID:A3TSZMH62KS. Received Ksh 150 from VIRGINIA WAITHIRA KUNGU 254725723230 on 19/11/26 07:48 PM. Bal:Ksh 161.0 Sender TID:UKJGV27I97.

W3ITTXZUPH1 Confirmed. You have successfully purchased a bundle of Ksh 250 via Airtel Networks Kenya Ltd on 13/02/26 at 10:58 AM. Fee: Ksh 0. Bal: Ksh 11.0. 
TID:N3ITTLMZ9EK. Received Ksh 50 from Jack Murimi Kavita 254715485059 on 13/02/26 10:47 AM. Bal:Ksh 261.0 Sender TID:UBDQX6NACV.

TID:23ITTKHQE26. Received Ksh 100 from Jack Murimi Kavita 254715485059 on 13/02/26 10:46 AM. Bal:Ksh 211.0 Sender TID:UBDQX6N55G.

TID:E3ITT9WSGH3. Received Ksh 100 from Jack Murimi Kavita 254715485059 on 13/02/26 10:37 AM. Bal:Ksh 111.0 Sender 
TID:UBDQX6N3JN.

54334142659 Confirmed. You have successfully purchased a bundle of Ksh 50 via Airtel Networks Kenya Ltd on 05/02/26 at 02:11 PM. Fee: Ksh 0. Bal: Ksh 11.0. 

TID:D3IJ1CXP5B9. Received Ksh 60 from Jack Murimi Kavita 254715485059 on 05/02/26 02:10 PM. Bal:Ksh 61.0 Sender TID:UB5QX5VYBL.
''';
      final split = MpesaParser.parseBatch(block);
      expect(split.valid, hasLength(9));
      expect(split.unparsedSegments, isEmpty);
      expect(
        split.valid.map((r) => r.mpesaRef).toList(),
        [
          '83V47Y1A1SF',
          'P3U8LGIH9EW',
          'A3TSZMH62KS',
          'W3ITTXZUPH1',
          'N3ITTLMZ9EK',
          '23ITTKHQE26',
          'E3ITT9WSGH3',
          '54334142659',
          'D3IJ1CXP5B9',
        ],
      );
      expect(
        split.valid.every((r) => r.provider == MobileMoneyProvider.airtel),
        isTrue,
      );
      expect(
        split.valid.map((r) => r.amount).toList(),
        [250.0, 100.0, 150.0, 250.0, 50.0, 100.0, 100.0, 50.0, 60.0],
      );
      expect(
        split.valid.map((r) => r.newBalance).toList(),
        [11.0, 261.0, 161.0, 11.0, 261.0, 211.0, 111.0, 11.0, 61.0],
      );
    });

    test('parses Airtel send money, paybill, buy goods, airtime, withdraw, deposit, and reversal', () {
      final send = MpesaParser.parse(
        'TID:S3ABC123456. You have sent Ksh 500 to JOHN KAMAU 254733111222 on 10/12/26 at 09:15 AM. Fee: Ksh 15.0. Bal: Ksh 1,485.0.',
      );
      expect(send.isValid, isTrue);
      expect(send.provider, MobileMoneyProvider.airtel);
      expect(send.mpesaRef, 'S3ABC123456');
      expect(send.type, MpesaTransactionType.sendMoney);
      expect(send.amount, 500.0);
      expect(send.transactionCost, 15.0);
      expect(send.newBalance, 1485.0);
      expect(send.counterpartyName, 'JOHN KAMAU');
      expect(send.counterpartyAccount, '254733111222');

      final paybill = MpesaParser.parse(
        'A9PAY123456 Confirmed. Paid Ksh 1,200 to KPLC PREPAID for account 14289900112 on 12/12/26 at 06:30 PM. Fee: Ksh 0. Bal: Ksh 285.0.',
      );
      expect(paybill.isValid, isTrue);
      expect(paybill.provider, MobileMoneyProvider.airtel);
      expect(paybill.type, MpesaTransactionType.paybill);
      expect(paybill.amount, 1200.0);
      expect(paybill.counterpartyName, 'KPLC PREPAID');
      expect(paybill.counterpartyAccount, '14289900112');
      expect(paybill.newBalance, 285.0);

      final buyGoods = MpesaParser.parse(
        'TID:B9TILL12345. Paid Ksh 350 to NAIVAS SUPERMARKET on 14/12/26 01:20 PM. Fee: Ksh 0. Bal: Ksh 935.0.',
      );
      expect(buyGoods.isValid, isTrue);
      expect(buyGoods.provider, MobileMoneyProvider.airtel);
      expect(buyGoods.type, MpesaTransactionType.buyGoods);
      expect(buyGoods.amount, 350.0);
      expect(buyGoods.counterpartyName, 'NAIVAS SUPERMARKET');
      expect(buyGoods.newBalance, 935.0);

      final airtime = MpesaParser.parse(
        'A9AIR123456 Confirmed. You have purchased Ksh 100 airtime via Airtel Money on 15/12/26 at 08:00 AM. Fee: Ksh 0. Bal: Ksh 835.0.',
      );
      expect(airtime.isValid, isTrue);
      expect(airtime.provider, MobileMoneyProvider.airtel);
      expect(airtime.type, MpesaTransactionType.airtime);
      expect(airtime.amount, 100.0);
      expect(airtime.counterpartyName, 'Airtel Airtime');
      expect(airtime.newBalance, 835.0);

      final withdraw = MpesaParser.parse(
        'TID:W9AGT123456. You have withdrawn Ksh 2,000 from 543210 - MARY WANJIKU on 16/12/26 at 03:45 PM. Fee: Ksh 29.0. Bal: Ksh 1,000.0.',
      );
      expect(withdraw.isValid, isTrue);
      expect(withdraw.provider, MobileMoneyProvider.airtel);
      expect(withdraw.type, MpesaTransactionType.withdraw);
      expect(withdraw.amount, 2000.0);
      expect(withdraw.transactionCost, 29.0);
      expect(withdraw.counterpartyName, 'MARY WANJIKU');
      expect(withdraw.counterpartyAccount, '543210');
      expect(withdraw.newBalance, 1000.0);

      final deposit = MpesaParser.parse(
        'TID:D9CSH123456. Deposited Ksh 3,000 at SUNRISE AGENT on 17/12/26 at 10:00 AM. Bal: Ksh 4,000.0.',
      );
      expect(deposit.isValid, isTrue);
      expect(deposit.provider, MobileMoneyProvider.airtel);
      expect(deposit.type, MpesaTransactionType.receiveMoney);
      expect(deposit.resolvedTransactionType, 'income');
      expect(deposit.amount, 3000.0);
      expect(deposit.counterpartyName, 'SUNRISE AGENT');
      expect(deposit.newBalance, 4000.0);

      final reversal = MpesaParser.parse(
        'TID:R9REV123456. Transaction S3ABC123456 has been reversed for Ksh 500 on 18/12/26 at 11:00 AM. Bal: Ksh 4,500.0.',
      );
      expect(reversal.isValid, isTrue);
      expect(reversal.provider, MobileMoneyProvider.airtel);
      expect(reversal.type, MpesaTransactionType.reversal);
      expect(reversal.resolvedTransactionType, 'income');
      expect(reversal.amount, 500.0);
      expect(reversal.counterpartyAccount, 'S3ABC123456');
      expect(reversal.newBalance, 4500.0);
    });

    test('strips Airtel Money sender headers and rejects failed TID messages', () {
      const block = '''
[22/12, 16:51] Airtel Money:
83V47Y1A1SF Confirmed. Bundle purchase successful of Ksh 250 via Airtel Networks Kenya Ltd on 22/12/26 at 04:51 PM. Bal: Ksh 11.0.
AirtelMoney:
TID:P3U8LGIH9EW. Received Ksh 100 from VIRGINIA WAITHIRA KUNGU 254725723230 on 30/11/26 10:32 AM. Bal:Ksh 261.0 Sender TID:UKUGV3J47Q.
''';
      final split = MpesaParser.parseBatch(block);
      expect(split.valid, hasLength(2));
      expect(split.unparsedSegments, isEmpty);

      final failed = MpesaParser.parse(
        'TID:F9BAD123456. Transaction failed due to insufficient funds for Ksh 500 on 22/12/26 04:51 PM.',
      );
      expect(failed.isValid, isFalse);
      expect(failed.errorMessage, 'Not a confirmed transaction');
    });

    test('keeps M-Pesa paybill sent to AIRTEL MONEY tagged as M-Pesa', () {
      const msg =
          'UK9MP12345 Confirmed. Ksh500.00 sent to AIRTEL MONEY for account 0733123456 on 22/12/26 at 04:50 PM. New M-PESA balance is Ksh1,500.00. Transaction cost, Ksh0.00';
      final result = MpesaParser.parse(msg);
      expect(result.isValid, isTrue);
      expect(result.provider, MobileMoneyProvider.mpesa);
      expect(result.type, MpesaTransactionType.paybill);
      expect(result.counterpartyName, 'AIRTEL MONEY');
      expect(result.counterpartyAccount, '0733123456');
      expect(result.newBalance, 1500.0);
    });

    test('splits mixed M-Pesa and Airtel Money batch paste accurately', () {
      const block = '''
UK3QX11U87 Confirmed. Ksh70.00 sent to JOHN DOE 0712345678 on 3/12/26 at 10:41 PM. New M-PESA balance is Ksh500.00. Transaction cost, Ksh0.00
TID:P3U8LGIH9EW. Received Ksh 100 from VIRGINIA WAITHIRA KUNGU 254725723230 on 30/11/26 10:32 AM. Bal:Ksh 261.0 Sender TID:UKUGV3J47Q.
54334142659 Confirmed. You have successfully purchased a bundle of Ksh 50 via Airtel Networks Kenya Ltd on 05/02/26 at 02:11 PM. Fee: Ksh 0. Bal: Ksh 11.0.
''';
      final split = MpesaParser.parseBatch(block);
      expect(split.valid, hasLength(3));
      expect(split.unparsedSegments, isEmpty);
      expect(split.valid[0].provider, MobileMoneyProvider.mpesa);
      expect(split.valid[1].provider, MobileMoneyProvider.airtel);
      expect(split.valid[2].provider, MobileMoneyProvider.airtel);
    });
  });

  group('trailing promotional footers', () {
    test('parses user receiveMoney receipt with trailing ZIIDI promo footer as receiveMoney', () {
      const msg =
          'ULP8J7IJ1B Confirmed.You have received Ksh1,000.00 from FRANKLIN  MACHARIA 0119***364 on 25/12/26 at 1:22 PM  New M-PESA balance is Ksh5,820.09. Invest & earn daily interest with ZIIDI on https://saf.cx/cF6ir';
      final result = MpesaParser.parse(msg);

      expect(result.isValid, isTrue);
      expect(result.provider, MobileMoneyProvider.mpesa);
      expect(result.mpesaRef, 'ULP8J7IJ1B');
      expect(result.type, MpesaTransactionType.receiveMoney);
      expect(result.resolvedTransactionType, 'income');
      expect(result.amount, 1000.0);
      expect(result.newBalance, 5820.09);
      expect(result.counterpartyName, 'FRANKLIN MACHARIA');
      expect(result.counterpartyAccount, '0119***364');
      expect(result.transactionDate, DateTime(2026, 12, 25, 13, 22));
    });

    test('ignores Pochi, KCB M-PESA, and M-Shwari promo footers after balance', () {
      final pochiPromo = MpesaParser.parse(
        'UK9PR11111 Confirmed. You have received Ksh500.00 from JANE DOE 0712345678 on 25/12/26 at 2:00 PM. New M-PESA balance is Ksh1,500.00. Separate business money with Pochi la Biashara today.',
      );
      expect(pochiPromo.type, MpesaTransactionType.receiveMoney);
      expect(pochiPromo.resolvedTransactionType, 'income');
      expect(pochiPromo.counterpartyName, 'JANE DOE');
      expect(pochiPromo.newBalance, 1500.0);

      final kcbPromo = MpesaParser.parse(
        'UK9PR22222 Confirmed. Ksh250.00 sent to JOHN SMITH 0722111222 on 25/12/26 at 2:10 PM. New M-PESA balance is Ksh1,250.00. Transaction cost, Ksh0.00. Save easily on KCB M-PESA.',
      );
      expect(kcbPromo.type, MpesaTransactionType.sendMoney);
      expect(kcbPromo.resolvedTransactionType, 'expense');
      expect(kcbPromo.counterpartyName, 'JOHN SMITH');
      expect(kcbPromo.newBalance, 1250.0);

      final mshwariPromo = MpesaParser.parse(
        'UK9PR33333 Confirmed. Ksh400.00 sent to ALICE KAMAU 0733111222 on 25/12/26 at 2:20 PM. New M-PESA balance is Ksh850.00. Grow savings with M-Shwari Lock Savings.',
      );
      expect(mshwariPromo.type, MpesaTransactionType.sendMoney);
      expect(mshwariPromo.resolvedTransactionType, 'expense');
      expect(mshwariPromo.counterpartyName, 'ALICE KAMAU');
      expect(mshwariPromo.newBalance, 850.0);
    });

    test('keeps genuine Ziidi deposit as transfer even with withdraw promo and Ziidi withdrawal as income', () {
      final deposit = MpesaParser.parse(
        'UK9ZD11111 Confirmed. Ksh2,000.00 transferred to ZIIDI MMF on 25/12/26 at 3:00 PM. New M-PESA balance is Ksh3,820.09. Withdraw anytime via *334#.',
      );
      expect(deposit.type, MpesaTransactionType.ziidiMmf);
      expect(deposit.resolvedTransactionType, 'transfer');
      expect(deposit.counterpartyName, 'Ziidi Deposit');
      expect(deposit.newBalance, 3820.09);

      final withdraw = MpesaParser.parse(
        'UK9ZD22222 Confirmed. Ksh1,200.00 withdrawn from ZIIDI MMF on 25/12/26 at 3:30 PM. New M-PESA balance is Ksh5,020.09.',
      );
      expect(withdraw.type, MpesaTransactionType.ziidiMmf);
      expect(withdraw.resolvedTransactionType, 'income');
      expect(withdraw.counterpartyName, 'Ziidi Withdrawal');
      expect(withdraw.newBalance, 5020.09);
    });
  });

  group('short / My OneApp format', () {
    const shortMsg =
        'ULUQX8CTVG Confirmed. Ksh 250.00 sent to Brian Mbogo, 079***950 via My OneApp on 30th Dec 2026 at 4:09 am.';
    const fullMsg =
        'ULUQX8CTVG Confirmed. Ksh250.00 sent to BRIAN  MBOGO 0794664950 on 30/12/26 at 4:09 AM. New M-PESA balance is Ksh16,216.28. Transaction cost, Ksh7.00.  Amount you can transact within the day is 499,750.00. See all your balances now https://saf.cx/iqIzU';
    final fallback = DateTime(2025, 6, 15, 12, 0);

    test('parses exact user-provided short My OneApp sendMoney message', () {
      final result = MpesaParser.parse(shortMsg, fallbackDate: fallback);

      expect(result.isValid, isTrue);
      expect(result.provider, MobileMoneyProvider.mpesa);
      expect(result.mpesaRef, 'ULUQX8CTVG');
      expect(result.type, MpesaTransactionType.sendMoney);
      expect(result.resolvedTransactionType, 'expense');
      expect(result.amount, 250.0);
      expect(result.transactionCost, 0.0);
      expect(result.newBalance, 0.0);
      expect(result.counterpartyName, 'Brian Mbogo');
      expect(result.counterpartyAccount, '079***950');
      expect(result.transactionDate, DateTime(2026, 12, 30, 4, 9));
    });

    test('parses exact user-provided full M-Pesa sendMoney message', () {
      final result = MpesaParser.parse(fullMsg, fallbackDate: fallback);

      expect(result.isValid, isTrue);
      expect(result.provider, MobileMoneyProvider.mpesa);
      expect(result.mpesaRef, 'ULUQX8CTVG');
      expect(result.type, MpesaTransactionType.sendMoney);
      expect(result.resolvedTransactionType, 'expense');
      expect(result.amount, 250.0);
      expect(result.transactionCost, 7.0);
      expect(result.newBalance, 16216.28);
      expect(result.counterpartyName, 'BRIAN MBOGO');
      expect(result.counterpartyAccount, '0794664950');
      expect(result.transactionDate, DateTime(2026, 12, 30, 4, 9));
    });

    test('short and full formats produce consistent core transaction fields', () {
      final shortResult = MpesaParser.parse(shortMsg, fallbackDate: fallback);
      final fullResult = MpesaParser.parse(fullMsg, fallbackDate: fallback);

      expect(shortResult.mpesaRef, fullResult.mpesaRef);
      expect(shortResult.amount, fullResult.amount);
      expect(shortResult.type, fullResult.type);
      expect(shortResult.provider, fullResult.provider);
      expect(
        shortResult.resolvedTransactionType,
        fullResult.resolvedTransactionType,
      );
      expect(shortResult.transactionDate, fullResult.transactionDate);
      expect(
        shortResult.counterpartyName.toLowerCase(),
        fullResult.counterpartyName.toLowerCase(),
      );
    });

    test('parses ordinal and named date variants', () {
      final cases = <(String, DateTime)>[
        ('1st Jan 2026', DateTime(2026, 1, 1, 9, 15)),
        ('2nd Feb 2026', DateTime(2026, 2, 2, 9, 15)),
        ('3rd Mar 2026', DateTime(2026, 3, 3, 9, 15)),
        ('22nd Sept, 2026', DateTime(2026, 9, 22, 9, 15)),
        ('5 December 26', DateTime(2026, 12, 5, 9, 15)),
      ];

      for (final (dateStr, expected) in cases) {
        final msg =
            'AB1CD23EF4 Confirmed. Ksh 100.00 sent to Jane Doe, 071***234 via My OneApp on $dateStr at 9:15 am.';
        final result = MpesaParser.parse(msg, fallbackDate: fallback);
        expect(result.isValid, isTrue, reason: dateStr);
        expect(result.transactionDate, expected, reason: dateStr);
        expect(result.counterpartyName, 'Jane Doe', reason: dateStr);
        expect(result.counterpartyAccount, '071***234', reason: dateStr);
      }
    });

    test('parses other My OneApp transaction types and keeps Airtel Money paybill tagged as M-Pesa', () {
      final sendNoPhone = MpesaParser.parse(
        'OA1AA22B33 Confirmed. Ksh 300.00 sent to Jane Doe via My OneApp on 30th Dec 2026 at 5:00 am.',
        fallbackDate: fallback,
      );
      expect(sendNoPhone.isValid, isTrue);
      expect(sendNoPhone.type, MpesaTransactionType.sendMoney);
      expect(sendNoPhone.counterpartyName, 'Jane Doe');
      expect(sendNoPhone.counterpartyAccount, isEmpty);
      expect(sendNoPhone.transactionDate, DateTime(2026, 12, 30, 5, 0));

      final sendCommaVia = MpesaParser.parse(
        'OA1AA22B34 Confirmed. Ksh 350.00 sent to Jane Doe, via My OneApp on 30th Dec 2026 at 5:05 am.',
        fallbackDate: fallback,
      );
      expect(sendCommaVia.isValid, isTrue);
      expect(sendCommaVia.type, MpesaTransactionType.sendMoney);
      expect(sendCommaVia.counterpartyName, 'Jane Doe');
      expect(sendCommaVia.counterpartyAccount, isEmpty);
      expect(sendCommaVia.transactionDate, DateTime(2026, 12, 30, 5, 5));

      final paybill = MpesaParser.parse(
        'OA2BB33C44 Confirmed. Ksh 1,200.00 sent to KPLC PREPAID for account 14289900112 via My OneApp on 30th Dec 2026 at 6:30 pm.',
        fallbackDate: fallback,
      );
      expect(paybill.isValid, isTrue);
      expect(paybill.provider, MobileMoneyProvider.mpesa);
      expect(paybill.type, MpesaTransactionType.paybill);
      expect(paybill.counterpartyName, 'KPLC PREPAID');
      expect(paybill.counterpartyAccount, '14289900112');
      expect(paybill.transactionDate, DateTime(2026, 12, 30, 18, 30));

      final airtelPaybill = MpesaParser.parse(
        'OA2BB33C45 Confirmed. Ksh 500.00 sent to AIRTEL MONEY for account 0733123456 via My OneApp on 30th Dec 2026 at 6:45 pm.',
        fallbackDate: fallback,
      );
      expect(airtelPaybill.isValid, isTrue);
      expect(airtelPaybill.provider, MobileMoneyProvider.mpesa);
      expect(airtelPaybill.type, MpesaTransactionType.paybill);
      expect(airtelPaybill.counterpartyName, 'AIRTEL MONEY');
      expect(airtelPaybill.counterpartyAccount, '0733123456');

      final buyGoods = MpesaParser.parse(
        'OA3CC44D55 Confirmed. Ksh 450.00 paid to NAIVAS SUPERMARKET via My OneApp on 30th Dec 2026 at 1:15 pm.',
        fallbackDate: fallback,
      );
      expect(buyGoods.isValid, isTrue);
      expect(buyGoods.type, MpesaTransactionType.buyGoods);
      expect(buyGoods.counterpartyName, 'NAIVAS SUPERMARKET');
      expect(buyGoods.counterpartyAccount, isEmpty);

      final buyGoodsTill = MpesaParser.parse(
        'OA3CC44D56 Confirmed. Ksh 650.00 paid to QUICKMART, Till 123456 via My OneApp on 30th Dec 2026 at 2:10 pm.',
        fallbackDate: fallback,
      );
      expect(buyGoodsTill.isValid, isTrue);
      expect(buyGoodsTill.type, MpesaTransactionType.buyGoods);
      expect(buyGoodsTill.counterpartyName, 'QUICKMART');
      expect(buyGoodsTill.counterpartyAccount, '123456');

      final receive = MpesaParser.parse(
        'OA4DD55E66 Confirmed. You have received Ksh 800.00 from Brian Mbogo, 079***950 via My OneApp on 30th Dec 2026 at 7:20 am.',
        fallbackDate: fallback,
      );
      expect(receive.isValid, isTrue);
      expect(receive.type, MpesaTransactionType.receiveMoney);
      expect(receive.resolvedTransactionType, 'income');
      expect(receive.counterpartyName, 'Brian Mbogo');
      expect(receive.counterpartyAccount, '079***950');
      expect(receive.transactionDate, DateTime(2026, 12, 30, 7, 20));
    });

    test('parseBatch parses both short and full messages pasted together', () {
      const block = '$shortMsg\n\n$fullMsg';
      final split = MpesaParser.parseBatch(block, fallbackDate: fallback);

      expect(split.valid, hasLength(2));
      expect(split.unparsedSegments, isEmpty);
      expect(split.valid[0].mpesaRef, 'ULUQX8CTVG');
      expect(split.valid[1].mpesaRef, 'ULUQX8CTVG');
      expect(split.valid[0].counterpartyAccount, '079***950');
      expect(split.valid[1].counterpartyAccount, '0794664950');
      expect(split.valid[0].transactionDate, DateTime(2026, 12, 30, 4, 9));
      expect(split.valid[1].transactionDate, DateTime(2026, 12, 30, 4, 9));
    });
  });
}
