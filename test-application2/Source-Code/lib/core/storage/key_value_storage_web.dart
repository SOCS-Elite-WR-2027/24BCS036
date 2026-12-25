import 'dart:js_interop';

import 'key_value_storage.dart';

@JS('window.localStorage')
external _LocalStorage get _localStorage;

extension type _LocalStorage(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
  external void removeItem(String key);
}

KeyValueStorage createPlatformStorage() => _WebLocalStorage();

class _WebLocalStorage implements KeyValueStorage {
  @override
  Future<String?> read(String key) async => _localStorage.getItem(key);

  @override
  Future<void> write(String key, String value) async {
    _localStorage.setItem(key, value);
  }

  @override
  Future<void> delete(String key) async {
    _localStorage.removeItem(key);
  }
}
