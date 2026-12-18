// test/unit/product/product_initials_test.dart
// Inisial produk dipakai sebagai thumbnail pengganti foto di halaman POS.
// Aturannya sengaja sederhana supaya kasir bisa menebak hasilnya.

import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/core/product_initials.dart';

void main() {
  test('dua kata memakai huruf awal masing-masing', () {
    expect(productInitials('KLEPON KOPI'), 'KK');
    expect(productInitials('Matcha Milk'), 'MM');
    expect(productInitials('es kopi susu'), 'EK');
  });

  test('satu kata memakai dua huruf pertama', () {
    expect(productInitials('Klepon'), 'KL');
    expect(productInitials('TEH'), 'TE');
  });

  test('spasi berlebih dan tanda baca tidak mengubah hasil', () {
    expect(productInitials('  Klepon   Kopi  '), 'KK');
    expect(productInitials('Kopi-Susu'), 'KS');
    expect(productInitials('Americano (Hot)'), 'AH');
  });

  test('nama satu karakter tetap tampil', () {
    expect(productInitials('A'), 'A');
  });

  test('nama tanpa huruf atau angka memakai penanda aman', () {
    expect(productInitials(''), '?');
    expect(productInitials('   '), '?');
    expect(productInitials('---'), '?');
  });
}
