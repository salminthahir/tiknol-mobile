// test/widget/pos/pos_variant_sheet_test.dart
// Regression guard untuk kontras bottom sheet Varian (POS):
// - pil Size terpilih dulu memakai amber 20% di atas kartu gelap dengan teks
//   hitam (2,4:1). Sekarang amber penuh + teks hitam (12,7:1).
// - harga size tidak terpilih dulu white38 (3,1:1). Sekarang white54 (5,2:1).
// - pil HOT terpilih dulu merah terang + teks putih (3,1:1). Sekarang merah
//   gelap (6,5:1).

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
            (ref) async => [
              Product(
                id: 'p1',
                name: 'Americano',
                price: 25000,
                category: 'COFFEE',
                isAvailable: true,
                hasCustomization: true,
                customizationOptions: CustomizationOptions(
                  temps: ['ICE', 'HOT'],
                  sizes: ['M', 'L'],
                ),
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

  Future<void> openVariantSheet(WidgetTester tester) async {
    await pumpPos(tester);
    await tester.tap(find.text('Americano'));
    await tester.pumpAndSettle();
  }

  /// Menutup sisa timer koneksi printer di cart panel supaya tes tidak gagal
  /// karena pending timer (perilaku lama, bukan berasal dari sheet ini).
  Future<void> settlePrinterRetry(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  }

  BoxDecoration chipDecoration(WidgetTester tester, String label) {
    final container = tester.widget<AnimatedContainer>(
      find
          .ancestor(
            of: find.text(label),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    return container.decoration! as BoxDecoration;
  }

  testWidgets('kartu POS menampilkan M/L dan harga dengan huruf lebih besar', (
    tester,
  ) async {
    await pumpPos(tester);

    final sizes = tester.widget<Text>(find.text('M/L'));
    expect(sizes.style?.fontSize, 11);
    expect(sizes.style?.color, Colors.white70);

    final price = tester.widget<Text>(find.text('25K'));
    expect(price.style?.fontSize, 13);

    await settlePrinterRetry(tester);
  });

  testWidgets('kartu M/L tidak meluber di layar ponsel tiga kolom', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await pumpPos(tester);

    expect(find.text('M/L'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settlePrinterRetry(tester);
  });

  testWidgets('size terpilih memakai amber penuh dengan teks hitam', (
    tester,
  ) async {
    await openVariantSheet(tester);

    // M adalah pilihan awal.
    expect(chipDecoration(tester, 'M').color, AppColors.reserve);
    expect(tester.widget<Text>(find.text('M')).style?.color, Colors.black);

    expect(chipDecoration(tester, 'L').color, AppColors.posCardBg);
    expect(tester.widget<Text>(find.text('L')).style?.color, Colors.white70);

    // Harga kedua size netral dan memakai token yang lolos AA. Harga di judul
    // sheet punya ukuran 16, jadi disaring lewat ukuran font.
    final prices = tester
        .widgetList<Text>(
          find.byWidgetPredicate(
            (w) =>
                w is Text && w.data == 'Rp 25.000' && w.style?.fontSize == 12,
          ),
        )
        .toList();
    expect(prices, hasLength(2));
    expect(prices.first.style?.color, Colors.black87);
    expect(prices.last.style?.color, Colors.white70);

    await settlePrinterRetry(tester);
  });

  testWidgets('pindah ke size L memindahkan penanda terpilih', (tester) async {
    await openVariantSheet(tester);

    await tester.tap(find.text('L'));
    await tester.pumpAndSettle();

    expect(chipDecoration(tester, 'L').color, AppColors.reserve);
    expect(tester.widget<Text>(find.text('L')).style?.color, Colors.black);
    expect(chipDecoration(tester, 'M').color, AppColors.posCardBg);

    await settlePrinterRetry(tester);
  });

  testWidgets('HOT terpilih memakai merah gelap dengan teks putih', (
    tester,
  ) async {
    await openVariantSheet(tester);

    await tester.tap(find.text('HOT'));
    await tester.pumpAndSettle();

    expect(chipDecoration(tester, 'HOT').color, AppColors.dangerDeep);
    expect(tester.widget<Text>(find.text('HOT')).style?.color, Colors.white);

    // ICE tidak terpilih kembali ke permukaan kartu, bukan merah.
    expect(chipDecoration(tester, 'ICE').color, AppColors.posCardBg);
    expect(tester.widget<Text>(find.text('ICE')).style?.color, Colors.white70);

    await settlePrinterRetry(tester);
  });
}
