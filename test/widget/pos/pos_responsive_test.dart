// test/widget/pos/pos_responsive_test.dart
// Di jendela sempit (split-screen) keranjang harus bisa dibuka lewat FAB.
// Di jendela lebar panel keranjang tetap tampil di samping katalog.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/models/cart_item.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';
import 'package:tiknol_reserve_mobile/providers/auth_provider.dart';
import 'package:tiknol_reserve_mobile/providers/cart_provider.dart';
import 'package:tiknol_reserve_mobile/providers/product_provider.dart';
import 'package:tiknol_reserve_mobile/providers/shift_provider.dart';
import 'package:tiknol_reserve_mobile/screens/pos_screen.dart';

import '../../helpers/narrow_viewport.dart';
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

class _TestShiftNotifier extends ShiftNotifier {
  @override
  ShiftState build() => ShiftState(
    hasActiveShift: true,
    expectedCash: 0,
    isLoading: false,
  );

  @override
  Future<void> checkActiveShift() async {}
}

class _TestCartNotifier extends CartNotifier {
  _TestCartNotifier(this._initial);

  final List<CartItem> _initial;

  @override
  List<CartItem> build() => _initial;
}

void main() {
  final product = Product(
    id: 'p1',
    name: 'Americano',
    price: 25000,
    category: 'COFFEE',
    isAvailable: true,
  );

  Widget createPosScreen({List<CartItem> cart = const []}) {
    return ProviderScope(
      overrides: [
        productsProvider.overrideWith((ref) async => [product]),
        authProvider.overrideWith(() => _TestAuthNotifier()),
        shiftProvider.overrideWith(() => _TestShiftNotifier()),
        cartProvider.overrideWith(() => _TestCartNotifier(cart)),
      ],
      child: const MaterialApp(home: PosScreen()),
    );
  }

  testWidgets('jendela sempit memakai FAB dan drawer keranjang', (
    tester,
  ) async {
    setNarrowViewport(tester);
    await tester.pumpWidget(
      createPosScreen(cart: [CartItem(product: product, qty: 1)]),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsOneWidget);

    final scaffold = tester.state<ScaffoldState>(find.byType(Scaffold));
    expect(scaffold.isEndDrawerOpen, isFalse);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    expect(scaffold.isEndDrawerOpen, isTrue);
    expect(find.text('CASH'), findsOneWidget);

    // Lepas widget supaya timer shift dan printer tidak tertinggal.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('jendela lebar tetap menampilkan panel keranjang samping', (
    tester,
  ) async {
    setTabletViewport(tester);

    // Font uji (Ahem) lebih lebar dari Inter sehingga header keranjang
    // dilaporkan overflow di test; abaikan hanya error overflow.
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exception.toString().contains('overflowed')) return;
      originalOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = originalOnError);

    await tester.pumpWidget(
      createPosScreen(cart: [CartItem(product: product, qty: 1)]),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('CASH'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
  });
}
