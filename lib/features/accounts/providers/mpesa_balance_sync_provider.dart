import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/database/converters/cents_converter.dart';
import '../../../shared/providers/theme_provider.dart';

const kLastParsedMpesaBalanceCentsKey = 'last_parsed_mpesa_balance_cents';
const kLastParsedMpesaBalanceAtKey = 'last_parsed_mpesa_balance_at';
const kLastParsedMpesaBalanceRefKey = 'last_parsed_mpesa_balance_ref';
const kMpesaBalanceDriftDismissedRefKey = 'mpesa_balance_drift_dismissed_ref';

const kLastParsedAirtelBalanceCentsKey = 'last_parsed_airtel_balance_cents';
const kLastParsedAirtelBalanceAtKey = 'last_parsed_airtel_balance_at';
const kLastParsedAirtelBalanceRefKey = 'last_parsed_airtel_balance_ref';
const kAirtelBalanceDriftDismissedRefKey = 'airtel_balance_drift_dismissed_ref';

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

abstract class MobileMoneyBalanceSyncNotifier
    extends Notifier<MpesaBalanceSyncState> {
  String get balanceCentsKey;
  String get balanceAtKey;
  String get balanceRefKey;
  String get dismissedRefKey;

  @override
  MpesaBalanceSyncState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return _readFromPrefs(prefs);
  }

  MpesaBalanceSyncState _readFromPrefs(SharedPreferences? prefs) {
    if (prefs == null) return const MpesaBalanceSyncState();
    final cents = prefs.getInt(balanceCentsKey);
    final atIso = prefs.getString(balanceAtKey);
    final ref = prefs.getString(balanceRefKey);
    final dismissed = prefs.getString(dismissedRefKey);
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
      await prefs.setInt(balanceCentsKey, cents);
      await prefs.setString(
        balanceAtKey,
        incomingTime.toIso8601String(),
      );
      await prefs.setString(balanceRefKey, normalizedRef);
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
      await prefs.setString(dismissedRefKey, currentRef);
    }
    state = MpesaBalanceSyncState(
      parsedBalanceCents: state.parsedBalanceCents,
      recordedAt: state.recordedAt,
      mpesaRef: state.mpesaRef,
      dismissedRef: currentRef,
    );
  }
}

class MpesaBalanceSyncNotifier extends MobileMoneyBalanceSyncNotifier {
  @override
  String get balanceCentsKey => kLastParsedMpesaBalanceCentsKey;

  @override
  String get balanceAtKey => kLastParsedMpesaBalanceAtKey;

  @override
  String get balanceRefKey => kLastParsedMpesaBalanceRefKey;

  @override
  String get dismissedRefKey => kMpesaBalanceDriftDismissedRefKey;
}

class AirtelBalanceSyncNotifier extends MobileMoneyBalanceSyncNotifier {
  @override
  String get balanceCentsKey => kLastParsedAirtelBalanceCentsKey;

  @override
  String get balanceAtKey => kLastParsedAirtelBalanceAtKey;

  @override
  String get balanceRefKey => kLastParsedAirtelBalanceRefKey;

  @override
  String get dismissedRefKey => kAirtelBalanceDriftDismissedRefKey;
}

final mpesaBalanceSyncProvider =
    NotifierProvider<MpesaBalanceSyncNotifier, MpesaBalanceSyncState>(
  MpesaBalanceSyncNotifier.new,
);

final airtelBalanceSyncProvider =
    NotifierProvider<AirtelBalanceSyncNotifier, MpesaBalanceSyncState>(
  AirtelBalanceSyncNotifier.new,
);
