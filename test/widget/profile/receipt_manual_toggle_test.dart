// test/widget/profile/receipt_manual_toggle_test.dart
// Toggle cetak struk manual ada di grup Pengaturan pada layar Profil dan
// langsung mengubah provider serta nilai tersimpan.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiknol_reserve_mobile/core/theme.dart';
import 'package:tiknol_reserve_mobile/providers/auth_provider.dart';
import 'package:tiknol_reserve_mobile/providers/receipt_config_provider.dart';
import 'package:tiknol_reserve_mobile/screens/profile_screen.dart';
import 'package:tiknol_reserve_mobile/services/receipt_config_service.dart';

import '../../helpers/tablet_viewport.dart';

class _TestAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    userName: 'Test',
    role: 'CASHIER',
    branchName: 'HQ',
    branchCode: 'HQ',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ReceiptConfigService.load();
  });

  testWidgets('toggle Cetak Struk Manual mengubah nilai tersimpan', (
    tester,
  ) async {
    setTabletViewport(tester);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith(() => _TestAuthNotifier())],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final tile = find.widgetWithText(SwitchListTile, 'Cetak Struk Manual');
    expect(tile, findsOneWidget);
    expect(tester.widget<SwitchListTile>(tile).value, false);

    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(tile).value, true);
    expect(ReceiptConfigService.manualMode, true);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('receipt_manual_mode'), true);
  });
}
