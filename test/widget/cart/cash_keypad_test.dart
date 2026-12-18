// test/widget/cart/cash_keypad_test.dart
// Memastikan keypad nominal cash berperilaku seperti kalkulator: tambah digit,
// tombol 000, hapus satu digit, dan tekan lama untuk reset.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/screens/widgets/numeric_keypad.dart';

void main() {
  Future<void> pumpKeypad(
    WidgetTester tester, {
    required int initial,
    required ValueChanged<int> onChanged,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return SizedBox(
                width: 360,
                child: NumericKeypad(
                  value: initial,
                  onChanged: (value) {
                    setState(() => initial = value);
                    onChanged(value);
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  testWidgets('angka dan 000 tersusun jadi nominal', (tester) async {
    var value = 0;
    await pumpKeypad(tester, initial: 0, onChanged: (v) => value = v);

    await tester.tap(find.text('5'));
    await tester.pump();
    await tester.tap(find.text('000'));
    await tester.pump();

    expect(value, 5000);
  });

  testWidgets('backspace menghapus satu digit', (tester) async {
    var value = 4500;
    await pumpKeypad(tester, initial: 4500, onChanged: (v) => value = v);

    await tester.tap(find.byIcon(Icons.backspace_outlined));
    await tester.pump();

    expect(value, 450);
  });

  testWidgets('tekan lama backspace mereset ke nol', (tester) async {
    var value = 125000;
    await pumpKeypad(tester, initial: 125000, onChanged: (v) => value = v);

    await tester.longPress(find.byIcon(Icons.backspace_outlined));
    await tester.pump();

    expect(value, 0);
  });

  testWidgets('digit dibatasi supaya nominal tidak meluber', (tester) async {
    var value = 123456789;
    await pumpKeypad(tester, initial: 123456789, onChanged: (v) => value = v);

    await tester.tap(find.text('9').last);
    await tester.pump();

    expect(value, 123456789);
  });

  testWidgets('keypad tidak memunculkan keyboard sistem', (tester) async {
    await pumpKeypad(tester, initial: 0, onChanged: (_) {});

    expect(find.byType(EditableText), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
  });
}
