import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const posBg = Color(0xFF1E1E24);
  static const posCartBg = Color(0xFF25252D);
  static const posCardBg = Color(0xFF2C2C35);
  static const posDivider = Color(0xFF3A3A45);
  static const bg = Color(0xFFF5F0E8);
  static const surface = Colors.white;
  static const primary = Color(0xFF552CB7);
  static const accent = Color(0xFFFBC02D);
  static const reserve = Color(0xFFFBC02D);
  static const reserveSurface = Color(0xFF1A1A1A);
  static const reserveOutline = Color(0xFFF5F5F5);
  static const danger = Color(0xFFFD5A46);
  static const success = Color(0xFF00995E);
  static const grab = Color(0xFF2DB34A);
  // Varian gelap untuk latar dengan teks putih. grab murni hanya 2,7:1 terhadap
  // putih dan gagal WCAG AA; warna ini 5,4:1.
  static const grabDeep = Color(0xFF1E7A38);
  // Untuk teks peringatan di latar terang. 6,4:1 terhadap putih.
  static const warning = Color(0xFF8A5200);
  // Teks error di latar terang. danger murni hanya 3,1:1 terhadap putih dan
  // gagal WCAG AA untuk teks kecil; warna ini 5,4:1.
  static const dangerInk = Color(0xFFC0392B);
  // Aksen brand untuk latar terang (teks, ikon, border). Selaras amber POS,
  // versi gelap agar tetap 6,4:1 di atas putih dan lolos WCAG AA.
  static const brandInk = warning;
  // Varian yang sama untuk latar gelap (panel cart). warning di atas posCartBg
  // hanya 2,4:1; warna ini 8,8:1.
  static const warningOnDark = Color(0xFFFFB84D);
  // Nominal di atas kartu gelap POS. success hanya 3,8:1 di posCardBg; warna
  // ini 7,9:1.
  static const successOnDark = Color(0xFF4ADE80);
  // danger hanya 4,4:1 di posCardBg; warna ini 5,4:1.
  static const dangerOnDark = Color(0xFFFF7A66);
  // Latar SnackBar hijau berteks putih. success hanya 3,7:1 dengan putih;
  // warna ini 5,4:1.
  static const successDeep = Color(0xFF1E7A38);
  // Latar SnackBar merah berteks putih. danger hanya 3,1:1 dengan putih;
  // warna ini 6,5:1.
  static const dangerDeep = Color(0xFFB3261E);
  static const textPrimary = Color(0xFF1A1A2E);
  static const textSecondary = Color(0xFF6B7280);
  static const border = Color(0xFFE5E7EB);
  static const darkBg = Color(0xFF121212);
  static const darkSurface = Color(0xFF1E1E2E);
}

class AppTheme {
  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.light,
      ),
      textTheme: GoogleFonts.interTextTheme().apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      scaffoldBackgroundColor: AppColors.posBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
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
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }
}
