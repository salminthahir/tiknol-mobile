import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'services/kitchen_config_service.dart';
import 'services/note_template_service.dart';
import 'services/pos_stock_config_service.dart';
import 'services/qris_config_service.dart';
import 'services/receipt_config_service.dart';
import 'services/server_config_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id', null);

  // Pre-load saved server URL so ApiClient uses correct baseUrl on first request
  await ServerConfigService.getBaseUrl(); // warm up SharedPreferences
  // Load the Kitchen tab preference before the router resolves its redirect.
  await KitchenConfigService.load();
  // Mode QRIS perangkat dibaca provider POS saat checkout.
  await QrisConfigService.load();
  // Mode cetak struk perangkat dibaca provider POS setelah transaksi.
  await ReceiptConfigService.load();
  // Memori template catatan perangkat dibaca dialog catatan item.
  await NoteTemplateService.load();
  // Mode abaikan stok perangkat dibaca provider POS dan Inventory.
  await PosStockConfigService.load();

  runApp(const ProviderScope(child: TiknolPosApp()));
}

class TiknolPosApp extends ConsumerWidget {
  const TiknolPosApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Tiknol POS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
    );
  }
}
