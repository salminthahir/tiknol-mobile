// test/widget/cart/item_note_dialog_test.dart
// Chip catatan muncul dari memori template dan bisa diisi atau dihapus.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/providers/note_template_provider.dart';
import 'package:tiknol_reserve_mobile/screens/widgets/item_note_dialog.dart';
import 'package:tiknol_reserve_mobile/services/note_template_service.dart';

class _FakeNoteTemplateNotifier extends NoteTemplateNotifier {
  _FakeNoteTemplateNotifier(this.initial);

  final List<NoteTemplate> initial;

  @override
  List<NoteTemplate> build() => initial;

  @override
  Future<void> remove(String text) async {
    final key = text.toLowerCase();
    state = state
        .where((template) => template.text.toLowerCase() != key)
        .toList();
  }
}

void main() {
  Future<void> openDialog(
    WidgetTester tester,
    List<NoteTemplate> templates,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          noteTemplateProvider.overrideWith(
            () => _FakeNoteTemplateNotifier(templates),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () =>
                    ItemNoteDialog.show(context, productName: 'Americano'),
                child: const Text('buka'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
  }

  testWidgets('memori kosong tidak menampilkan bagian template', (
    tester,
  ) async {
    await openDialog(tester, const []);

    expect(find.text('Sering dipakai'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('chip tampil maksimal enam dan tap mengisi catatan', (
    tester,
  ) async {
    final templates = [
      for (var i = 0; i < 7; i++)
        NoteTemplate(
          text: 'catatan $i',
          count: 7 - i,
          lastUsedAt: DateTime.fromMillisecondsSinceEpoch(1000 + i),
        ),
    ];

    await openDialog(tester, templates);

    expect(find.text('Sering dipakai'), findsOneWidget);
    expect(find.text('catatan 0'), findsOneWidget);
    expect(find.text('catatan 5'), findsOneWidget);
    expect(find.text('catatan 6'), findsNothing);

    await tester.tap(find.text('catatan 0'));
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller?.text, 'catatan 0');
  });

  testWidgets('long-press chip menghapus template', (tester) async {
    await openDialog(tester, [
      NoteTemplate(
        text: 'less ice',
        count: 3,
        lastUsedAt: DateTime.fromMillisecondsSinceEpoch(1000),
      ),
      NoteTemplate(
        text: 'tanpa gula',
        count: 1,
        lastUsedAt: DateTime.fromMillisecondsSinceEpoch(2000),
      ),
    ]);

    expect(find.text('less ice'), findsOneWidget);

    await tester.longPress(find.text('less ice'));
    await tester.pumpAndSettle();

    expect(find.text('less ice'), findsNothing);
    expect(find.text('tanpa gula'), findsOneWidget);
  });
}
