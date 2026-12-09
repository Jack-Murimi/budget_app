import 'package:drift/drift.dart';
import '../../../core/database/app_database.dart';

class PayeeCategoryRepository {
  final AppDatabase _db;
  PayeeCategoryRepository(this._db);

  static String _normalise(String payee) => payee.trim().toLowerCase();
  static String _normaliseAccount(String? account) =>
      (account ?? '').trim().toLowerCase();

  static String? _compoundKey(String payeeKey, String? account) {
    final accKey = _normaliseAccount(account);
    if (accKey.isEmpty) return null;
    return '$payeeKey::$accKey';
  }

  Future<void> _upsertRule(String pattern, int categoryId, DateTime now) {
    return _db.customInsert(
      '''
      INSERT INTO payee_category_rules (payee_pattern, category_id, hit_count, updated_at)
      VALUES (?, ?, 1, ?)
      ON CONFLICT(payee_pattern) DO UPDATE SET
        category_id = excluded.category_id,
        hit_count = payee_category_rules.hit_count + 1,
        updated_at = excluded.updated_at
      ''',
      variables: [
        Variable.withString(pattern),
        Variable.withInt(categoryId),
        Variable.withDateTime(now),
      ],
      updates: {_db.payeeCategoryRules},
    );
  }

  /// Record that [payee] (and optionally [account]) was categorised as
  /// [categoryId], atomically reinforcing [hitCount] on repeated calls.
  Future<void> learn(
    String payee,
    int categoryId, {
    String? account,
  }) async {
    final key = _normalise(payee);
    if (key.isEmpty) return;
    final now = DateTime.now();
    final compound = _compoundKey(key, account);
    if (compound != null) {
      await _upsertRule(compound, categoryId, now);
    }
    await _upsertRule(key, categoryId, now);
  }

  /// Returns the best-guess category id for [payee] (checking `(payee, account)`
  /// first when [account] is provided), or null.
  Future<int?> suggest(String payee, {String? account}) async {
    final key = _normalise(payee);
    if (key.isEmpty) return null;

    final compound = _compoundKey(key, account);
    if (compound != null) {
      final compoundMatch = await (_db.select(_db.payeeCategoryRules)
            ..where((r) => r.payeePattern.equals(compound)))
          .getSingleOrNull();
      if (compoundMatch != null) return compoundMatch.categoryId;
    }

    // Exact payee match second
    final exact = await (_db.select(_db.payeeCategoryRules)
          ..where((r) => r.payeePattern.equals(key)))
        .getSingleOrNull();
    if (exact != null) return exact.categoryId;

    // Substring fallback only for >= 5-char plain patterns (never short tokens
    // or compound `payee::account` rules).
    if (key.length < 5) return null;
    final rows = await _db.customSelect(
      '''
      SELECT category_id
      FROM payee_category_rules
      WHERE payee_pattern NOT LIKE '%::%'
        AND LENGTH(payee_pattern) >= 5
        AND (INSTR(LOWER(payee_pattern), ?) > 0
             OR INSTR(?, LOWER(payee_pattern)) > 0)
      ORDER BY hit_count DESC, LENGTH(payee_pattern) DESC
      LIMIT 1
      ''',
      variables: [
        Variable.withString(key),
        Variable.withString(key),
      ],
      readsFrom: {_db.payeeCategoryRules},
    ).get();
    return rows.isEmpty ? null : rows.first.read<int>('category_id');
  }

  Future<List<PayeeCategoryRule>> getAll() =>
      _db.select(_db.payeeCategoryRules).get();

  Stream<List<PayeeCategoryRule>> watchAll() =>
      _db.select(_db.payeeCategoryRules).watch();

  Future<void> delete(String payeePattern) =>
      (_db.delete(_db.payeeCategoryRules)
            ..where((r) => r.payeePattern.equals(payeePattern)))
          .go();
}
