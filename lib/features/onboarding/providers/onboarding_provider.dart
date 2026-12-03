import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/providers/theme_provider.dart';

const kOnboardingCompletedKey = 'onboarding_completed';

class OnboardingCompletedNotifier extends Notifier<bool> {
  @override
  bool build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    // Preserve tests that mount BudgetApp without SharedPreferences overrides.
    if (prefs == null) return true;
    return prefs.getBool(kOnboardingCompletedKey) ?? false;
  }

  Future<void> complete() async {
    state = true;
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs != null) {
      await prefs.setBool(kOnboardingCompletedKey, true);
    }
  }

  Future<void> reset() async {
    state = false;
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs != null) {
      await prefs.setBool(kOnboardingCompletedKey, false);
    }
  }
}

final onboardingCompletedProvider =
    NotifierProvider<OnboardingCompletedNotifier, bool>(
  OnboardingCompletedNotifier.new,
);
