// test/widget/cart/static_qris_test.dart
// QRIS statis: tombol QRIS mencatat order manual seperti cash, tetap
// paymentType QRIS dengan qrisMode STATIC, tanpa layar QR Duitku.
//
// Yang dijaga di sini:
//   1. mode statis menampilkan banner dan tanpa keypad cash
//   2. konfirmasi memanggil createCashOrder(QRIS, STATIC), bukan alur online
//   3. mode dinamis tidak menampilkan banner QRIS statis

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiknol_reserve_mobile/models/cart_item.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';
import 'package:tiknol_reserve_mobile/models/shift.dart';
import 'package:tiknol_reserve_mobile/providers/auth_provider.dart';
import 'package:tiknol_reserve_mobile/providers/cart_provider.dart';
import 'package:tiknol_reserve_mobile/providers/qris_config_provider.dart';
import 'package:tiknol_reserve_mobile/providers/shift_provider.dart';
import 'package:tiknol_reserve_mobile/screens/widgets/cart_panel.dart';
import 'package:tiknol_reserve_mobile/screens/widgets/numeric_keypad.dart';
import 'package:tiknol_reserve_mobile/services/order_service.dart';
import 'package:tiknol_reserve_mobile/screens/qris_payment_screen.dart';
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

class _TestShiftNotifier extends ShiftNotifier {
  @override
  ShiftState build() => ShiftState(
    hasActiveShift: true,
    currentShift: Shift(
      id: 'shift-1',
      startCash: 0,
      startTime: DateTime(2026, 12, 19, 8),
      status: ShiftStatus.open,
      expectedCash: 0,
    ),
    expectedCash: 0,
    isLoading: false,
  );
}

class _FixedQrisStaticNotifier extends QrisStaticNotifier {
  final bool value;
  _FixedQrisStaticNotifier(this.value);

  @override
  bool build() => value;
}

class _FakeOrderService extends OrderService {
  _FakeOrderService(super.ref);

  final List<Map<String, dynamic>> cashOrders = [];

  @override
  Future<Map<String, dynamic>> createCashOrder({
    required String customerName,
    required String orderType,
    required List<CartItem> items,
    required int totalAmount,
    required int subtotal,
    required int discountAmount,
    required String shiftId,
    required int uangDiterima,
    String? voucherId,
    String? clientTransactionId,
    String paymentType = 'CASH',
    String? qrisMode,
  }) async {
    cashOrders.add({
      'paymentType': paymentType,
      'qrisMode': qrisMode,
      'totalAmount': totalAmount,
      'uangDiterima': uangDiterima,
    });
    return {'id': 'QRISSTATICORDER1', 'status': 'PAID'};
  }
}

void main() {
  final product = Product(
    id: 'p1',
    name: 'Americano',
    price: 25000,
    category: 'COFFEE',
  );

  Future<_FakeOrderService> pumpAndOpenQris(
    WidgetTester tester, {
    required bool staticMode,
  }) async {
    SharedPreferences.setMockInitialValues({});
    setTabletViewport(tester);

    late _FakeOrderService fake;
    final container = ProviderContainer(
      overrides: [
        cartProvider.overrideWith(
          () => _TestCartNotifier([CartItem(product: product, qty: 1)]),
        ),
        authProvider.overrideWith(_TestAuthNotifier.new),
        shiftProvider.overrideWith(_TestShiftNotifier.new),
        qrisStaticProvider.overrideWith(() => _FixedQrisStaticNotifier(staticMode)),
        orderServiceProvider.overrideWith((ref) => _FakeOrderService(ref)),
      ],
    );
    fake = container.read(orderServiceProvider) as _FakeOrderService;
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: CartPanel())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('QRIS'));
    await tester.pumpAndSettle();

    return fake;
  }

  // CartPanel mencoba reconnect printer dengan timeout 5 detik; beri waktu
  // agar timer itu selesai sebelum test berakhir.
  Future<void> drainPrinterTimeout(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
  }

  testWidgets('mode statis: banner tampil dan tanpa keypad cash', (tester) async {
    await pumpAndOpenQris(tester, staticMode: true);

    expect(
      find.textContaining('QRIS statis. Pastikan dana sudah masuk'),
      findsOneWidget,
    );
    expect(find.byType(NumericKeypad), findsNothing);

    final confirm = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Konfirmasi Bayar'),
    );
    expect(confirm.onPressed, isNotNull);

    await drainPrinterTimeout(tester);
  });

  testWidgets('konfirmasi mencatat QRIS STATIC tanpa membuka layar QR', (
    tester,
  ) async {
    final fake = await pumpAndOpenQris(tester, staticMode: true);

    await tester.tap(find.text('Konfirmasi Bayar'));
    await tester.pumpAndSettle();

    expect(fake.cashOrders, hasLength(1));
    expect(fake.cashOrders.single['paymentType'], 'QRIS');
    expect(fake.cashOrders.single['qrisMode'], 'STATIC');
    expect(find.byType(QrisPaymentScreen), findsNothing);
    expect(find.text('Pembayaran Berhasil!'), findsOneWidget);

    await drainPrinterTimeout(tester);
  });

  testWidgets('mode dinamis tidak menampilkan banner QRIS statis', (
    tester,
  ) async {
    await pumpAndOpenQris(tester, staticMode: false);

    expect(
      find.textContaining('QRIS statis. Pastikan dana sudah masuk'),
      findsNothing,
    );
    expect(find.byType(NumericKeypad), findsNothing);

    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    await drainPrinterTimeout(tester);
  });
}
