import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/cart_item.dart';
import '../services/note_template_service.dart';

/// Memori template catatan perangkat. Nilai awal dari disk, bertambah setelah
/// order berhasil.
final noteTemplateProvider =
    NotifierProvider<NoteTemplateNotifier, List<NoteTemplate>>(
      NoteTemplateNotifier.new,
    );

/// Enam template teratas untuk chip di dialog catatan.
final noteSuggestionsProvider = Provider<List<NoteTemplate>>((ref) {
  final templates = ref.watch(noteTemplateProvider);
  return NoteTemplateService.sorted(
    templates,
    limit: NoteTemplateService.maxSuggestions,
  );
});

class NoteTemplateNotifier extends Notifier<List<NoteTemplate>> {
  @override
  List<NoteTemplate> build() => NoteTemplateService.templates;

  Future<void> recordFromCart(List<CartItem> items) async {
    try {
      final updated = await NoteTemplateService.recordAll(
        items.map((item) => item.note),
      );
      state = updated;
    } catch (_) {
      // Memori template tidak boleh menggagalkan transaksi yang sudah sukses.
    }
  }

  Future<void> remove(String text) async {
    final updated = await NoteTemplateService.remove(text);
    state = updated;
  }
}
