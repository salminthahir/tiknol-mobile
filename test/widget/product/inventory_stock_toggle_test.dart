// Toggle "Abaikan Stok di POS" ada di header Inventory Stok dan mengubah
// preferensi perangkat tanpa mengubah data stok yang tersimpan.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';
import 'package:tiknol_reserve_mobile/providers/pos_stock_config_provider.dart';
import 'package:tiknol_reserve_mobile/screens/inventory_screen.dart';
import 'package:tiknol_reserve_mobile/services/product_service.dart';

import '../../helpers/tablet_viewport.dart';

class _FakeProductService extends ProductService {
  _FakeProductService(super.ref);

  @override
  Future<List<Product>> getProducts({bool all = false}) async => [];
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('toggle abaikan stok tampil dan bisa dimatikan', (tester) async {
    setTabletViewport(tester);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productServiceProvider.overrideWith(_FakeProductService.new),
        ],
        child: const MaterialApp(home: InventoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Abaikan Stok di POS'), findsOneWidget);
    final toggle = find.widgetWithText(SwitchListTile, 'Abaikan Stok di POS');
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(InventoryScreen)),
    );
    expect(container.read(ignoreStockProvider), isTrue);
  });
}
