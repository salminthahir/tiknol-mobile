// test/widget/history/order_detail_pull_refresh_test.dart
// Memastikan pull-to-refresh di detail order PENDING memicu cek status
// pembayaran, bukan sekadar memuat ulang daftar.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiknol_reserve_mobile/core/theme.dart';
import 'package:tiknol_reserve_mobile/models/payment_status.dart';
import 'package:tiknol_reserve_mobile/providers/history_provider.dart';
import 'package:tiknol_reserve_mobile/screens/widgets/order_detail_panel.dart';
import 'package:tiknol_reserve_mobile/services/order_service.dart';

class _FakeHistoryNotifier extends HistoryNotifier {
  int fetchCalls = 0;

  @override
  HistoryState build() => const HistoryState();

  @override
  Future<void> fetch() async {
    fetchCalls++;
  }
}

class _FakeOrderService extends OrderService {
  _FakeOrderService(super.ref);

  int checkCalls = 0;
  PaymentStatus result = PaymentStatus.pending;

  @override
  Future<PaymentStatus> checkPaymentStatus(String orderId) async {
    checkCalls++;
    return result;
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<_FakeOrderService> pumpPendingDetail(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          historyProvider.overrideWith(_FakeHistoryNotifier.new),
          orderServiceProvider.overrideWith((ref) => _FakeOrderService(ref)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: OrderDetailPanel(
              order: {
                'id': 'order-1',
                'totalAmount': 25000,
                'subtotal': 25000,
                'discountAmount': 0,
                'status': 'PENDING',
                'paymentType': 'QRIS',
                'customerName': 'Test',
                'orderType': 'DINE_IN',
                'items': <dynamic>[],
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(OrderDetailPanel)),
    );
    return container.read(orderServiceProvider) as _FakeOrderService;
  }

  testWidgets('tarik ke bawah mengecek status pembayaran pending', (
    tester,
  ) async {
    final orderService = await pumpPendingDetail(tester);

    await tester.fling(
      find.byType(SingleChildScrollView),
      const Offset(0, 300),
      1000,
    );
    await tester.pumpAndSettle();

    expect(orderService.checkCalls, 1);
    expect(find.text('Status: PENDING'), findsOneWidget);
    final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(snackBar.backgroundColor, AppColors.reserve);
  });
}
