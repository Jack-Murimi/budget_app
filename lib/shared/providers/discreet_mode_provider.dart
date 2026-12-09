import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/providers/theme_provider.dart';

const kDiscreetModeKey = 'discreet_mode';

class DiscreetModeNotifier extends Notifier<bool> {
  @override
  bool build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs?.getBool(kDiscreetModeKey) ?? false;
  }

  Future<void> toggle() => set(!state);

  Future<void> set(bool value) async {
    state = value;
    await ref.read(sharedPreferencesProvider)?.setBool(kDiscreetModeKey, value);
  }
}

final discreetModeProvider =
    NotifierProvider<DiscreetModeNotifier, bool>(DiscreetModeNotifier.new);
