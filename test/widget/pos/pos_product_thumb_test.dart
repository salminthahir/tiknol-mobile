// test/widget/pos/pos_product_thumb_test.dart
// Regression guard untuk thumbnail produk tanpa foto di grid POS:
// dulu semuanya memakai ikon cangkir kopi sehingga item berbeda tampak sama.
// Sekarang thumbnail menampilkan inisial nama item.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/core/theme.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';
import 'package:tiknol_reserve_mobile/providers/auth_provider.dart';
import 'package:tiknol_reserve_mobile/providers/product_provider.dart';
import 'package:tiknol_reserve_mobile/screens/pos_screen.dart';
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

void main() {
  Future<void> pumpPos(WidgetTester tester) async {
    setTabletViewport(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productsProvider.overrideWith(
            (ref) async => const [
              Product(
                id: 'p1',
                name: 'Klepon Kopi',
                price: 22000,
                category: 'COFFEE',
                isAvailable: true,
              ),
              Product(
                id: 'p2',
                name: 'Matcha Milk',
                price: 26000,
                category: 'NON-COFFEE',
                isAvailable: true,
              ),
              Product(
                id: 'p3',
                name: 'Klepon',
                price: 15000,
                category: 'SNACK',
                isAvailable: true,
              ),
            ],
          ),
          authProvider.overrideWith(_TestAuthNotifier.new),
        ],
        child: const MaterialApp(home: PosScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Menutup sisa timer koneksi printer di cart panel (perilaku lama, bukan
  /// berasal dari thumbnail).
  Future<void> settlePrinterRetry(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  }

  testWidgets('produk tanpa foto menampilkan inisial dari namanya', (
    tester,
  ) async {
    await pumpPos(tester);

    expect(find.text('Klepon Kopi'), findsOneWidget);
    expect(find.text('KK'), findsOneWidget);
    expect(find.text('MM'), findsOneWidget);
    expect(find.text('KL'), findsOneWidget);

    final initials = tester.widget<Text>(find.text('KK'));
    expect(initials.style?.color, Colors.white70);
    // Di grid tablet kartu sekitar 150px, jadi inisial harus ikut membesar.
    // Batas bawah 40 menjaga agar tidak kembali ke 26px seperti versi pertama.
    expect(initials.style!.fontSize!, greaterThanOrEqualTo(40));

    await settlePrinterRetry(tester);
  });

  testWidgets('inisial tidak meluber di layar ponsel tiga kolom', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await pumpPos(tester);

    expect(find.text('KK'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settlePrinterRetry(tester);
  });

  testWidgets('inisial tetap satu per kartu, bukan label ganda', (
    tester,
  ) async {
    await pumpPos(tester);

    // Satu kartu hanya punya satu thumbnail. Kalau inisial ikut dirender di
    // atas foto, jumlahnya akan berlipat.
    expect(find.text('KK'), findsOneWidget);
    expect(find.text('Klepon Kopi'), findsOneWidget);

    await settlePrinterRetry(tester);
  });
}
