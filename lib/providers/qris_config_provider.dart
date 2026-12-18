import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/qris_config_service.dart';

/// Apakah tombol QRIS di POS mencatat order manual (QRIS statis toko) atau
/// membuka QR Duitku. Nilai awal dari disk, diubah lewat Profil.
final qrisStaticProvider =
    NotifierProvider<QrisStaticNotifier, bool>(QrisStaticNotifier.new);

class QrisStaticNotifier extends Notifier<bool> {
  @override
  bool build() => QrisConfigService.staticMode;

  Future<void> setStaticMode(bool value) async {
    state = value;
    await QrisConfigService.setStaticMode(value);
  }
}
