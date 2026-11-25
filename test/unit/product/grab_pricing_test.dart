// test/unit/product/grab_pricing_test.dart
// Unit test untuk resolusi harga Grab (lib/core/pricing.dart).
//
// Rantai yang diuji: grabPrice -> branchPrice -> price, dan penandaan
// sumber harga supaya checkout tahu baris mana yang memakai fallback POS.

import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/core/pricing.dart';
import 'package:tiknol_reserve_mobile/models/cart_item.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';

Product product({
  String id = 'p1',
  int price = 25000,
  int? branchPrice,
  int? grabPrice,
}) {
  return Product(
    id: id,
    name: 'Kopi Susu',
    price: price,
    branchPrice: branchPrice,
    grabPrice: grabPrice,
    category: 'COFFEE',
  );
}

void main() {
  group('GRAB-01 resolveUnitPrice mode GRAB', () {
    test('memakai grabPrice bila terisi', () {
      final result = resolveUnitPrice(
        product(price: 25000, branchPrice: 27000, grabPrice: 30000),
        PriceMode.grab,
      );
      expect(result.unitPrice, 30000);
      expect(result.source, PriceSource.grab);
      expect(result.isFallback, isFalse);
    });

    test('fallback ke branchPrice bila grabPrice null', () {
      final result = resolveUnitPrice(
        product(price: 25000, branchPrice: 27000),
        PriceMode.grab,
      );
      expect(result.unitPrice, 27000);
      expect(result.source, PriceSource.posFallback);
      expect(result.isFallback, isTrue);
    });

    test('fallback ke price bila grabPrice dan branchPrice null', () {
      final result = resolveUnitPrice(product(price: 25000), PriceMode.grab);
      expect(result.unitPrice, 25000);
      expect(result.source, PriceSource.posFallback);
      expect(result.isFallback, isTrue);
    });

    test('grabPrice 0 dianggap belum diatur, bukan gratis', () {
      final result = resolveUnitPrice(
        product(price: 25000, grabPrice: 0),
        PriceMode.grab,
      );
      expect(result.unitPrice, 25000);
      expect(result.source, PriceSource.posFallback);
    });

    test('grabPrice boleh lebih murah dari harga POS', () {
      final result = resolveUnitPrice(
        product(price: 25000, grabPrice: 20000),
        PriceMode.grab,
      );
      expect(result.unitPrice, 20000);
      expect(result.source, PriceSource.grab);
    });
  });

  group('GRAB-02 resolveUnitPrice mode POS', () {
    test('mengabaikan grabPrice', () {
      final result = resolveUnitPrice(
        product(price: 25000, grabPrice: 30000),
        PriceMode.pos,
      );
      expect(result.unitPrice, 25000);
      expect(result.source, PriceSource.pos);
    });

    test('tetap memakai branchPrice bila ada', () {
      final result = resolveUnitPrice(
        product(price: 25000, branchPrice: 27000, grabPrice: 30000),
        PriceMode.pos,
      );
      expect(result.unitPrice, 27000);
      expect(result.source, PriceSource.pos);
    });
  });

  group('GRAB-03 resolveSubtotal', () {
    final cart = [
      CartItem(product: product(id: 'a', price: 25000, grabPrice: 30000), qty: 2),
      CartItem(product: product(id: 'b', price: 10000), qty: 1),
    ];

    test('mode GRAB menjumlah harga Grab dan fallback POS', () {
      expect(resolveSubtotal(cart, PriceMode.grab), 30000 * 2 + 10000);
    });

    test('mode POS menjumlah harga POS saja', () {
      expect(resolveSubtotal(cart, PriceMode.pos), 25000 * 2 + 10000);
    });
  });

  group('GRAB-04 resolveFallbackCount', () {
    test('menghitung hanya baris tanpa harga Grab', () {
      final cart = [
        CartItem(product: product(id: 'a', grabPrice: 30000), qty: 1),
        CartItem(product: product(id: 'b'), qty: 2),
        CartItem(product: product(id: 'c', branchPrice: 12000), qty: 1),
      ];
      expect(resolveFallbackCount(cart, PriceMode.grab), 2);
      expect(resolveFallbackCount(cart, PriceMode.pos), 0);
    });
  });

  group('GRAB-05 PricedLine dari respons server', () {
    test('membaca unitPrice dan priceSource', () {
      final line = PricedLine.fromJson({
        'id': 'p1',
        'name': 'Kopi Susu (ICE)',
        'qty': 2,
        'unitPrice': 30000,
        'price': 30000,
        'lineTotal': 60000,
        'priceSource': 'GRAB',
      });
      expect(line.productId, 'p1');
      expect(line.unitPrice, 30000);
      expect(line.lineTotal, 60000);
      expect(line.source, PriceSource.grab);
      expect(line.isFallback, isFalse);
    });

    test('menandai POS_FALLBACK sebagai fallback', () {
      final line = PricedLine.fromJson({
        'id': 'p2',
        'qty': 1,
        'unitPrice': 8000,
        'priceSource': 'POS_FALLBACK',
      });
      expect(line.isFallback, isTrue);
    });

    test('fallback ke field price untuk payload lama tanpa unitPrice', () {
      final line = PricedLine.fromJson({'id': 'p3', 'qty': 1, 'price': 15000});
      expect(line.unitPrice, 15000);
      expect(line.source, PriceSource.pos);
    });
  });

  group('GRAB-06 pricedLinesFromOrderItems', () {
    test('memetakan daftar items menjadi PricedLine', () {
      final lines = pricedLinesFromOrderItems([
        {'id': 'a', 'qty': 1, 'unitPrice': 30000, 'priceSource': 'GRAB'},
        {'id': 'b', 'qty': 2, 'unitPrice': 8000, 'priceSource': 'POS_FALLBACK'},
      ]);
      expect(lines, isNotNull);
      expect(lines!.length, 2);
      expect(lines.where((l) => l.isFallback).length, 1);
    });

    test('mengembalikan null untuk nilai yang bukan daftar', () {
      expect(pricedLinesFromOrderItems(null), isNull);
      expect(pricedLinesFromOrderItems('bukan list'), isNull);
      expect(pricedLinesFromOrderItems(<dynamic>[]), isNull);
    });
  });
}
