import '../core/constants.dart';

class Product {
  final String id;
  final String name;
  final String? description;
  final int price;
  final int? branchPrice;
  final int? grabPrice;
  /// Harga POS absolut per ukuran untuk cabang aktif, hasil flatten
  /// `ProductBranch.sizePrices`. Kosong = pakai rantai fallback.
  final Map<String, int> sizePrices;
  /// Harga Grab absolut per ukuran untuk cabang aktif, hasil flatten
  /// `ProductBranch.grabSizePrices`.
  final Map<String, int> grabSizePrices;
  final String category;
  final String? image;
  final bool isAvailable;
  final bool hasCustomization;
  final CustomizationOptions? customizationOptions;

  const Product({
    required this.id,
    required this.name,
    this.description,
    required this.price,
    this.branchPrice,
    this.grabPrice,
    this.sizePrices = const {},
    this.grabSizePrices = const {},
    required this.category,
    this.image,
    this.isAvailable = true,
    this.hasCustomization = false,
    this.customizationOptions,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    final rawImage = json['image'] as String?;
    String? imageUrl;
    if (rawImage != null && rawImage.isNotEmpty) {
      if (rawImage.startsWith('http://') || rawImage.startsWith('https://')) {
        imageUrl = rawImage;
      } else if (rawImage.startsWith('/')) {
        imageUrl = '${Constants.baseUrl}$rawImage';
      } else {
        imageUrl = rawImage;
      }
    }

    return Product(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      description: json['description'] as String?,
      price: json['price'] ?? 0,
      branchPrice: (json['branchPrice'] as num?)?.toInt(),
      grabPrice: (json['grabPrice'] as num?)?.toInt(),
      sizePrices: _parsePriceMap(json['sizePrices']),
      grabSizePrices: _parsePriceMap(json['grabSizePrices']),
      category: json['category'] ?? 'OTHER',
      image: imageUrl,
      isAvailable: json['isAvailable'] ?? true,
      hasCustomization: json['hasCustomization'] ?? false,
      customizationOptions: json['customizationOptions'] != null
          ? CustomizationOptions.fromJson(json['customizationOptions'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'price': price,
      'branchPrice': branchPrice,
      'grabPrice': grabPrice,
      'sizePrices': sizePrices,
      'grabSizePrices': grabSizePrices,
      'category': category,
      'image': image,
      'isAvailable': isAvailable,
      'hasCustomization': hasCustomization,
      'customizationOptions': customizationOptions?.toJson(),
    };
  }

  static Map<String, int> _parsePriceMap(dynamic raw) {
    if (raw is! Map) return const {};
    final result = <String, int>{};
    raw.forEach((key, value) {
      final parsed = value is num ? value.toInt() : int.tryParse('$value');
      if (parsed != null && parsed > 0) {
        result['$key'] = parsed;
      }
    });
    return result;
  }

  List<String> get _sizes => customizationOptions?.sizes ?? const [];

  /// Harga POS efektif untuk [size] di cabang aktif.
  /// Rantai: sizePrices[size] -> branchPrice -> price.
  int posPriceForSize(String? size) {
    if (size != null) {
      final price = sizePrices[size];
      if (price != null && price > 0) return price;
    }
    return branchPrice ?? price;
  }

  /// Harga Grab efektif untuk [size] di cabang aktif.
  /// Rantai: grabSizePrices[size] -> grabPrice -> sizePrices[size]
  ///         -> branchPrice -> price.
  int grabPriceForSize(String? size) {
    if (size != null) {
      final price = grabSizePrices[size];
      if (price != null && price > 0) return price;
    }
    final grab = grabPrice;
    if (grab != null && grab > 0) return grab;
    return posPriceForSize(size);
  }

  /// Harga tampilan kartu POS: harga varian terendah bila produk bervarian.
  int get displayPrice {
    final sizes = _sizes;
    if (!hasCustomization || sizes.isEmpty) return branchPrice ?? price;
    final values = sizes.map(posPriceForSize).where((v) => v > 0).toList();
    if (values.isEmpty) return branchPrice ?? price;
    values.sort();
    return values.first;
  }

  /// True bila semua ukuran aktif sudah punya harga POS dan Grab.
  /// Produk tanpa varian dianggap sudah lengkap.
  bool get hasSizePricing {
    final sizes = _sizes;
    if (!hasCustomization || sizes.isEmpty) return true;
    return sizes.every(
      (size) =>
          (sizePrices[size] ?? 0) > 0 && (grabSizePrices[size] ?? 0) > 0,
    );
  }

  // Sentinel untuk copyWith agar bisa menerima null
  static const _unset = Object();

  Product copyWith({
    String? id,
    String? name,
    Object? description = _unset,
    int? price,
    Object? branchPrice = _unset,
    Object? grabPrice = _unset,
    Map<String, int>? sizePrices,
    Map<String, int>? grabSizePrices,
    String? category,
    Object? image = _unset,
    bool? isAvailable,
    bool? hasCustomization,
    Object? customizationOptions = _unset,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      description: identical(description, _unset) ? this.description : description as String?,
      price: price ?? this.price,
      branchPrice: identical(branchPrice, _unset) ? this.branchPrice : branchPrice as int?,
      grabPrice: identical(grabPrice, _unset) ? this.grabPrice : grabPrice as int?,
      sizePrices: sizePrices ?? this.sizePrices,
      grabSizePrices: grabSizePrices ?? this.grabSizePrices,
      category: category ?? this.category,
      image: identical(image, _unset) ? this.image : image as String?,
      isAvailable: isAvailable ?? this.isAvailable,
      hasCustomization: hasCustomization ?? this.hasCustomization,
      customizationOptions: identical(customizationOptions, _unset) 
          ? this.customizationOptions 
          : customizationOptions as CustomizationOptions?,
    );
  }
}

class CustomizationOptions {
  final List<String> temps;
  final List<String> sizes;

  const CustomizationOptions({
    this.temps = const [],
    this.sizes = const [],
  });

  factory CustomizationOptions.fromJson(Map<String, dynamic> json) {
    return CustomizationOptions(
      temps: (json['temps'] as List<dynamic>?)?.cast<String>() ?? [],
      sizes: (json['sizes'] as List<dynamic>?)?.cast<String>() ?? [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'temps': temps,
      'sizes': sizes,
    };
  }
}
