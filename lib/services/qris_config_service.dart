import 'package:shared_preferences/shared_preferences.dart';

/// Pilihan mode QRIS untuk perangkat ini.
///
/// `false` (default) = QRIS dinamis lewat Duitku, `true` = QRIS statis milik
/// toko yang dicatat manual kasir seperti cash. [load] dipanggil sekali saat
/// startup supaya layar lain bisa membaca [staticMode] tanpa menunggu.
class QrisConfigService {
  static const _key = 'qris_static_mode';

  static bool _cached = false;

  static bool get staticMode => _cached;

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _cached = prefs.getBool(_key) ?? false;
  }

  static Future<void> setStaticMode(bool value) async {
    _cached = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
  }
}
