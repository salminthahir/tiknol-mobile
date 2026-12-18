// test/widget/product/new_category_dialog_test.dart
// Dialog nama kategori: satu field, simpan nonaktif selama nama kosong atau
// duplikat, dan hasilnya sudah dinormalisasi.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/core/theme.dart';
import 'package:tiknol_reserve_mobile/widgets/new_category_dialog.dart';

void main() {
  Future<String?> pumpDialog(
    WidgetTester tester, {
    List<String> existing = const ['COFFEE', 'SNACK'],
  }) async {
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await NewCategoryDialog.show(
                    context,
                    existing: existing,
                  );
                },
                child: const Text('buka'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
    return result;
  }

  Finder saveButton() => find.widgetWithText(ElevatedButton, 'Simpan');

  testWidgets('simpan nonaktif selama nama kosong', (tester) async {
    await pumpDialog(tester);

    final button = tester.widget<ElevatedButton>(saveButton());
    expect(button.onPressed, isNull);
  });

  testWidgets('nama duplikat ditolak dengan penjelasan', (tester) async {
    await pumpDialog(tester);

    await tester.enterText(find.byType(TextField), 'coffee');
    await tester.pump();

    expect(find.text('Kategori "COFFEE" sudah ada.'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(saveButton()).onPressed, isNull);
  });

  testWidgets('nama baru disimpan dalam huruf besar', (tester) async {
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await NewCategoryDialog.show(
                    context,
                    existing: const ['COFFEE'],
                  );
                },
                child: const Text('buka'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '  dessert  ');
    await tester.pump();
    await tester.tap(saveButton());
    await tester.pumpAndSettle();

    expect(result, 'DESSERT');
    expect(find.text('Kategori baru'), findsNothing);
  });
}
