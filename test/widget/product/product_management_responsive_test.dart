// test/widget/product/product_management_responsive_test.dart
// Di jendela sempit daftar dan form produk bergantian memakai seluruh lebar.
// Di jendela lebar keduanya tetap berdampingan seperti sebelumnya.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiknol_reserve_mobile/core/theme.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';
import 'package:tiknol_reserve_mobile/screens/product_management_screen.dart';
import 'package:tiknol_reserve_mobile/services/product_service.dart';

import '../../helpers/narrow_viewport.dart';
import '../../helpers/tablet_viewport.dart';

class _FakeProductService extends ProductService {
  _FakeProductService(super.ref);

  @override
  Future<List<Product>> getProducts({bool all = false}) async => [
    Product(
      id: 'p1',
      name: 'Americano',
      price: 22000,
      category: 'COFFEE',
      isAvailable: true,
    ),
  ];
}

Widget createScreen() {
  return ProviderScope(
    overrides: [
      productServiceProvider.overrideWith((ref) => _FakeProductService(ref)),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: const ProductManagementScreen(),
    ),
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('jendela sempit: pilih produk membuka form, kembali ke daftar', (
    tester,
  ) async {
    setNarrowViewport(tester);
    await tester.pumpWidget(createScreen());
    await tester.pumpAndSettle();

    expect(find.text('Katalog Produk'), findsOneWidget);
    expect(find.text('Pilih produk untuk edit'), findsNothing);

    await tester.tap(find.text('Americano'));
    await tester.pumpAndSettle();

    expect(find.text('Edit: Americano'), findsOneWidget);
    expect(find.text('Katalog Produk'), findsNothing);

    await tester.tap(find.byIcon(LucideIcons.arrowLeft));
    await tester.pumpAndSettle();

    expect(find.text('Katalog Produk'), findsOneWidget);
  });

  testWidgets('jendela lebar tetap dua panel', (tester) async {
    setTabletViewport(tester);
    await tester.pumpWidget(createScreen());
    await tester.pumpAndSettle();

    expect(find.text('Katalog Produk'), findsOneWidget);
    expect(find.text('Pilih produk untuk edit'), findsOneWidget);
    expect(find.byIcon(LucideIcons.arrowLeft), findsNothing);
  });
}
