// test/unit/product/product_grab_price_parsing_test.dart
// Unit test untuk field grabPrice pada model Product dan parsing input form.

import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';

/// Meniru parsing yang dilakukan form Produk: kosong -> null, angka -> int.
int? parseGrabPriceInput(String raw) {
  final text = raw.replaceAll('.', '').trim();
  if (text.isEmpty) return null;
  return int.tryParse(text);
}

void main() {
  group('PROD-GRAB-01 Product.grabPrice', () {
    test('terbaca dari JSON sebagai int', () {
      final product = Product.fromJson({
        'id': 'p1',
        'name': 'Kopi',
        'price': 25000,
        'grabPrice': 30000,
        'category': 'COFFEE',
      });
      expect(product.grabPrice, 30000);
    });

    test('null bila server tidak mengirim grabPrice', () {
      final product = Product.fromJson({
        'id': 'p1',
        'name': 'Kopi',
        'price': 25000,
        'category': 'COFFEE',
      });
      expect(product.grabPrice, isNull);
    });

    test('menerima nilai berbentuk num (double dari JSON)', () {
      final product = Product.fromJson({
        'id': 'p1',
        'name': 'Kopi',
        'price': 25000,
        'grabPrice': 30000.0,
        'category': 'COFFEE',
      });
      expect(product.grabPrice, 30000);
    });

    test('toJson menyertakan grabPrice', () {
      const product = Product(
        id: 'p1',
        name: 'Kopi',
        price: 25000,
        grabPrice: 30000,
        category: 'COFFEE',
      );
      expect(product.toJson()['grabPrice'], 30000);
    });
  });

  group('PROD-GRAB-02 copyWith grabPrice', () {
    const base = Product(
      id: 'p1',
      name: 'Kopi',
      price: 25000,
      grabPrice: 30000,
      category: 'COFFEE',
    );

    test('tanpa argumen mempertahankan nilai lama', () {
      expect(base.copyWith(name: 'Kopi Baru').grabPrice, 30000);
    });

    test('bisa mengubah ke nilai baru', () {
      expect(base.copyWith(grabPrice: 35000).grabPrice, 35000);
    });

    test('bisa dikosongkan menjadi null secara eksplisit', () {
      final cleared = base.copyWith(grabPrice: null);
      expect(cleared.grabPrice, isNull);
    });
  });

  group('PROD-GRAB-03 parsing input form', () {
    test('kosong menjadi null', () {
      expect(parseGrabPriceInput(''), isNull);
      expect(parseGrabPriceInput('   '), isNull);
    });

    test('angka menjadi int', () {
      expect(parseGrabPriceInput('30000'), 30000);
    });

    test('format ribuan bertitik tetap terbaca', () {
      expect(parseGrabPriceInput('30.000'), 30000);
    });

    test('non-numerik menjadi null sehingga ditolak validasi form', () {
      expect(parseGrabPriceInput('abc'), isNull);
    });
  });
}
