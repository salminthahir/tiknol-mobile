// test/widget/shared/filter_chip_test.dart
// Mengunci pil filter bersama agar Revenue dan Riwayat tidak melenceng lagi:
// radius 8, padding 12/7, teks 11 w700, aktif = tint amber + border amber.
// Warna teks aktif mengikuti tema supaya kontras tetap lolos WCAG AA.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/core/theme.dart';
import 'package:tiknol_reserve_mobile/screens/widgets/filter_chip.dart';

void main() {
  Future<void> pumpChip(
    WidgetTester tester, {
    required bool active,
    required bool dark,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: dark ? AppColors.posBg : Colors.white,
          body: Center(
            child: AppFilterChip(
              label: 'Hari Ini',
              active: active,
              dark: dark,
              onTap: () {},
            ),
          ),
        ),
      ),
    );
  }

  Container chipBox(WidgetTester tester) {
    return tester.widget<Container>(
      find.descendant(
        of: find.byType(AppFilterChip),
        matching: find.byType(Container),
      ),
    );
  }

  Material chipMaterial(WidgetTester tester) {
    return tester.widget<Material>(
      find
          .descendant(
            of: find.byType(AppFilterChip),
            matching: find.byType(Material),
          )
          .first,
    );
  }

  testWidgets('ukuran pil sama dengan chip Revenue', (tester) async {
    await pumpChip(tester, active: false, dark: false);

    final box = chipBox(tester);
    expect(
      box.padding,
      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    );
    expect(
      box.decoration,
      isA<BoxDecoration>().having(
        (d) => d.borderRadius,
        'borderRadius',
        BorderRadius.circular(8),
      ),
    );
    expect(chipMaterial(tester).borderRadius, BorderRadius.circular(8));

    final label = tester.widget<Text>(find.text('Hari Ini'));
    expect(label.style?.fontSize, 11);
    expect(label.style?.fontWeight, FontWeight.w700);
  });

  testWidgets('pil terang memakai isian abu dan teks sekunder', (tester) async {
    await pumpChip(tester, active: false, dark: false);

    expect(chipMaterial(tester).color, const Color(0xFFF3F4F6));
    expect(
      tester.widget<Text>(find.text('Hari Ini')).style?.color,
      AppColors.textSecondary,
    );
  });

  testWidgets('pil terang aktif memakai amber gelap yang kontras', (
    tester,
  ) async {
    await pumpChip(tester, active: true, dark: false);

    expect(
      chipMaterial(tester).color,
      AppColors.reserve.withValues(alpha: 0.16),
    );
    expect(
      tester.widget<Text>(find.text('Hari Ini')).style?.color,
      AppColors.warning,
    );
  });

  testWidgets('pil gelap aktif tetap memakai amber terang', (tester) async {
    await pumpChip(tester, active: true, dark: true);

    expect(
      chipMaterial(tester).color,
      AppColors.reserve.withValues(alpha: 0.16),
    );
    expect(
      tester.widget<Text>(find.text('Hari Ini')).style?.color,
      AppColors.reserve,
    );
  });
}
