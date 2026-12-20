import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/receipt_config_service.dart';

/// Apakah struk dicetak manual (tidak otomatis setelah transaksi). Nilai awal
/// dari disk, diubah lewat Profil.
final receiptManualProvider =
    NotifierProvider<ReceiptManualNotifier, bool>(ReceiptManualNotifier.new);

class ReceiptManualNotifier extends Notifier<bool> {
  @override
  bool build() => ReceiptConfigService.manualMode;

  Future<void> setManualMode(bool value) async {
    state = value;
    await ReceiptConfigService.setManualMode(value);
  }
}
