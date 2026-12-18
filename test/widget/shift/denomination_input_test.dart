// Widget tests untuk DenominationInput (model tombol tap-to-count).
// Memastikan tap menambah total, tombol minus mengurangi, dan Reset mengosongkan.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/screens/widgets/denomination_input.dart';

void main() {
  Future<void> pumpInput(WidgetTester tester, ValueChanged<int> onTotal) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 520,
            child: DenominationInput(onTotalChanged: onTotal),
          ),
        ),
      ),
    );
  }

  testWidgets('tap 100.000 tiga kali menambah total menjadi 300.000',
      (tester) async {
    var total = -1;
    await pumpInput(tester, (value) => total = value);

    final button = find.byKey(const ValueKey('denom_100000'));
    for (var i = 0; i < 3; i++) {
      await tester.tap(button);
      await tester.pump();
    }

    expect(total, 300000);
    // Header dan subtotal kartu sama-sama menampilkan Rp 300.000.
    expect(find.text('Rp 300.000'), findsWidgets);
    expect(find.text('x3'), findsOneWidget);
  });

  testWidgets('tombol minus mengurangi satu dan Reset mengosongkan total',
      (tester) async {
    var total = -1;
    await pumpInput(tester, (value) => total = value);

    final button = find.byKey(const ValueKey('denom_50000'));
    await tester.tap(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    expect(total, 100000);

    await tester.tap(find.byKey(const ValueKey('denom_minus_50000')));
    await tester.pump();
    expect(total, 50000);

    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(total, 0);
    expect(find.text('x1'), findsNothing);
  });
}
