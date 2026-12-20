// test/unit/payment/order_service_note_test.dart
// Catatan per item harus ikut pada semua jalur pembuatan order.

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tiknol_reserve_mobile/core/api_client.dart';
import 'package:tiknol_reserve_mobile/models/cart_item.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';
import 'package:tiknol_reserve_mobile/services/order_service.dart';

import '../../helpers/mock_services.dart';

void main() {
  late ProviderContainer container;
  late MockApiClient mockApiClient;
  late MockDio mockDio;
  late OrderService orderService;

  const product = Product(
    id: 'p1',
    name: 'Americano',
    price: 25000,
    category: 'COFFEE',
  );
  const item = CartItem(product: product, qty: 1, note: 'less ice');

  Map<String, dynamic> capturedPayload() {
    return verify(() => mockDio.post(
      any(),
      data: captureAny(named: 'data'),
    )).captured.single as Map<String, dynamic>;
  }

  setUp(() {
    mockApiClient = MockApiClient();
    mockDio = MockDio();
    when(() => mockApiClient.client).thenReturn(mockDio);
    when(() => mockDio.post(any(), data: any(named: 'data'))).thenAnswer(
      (_) async => Response(
        data: {'orderId': 'ORD-1', 'status': 'PAID'},
        statusCode: 200,
        requestOptions: RequestOptions(path: '/'),
      ),
    );
    container = ProviderContainer(
      overrides: [apiClientProvider.overrideWithValue(mockApiClient)],
    );
    addTearDown(container.dispose);
    orderService = container.read(orderServiceProvider);
  });

  test('createCashOrder mengirim notes per item', () async {
    await orderService.createCashOrder(
      customerName: 'Budi',
      orderType: 'DINE_IN',
      items: [item],
      totalAmount: 25000,
      subtotal: 25000,
      discountAmount: 0,
      shiftId: 'shift-1',
      uangDiterima: 25000,
    );

    final payload = capturedPayload();
    expect(payload['items'][0]['notes'], 'less ice');
  });

  test('createGrabOrder mengirim notes per item', () async {
    await orderService.createGrabOrder(
      customerName: 'Budi',
      orderType: 'TAKE_AWAY',
      items: [item],
      shiftId: 'shift-1',
      clientTransactionId: 'grab-1',
    );

    final payload = capturedPayload();
    expect(payload['items'][0]['notes'], 'less ice');
  });

  test('createOnlinePayment mengirim notes per item', () async {
    await orderService.createOnlinePayment(
      customerName: 'Budi',
      orderType: 'DINE_IN',
      items: [item],
      subtotal: 25000,
      discountAmount: 0,
      branchId: 'B1',
    );

    final payload = capturedPayload();
    expect(payload['items'][0]['notes'], 'less ice');
  });
}
