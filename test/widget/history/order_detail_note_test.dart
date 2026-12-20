// test/widget/history/order_detail_note_test.dart
// Catatan item dari order tersimpan tampil di detail riwayat.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiknol_reserve_mobile/core/theme.dart';
import 'package:tiknol_reserve_mobile/screens/widgets/order_detail_panel.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('detail order menampilkan catatan per item', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: OrderDetailPanel(
              order: {
                'id': 'order-1',
                'totalAmount': 25000,
                'subtotal': 25000,
                'discountAmount': 0,
                'status': 'PAID',
                'paymentType': 'CASH',
                'customerName': 'Test',
                'orderType': 'DINE_IN',
                'items': [
                  {
                    'id': 'p1',
                    'name': 'Americano',
                    'qty': 1,
                    'price': 25000,
                    'notes': 'less ice',
                  },
                ],
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Catatan: less ice'), findsOneWidget);
  });
}
