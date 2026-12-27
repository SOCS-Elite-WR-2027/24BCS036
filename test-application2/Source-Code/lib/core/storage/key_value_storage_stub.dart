import 'package:shared_preferences/shared_preferences.dart';

import 'key_value_storage.dart';

KeyValueStorage createPlatformStorage() => _SharedPrefsStorage();

/// Persistent key-value storage backed by `shared_preferences` on Android/iOS/desktop.
class _SharedPrefsStorage implements KeyValueStorage {
  SharedPreferences? _prefs;

  Future<SharedPreferences> _instance() async =>
      _prefs ??= await SharedPreferences.getInstance();

  @override
  Future<String?> read(String key) async => (await _instance()).getString(key);

  @override
  Future<void> write(String key, String value) async {
    await (await _instance()).setString(key, value);
  }

  @override
  Future<void> delete(String key) async {
    await (await _instance()).remove(key);
  }
}
