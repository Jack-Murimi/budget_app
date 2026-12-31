import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../main.dart';
import '../../transactions/models/mpesa_parse_result.dart';
import '../services/sms_inbox_scanner.dart';

class ExistingSmsState {
  final Set<String> transactionRefs;
  final Set<String> fulizaRefs;
  final Set<String> approvedBodies;
  final Set<String> dismissedBodies;

  const ExistingSmsState({
    required this.transactionRefs,
    required this.fulizaRefs,
    required this.approvedBodies,
    required this.dismissedBodies,
  });

  bool isAlreadyImported(SmsParseItem item) {
    final body = item.raw.body.trim();
    if (approvedBodies.contains(body)) return true;

    final ref = item.result.mpesaRef.trim();
    if (ref.isEmpty) return false;

    if (item.result.type == MpesaTransactionType.fulizaDrawdown ||
        item.result.type == MpesaTransactionType.fulizaRepayment) {
      return fulizaRefs.contains(ref);
    }
    return transactionRefs.contains(ref);
  }

  bool isDismissed(SmsParseItem item) {
    if (isAlreadyImported(item)) return false;
    return dismissedBodies.contains(item.raw.body.trim());
  }
}

class SmsInboxRepository {
  final AppDatabase db;
  const SmsInboxRepository(this.db);

  /// Loads M-Pesa/Airtel refs already recorded in transactions/fuliza_records
  /// and SMS bodies already marked approved or dismissed in sms_inbox_items.
  Future<ExistingSmsState> getExistingState() async {
    final txRefs = <String>{};
    final fulizaRefs = <String>{};

    final txRows = await db.customSelect(
      'SELECT mpesa_ref FROM transactions WHERE mpesa_ref IS NOT NULL',
    ).get();
    for (final r in txRows) {
      final v = r.readNullable<String>('mpesa_ref')?.trim();
      if (v != null && v.isNotEmpty) txRefs.add(v);
    }

    final fulizaRows = await db.customSelect(
      'SELECT mpesa_ref FROM fuliza_records WHERE mpesa_ref IS NOT NULL',
    ).get();
    for (final r in fulizaRows) {
      final v = r.readNullable<String>('mpesa_ref')?.trim();
      if (v != null && v.isNotEmpty) fulizaRefs.add(v);
    }

    final inboxRows = await (db.select(db.smsInboxItems)
          ..where((i) => i.status.isIn(const ['approved', 'dismissed'])))
        .get();
    final approvedBodies = <String>{};
    final dismissedBodies = <String>{};
    for (final r in inboxRows) {
      final body = r.rawBody.trim();
      if (body.isEmpty) continue;
      if (r.status == 'approved') {
        approvedBodies.add(body);
      } else if (r.status == 'dismissed') {
        dismissedBodies.add(body);
      }
    }

    return ExistingSmsState(
      transactionRefs: txRefs,
      fulizaRefs: fulizaRefs,
      approvedBodies: approvedBodies,
      dismissedBodies: dismissedBodies,
    );
  }

  /// Updates an SMS inbox item status ('approved' | 'dismissed') keyed by
  /// [rawBody] so paired Fuliza + spend messages sharing the same ref stay distinct.
  Future<void> markStatus({
    String? ref,
    required String rawBody,
    required String status,
    MpesaParseResult? parsed,
    DateTime? parsedDate,
  }) async {
    final cleanRef = ref?.trim();
    final cleanBody = rawBody.trim();
    if (cleanBody.isEmpty) return;

    await db.transaction(() async {
      await _upsertStatus(
        cleanRef: cleanRef,
        rawBody: rawBody,
        status: status,
        parsed: parsed,
        parsedDate: parsedDate,
      );
    });
  }

  /// Batch-updates multiple SMS items inside a single database transaction.
  Future<void> markStatusBatch(List<SmsParseItem> items, String status) async {
    if (items.isEmpty) return;
    await db.transaction(() async {
      for (final item in items) {
        final cleanBody = item.raw.body.trim();
        if (cleanBody.isEmpty) continue;
        final ref = item.result.mpesaRef.trim();
        await _upsertStatus(
          cleanRef: ref.isEmpty ? null : ref,
          rawBody: item.raw.body,
          status: status,
          parsed: item.result,
          parsedDate: item.raw.date,
        );
      }
    });
  }

  Future<void> _upsertStatus({
    String? cleanRef,
    required String rawBody,
    required String status,
    MpesaParseResult? parsed,
    DateTime? parsedDate,
  }) async {
    final updated = await (db.update(db.smsInboxItems)
          ..where((i) => i.rawBody.equals(rawBody)))
        .write(SmsInboxItemsCompanion(status: Value(status)));
    if (updated == 0) {
      await db.into(db.smsInboxItems).insert(
            SmsInboxItemsCompanion.insert(
              rawBody: rawBody,
              parsedType: Value(
                parsed != null && parsed.isValid ? parsed.type.name : null,
              ),
              parsedAmount: Value(
                parsed != null && parsed.isValid ? parsed.amount : null,
              ),
              parsedPayee: Value(
                parsed != null && parsed.counterpartyName.isNotEmpty
                    ? parsed.counterpartyName
                    : null,
              ),
              parsedRef: Value(
                (cleanRef != null && cleanRef.isNotEmpty) ? cleanRef : null,
              ),
              parsedDate: Value(parsedDate?.millisecondsSinceEpoch),
              status: Value(status),
              parseNote: Value(parsed?.errorMessage),
              createdAt: DateTime.now(),
            ),
          );
    }
  }

  /// Removes all 'dismissed' rows so hidden SMS messages reappear on rescan.
  Future<int> restoreDismissed() {
    return (db.delete(db.smsInboxItems)
          ..where((i) => i.status.equals('dismissed')))
        .go();
  }
}

final smsInboxRepositoryProvider = Provider<SmsInboxRepository>((ref) {
  return SmsInboxRepository(ref.watch(dbProvider));
});
