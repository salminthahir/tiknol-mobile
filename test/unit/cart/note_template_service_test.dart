// test/unit/cart/note_template_service_test.dart
// Memori template catatan mulai kosong, tumbuh dari pemakaian, dan tahan
// restart aplikasi.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiknol_reserve_mobile/services/note_template_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const key = 'item_note_templates_v1';

  Future<void> reset([Map<String, Object> values = const {}]) async {
    SharedPreferences.setMockInitialValues(values);
    await NoteTemplateService.load();
  }

  test('memori awal kosong', () async {
    await reset();

    expect(NoteTemplateService.templates, isEmpty);
    expect(NoteTemplateService.suggestions(), isEmpty);
  });

  test('recordAll menambah entri baru dengan count 1', () async {
    await reset();

    await NoteTemplateService.recordAll(['less ice']);

    final template = NoteTemplateService.templates.single;
    expect(template.text, 'less ice');
    expect(template.count, 1);
  });

  test('pemakaian ulang menaikkan count dan lastUsedAt', () async {
    await reset();

    await NoteTemplateService.recordAll(['less ice']);
    final first = NoteTemplateService.templates.single.lastUsedAt;
    await Future<void>.delayed(const Duration(milliseconds: 2));
    await NoteTemplateService.recordAll(['less ice']);

    final template = NoteTemplateService.templates.single;
    expect(template.count, 2);
    expect(template.lastUsedAt.isAfter(first), isTrue);
  });

  test('beda kapitalisasi digabung dan memakai ejaan terakhir', () async {
    await reset();

    await NoteTemplateService.recordAll(['Less Ice']);
    await NoteTemplateService.recordAll(['less ice']);

    final template = NoteTemplateService.templates.single;
    expect(template.text, 'less ice');
    expect(template.count, 2);
  });

  test('catatan kosong diabaikan', () async {
    await reset();

    await NoteTemplateService.recordAll([null, '', '   ', '\n']);

    expect(NoteTemplateService.templates, isEmpty);
  });

  test('duplikat dalam satu order dihitung sekali', () async {
    await reset();

    await NoteTemplateService.recordAll(['less ice', 'Less Ice']);

    expect(NoteTemplateService.templates.single.count, 1);
  });

  test('suggestions mengurutkan frekuensi lalu pemakaian terakhir', () async {
    await reset({
      key: jsonEncode([
        {'text': 'jarang', 'count': 1, 'lastUsedAt': 3000},
        {'text': 'sering', 'count': 5, 'lastUsedAt': 1000},
        {'text': 'sedang', 'count': 2, 'lastUsedAt': 2000},
      ]),
    });

    final suggestions = NoteTemplateService.suggestions();
    expect(suggestions.map((t) => t.text).toList(), [
      'sering',
      'sedang',
      'jarang',
    ]);
  });

  test('suggestions dibatasi enam entri', () async {
    await reset({
      key: jsonEncode([
        for (var i = 0; i < 8; i++)
          {'text': 'catatan $i', 'count': 8 - i, 'lastUsedAt': 1000 + i},
      ]),
    });

    final suggestions = NoteTemplateService.suggestions();
    expect(suggestions.length, 6);
    expect(suggestions.first.text, 'catatan 0');
  });

  test('batas 50 entri membuang frekuensi terendah', () async {
    await reset({
      key: jsonEncode([
        for (var i = 0; i < 50; i++)
          {'text': 'lama $i', 'count': i + 1, 'lastUsedAt': 1000 + i},
      ]),
    });
    expect(NoteTemplateService.templates.length, 50);

    await NoteTemplateService.recordAll(['baru']);

    final templates = NoteTemplateService.templates;
    expect(templates.length, 50);
    expect(templates.any((t) => t.text == 'baru'), isTrue);
    expect(templates.any((t) => t.text == 'lama 0'), isFalse);
  });

  test('JSON rusak dianggap memori kosong', () async {
    await reset({key: 'bukan json'});

    expect(NoteTemplateService.templates, isEmpty);
  });

  test('remove menghapus entri tanpa peduli kapitalisasi', () async {
    await reset();
    await NoteTemplateService.recordAll(['less ice']);

    await NoteTemplateService.remove('LESS ICE');

    expect(NoteTemplateService.templates, isEmpty);
  });

  test('template tersimpan dan terbaca lagi setelah load', () async {
    await reset();
    await NoteTemplateService.recordAll(['less ice']);

    await NoteTemplateService.load();

    expect(NoteTemplateService.templates.single.text, 'less ice');
    expect(NoteTemplateService.templates.single.count, 1);
  });
}
