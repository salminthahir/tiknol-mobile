import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/kitchen_config_service.dart';

/// Whether the Kitchen tab is available in the app.
///
/// The initial value comes from disk (loaded in `main`), and the Profile
/// screen toggles it through [KitchenEnabledNotifier.setEnabled].
final kitchenEnabledProvider =
    NotifierProvider<KitchenEnabledNotifier, bool>(KitchenEnabledNotifier.new);

class KitchenEnabledNotifier extends Notifier<bool> {
  @override
  bool build() => KitchenConfigService.enabled;

  Future<void> setEnabled(bool value) async {
    state = value;
    await KitchenConfigService.setEnabled(value);
  }
}
