import 'package:shared_preferences/shared_preferences.dart';

/// A no-persistence [SharedPreferences] used only when the platform store is
/// unavailable. Settings still work for the current session; they are simply
/// not written to disk.
class InMemorySharedPreferences implements SharedPreferences {
  final Map<String, Object> _store = {};

  @override
  Set<String> getKeys() => Set.unmodifiable(_store.keys);

  @override
  Object? get(String key) => _store[key];

  @override
  bool? getBool(String key) => _store[key] as bool?;

  @override
  int? getInt(String key) => _store[key] as int?;

  @override
  double? getDouble(String key) => _store[key] as double?;

  @override
  String? getString(String key) => _store[key] as String?;

  @override
  List<String>? getStringList(String key) => _store[key] as List<String>?;

  @override
  Future<bool> setBool(String key, bool value) async {
    _store[key] = value;
    return true;
  }

  @override
  Future<bool> setInt(String key, int value) async {
    _store[key] = value;
    return true;
  }

  @override
  Future<bool> setDouble(String key, double value) async {
    _store[key] = value;
    return true;
  }

  @override
  Future<bool> setString(String key, String value) async {
    _store[key] = value;
    return true;
  }

  @override
  Future<bool> setStringList(String key, List<String> value) async {
    _store[key] = value;
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    _store.remove(key);
    return true;
  }

  @override
  Future<bool> clear() async {
    _store.clear();
    return true;
  }

  @override
  Future<void> reload() async {}

  @override
  bool containsKey(String key) => _store.containsKey(key);

  @override
  Future<bool> commit() async => true;
}
