import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/theme.dart';
import '../services/category_service.dart';

/// Dialog satu field untuk membuat label kategori baru.
///
/// Kategori di app ini hanya label pada produk, jadi dialog sengaja sesederhana
/// mungkin: satu nama, satu pratinjau chip, tanpa pengaturan lain. Mengembalikan
/// nama yang sudah dinormalisasi, atau `null` kalau dibatalkan.
class NewCategoryDialog extends StatefulWidget {
  const NewCategoryDialog({super.key, required this.existing});

  /// Semua kategori yang sudah dikenal, untuk mencegah duplikat.
  final List<String> existing;

  static Future<String?> show(
    BuildContext context, {
    required List<String> existing,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => NewCategoryDialog(existing: existing),
    );
  }

  @override
  State<NewCategoryDialog> createState() => _NewCategoryDialogState();
}

class _NewCategoryDialogState extends State<NewCategoryDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _name => CategoryService.normalize(_controller.text);

  bool get _isDuplicate => widget.existing.contains(_name);

  bool get _canSave => _name.isNotEmpty && !_isDuplicate;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text(
        'Kategori baru',
        style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                LengthLimitingTextInputFormatter(CategoryService.maxLength),
              ],
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                if (_canSave) Navigator.pop(context, _name);
              },
              decoration: InputDecoration(
                labelText: 'Nama kategori',
                hintText: 'Contoh: DESSERT',
                helperText: 'Dipakai untuk mengelompokkan produk di POS',
                helperMaxLines: 2,
                isDense: true,
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: AppColors.brandInk,
                    width: 2,
                  ),
                ),
              ),
              style: GoogleFonts.inter(fontSize: 13),
            ),
            const SizedBox(height: 14),
            Text(
              'Pratinjau chip',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _name.isEmpty
                    ? const Color(0xFFF3F4F6)
                    : AppColors.reserve,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                _name.isEmpty ? 'KATEGORI' : _name,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: _name.isEmpty
                      ? AppColors.textSecondary
                      : Colors.black,
                ),
              ),
            ),
            if (_isDuplicate) ...[
              const SizedBox(height: 10),
              Text(
                'Kategori "$_name" sudah ada.',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.dangerInk,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Batal',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: _canSave ? () => Navigator.pop(context, _name) : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.reserve,
            foregroundColor: Colors.black,
          ),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
