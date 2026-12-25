import '../../core/storage/key_value_storage.dart';

/// Storage contract for onboarding completion state.
abstract class OnboardingStore {
  Future<bool> hasCompletedOnboarding();
  Future<void> setCompleted(bool completed);
}

/// Safe in-memory onboarding store (used by unit tests).
class InMemoryOnboardingStore implements OnboardingStore {
  bool _completed = false;

  @override
  Future<bool> hasCompletedOnboarding() async => _completed;

  @override
  Future<void> setCompleted(bool completed) async {
    _completed = completed;
  }
}

/// Key-value persisted onboarding store (survives browser refresh on Web).
class PersistentOnboardingStore implements OnboardingStore {
  PersistentOnboardingStore(this._storage);

  static const String _key = 'bb_onboarding_completed';
  final KeyValueStorage _storage;

  @override
  Future<bool> hasCompletedOnboarding() async {
    return (await _storage.read(_key)) == 'true';
  }

  @override
  Future<void> setCompleted(bool completed) async {
    await _storage.write(_key, completed ? 'true' : 'false');
  }
}
