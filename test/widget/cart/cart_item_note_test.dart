// test/widget/cart/cart_item_note_test.dart
// Kasir mengisi catatan dari baris keranjang dan catatan langsung terlihat.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/models/cart_item.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';
import 'package:tiknol_reserve_mobile/providers/auth_provider.dart';
import 'package:tiknol_reserve_mobile/providers/cart_provider.dart';
import 'package:tiknol_reserve_mobile/screens/widgets/cart_panel.dart';

import '../../helpers/tablet_viewport.dart';

class _TestAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    userName: 'Test',
    branchName: 'HQ',
    branchId: 'B1',
  );
}

class _TestCartNotifier extends CartNotifier {
  final List<CartItem> _initialCart;
  _TestCartNotifier(this._initialCart);

  @override
  List<CartItem> build() => _initialCart;
}

void main() {
  const product = Product(
    id: 'p1',
    name: 'Americano',
    price: 25000,
    category: 'COFFEE',
  );

  testWidgets('tambah catatan dari baris keranjang', (tester) async {
    setTabletViewport(tester);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cartProvider.overrideWith(
            () => _TestCartNotifier([const CartItem(product: product)]),
          ),
          authProvider.overrideWith(() => _TestAuthNotifier()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SizedBox(width: 500, height: 1000, child: CartPanel()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tambah catatan'), findsOneWidget);

    final noteButton = tester.getSize(
      find.widgetWithText(InkWell, 'Tambah catatan'),
    );
    expect(noteButton.height, greaterThanOrEqualTo(44));
    expect(noteButton.width, greaterThan(200));

    await tester.tap(find.text('Tambah catatan'));
    await tester.pumpAndSettle();

    expect(find.text('Catatan Item'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'less ice');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(find.text('Catatan: less ice'), findsOneWidget);
    expect(find.text('Ubah catatan'), findsOneWidget);
    final cart = ProviderScope.containerOf(
      tester.element(find.byType(CartPanel)),
    ).read(cartProvider);
    expect(cart.single.note, 'less ice');

    // Lepas widget supaya timer printer tidak tertinggal.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
  });
}
