// test/unit/product/product_service_update_test.dart
// Regression guard: update produk dari aplikasi kasir tidak boleh menimpa
// harga dasar global. Satu-satunya harga yang dikirim adalah branchPrice
// cabang aktif.

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tiknol_reserve_mobile/core/api_client.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';
import 'package:tiknol_reserve_mobile/providers/auth_provider.dart';
import 'package:tiknol_reserve_mobile/services/product_service.dart';

import '../../helpers/mock_services.dart';

class _TestAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    userName: 'Test',
    branchName: 'HQ',
    branchId: 'B1',
  );
}

void main() {
  late ProviderContainer container;
  late MockApiClient mockApiClient;
  late MockDio mockDio;
  late ProductService productService;

  setUp(() {
    mockApiClient = MockApiClient();
    mockDio = MockDio();
    when(() => mockApiClient.client).thenReturn(mockDio);
    container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(mockApiClient),
        authProvider.overrideWith(_TestAuthNotifier.new),
      ],
    );
    productService = container.read(productServiceProvider);
  });

  tearDown(() => container.dispose());

  test('updateProduct tidak mengirim harga dasar global', () async {
    when(
      () => mockDio.put('/api/admin/products', data: any(named: 'data')),
    ).thenAnswer(
      (_) async => Response(
        data: {
          'id': 'p1',
          'name': 'Americano',
          'price': 25000,
          'category': 'COFFEE',
        },
        statusCode: 200,
        requestOptions: RequestOptions(path: '/api/admin/products'),
      ),
    );

    await productService.updateProduct(
      const Product(
        id: 'p1',
        name: 'Americano',
        price: 25000,
        branchPrice: 27000,
        category: 'COFFEE',
        isAvailable: false,
      ),
    );

    final body =
        verify(
              () => mockDio.put(
                '/api/admin/products',
                data: captureAny(named: 'data'),
              ),
            ).captured.single
            as Map<String, dynamic>;

    expect(body.containsKey('price'), isFalse);
    expect(body['branchId'], 'B1');
    expect(body['branchPrice'], 27000);
    expect(body['isAvailable'], isFalse);
  });
}
