// test/widget/cart/cash_entry_test.dart
// Bagian uang diterima pada pembayaran cash: nominal lewat keypad, kembalian
// selalu tampil, dan chip memakai pecahan uang kertas terdekat.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:tiknol_reserve_mobile/screens/widgets/cart_panel.dart';
import 'package:tiknol_reserve_mobile/screens/widgets/numeric_keypad.dart';

void main() {
  final formatter = NumberFormat('#,###', 'id');

  Future<ValueNotifier<int>> pumpCashEntry(
    WidgetTester tester, {
    required int total,
    int initial = 0,
    ValueChanged<int>? onChanged,
  }) async {
    final received = ValueNotifier<int>(initial);
    addTearDown(received.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              child: CashEntrySection(
                total: total,
                formatter: formatter,
                received: received,
                onChanged: (value) {
                  received.value = value;
                  onChanged?.call(value);
                },
              ),
            ),
          ),
        ),
      ),
    );
    return received;
  }

  Finder keypadKey(String label) {
    return find.descendant(
      of: find.byType(NumericKeypad),
      matching: find.text(label),
    );
  }

  testWidgets('kembalian tampil nol saat uang pas', (tester) async {
    await pumpCashEntry(tester, total: 25000);

    await tester.tap(find.text('Uang Pas'));
    await tester.pumpAndSettle();

    expect(find.text('Kembalian'), findsOneWidget);
    expect(find.text('Rp 0'), findsWidgets);
    expect(find.text('Rp 25.000'), findsWidgets);
  });

  testWidgets('kekurangan ditandai Kurang, bukan kembalian negatif', (
    tester,
  ) async {
    await pumpCashEntry(tester, total: 25000, initial: 10000);

    expect(find.text('Kurang'), findsOneWidget);
    expect(find.text('Kembalian'), findsNothing);
    expect(find.text('Rp 15.000'), findsOneWidget);
  });

  testWidgets('keypad menambah nominal dan kembalian ikut naik', (
    tester,
  ) async {
    var received = 0;
    await pumpCashEntry(
      tester,
      total: 18000,
      onChanged: (value) => received = value,
    );

    await tester.tap(keypadKey('2'));
    await tester.tap(keypadKey('000'));
    await tester.pumpAndSettle();
    expect(received, 2000);

    await tester.tap(keypadKey('0'));
    await tester.pumpAndSettle();
    expect(received, 20000);

    expect(find.text('Kembalian'), findsOneWidget);
    expect(find.text('Rp 2.000'), findsWidgets);
  });

  testWidgets('chip memakai pecahan uang kertas terdekat di atas total', (
    tester,
  ) async {
    await pumpCashEntry(tester, total: 37500);

    expect(find.text('Uang Pas'), findsOneWidget);
    expect(find.text('50rb'), findsOneWidget);
    expect(find.text('100rb'), findsOneWidget);
  });

  testWidgets('total di atas 100rb tetap punya chip pembulatan 50rb', (
    tester,
  ) async {
    await pumpCashEntry(tester, total: 120000);

    expect(find.text('Uang Pas'), findsOneWidget);
    expect(find.text('150rb'), findsOneWidget);
    expect(find.text('200rb'), findsOneWidget);
  });

  testWidgets('tidak ada input teks, jadi keyboard sistem tidak muncul', (
    tester,
  ) async {
    await pumpCashEntry(tester, total: 25000);

    expect(find.byType(EditableText), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
  });
}
