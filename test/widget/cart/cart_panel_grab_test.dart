// test/widget/cart/cart_panel_grab_test.dart
// Widget test untuk alur checkout GRAB di CartPanel:
//   - harga per baris memakai harga Grab, bukan harga POS
//   - baris tanpa harga Grab ditandai sebagai fallback
//   - tombol "Catat Order" terkunci sampai kasir mencentang konfirmasi

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tiknol_reserve_mobile/screens/widgets/cart_panel.dart';
import 'package:tiknol_reserve_mobile/providers/cart_provider.dart';
import 'package:tiknol_reserve_mobile/providers/auth_provider.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';
import 'package:tiknol_reserve_mobile/models/cart_item.dart';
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
  // Sudah punya harga Grab: 30.000 (POS 25.000).
  final productWithGrab = Product(
    id: 'p1',
    name: 'Americano',
    price: 25000,
    grabPrice: 30000,
    category: 'COFFEE',
  );

  // Belum punya harga Grab: jatuh ke harga POS 25.000.
  final productWithoutGrab = Product(
    id: 'p2',
    name: 'Croissant',
    price: 25000,
    category: 'SNACK',
  );

  Widget createCartPanel({required List<CartItem> initialCart}) {
    return ProviderScope(
      overrides: [
        cartProvider.overrideWith(() => _TestCartNotifier(initialCart)),
        authProvider.overrideWith(() => _TestAuthNotifier()),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 500,
            height: 1000,
            child: CartPanel(),
          ),
        ),
      ),
    );
  }

  /// Harga di dialog saja. Panel cart di belakangnya juga menampilkan angka,
  /// jadi finder harus dibatasi ke AlertDialog.
  Finder inDialog(Finder matching) =>
      find.descendant(of: find.byType(AlertDialog), matching: matching);

  Future<void> openGrabDialog(
    WidgetTester tester, {
    required List<CartItem> initialCart,
  }) async {
    setTabletViewport(tester);
    await tester.pumpWidget(createCartPanel(initialCart: initialCart));
    await tester.pumpAndSettle();

    // CartPanel mencoba reconnect printer dengan timeout 5 detik di initState.
    // Tanpa dimajukan, Flutter Test menganggap timer itu masih pending saat
    // widget dibuang dan menggagalkan test.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    await tester.tap(find.text('GRAB'));
    await tester.pumpAndSettle();
  }

  group('GRAB-07: dialog konfirmasi memakai harga Grab', () {
    testWidgets('baris tanpa fallback ditagih harga Grab', (tester) async {
      await openGrabDialog(
        tester,
        initialCart: [CartItem(product: productWithGrab, qty: 2)],
      );

      expect(find.text('Catat Order GRAB'), findsOneWidget);
      // 2 x 30.000, bukan 2 x 25.000. Angka yang sama muncul di baris item dan
      // di TOTAL, jadi diharapkan dua kemunculan di dalam dialog.
      expect(inDialog(find.text('Rp 60.000')), findsNWidgets(2));
      expect(inDialog(find.text('Rp 50.000')), findsNothing);
      // Order platform selalu dibawa pulang.
      expect(inDialog(find.text('TAKE_AWAY • GRAB')), findsOneWidget);
    });

    testWidgets('tanpa item fallback, checkbox konfirmasi tidak muncul',
        (tester) async {
      await openGrabDialog(
        tester,
        initialCart: [CartItem(product: productWithGrab, qty: 1)],
      );

      expect(inDialog(find.byType(Checkbox)), findsNothing);
      expect(
        find.textContaining('belum punya harga Grab'),
        findsNothing,
      );
    });
  });

  group('GRAB-08: peringatan item tanpa harga Grab', () {
    testWidgets('menampilkan peringatan dan harga POS per baris',
        (tester) async {
      await openGrabDialog(
        tester,
        initialCart: [
          CartItem(product: productWithGrab, qty: 1),
          CartItem(product: productWithoutGrab, qty: 1),
        ],
      );

      // Baris harga Grab dan baris fallback berdampingan di dialog.
      expect(inDialog(find.text('Rp 30.000')), findsOneWidget);
      expect(inDialog(find.text('Rp 25.000')), findsOneWidget);
      // Subtotal dialog = 55.000.
      expect(inDialog(find.text('Rp 55.000')), findsOneWidget);
      expect(
        inDialog(find.textContaining('1 item belum punya harga Grab')),
        findsOneWidget,
      );
      expect(
        find.text('Harga Grab belum diatur, dipakai harga POS Rp 25.000'),
        findsOneWidget,
      );
      expect(inDialog(find.byType(Checkbox)), findsOneWidget);
    });

    testWidgets('tombol Catat Order terkunci sampai checkbox dicentang',
        (tester) async {
      await openGrabDialog(
        tester,
        initialCart: [
          CartItem(product: productWithGrab, qty: 1),
          CartItem(product: productWithoutGrab, qty: 1),
        ],
      );

      final confirmButton = find.ancestor(
        of: find.text('Catat Order'),
        matching: find.byType(ElevatedButton),
      );
      expect(confirmButton, findsOneWidget);
      expect(tester.widget<ElevatedButton>(confirmButton).onPressed, isNull);

      await tester.tap(inDialog(find.byType(Checkbox)));
      await tester.pumpAndSettle();

      expect(
        tester.widget<ElevatedButton>(confirmButton).onPressed,
        isNotNull,
      );
    });
  });

  group('GRAB-09: tipe order dipaksa TAKE AWAY', () {
    testWidgets('dialog menampilkan TAKE_AWAY, bukan DINE_IN', (tester) async {
      await openGrabDialog(
        tester,
        initialCart: [CartItem(product: productWithGrab, qty: 1)],
      );

      expect(inDialog(find.text('TAKE_AWAY • GRAB')), findsOneWidget);
      expect(inDialog(find.text('DINE_IN • GRAB')), findsNothing);
    });
  });
}
