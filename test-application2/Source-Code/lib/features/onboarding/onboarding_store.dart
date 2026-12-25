/// Storage contract for onboarding completion state.
abstract class OnboardingStore {
  Future<bool> hasCompletedOnboarding();
  Future<void> setCompleted(bool completed);
}

/// Safe in-memory onboarding store (no permissions or external SDK required).
class InMemoryOnboardingStore implements OnboardingStore {
  bool _completed = false;

  @override
  Future<bool> hasCompletedOnboarding() async => _completed;

  @override
  Future<void> setCompleted(bool completed) async {
    _completed = completed;
  }
}
