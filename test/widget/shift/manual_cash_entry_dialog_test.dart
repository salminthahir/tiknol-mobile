// test/widget/shift/manual_cash_entry_dialog_test.dart
// Regression guard untuk keterbacaan dialog "Catat Kas / Pengeluaran":
// - judul tidak boleh mewarisi warna teks tema terang (dulu nyaris tak terlihat)
// - isian tidak boleh putih dengan teks putih
// - chip jenis transaksi memakai token kontras di latar gelap
// - dialog tetap muat di layar ponsel

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/core/theme.dart';
import 'package:tiknol_reserve_mobile/providers/shift_provider.dart';
import 'package:tiknol_reserve_mobile/screens/widgets/manual_cash_entry_dialog.dart';
import '../../helpers/tablet_viewport.dart';

class _FakeShiftNotifier extends ShiftNotifier {
  @override
  ShiftState build() =>
      ShiftState(hasActiveShift: true, expectedCash: 100000, isLoading: false);
}

void main() {
  Future<void> pumpDialog(WidgetTester tester, {bool tablet = true}) async {
    if (tablet) {
      setTabletViewport(tester);
    } else {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [shiftProvider.overrideWith(_FakeShiftNotifier.new)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => showDialog<bool>(
                    context: ctx,
                    builder: (_) => const ManualCashEntryDialog(),
                  ),
                  child: const Text('Buka'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
  }

  testWidgets('judul dan isian terbaca di latar gelap', (tester) async {
    await pumpDialog(tester);

    final title = tester.widget<Text>(find.text('Catat Kas / Pengeluaran'));
    expect(title.style?.color, Colors.white);

    final fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    expect(fields, hasLength(2));
    for (final field in fields) {
      expect(field.style?.color, Colors.white);
      expect(field.decoration?.fillColor, AppColors.posBg);
    }
  });

  testWidgets('nominal yang diketik langsung terlihat', (tester) async {
    await pumpDialog(tester);

    await tester.enterText(find.byType(TextField).first, '25000');
    await tester.pump();

    expect(find.text('Kas Keluar: Rp 25.000'), findsOneWidget);
    expect(find.text('Sisa setelah pengeluaran: Rp 75.000'), findsOneWidget);

    final chipLabel = tester.widget<Text>(find.text('Kas Keluar'));
    expect(chipLabel.style?.color, AppColors.dangerOnDark);
  });

  testWidgets('kolom nominal berlabel, bukan placeholder 0', (tester) async {
    await pumpDialog(tester);

    expect(find.text('Nominal'), findsOneWidget);

    final amountField = tester.widget<TextField>(find.byType(TextField).first);
    expect(amountField.decoration?.hintText, 'Masukkan nominal');
  });

  testWidgets('simpan aktif tanpa perlu ganti kategori', (tester) async {
    await pumpDialog(tester);

    ElevatedButton saveButton() => tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Simpan'),
        );
    expect(saveButton().onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, '15000');
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, 'Gas LPG');
    await tester.pump();

    expect(saveButton().onPressed, isNotNull);
  });

  testWidgets('dialog tidak overflow di layar ponsel', (tester) async {
    await pumpDialog(tester, tablet: false);

    expect(tester.takeException(), isNull);
  });
}
