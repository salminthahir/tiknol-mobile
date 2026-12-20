import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme.dart';
import '../../models/cart_item.dart';
import '../../providers/note_template_provider.dart';
import '../../services/note_template_service.dart';

/// Dialog catatan singkat untuk satu baris item di keranjang POS.
///
/// Menampilkan chip frasa yang sering dipakai bila memori template sudah
/// terisi. Mengembalikan teks yang diketik (boleh kosong untuk menghapus
/// catatan), atau `null` bila kasir membatalkan.
class ItemNoteDialog extends ConsumerStatefulWidget {
  final String productName;
  final String? initialNote;

  const ItemNoteDialog({
    super.key,
    required this.productName,
    this.initialNote,
  });

  static Future<String?> show(
    BuildContext context, {
    required String productName,
    String? initialNote,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) =>
          ItemNoteDialog(productName: productName, initialNote: initialNote),
    );
  }

  @override
  ConsumerState<ItemNoteDialog> createState() => _ItemNoteDialogState();
}

class _ItemNoteDialogState extends ConsumerState<ItemNoteDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialNote ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _applyTemplate(NoteTemplate template) {
    _controller.value = TextEditingValue(
      text: template.text,
      selection: TextSelection.collapsed(offset: template.text.length),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final suggestions = ref.watch(noteSuggestionsProvider);
    final current = CartItem.normalizeNote(_controller.text);

    return AlertDialog(
      backgroundColor: AppColors.posCartBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Catatan Item',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            widget.productName,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.white70,
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (suggestions.isNotEmpty) ...[
                Text(
                  'Sering dipakai',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final template in suggestions)
                      _TemplateChip(
                        template: template,
                        selected:
                            current != null &&
                            current.toLowerCase() ==
                                template.text.toLowerCase(),
                        onTap: () => _applyTemplate(template),
                        onLongPress: () => ref
                            .read(noteTemplateProvider.notifier)
                            .remove(template.text),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _controller,
                autofocus: true,
                maxLength: 120,
                maxLines: 2,
                minLines: 1,
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                onSubmitted: (value) => Navigator.pop(context, value),
                style: const TextStyle(fontSize: 14, color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Contoh: less ice, tanpa gula',
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: Colors.white54,
                  ),
                  counterStyle: const TextStyle(
                    fontSize: 11,
                    color: Colors.white54,
                  ),
                  filled: true,
                  fillColor: AppColors.posBg,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.posDivider),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.posDivider),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                      color: AppColors.reserve,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Batal',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w700,
              color: Colors.white70,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.reserve,
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text(
            'Simpan',
            style: GoogleFonts.spaceMono(fontWeight: FontWeight.w900),
          ),
        ),
      ],
    );
  }
}

class _TemplateChip extends StatelessWidget {
  final NoteTemplate template;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _TemplateChip({
    required this.template,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.reserve : AppColors.posCardBg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? AppColors.reserve : AppColors.posDivider,
            ),
          ),
          child: Text(
            template.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.black : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
