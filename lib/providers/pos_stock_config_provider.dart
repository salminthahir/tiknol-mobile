import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/pos_stock_config_service.dart';

/// Apakah POS mengabaikan inventory stok pada perangkat ini.
///
/// Nilai awal dibaca dari disk di `main`, diubah lewat toggle di layar
/// Inventory Stok.
final ignoreStockProvider =
    NotifierProvider<IgnoreStockNotifier, bool>(IgnoreStockNotifier.new);

class IgnoreStockNotifier extends Notifier<bool> {
  @override
  bool build() => PosStockConfigService.ignoreStock;

  Future<void> setIgnored(bool value) async {
    state = value;
    await PosStockConfigService.setIgnoreStock(value);
  }
}
