// test/widget/cart/cash_payment_dialog_test.dart
// Smoke test dialog pembayaran cash di CartPanel: memakai keypad di layar,
// bukan keyboard, dan tombol konfirmasi mengikuti kecukupan uang.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tiknol_reserve_mobile/models/cart_item.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';
import 'package:tiknol_reserve_mobile/providers/auth_provider.dart';
import 'package:tiknol_reserve_mobile/providers/cart_provider.dart';
import 'package:tiknol_reserve_mobile/screens/widgets/cart_panel.dart';
import 'package:tiknol_reserve_mobile/screens/widgets/numeric_keypad.dart';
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
  final product = Product(
    id: 'p1',
    name: 'Americano',
    price: 25000,
    category: 'COFFEE',
  );

  Future<void> openCashDialog(WidgetTester tester) async {
    setTabletViewport(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cartProvider.overrideWith(
            () => _TestCartNotifier([CartItem(product: product, qty: 1)]),
          ),
          authProvider.overrideWith(_TestAuthNotifier.new),
        ],
        child: const MaterialApp(home: Scaffold(body: CartPanel())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('CASH'));
    await tester.pumpAndSettle();
  }

  // CartPanel mencoba reconnect printer dengan timeout 5 detik; beri waktu
  // agar timer itu selesai sebelum test berakhir.
  Future<void> drainPrinterTimeout(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
  }

  Finder keypadKey(String label) {
    return find.descendant(
      of: find.byType(NumericKeypad),
      matching: find.text(label),
    );
  }

  testWidgets('dialog cash memakai keypad dan bukan keyboard', (tester) async {
    await openCashDialog(tester);

    expect(find.byType(NumericKeypad), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(EditableText),
      ),
      findsNothing,
    );

    await drainPrinterTimeout(tester);
  });

  testWidgets('konfirmasi baru aktif saat uang cukup', (tester) async {
    await openCashDialog(tester);

    ElevatedButton confirm() => tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Konfirmasi Bayar'),
    );

    expect(confirm().onPressed, isNull);

    await tester.tap(keypadKey('2'));
    await tester.pump();
    await tester.tap(keypadKey('5'));
    await tester.pump();
    await tester.tap(keypadKey('000'));
    await tester.pumpAndSettle();

    expect(confirm().onPressed, isNotNull);
    expect(find.text('Kembalian'), findsOneWidget);
    expect(find.text('Rp 0'), findsWidgets);

    await drainPrinterTimeout(tester);
  });

  testWidgets('Uang Pas menampilkan kembalian nol', (tester) async {
    await openCashDialog(tester);

    await tester.tap(find.text('Uang Pas'));
    await tester.pumpAndSettle();

    expect(find.text('Kembalian'), findsOneWidget);
    expect(find.text('Rp 0'), findsWidgets);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Rp 25.000'),
      ),
      findsWidgets,
    );

    await drainPrinterTimeout(tester);
  });
}
