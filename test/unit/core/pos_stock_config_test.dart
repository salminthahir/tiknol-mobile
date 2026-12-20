// Mode abaikan stok disimpan per perangkat. Default OFF supaya tablet yang
// belum diatur tetap memakai pembatasan stok seperti biasa.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiknol_reserve_mobile/services/pos_stock_config_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('default memakai stok saat belum pernah diatur', () async {
    SharedPreferences.setMockInitialValues({});
    await PosStockConfigService.load();

    expect(PosStockConfigService.ignoreStock, isFalse);
  });

  test('pilihan abaikan stok tersimpan dan terbaca lagi setelah load', () async {
    SharedPreferences.setMockInitialValues({});
    await PosStockConfigService.load();

    await PosStockConfigService.setIgnoreStock(true);
    expect(PosStockConfigService.ignoreStock, isTrue);

    // Simulasi app dibuka ulang.
    await PosStockConfigService.load();
    expect(PosStockConfigService.ignoreStock, isTrue);

    await PosStockConfigService.setIgnoreStock(false);
    expect(PosStockConfigService.ignoreStock, isFalse);
  });
}
