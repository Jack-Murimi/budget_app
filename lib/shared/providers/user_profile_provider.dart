import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/providers/theme_provider.dart';

const String kUserDisplayNameKey = 'user_display_name';

/// Stores an optional user display name shown in the Home screen greeting header.
final userDisplayNameProvider =
    StateNotifierProvider<UserDisplayNameNotifier, String>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return UserDisplayNameNotifier(prefs);
});

class UserDisplayNameNotifier extends StateNotifier<String> {
  final SharedPreferences? _prefs;

  UserDisplayNameNotifier(this._prefs)
      : super(_prefs?.getString(kUserDisplayNameKey)?.trim() ?? '');

  Future<void> setName(String raw) async {
    final trimmed = raw.trim();
    state = trimmed;
    final prefs = _prefs;
    if (prefs == null) return;
    if (trimmed.isEmpty) {
      await prefs.remove(kUserDisplayNameKey);
    } else {
      await prefs.setString(kUserDisplayNameKey, trimmed);
    }
  }
}
