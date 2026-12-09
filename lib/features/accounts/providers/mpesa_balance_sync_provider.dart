import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/database/converters/cents_converter.dart';
import '../../../shared/providers/theme_provider.dart';

const kLastParsedMpesaBalanceCentsKey = 'last_parsed_mpesa_balance_cents';
const kLastParsedMpesaBalanceAtKey = 'last_parsed_mpesa_balance_at';
const kLastParsedMpesaBalanceRefKey = 'last_parsed_mpesa_balance_ref';
const kMpesaBalanceDriftDismissedRefKey = 'mpesa_balance_drift_dismissed_ref';

class MpesaBalanceSyncState {
  final int? parsedBalanceCents;
  final DateTime? recordedAt;
  final String? mpesaRef;
  final String? dismissedRef;

  const MpesaBalanceSyncState({
    this.parsedBalanceCents,
    this.recordedAt,
    this.mpesaRef,
    this.dismissedRef,
  });

  double? get parsedBalance => parsedBalanceCents == null
      ? null
      : CentsConverter.fromCents(parsedBalanceCents!);

  bool get isDismissed =>
      mpesaRef != null && mpesaRef!.isNotEmpty && dismissedRef == mpesaRef;

  int? driftCentsFor(double computedBalance) {
    if (parsedBalanceCents == null || isDismissed) return null;
    final computedCents = CentsConverter.toCents(computedBalance);
    final diff = parsedBalanceCents! - computedCents;
    if (diff.abs() < 100) return null; // Ignore < Ksh 1.00
    return diff;
  }
}

class MpesaBalanceSyncNotifier extends Notifier<MpesaBalanceSyncState> {
  @override
  MpesaBalanceSyncState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return _readFromPrefs(prefs);
  }

  static MpesaBalanceSyncState _readFromPrefs(SharedPreferences? prefs) {
    if (prefs == null) return const MpesaBalanceSyncState();
    final cents = prefs.getInt(kLastParsedMpesaBalanceCentsKey);
    final atIso = prefs.getString(kLastParsedMpesaBalanceAtKey);
    final ref = prefs.getString(kLastParsedMpesaBalanceRefKey);
    final dismissed = prefs.getString(kMpesaBalanceDriftDismissedRefKey);
    return MpesaBalanceSyncState(
      parsedBalanceCents: cents,
      recordedAt: atIso != null ? DateTime.tryParse(atIso) : null,
      mpesaRef: ref,
      dismissedRef: dismissed,
    );
  }

  Future<void> recordParsedBalance({
    required double balance,
    required DateTime at,
    required String refCode,
  }) async {
    if (balance <= 0) return;
    final incomingTime = at;
    final prevAt = state.recordedAt;
    // Keep the most recent SMS balance chronologically.
    if (prevAt != null && incomingTime.isBefore(prevAt)) return;

    final cents = CentsConverter.toCents(balance);
    final normalizedRef = refCode.trim().isEmpty
        ? 'SMS-${incomingTime.millisecondsSinceEpoch}'
        : refCode.trim();
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs != null) {
      await prefs.setInt(kLastParsedMpesaBalanceCentsKey, cents);
      await prefs.setString(
        kLastParsedMpesaBalanceAtKey,
        incomingTime.toIso8601String(),
      );
      await prefs.setString(kLastParsedMpesaBalanceRefKey, normalizedRef);
    }
    state = MpesaBalanceSyncState(
      parsedBalanceCents: cents,
      recordedAt: incomingTime,
      mpesaRef: normalizedRef,
      dismissedRef: state.dismissedRef,
    );
  }

  Future<void> dismissCurrentDrift() async {
    final currentRef = state.mpesaRef;
    if (currentRef == null || currentRef.isEmpty) return;
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs != null) {
      await prefs.setString(kMpesaBalanceDriftDismissedRefKey, currentRef);
    }
    state = MpesaBalanceSyncState(
      parsedBalanceCents: state.parsedBalanceCents,
      recordedAt: state.recordedAt,
      mpesaRef: state.mpesaRef,
      dismissedRef: currentRef,
    );
  }
}

final mpesaBalanceSyncProvider =
    NotifierProvider<MpesaBalanceSyncNotifier, MpesaBalanceSyncState>(
  MpesaBalanceSyncNotifier.new,
);
