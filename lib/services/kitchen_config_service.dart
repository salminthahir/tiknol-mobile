import 'package:shared_preferences/shared_preferences.dart';

/// Persisted on/off switch for the Kitchen tab.
///
/// [load] is called once at startup so the router can read [enabled]
/// synchronously while resolving redirects.
class KitchenConfigService {
  static const _key = 'kitchen_enabled';

  static bool _cached = true;

  static bool get enabled => _cached;

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _cached = prefs.getBool(_key) ?? true;
  }

  static Future<void> setEnabled(bool value) async {
    _cached = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
  }
}
