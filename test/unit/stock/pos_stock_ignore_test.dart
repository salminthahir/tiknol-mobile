// Saat mode abaikan stok aktif, POS tidak boleh membatasi qty atau memblokir
// pembayaran karena stok. Test ini menjaga provider stok tetap konsisten.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';
import 'package:tiknol_reserve_mobile/providers/cart_provider.dart';
import 'package:tiknol_reserve_mobile/providers/pos_stock_config_provider.dart';
import 'package:tiknol_reserve_mobile/providers/stock_provider.dart';

class _FakeStockNotifier extends StockNotifier {
  @override
  Future<Map<String, int>> build() async => {'p1': 0};
}

class _FakeIgnoreStockNotifier extends IgnoreStockNotifier {
  @override
  bool build() => true;
}

Product _product() => Product(
  id: 'p1',
  name: 'Es Kopi',
  price: 18000,
  category: 'COFFEE',
  isAvailable: true,
);

void main() {
  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        stockProvider.overrideWith(_FakeStockNotifier.new),
        ignoreStockProvider.overrideWith(_FakeIgnoreStockNotifier.new),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('stok habis tetap dianggap tersedia saat mode abaikan aktif', () {
    final c = container();
    expect(c.read(stockAvailableByIdProvider('p1')), 9999);
  });

  test('qty melebihi stok tidak memicu blokir bayar', () {
    final c = container();
    c.read(cartProvider.notifier).addItem(_product(), maxQty: 9999);

    expect(c.read(cartHasStockIssueProvider), isFalse);
  });
}
