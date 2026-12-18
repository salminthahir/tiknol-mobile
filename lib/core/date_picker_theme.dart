import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'theme.dart';

/// Tema pemilih rentang tanggal.
///
/// `showDateRangePicker` tidak mewarisi gaya layar pemanggil: dialognya memakai
/// `DatePickerThemeData` dari theme terdekat. Tanpa override, dialog muncul
/// putih keunguan di atas layar POS gelap dan memutus alur kerja kasir. Dua
/// builder di bawah menyiapkan versi gelap (POS) dan terang (riwayat).
class AppDatePickerTheme {
  const AppDatePickerTheme._();

  static const _radius = 16.0;

  /// Pemilih tanggal untuk layar bertema gelap (Revenue).
  static ThemeData dark(ThemeData base) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.reserve,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.reserve,
          onPrimary: Colors.black,
          surface: AppColors.posCartBg,
          onSurface: Colors.white,
          surfaceContainerHigh: AppColors.posCardBg,
          surfaceContainerHighest: AppColors.posCardBg,
          outline: AppColors.posDivider,
        );

    final dayForeground = WidgetStateProperty.resolveWith<Color>((states) {
      if (states.contains(WidgetState.selected)) return Colors.black;
      if (states.contains(WidgetState.disabled)) return Colors.white30;
      return Colors.white;
    });
    final dayBackground = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.selected)) return AppColors.reserve;
      return null;
    });
    final dayOverlay = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.pressed)) return Colors.white24;
      if (states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.focused)) {
        return Colors.white12;
      }
      return null;
    });

    return base.copyWith(
      colorScheme: scheme,
      textTheme: base.textTheme.apply(
        bodyColor: Colors.white,
        displayColor: Colors.white,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: AppColors.posCartBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_radius),
        ),
        headerBackgroundColor: AppColors.posBg,
        headerForegroundColor: Colors.white,
        headerHelpStyle: GoogleFonts.inter(fontSize: 12, color: Colors.white54),
        headerHeadlineStyle: GoogleFonts.inter(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
        weekdayStyle: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Colors.white54,
        ),
        dayStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
        dayForegroundColor: dayForeground,
        dayBackgroundColor: dayBackground,
        dayOverlayColor: dayOverlay,
        todayForegroundColor: WidgetStateProperty.all(AppColors.reserve),
        todayBorder: const BorderSide(color: AppColors.reserve, width: 1.5),
        yearForegroundColor: dayForeground,
        yearBackgroundColor: dayBackground,
        yearShape: WidgetStateProperty.all(
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
        ),
        dividerColor: AppColors.posDivider,
        rangePickerBackgroundColor: AppColors.posCartBg,
        rangePickerSurfaceTintColor: Colors.transparent,
        rangePickerShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_radius),
        ),
        rangePickerHeaderBackgroundColor: AppColors.posBg,
        rangePickerHeaderForegroundColor: Colors.white,
        rangePickerHeaderHelpStyle: GoogleFonts.inter(
          fontSize: 12,
          color: Colors.white54,
        ),
        rangePickerHeaderHeadlineStyle: GoogleFonts.inter(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
        rangeSelectionBackgroundColor: AppColors.reserve.withValues(
          alpha: 0.22,
        ),
        rangeSelectionOverlayColor: dayOverlay,
        cancelButtonStyle: TextButton.styleFrom(
          foregroundColor: Colors.white70,
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
        confirmButtonStyle: TextButton.styleFrom(
          foregroundColor: AppColors.reserve,
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w800),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppColors.posBg,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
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
            borderSide: const BorderSide(color: AppColors.reserve, width: 2),
          ),
          labelStyle: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
          hintStyle: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
        ),
      ),
    );
  }

  /// Pemilih tanggal untuk layar bertema terang (Riwayat).
  ///
  /// Skema ungu bawaan `fromSeed` membuat dialog berwarna lavender. Di sini
  /// permukaannya dipaksa putih dengan aksen ungu hanya untuk hari terpilih.
  static ThemeData light(ThemeData base) {
    final dayForeground = WidgetStateProperty.resolveWith<Color>((states) {
      if (states.contains(WidgetState.selected)) return Colors.white;
      if (states.contains(WidgetState.disabled)) return Colors.black26;
      return AppColors.textPrimary;
    });
    final dayBackground = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.selected)) return AppColors.primary;
      return null;
    });
    final dayOverlay = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.pressed)) return Colors.black12;
      if (states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.focused)) {
        return Colors.black.withValues(alpha: 0.06);
      }
      return null;
    });

    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.primary,
        onPrimary: Colors.white,
        surface: Colors.white,
        onSurface: AppColors.textPrimary,
        surfaceContainerHigh: Colors.white,
        surfaceContainerHighest: Colors.white,
        outline: AppColors.border,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_radius),
        ),
        headerBackgroundColor: AppColors.primary,
        headerForegroundColor: Colors.white,
        headerHelpStyle: GoogleFonts.inter(fontSize: 12, color: Colors.white70),
        headerHeadlineStyle: GoogleFonts.inter(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
        weekdayStyle: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
        dayStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
        dayForegroundColor: dayForeground,
        dayBackgroundColor: dayBackground,
        dayOverlayColor: dayOverlay,
        todayForegroundColor: WidgetStateProperty.all(AppColors.primary),
        todayBorder: const BorderSide(color: AppColors.primary, width: 1.5),
        yearForegroundColor: dayForeground,
        yearBackgroundColor: dayBackground,
        yearShape: WidgetStateProperty.all(
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
        ),
        dividerColor: AppColors.border,
        rangePickerBackgroundColor: Colors.white,
        rangePickerSurfaceTintColor: Colors.transparent,
        rangePickerShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_radius),
        ),
        rangePickerHeaderBackgroundColor: AppColors.primary,
        rangePickerHeaderForegroundColor: Colors.white,
        rangePickerHeaderHelpStyle: GoogleFonts.inter(
          fontSize: 12,
          color: Colors.white70,
        ),
        rangePickerHeaderHeadlineStyle: GoogleFonts.inter(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
        rangeSelectionBackgroundColor: AppColors.primary.withValues(
          alpha: 0.12,
        ),
        rangeSelectionOverlayColor: dayOverlay,
        cancelButtonStyle: TextButton.styleFrom(
          foregroundColor: AppColors.textSecondary,
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
        confirmButtonStyle: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w800),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF8F9FA),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.primary, width: 2),
          ),
          labelStyle: GoogleFonts.inter(
            color: AppColors.textSecondary,
            fontSize: 12,
          ),
          hintStyle: GoogleFonts.inter(
            color: AppColors.textSecondary,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
