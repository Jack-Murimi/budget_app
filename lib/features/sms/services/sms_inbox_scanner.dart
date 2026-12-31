import 'package:flutter/services.dart';
import '../../../core/constants/app_edition.dart';
import '../../transactions/models/mpesa_parse_result.dart';
import '../../transactions/services/mpesa_parser.dart';

enum SmsPermissionStatus { granted, denied, permanentlyDenied, unsupported }

enum SmsConfidence { high, medium, low, unrecognised }

class RawSms {
  final String id;
  final String address;
  final String body;
  final DateTime date;

  const RawSms({
    required this.id,
    required this.address,
    required this.body,
    required this.date,
  });
}

class SmsParseItem {
  final RawSms raw;
  final MpesaParseResult result;
  final SmsConfidence confidence;

  const SmsParseItem({
    required this.raw,
    required this.result,
    required this.confidence,
  });

  String get stableKey =>
      '${raw.id}|${raw.date.millisecondsSinceEpoch}|${raw.body.hashCode}';
}

class SmsInboxScanner {
  static const _channel = MethodChannel('budget_app/sms');

  /// Detects the compiled native Android edition (`play` or `full`).
  /// Returns `null` on platforms without the Android channel or in widget tests.
  static Future<AppEdition?> detectNativeEdition() async {
    try {
      final raw = await _channel.invokeMethod<String>('getEdition');
      if (raw == 'full') return AppEdition.full;
      if (raw == 'play') return AppEdition.play;
      return null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static SmsPermissionStatus _mapPermission(String? raw) => switch (raw) {
        'granted' => SmsPermissionStatus.granted,
        'permanently_denied' => SmsPermissionStatus.permanentlyDenied,
        'unsupported' => SmsPermissionStatus.unsupported,
        _ => SmsPermissionStatus.denied,
      };

  static Future<SmsPermissionStatus> checkPermission() async {
    try {
      final raw = await _channel.invokeMethod<String>('checkSmsPermission');
      return _mapPermission(raw);
    } on MissingPluginException {
      return SmsPermissionStatus.unsupported;
    }
  }

  static Future<SmsPermissionStatus> requestPermission() async {
    try {
      final raw = await _channel.invokeMethod<String>('requestSmsPermission');
      return _mapPermission(raw);
    } on MissingPluginException {
      return SmsPermissionStatus.unsupported;
    }
  }

  static Future<void> openAppSettings() async {
    try {
      await _channel.invokeMethod<bool>('openAppSettings');
    } on MissingPluginException {
      // No-op on non-Android platforms.
    }
  }

  /// Reads financial SMS messages (M-Pesa & Airtel Money) from the device inbox.
  /// Rethrows [PlatformException] so callers can surface permission/query errors.
  static Future<List<RawSms>> readFinancialSms({
    DateTime? since,
    int limit = 500,
    bool includeAllSenders = false,
  }) async {
    try {
      final List<dynamic>? result =
          await _channel.invokeMethod<List<dynamic>>('readFinancialSms', {
        if (since != null) 'sinceMillis': since.millisecondsSinceEpoch,
        'limit': limit,
        'queryAllSenders': includeAllSenders,
      });
      if (result == null) return const [];
      return result.map((entry) {
        final map = Map<String, dynamic>.from(entry as Map);
        return RawSms(
          id: (map['id'] as String?) ?? '',
          address: (map['address'] as String?) ?? '',
          body: (map['body'] as String?) ?? '',
          date: DateTime.fromMillisecondsSinceEpoch(
            (map['date'] as num?)?.toInt() ?? 0,
          ),
        );
      }).toList();
    } on MissingPluginException {
      return const [];
    }
  }

  /// Parses raw SMS messages with [MpesaParser] using each SMS timestamp as
  /// fallback when the text lacks an explicit date.
  static List<SmsParseItem> scanAndParse(List<RawSms> messages) {
    return messages.map((sms) {
      final result = MpesaParser.parse(sms.body, fallbackDate: sms.date);
      return SmsParseItem(
        raw: sms,
        result: result,
        confidence: _confidence(result),
      );
    }).toList();
  }

  static SmsConfidence _confidence(MpesaParseResult r) {
    if (!r.isValid) return SmsConfidence.unrecognised;
    if (r.type == MpesaTransactionType.unknown) return SmsConfidence.low;
    if (r.amount > 0 && r.mpesaRef.isNotEmpty) return SmsConfidence.high;
    return SmsConfidence.medium;
  }
}
