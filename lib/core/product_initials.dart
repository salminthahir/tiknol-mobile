/// Dua huruf identitas untuk produk yang tidak punya foto.
///
/// Aturan dipilih supaya kasir tetap bisa membedakan item tanpa foto:
/// dua kata pertama dipakai huruf awalnya (`Klepon Kopi` -> `KK`,
/// `Matcha Milk` -> `MM`). Nama satu kata dipakai dua huruf pertamanya
/// (`Klepon` -> `KL`). Nama yang tidak punya huruf atau angka menghasilkan
/// `?`.
String productInitials(String name) {
  final words = name
      .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
      .where((word) => word.isNotEmpty)
      .toList();

  if (words.isEmpty) return '?';

  String firstChar(String word) => word.substring(0, 1).toUpperCase();

  if (words.length == 1) {
    final word = words.first;
    return word.substring(0, word.length >= 2 ? 2 : 1).toUpperCase();
  }
  return '${firstChar(words[0])}${firstChar(words[1])}';
}
