// test/unit/history/history_provider_test.dart
// Regression guard untuk filter tanggal Riwayat:
// - clearDateRange() dulu tidak berefek karena copyWith memakai `?? this.from`,
//   sehingga pil "All" tetap memakai rentang lama.
// - setDateRange() harus mengembalikan halaman ke 1.

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tiknol_reserve_mobile/core/api_client.dart';
import 'package:tiknol_reserve_mobile/providers/auth_provider.dart';
import 'package:tiknol_reserve_mobile/providers/history_provider.dart';
import '../../helpers/mock_services.dart';

class _TestAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    userName: 'Kasir Test',
    branchId: 'B1',
    branchName: 'HQ',
  );
}

void main() {
  late ProviderContainer container;
  late MockApiClient mockApiClient;
  late MockDio mockDio;

  setUp(() {
    mockApiClient = MockApiClient();
    mockDio = MockDio();
    when(() => mockApiClient.client).thenReturn(mockDio);
    when(() => mockDio.get(any())).thenAnswer(
      (invocation) async => Response(
        data: {
          'data': <dynamic>[],
          'meta': {'total': 0, 'totalPages': 1},
        },
        statusCode: 200,
        requestOptions: RequestOptions(
          path: invocation.positionalArguments.first as String,
        ),
      ),
    );

    container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(mockApiClient),
        authProvider.overrideWith(_TestAuthNotifier.new),
      ],
    );
  });

  tearDown(() {
    container.dispose();
  });

  test('setDateRange mengisi filter dan mereset halaman', () async {
    final notifier = container.read(historyProvider.notifier);

    notifier.setDateRange(DateTime(2026, 1, 1), DateTime(2026, 1, 31));
    await Future<void>.delayed(Duration.zero);

    final state = container.read(historyProvider);
    expect(state.from, DateTime(2026, 1, 1));
    expect(state.to, DateTime(2026, 1, 31));
    expect(state.page, 1);
  });

  test('clearDateRange benar benar mengosongkan filter tanggal', () async {
    final notifier = container.read(historyProvider.notifier);

    notifier.setDateRange(DateTime(2026, 1, 1), DateTime(2026, 1, 31));
    await Future<void>.delayed(Duration.zero);
    expect(container.read(historyProvider).from, isNotNull);

    notifier.clearDateRange();
    await Future<void>.delayed(Duration.zero);

    final state = container.read(historyProvider);
    expect(state.from, isNull);
    expect(state.to, isNull);
  });
}
