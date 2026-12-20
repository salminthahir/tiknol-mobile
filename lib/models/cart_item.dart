import '../models/product.dart';

class CartItem {
  final Product product;
  final int qty;
  final String? selectedTemp;
  final String? selectedSize;

  /// Catatan bebas untuk baris ini, mis. "less ice". Disimpan per item supaya
  /// produk yang sama dengan permintaan berbeda tidak tergabung.
  final String? note;

  const CartItem({
    required this.product,
    this.qty = 1,
    this.selectedTemp,
    this.selectedSize,
    this.note,
  });

  /// Unique key for identifying same product with same customization and note.
  /// Catatan kosong tidak mengubah key lama supaya item tanpa catatan tetap
  /// kompatibel dengan state dan test yang sudah ada.
  String get key {
    final base = '${product.id}_${selectedTemp ?? ''}_${selectedSize ?? ''}';
    final normalized = normalizeNote(note);
    return normalized == null ? base : '${base}_$normalized';
  }

  /// Display name with customization
  String get displayName {
    final parts = <String>[];
    if (selectedTemp != null) parts.add(selectedTemp!);
    if (selectedSize != null) parts.add(selectedSize!);
    if (parts.isEmpty) return product.name;
    return '${product.name} (${parts.join('/')})';
  }

  /// Harga satuan efektif untuk varian yang dipilih.
  int get unitPrice => product.posPriceForSize(selectedSize);

  int get subtotal => unitPrice * qty;

  /// Rapikan catatan kasir: buang karakter kontrol, newline jadi spasi, dan
  /// batasi panjangnya supaya struk tetap terbaca.
  static String? normalizeNote(String? raw) {
    if (raw == null) return null;
    final cleaned = raw
        .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return null;
    return cleaned.length > 120 ? cleaned.substring(0, 120).trim() : cleaned;
  }

  CartItem copyWith({int? qty, String? note, bool clearNote = false}) {
    return CartItem(
      product: product,
      qty: qty ?? this.qty,
      selectedTemp: selectedTemp,
      selectedSize: selectedSize,
      note: clearNote ? null : (note ?? this.note),
    );
  }
}
