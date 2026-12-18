import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme.dart';

/// Pil filter tanggal yang dipakai bersama layar Revenue (gelap) dan Riwayat
/// (terang). Ukuran dan bentuknya sengaja satu sumber: radius 8, padding 12/7,
/// teks 11 w700, aktif ditandai tint amber 16% plus border amber.
///
/// Warna teks aktif dibedakan per tema. Amber terang (#FBC02D) hanya sekitar
/// 1,9:1 di latar putih, sedangkan #8A5200 mencapai 5,9:1 sehingga tetap lolos
/// WCAG AA di layar Riwayat.
class AppFilterChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  final bool dark;

  const AppFilterChip({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.dark = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color background;
    final Color border;
    final Color textColor;

    if (active) {
      background = AppColors.reserve.withValues(alpha: 0.16);
      border = AppColors.reserve;
      textColor = dark ? AppColors.reserve : AppColors.warning;
    } else if (dark) {
      background = AppColors.posCartBg;
      border = AppColors.posDivider;
      textColor = Colors.white70;
    } else {
      background = const Color(0xFFF3F4F6);
      border = AppColors.border;
      textColor = AppColors.textSecondary;
    }

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: border),
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ),
      ),
    );
  }
}
