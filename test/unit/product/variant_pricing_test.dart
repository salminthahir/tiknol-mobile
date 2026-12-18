import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/core/pricing.dart';
import 'package:tiknol_reserve_mobile/models/cart_item.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';

Product variantProduct({
  Map<String, int> sizePrices = const {'M': 22000, 'L': 27000},
  Map<String, int> grabSizePrices = const {'M': 28000, 'L': 33000},
  int? branchPrice = 22000,
  int? grabPrice,
}) {
  return Product(
    id: 'p1',
    name: 'Americano',
    price: 20000,
    branchPrice: branchPrice,
    grabPrice: grabPrice,
    category: 'COFFEE',
    hasCustomization: true,
    customizationOptions: const CustomizationOptions(
      temps: ['ICE', 'HOT'],
      sizes: ['M', 'L'],
    ),
    sizePrices: sizePrices,
    grabSizePrices: grabSizePrices,
  );
}

void main() {
  group('Product variant pricing', () {
    test('parses sizePrices and grabSizePrices from JSON', () {
      final product = Product.fromJson({
        'id': 'p1',
        'name': 'Americano',
        'price': 20000,
        'category': 'COFFEE',
        'hasCustomization': true,
        'customizationOptions': {
          'temps': ['ICE'],
          'sizes': ['M', 'L'],
        },
        'sizePrices': {'M': 22000, 'L': 27000},
        'grabSizePrices': {'M': 28000, 'L': 33000},
      });

      expect(product.posPriceForSize('M'), 22000);
      expect(product.posPriceForSize('L'), 27000);
      expect(product.grabPriceForSize('M'), 28000);
      expect(product.grabPriceForSize('L'), 33000);
      expect(product.hasSizePricing, isTrue);
      expect(product.displayPrice, 22000);
    });

    test('falls back to branchPrice then base price for legacy data', () {
      final product = variantProduct(
        sizePrices: const {},
        grabSizePrices: const {},
        branchPrice: 21000,
      );

      expect(product.posPriceForSize('M'), 21000);
      expect(product.posPriceForSize('L'), 21000);
      expect(product.grabPriceForSize('M'), 21000);
      expect(product.hasSizePricing, isFalse);
    });

    test('grab chain uses grabPrice before POS size price', () {
      final product = variantProduct(
        grabSizePrices: const {},
        grabPrice: 25000,
      );

      expect(product.grabPriceForSize('M'), 25000);
      expect(product.grabPriceForSize('L'), 25000);
    });
  });

  group('Cart and pricing resolution per size', () {
    test('M and L cart lines use their own unit prices', () {
      final product = variantProduct();
      final cart = [
        CartItem(product: product, selectedSize: 'M'),
        CartItem(product: product, selectedSize: 'L'),
      ];

      expect(cart[0].unitPrice, 22000);
      expect(cart[1].unitPrice, 27000);
      expect(resolveSubtotal(cart, PriceMode.pos), 49000);
    });

    test('grab resolution uses grabSizePrices per size', () {
      final product = variantProduct();
      final cart = [
        CartItem(product: product, selectedSize: 'M'),
        CartItem(product: product, selectedSize: 'L'),
      ];

      expect(resolveSubtotal(cart, PriceMode.grab), 61000);
      expect(resolveFallbackCount(cart, PriceMode.grab), 0);
    });
  });
}
