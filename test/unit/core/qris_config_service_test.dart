// test/unit/core/qris_config_service_test.dart
// Mode QRIS disimpan per perangkat. Default dinamis (false) supaya tablet
// yang belum diatur tetap memakai alur Duitku.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiknol_reserve_mobile/services/qris_config_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('default dinamis saat belum pernah diatur', () async {
    SharedPreferences.setMockInitialValues({});
    await QrisConfigService.load();

    expect(QrisConfigService.staticMode, isFalse);
  });

  test('pilihan statis tersimpan dan terbaca lagi setelah load', () async {
    SharedPreferences.setMockInitialValues({});
    await QrisConfigService.load();

    await QrisConfigService.setStaticMode(true);
    expect(QrisConfigService.staticMode, isTrue);

    // Simulasi app dibuka ulang.
    await QrisConfigService.load();
    expect(QrisConfigService.staticMode, isTrue);
  });

  test('bisa dikembalikan ke dinamis', () async {
    SharedPreferences.setMockInitialValues({'qris_static_mode': true});
    await QrisConfigService.load();
    expect(QrisConfigService.staticMode, isTrue);

    await QrisConfigService.setStaticMode(false);
    expect(QrisConfigService.staticMode, isFalse);
  });
}
