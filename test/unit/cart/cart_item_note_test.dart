// test/unit/cart/cart_item_note_test.dart
// Catatan per item: baris dengan catatan berbeda harus terpisah, dan catatan
// dirapikan sebelum disimpan.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/models/cart_item.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';
import 'package:tiknol_reserve_mobile/providers/cart_provider.dart';

void main() {
  const product = Product(
    id: 'p1',
    name: 'Americano',
    price: 25000,
    category: 'COFFEE',
  );

  group('CartItem note', () {
    test('key sama bila catatan sama, berbeda bila catatan berbeda', () {
      const a = CartItem(product: product, note: 'less ice');
      const b = CartItem(product: product, note: 'less ice');
      const c = CartItem(product: product, note: 'tanpa gula');

      expect(a.key, b.key);
      expect(a.key, isNot(c.key));
    });

    test('item tanpa catatan mempertahankan key lama', () {
      const item = CartItem(product: product, selectedTemp: 'ICE');
      expect(item.key, 'p1_ICE_');
    });

    test('displayName tidak menduplikasi catatan', () {
      const item = CartItem(product: product, note: 'less ice');
      expect(item.displayName, 'Americano');
    });

    test('normalisasi membuang newline dan membatasi 120 karakter', () {
      expect(CartItem.normalizeNote('  less\nice  '), 'less ice');
      expect(CartItem.normalizeNote('   '), isNull);

      final long = CartItem.normalizeNote('a' * 140);
      expect(long?.length, 120);
    });

    test('copyWith dapat mengganti dan menghapus catatan', () {
      const item = CartItem(product: product, note: 'less ice');
      expect(item.copyWith(note: 'no ice').note, 'no ice');
      expect(item.copyWith(clearNote: true).note, isNull);
    });
  });

  group('CartNotifier note', () {
    test('addItem menyimpan catatan yang sudah dirapikan', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(cartProvider.notifier).addItem(
        product,
        note: '  less\nice ',
      );

      expect(container.read(cartProvider).single.note, 'less ice');
    });

    test('setNote mengganti catatan baris', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(cartProvider.notifier);
      notifier.addItem(product);
      final key = container.read(cartProvider).single.key;

      notifier.setNote(key, 'less ice');

      expect(container.read(cartProvider).single.note, 'less ice');
      expect(container.read(cartProvider).single.key, 'p1___less ice');
    });

    test('setNote menghapus catatan bila teks kosong', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(cartProvider.notifier);
      notifier.addItem(product, note: 'less ice');
      final key = container.read(cartProvider).single.key;

      notifier.setNote(key, '   ');

      expect(container.read(cartProvider).single.note, isNull);
    });

    test('setNote menggabungkan qty bila hasilnya sama dengan baris lain', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(cartProvider.notifier);
      notifier.addItem(product, note: 'less ice');
      notifier.addItem(product);
      final plainKey = container
          .read(cartProvider)
          .firstWhere((item) => item.note == null)
          .key;

      notifier.setNote(plainKey, 'less ice');

      final cart = container.read(cartProvider);
      expect(cart.length, 1);
      expect(cart.single.note, 'less ice');
      expect(cart.single.qty, 2);
    });
  });
}
