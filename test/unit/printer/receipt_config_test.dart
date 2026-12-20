// test/unit/printer/receipt_config_test.dart
// Mode cetak struk manual disimpan per perangkat. Default nonaktif supaya
// perilaku auto-print lama tidak berubah.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiknol_reserve_mobile/providers/receipt_config_provider.dart';
import 'package:tiknol_reserve_mobile/services/receipt_config_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('default: struk tetap tercetak otomatis', () async {
    await ReceiptConfigService.load();
    expect(ReceiptConfigService.manualMode, false);
  });

  test('setManualMode(true) tersimpan di SharedPreferences', () async {
    await ReceiptConfigService.load();
    await ReceiptConfigService.setManualMode(true);

    expect(ReceiptConfigService.manualMode, true);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('receipt_manual_mode'), true);
  });

  test('provider mengikuti nilai tersimpan dan menulis balik', () async {
    await ReceiptConfigService.load();
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(receiptManualProvider), false);

    await container.read(receiptManualProvider.notifier).setManualMode(true);

    expect(container.read(receiptManualProvider), true);
    expect(ReceiptConfigService.manualMode, true);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('receipt_manual_mode'), true);
  });
}
