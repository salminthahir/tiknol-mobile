import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/cart_item.dart';

/// Satu frasa catatan yang pernah dipakai di order sukses.
class NoteTemplate {
  final String text;
  final int count;
  final DateTime lastUsedAt;

  const NoteTemplate({
    required this.text,
    required this.count,
    required this.lastUsedAt,
  });

  Map<String, dynamic> toJson() => {
    'text': text,
    'count': count,
    'lastUsedAt': lastUsedAt.millisecondsSinceEpoch,
  };

  static NoteTemplate? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final textRaw = raw['text'];
    if (textRaw is! String) return null;
    final text = CartItem.normalizeNote(textRaw);
    if (text == null) return null;
    final countRaw = raw['count'];
    final count = countRaw is int && countRaw > 0 ? countRaw : 1;
    final tsRaw = raw['lastUsedAt'];
    final ts = tsRaw is num ? tsRaw.toInt() : 0;
    return NoteTemplate(
      text: text,
      count: count,
      lastUsedAt: DateTime.fromMillisecondsSinceEpoch(ts),
    );
  }
}

/// Memori template catatan per perangkat.
///
/// Mulai kosong, lalu tumbuh dari catatan pada order yang berhasil. [load]
/// dipanggil sekali saat startup supaya dialog catatan bisa membaca
/// [templates] tanpa menunggu.
class NoteTemplateService {
  static const _key = 'item_note_templates_v1';
  static const maxEntries = 50;
  static const maxSuggestions = 6;

  static List<NoteTemplate> _cached = const [];

  static List<NoteTemplate> get templates => _cached;

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _cached = _decode(prefs.getString(_key));
  }

  /// Urutkan frekuensi tertinggi lalu pemakaian terakhir.
  static List<NoteTemplate> sorted(List<NoteTemplate> templates, {int? limit}) {
    final result = [...templates]
      ..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        if (byCount != 0) return byCount;
        return b.lastUsedAt.compareTo(a.lastUsedAt);
      });
    return limit == null ? result : result.take(limit).toList();
  }

  static List<NoteTemplate> suggestions({int limit = maxSuggestions}) {
    return sorted(_cached, limit: limit);
  }

  /// Catat catatan dari satu order sukses. Duplikat dalam panggilan yang sama
  /// (beda kapitalisasi sekalipun) dihitung satu kali.
  static Future<List<NoteTemplate>> recordAll(Iterable<String?> notes) async {
    final seen = <String>{};
    final unique = <String>[];
    for (final raw in notes) {
      final normalized = CartItem.normalizeNote(raw);
      if (normalized == null) continue;
      if (seen.add(normalized.toLowerCase())) unique.add(normalized);
    }
    if (unique.isEmpty) return _cached;

    final now = DateTime.now();
    final byKey = <String, NoteTemplate>{
      for (final template in _cached) template.text.toLowerCase(): template,
    };
    for (final text in unique) {
      final key = text.toLowerCase();
      final existing = byKey[key];
      byKey[key] = NoteTemplate(
        text: text,
        count: (existing?.count ?? 0) + 1,
        lastUsedAt: now,
      );
    }

    var next = byKey.values.toList();
    if (next.length > maxEntries) {
      // Entri terlemah dibuang lebih dulu.
      next.sort((a, b) {
        final byCount = a.count.compareTo(b.count);
        if (byCount != 0) return byCount;
        return a.lastUsedAt.compareTo(b.lastUsedAt);
      });
      next = next.sublist(next.length - maxEntries);
    }
    await _save(sorted(next));
    return _cached;
  }

  static Future<List<NoteTemplate>> remove(String text) async {
    final normalized = CartItem.normalizeNote(text);
    if (normalized == null) return _cached;
    final key = normalized.toLowerCase();
    final next = _cached
        .where((template) => template.text.toLowerCase() != key)
        .toList();
    if (next.length == _cached.length) return _cached;
    await _save(next);
    return _cached;
  }

  static Future<void> _save(List<NoteTemplate> templates) async {
    _cached = List.unmodifiable(templates);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(templates.map((template) => template.toJson()).toList()),
    );
  }

  static List<NoteTemplate> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final result = <NoteTemplate>[];
      final seen = <String>{};
      for (final entry in decoded) {
        final template = NoteTemplate.fromJson(entry);
        if (template == null) continue;
        if (seen.add(template.text.toLowerCase())) result.add(template);
      }
      return List.unmodifiable(result);
    } catch (_) {
      return const [];
    }
  }
}
