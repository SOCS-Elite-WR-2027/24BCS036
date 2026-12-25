import 'key_value_storage_stub.dart'
    if (dart.library.js_interop) 'key_value_storage_web.dart';

/// Minimal key-value storage contract with in-memory fallback for tests/VM
/// and `localStorage` persistence on Web.
abstract class KeyValueStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);

  factory KeyValueStorage.platform() => createPlatformStorage();
}

/// Pure in-memory implementation for isolated unit tests.
class MemoryKeyValueStorage implements KeyValueStorage {
  final Map<String, String> _data = {};

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async {
    _data[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _data.remove(key);
  }
}
