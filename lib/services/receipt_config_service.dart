import 'package:shared_preferences/shared_preferences.dart';

/// Pilihan mode cetak struk untuk perangkat ini.
///
/// `false` (default) = struk tercetak otomatis setelah transaksi jika printer
/// terhubung. `true` = struk tidak dicetak otomatis, kasir mencetak lewat
/// tombol Cetak Struk. [load] dipanggil sekali saat startup supaya layar lain
/// bisa membaca [manualMode] tanpa menunggu.
class ReceiptConfigService {
  static const _key = 'receipt_manual_mode';

  static bool _cached = false;

  static bool get manualMode => _cached;

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _cached = prefs.getBool(_key) ?? false;
  }

  static Future<void> setManualMode(bool value) async {
    _cached = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
  }
}
