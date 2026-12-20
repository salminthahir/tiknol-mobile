import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/theme.dart';
import '../../models/cash_ledger_entry.dart';
import '../../providers/shift_provider.dart';

class ManualCashEntryDialog extends ConsumerStatefulWidget {
  const ManualCashEntryDialog({super.key});

  @override
  ConsumerState<ManualCashEntryDialog> createState() =>
      _ManualCashEntryDialogState();
}

class _ManualCashEntryDialogState extends ConsumerState<ManualCashEntryDialog> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  CashLedgerType _selectedType = CashLedgerType.cashOut;
  ExpenseCategory _category = ExpenseCategory.bahanBaku;
  bool _isLoading = false;

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  int get _amount =>
      int.tryParse(_amountController.text.replaceAll(',', '')) ?? 0;

  Future<bool> _confirmExceedsCash(int expectedCash) async {
    if (_selectedType != CashLedgerType.cashOut || _amount <= expectedCash) {
      return true;
    }
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.posCartBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Pengeluaran Melebihi Kas',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            color: Colors.white,
          ),
        ),
        content: Text(
          'Kas sistem saat ini Rp ${NumberFormat('#,###', 'id').format(expectedCash)}, '
          'sedangkan pengeluaran Rp ${NumberFormat('#,###', 'id').format(_amount)}. '
          'Data tetap disimpan, tetapi periksa kembali catatan kas.',
          style: GoogleFonts.inter(fontSize: 12, color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(
              foregroundColor: Colors.white70,
              textStyle: GoogleFonts.inter(fontWeight: FontWeight.w700),
            ),
            child: const Text('Periksa Lagi'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.reserve,
              foregroundColor: Colors.black,
              textStyle: GoogleFonts.inter(fontWeight: FontWeight.w800),
            ),
            child: const Text('Tetap Simpan'),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _submit() async {
    if (_amount <= 0 || _noteController.text.trim().isEmpty) return;

    final expectedCash = ref.read(shiftProvider).expectedCash;
    final proceed = await _confirmExceedsCash(expectedCash);
    if (!proceed) return;

    setState(() => _isLoading = true);
    final entry = await ref
        .read(shiftProvider.notifier)
        .recordManualCash(
          type: _selectedType,
          amount: _amount,
          note: _noteController.text.trim(),
          category: _selectedType == CashLedgerType.cashOut ? _category : null,
        );
    setState(() => _isLoading = false);

    if (!mounted) return;
    if (entry != null) {
      Navigator.pop(context, true);
      final isWarning = entry.warning != null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isWarning
                ? entry.warning!
                : 'Kas berhasil dicatat: ${entry.typeLabel} Rp ${NumberFormat('#,###', 'id').format(_amount)}',
            style: GoogleFonts.inter(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          backgroundColor: isWarning
              ? AppColors.warning
              : AppColors.successDeep,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal mencatat kas. Pastikan shift aktif.',
            style: GoogleFonts.inter(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          backgroundColor: AppColors.dangerDeep,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = NumberFormat('#,###', 'id');
    final expectedCash = ref.watch(shiftProvider).expectedCash;
    final isCashOut = _selectedType == CashLedgerType.cashOut;
    final remaining = expectedCash - _amount;

    return AlertDialog(
      backgroundColor: AppColors.posCartBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const Icon(
            Icons.account_balance_wallet,
            color: AppColors.reserve,
            size: 22,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              'Catat Kas / Pengeluaran',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w900,
                fontSize: 18,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Jenis Transaksi',
              style: GoogleFonts.inter(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _typeChip(
                    label: 'Kas Keluar',
                    type: CashLedgerType.cashOut,
                    icon: Icons.arrow_upward,
                    color: AppColors.dangerOnDark,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _typeChip(
                    label: 'Kas Masuk',
                    type: CashLedgerType.cashInOther,
                    icon: Icons.arrow_downward,
                    color: AppColors.successOnDark,
                  ),
                ),
              ],
            ),
            if (isCashOut) ...[
              const SizedBox(height: 14),
              Text(
                'Kategori Pengeluaran',
                style: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: ExpenseCategory.values.map((cat) {
                  final selected = _category == cat;
                  return GestureDetector(
                    onTap: () => setState(() => _category = cat),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.reserve.withValues(alpha: 0.2)
                            : AppColors.posBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: selected
                              ? AppColors.reserve
                              : AppColors.posDivider,
                          width: selected ? 2 : 1,
                        ),
                      ),
                      child: Text(
                        cat.label,
                        style: GoogleFonts.inter(
                          color: selected ? AppColors.reserve : Colors.white54,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: GoogleFonts.inter(color: Colors.white, fontSize: 18),
              cursorColor: AppColors.reserve,
              decoration: InputDecoration(
                prefixText: 'Rp ',
                prefixStyle: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 18,
                ),
                filled: true,
                fillColor: AppColors.posBg,
                labelText: 'Nominal',
                labelStyle: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 13,
                ),
                hintText: 'Masukkan nominal',
                hintStyle: GoogleFonts.inter(
                  color: Colors.white54,
                  fontSize: 16,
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
                    width: 2,
                  ),
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (_amount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${isCashOut ? 'Kas Keluar' : 'Kas Masuk'}: Rp ${f.format(_amount)}',
                  style: GoogleFonts.inter(
                    color: isCashOut
                        ? AppColors.dangerOnDark
                        : AppColors.successOnDark,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (isCashOut) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.posBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.posDivider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kas sistem: Rp ${f.format(expectedCash)}',
                      style: GoogleFonts.inter(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Sisa setelah pengeluaran: Rp ${f.format(remaining)}',
                      style: GoogleFonts.inter(
                        color: remaining < 0
                            ? AppColors.dangerOnDark
                            : AppColors.successOnDark,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _noteController,
              maxLines: 2,
              style: GoogleFonts.inter(color: Colors.white),
              cursorColor: AppColors.reserve,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Catatan',
                labelStyle: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 13,
                ),
                hintText: 'Contoh: Galon + es batu',
                hintStyle: GoogleFonts.inter(
                  color: Colors.white54,
                  fontSize: 12,
                ),
                filled: true,
                fillColor: AppColors.posBg,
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
                    width: 2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text('Batal', style: GoogleFonts.inter(color: Colors.grey)),
        ),
        ElevatedButton(
          onPressed:
              _amount > 0 &&
                  _noteController.text.trim().isNotEmpty &&
                  !_isLoading
              ? _submit
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.reserve,
            foregroundColor: Colors.black,
            disabledBackgroundColor: AppColors.reserve.withValues(alpha: 0.3),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(
                  'Simpan',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w900),
                ),
        ),
      ],
    );
  }

  Widget _typeChip({
    required String label,
    required CashLedgerType type,
    required IconData icon,
    required Color color,
  }) {
    final isSelected = _selectedType == type;
    return GestureDetector(
      onTap: () => setState(() => _selectedType = type),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.2) : AppColors.posBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? color : AppColors.posDivider,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: isSelected ? color : Colors.white54),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: GoogleFonts.inter(
                  color: isSelected ? color : Colors.white54,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
