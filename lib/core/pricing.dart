import '../models/cart_item.dart';
import '../models/product.dart';

/// Mode harga yang dipakai saat menghitung total.
enum PriceMode { pos, grab }

/// Asal harga satu baris, dikirim balik oleh server dan dipakai untuk menandai
/// baris yang tidak memakai harga Grab asli.
enum PriceSource {
  /// Harga Grab dari `ProductBranch.grabPrice`.
  grab,

  /// `grabPrice` belum diatur, dipakai harga POS. Ini kondisi fallback.
  posFallback,

  /// Mode POS biasa (CASH/QRIS).
  pos,
}

class PriceResolution {
  final int unitPrice;
  final PriceSource source;

  const PriceResolution({required this.unitPrice, required this.source});

  bool get isFallback => source == PriceSource.posFallback;
}

/// Harga satuan efektif untuk [product] pada [mode].
///
/// Rantai GRAB: `grabSizePrices[size] -> grabPrice -> sizePrices[size] ->
/// branchPrice -> price`. Bila tidak ada harga Grab asli, hasilnya ditandai
/// [PriceSource.posFallback] supaya checkout bisa meminta konfirmasi kasir.
///
/// Rantai POS: `sizePrices[size] -> branchPrice -> price`.
///
/// Catatan: server tetap otoritatif saat checkout. Fungsi ini hanya untuk
/// tampilan awal di dialog, dan nilainya bisa berbeda bila data produk di
/// perangkat sudah usang.
PriceResolution resolveUnitPrice(Product product, PriceMode mode, {String? size}) {
  if (mode == PriceMode.grab) {
    final grabSizePrice = size != null ? product.grabSizePrices[size] : null;
    if (grabSizePrice != null && grabSizePrice > 0) {
      return PriceResolution(unitPrice: grabSizePrice, source: PriceSource.grab);
    }
    final grabPrice = product.grabPrice;
    if (grabPrice != null && grabPrice > 0) {
      return PriceResolution(unitPrice: grabPrice, source: PriceSource.grab);
    }
    return PriceResolution(
      unitPrice: product.posPriceForSize(size),
      source: PriceSource.posFallback,
    );
  }

  return PriceResolution(
    unitPrice: product.posPriceForSize(size),
    source: PriceSource.pos,
  );
}

/// Total sebelum diskon untuk seluruh isi cart pada [mode].
int resolveSubtotal(List<CartItem> cart, PriceMode mode) {
  return cart.fold(
    0,
    (sum, item) =>
        sum + resolveUnitPrice(item.product, mode, size: item.selectedSize).unitPrice * item.qty,
  );
}

/// Jumlah baris cart yang memakai fallback harga POS pada [mode].
int resolveFallbackCount(List<CartItem> cart, PriceMode mode) {
  return cart
      .where((item) =>
          resolveUnitPrice(item.product, mode, size: item.selectedSize).isFallback)
      .length;
}

String priceSourceLabel(PriceSource source) {
  switch (source) {
    case PriceSource.grab:
      return 'Grab';
    case PriceSource.posFallback:
      return 'Harga POS';
    case PriceSource.pos:
      return 'POS';
  }
}

PriceSource priceSourceFromString(String? raw) {
  switch (raw) {
    case 'GRAB':
      return PriceSource.grab;
    case 'POS_FALLBACK':
      return PriceSource.posFallback;
    default:
      return PriceSource.pos;
  }
}

/// Satu baris harga untuk satu produk di cart.
///
/// Dipakai di dialog konfirmasi, dialog sukses, dan struk. Saat checkout GRAB
/// baris-baris ini berasal dari respons server, sehingga angka di layar sama
/// dengan angka yang tersimpan di database.
class PricedLine {
  final String productId;
  final String name;
  final int qty;
  final int unitPrice;
  final PriceSource source;

  const PricedLine({
    required this.productId,
    required this.name,
    required this.qty,
    required this.unitPrice,
    required this.source,
  });

  int get lineTotal => unitPrice * qty;

  bool get isFallback => source == PriceSource.posFallback;

  /// Membaca satu entri `items` pada respons `/api/cash-order`.
  factory PricedLine.fromJson(Map<String, dynamic> json) {
    return PricedLine(
      productId: (json['id'] ?? json['productId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      qty: (json['qty'] as num?)?.toInt() ?? 0,
      unitPrice: (json['unitPrice'] as num?)?.toInt() ??
          (json['price'] as num?)?.toInt() ??
          0,
      source: priceSourceFromString(json['priceSource']?.toString()),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': productId,
        'name': name,
        'qty': qty,
        'unitPrice': unitPrice,
        'priceSource': source.name,
      };
}

/// Membaca `items` dari respons order. Mengembalikan null bila bentuknya bukan
/// daftar objek harga hasil resolusi server (mis. order lama).
List<PricedLine>? pricedLinesFromOrderItems(dynamic rawItems) {
  if (rawItems is! List || rawItems.isEmpty) return null;
  if (rawItems.first is! Map) return null;
  return rawItems
      .map((e) => PricedLine.fromJson(Map<String, dynamic>.from(e as Map)))
      .toList();
}
