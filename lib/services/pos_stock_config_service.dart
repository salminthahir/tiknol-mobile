import 'package:shared_preferences/shared_preferences.dart';

/// Sakelar perangkat untuk mengabaikan stok di POS.
///
/// Saat aktif, POS memperlakukan semua produk selalu tersedia: badge stok dan
/// overlay habis disembunyikan, batas qty diabaikan, dan stok tidak dipotong
/// setelah order supaya angka di Inventory Stok tidak berubah diam-diam.
///
/// [load] dipanggil sekali saat startup agar provider bisa membaca nilai awal
/// secara sinkron.
class PosStockConfigService {
  static const _key = 'pos_ignore_stock';

  static bool _cached = false;

  static bool get ignoreStock => _cached;

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _cached = prefs.getBool(_key) ?? false;
  }

  static Future<void> setIgnoreStock(bool value) async {
    _cached = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
  }
}
