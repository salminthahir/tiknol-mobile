// test/unit/category/category_service_test.dart
// Kategori di app ini hanya label pada produk. Layanan ini menyimpan label
// buatan admin secara lokal supaya chip kategori sudah ada sebelum produk
// pertama memakainya.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiknol_reserve_mobile/services/category_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('normalize', () {
    test('buang spasi tepi dan samakan ke huruf besar', () {
      expect(CategoryService.normalize('  dessert  '), 'DESSERT');
    });

    test('rapatkan spasi ganda supaya tidak jadi kategori ganda', () {
      expect(CategoryService.normalize('Dessert   Baru'), 'DESSERT BARU');
    });

    test('input kosong jadi string kosong', () {
      expect(CategoryService.normalize('   '), '');
    });
  });

  group('merge', () {
    test('buang duplikat tanpa mengubah urutan pertama', () {
      final merged = CategoryService.merge([
        'COFFEE',
        'SNACK',
        'coffee',
        'Snack ',
        'MEALS',
      ]);

      expect(merged, ['COFFEE', 'SNACK', 'MEALS']);
    });

    test('abaikan entri kosong', () {
      expect(CategoryService.merge(['', '  ', 'SNACK']), ['SNACK']);
    });
  });

  group('penyimpanan', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('daftar kosong saat belum pernah menambah kategori', () async {
      expect(await CategoryService.load(), isEmpty);
    });

    test('kategori baru tersimpan dan terbaca lagi setelah app dibuka ulang',
        () async {
      await CategoryService.add('Dessert');

      expect(await CategoryService.load(), ['DESSERT']);
    });

    test('duplikat dengan beda kapital dan spasi tidak ditambahkan', () async {
      await CategoryService.add('DESSERT');
      final after = await CategoryService.add('  dessert  ');

      expect(after, ['DESSERT']);
      expect(await CategoryService.load(), ['DESSERT']);
    });

    test('nama kosong diabaikan', () async {
      final after = await CategoryService.add('   ');

      expect(after, isEmpty);
      expect(await CategoryService.load(), isEmpty);
    });

    test('beberapa kategori tetap berurutan sesuai urutan dibuat', () async {
      await CategoryService.add('DESSERT');
      await CategoryService.add('SANDWICH');

      expect(await CategoryService.load(), ['DESSERT', 'SANDWICH']);
    });
  });
}
