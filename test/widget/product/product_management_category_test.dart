// test/widget/product/product_management_category_test.dart
// Tombol Tambah di halaman Produk harus menawarkan dua niat yang berbeda:
// produk baru atau kategori baru. Kategori baru belum punya endpoint, jadi
// disimpan lokal dan langsung muncul sebagai chip filter.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiknol_reserve_mobile/core/theme.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';
import 'package:tiknol_reserve_mobile/screens/product_management_screen.dart';
import 'package:tiknol_reserve_mobile/services/product_service.dart';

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

  testWidgets('tombol Tambah menawarkan produk baru dan kategori baru',
      (tester) async {
    setTabletViewport(tester);
    await tester.pumpWidget(createScreen());
    await tester.pumpAndSettle();

    expect(find.text('Tambah'), findsOneWidget);

    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();

    expect(find.text('Produk baru'), findsOneWidget);
    expect(find.text('Kategori baru'), findsOneWidget);
  });

  testWidgets('kategori baru dari menu muncul sebagai chip filter',
      (tester) async {
    setTabletViewport(tester);
    await tester.pumpWidget(createScreen());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kategori baru'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'dessert',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Simpan'));
    await tester.pumpAndSettle();

    // Kategori kosong menawarkan pembuatan produk pertamanya.
    expect(find.text('Belum ada produk di DESSERT'), findsOneWidget);
    expect(find.text('Tambah produk di kategori ini'), findsOneWidget);

    // Chip filter kategori baru ada di ujung baris yang bisa digeser.
    await tester.dragUntilVisible(
      find.text('DESSERT'),
      find.byType(ListView).first,
      const Offset(-80, 0),
    );
    expect(find.text('DESSERT'), findsOneWidget);
  });

  testWidgets('chip kategori tersimpan lokal dan terbaca lagi setelah dibuka',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'custom_categories': ['DESSERT'],
    });

    setTabletViewport(tester);
    await tester.pumpWidget(createScreen());
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.text('DESSERT'),
      find.byType(ListView).first,
      const Offset(-80, 0),
    );
    expect(find.text('DESSERT'), findsOneWidget);
  });
}
