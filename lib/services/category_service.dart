import 'package:shared_preferences/shared_preferences.dart';

/// Kategori produk di sistem ini bukan entitas tersendiri: kategori hanya
/// label teks pada produk dan tidak ada endpoint kategori di backend. Layanan
/// ini menyimpan label yang dibuat admin dari app supaya chip kategori sudah
/// ada sebelum produk pertama memakainya. Kategori yang benar-benar dipakai
/// produk tetap diturunkan dari data produk di server.
class CategoryService {
  static const _key = 'custom_categories';

  /// Kategori bawaan yang selalu tersedia.
  static const defaults = ['COFFEE', 'NON-COFFEE', 'SNACK', 'MEALS'];

  /// Batas panjang nama kategori, cukup untuk satu kata label.
  static const maxLength = 20;

  /// Rapikan input admin: buang spasi tepi, samakan ke huruf besar, dan
  /// rapatkan spasi ganda supaya "Dessert  Baru" tidak jadi kategori ganda.
  static String normalize(String raw) =>
      raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');

  /// Gabungkan beberapa sumber kategori tanpa duplikat, urutan pertama menang.
  /// Dipakai untuk menggabungkan kategori bawaan, buatan admin, dan kategori
  /// yang sudah dipakai produk.
  static List<String> merge(Iterable<String> source) {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in source) {
      final name = normalize(raw);
      if (name.isNotEmpty && seen.add(name)) result.add(name);
    }
    return result;
  }

  static Future<List<String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return merge(prefs.getStringList(_key) ?? const []);
  }

  /// Tambah kategori baru. Nama kosong dan duplikat diabaikan, lalu daftar
  /// terbaru dikembalikan supaya pemanggil tidak perlu membaca ulang.
  static Future<List<String>> add(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final current = merge(prefs.getStringList(_key) ?? const []);
    final normalized = normalize(name);
    if (normalized.isEmpty || current.contains(normalized)) return current;
    current.add(normalized);
    await prefs.setStringList(_key, current);
    return current;
  }
}
