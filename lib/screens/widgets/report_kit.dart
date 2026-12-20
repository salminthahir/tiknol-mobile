import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme.dart';

/// Komponen bersama layar laporan bergaya gelap (Revenue, Shift).
///
/// Semua ukuran, warna, radius, dan padding di file ini adalah satu-satunya
/// sumber gaya untuk kedua layar. Kalau salah satu layar butuh variasi, ubah
/// di sini supaya Revenue dan Shift tetap bergerak bersama.
class ReportHeader extends StatelessWidget {
  final String title;
  final Widget subtitle;
  final VoidCallback onRefresh;

  /// Slot di bawah judul: pil filter (Revenue) atau TabBar (Shift).
  final Widget? bottom;

  const ReportHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onRefresh,
    this.bottom,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      decoration: const BoxDecoration(
        color: AppColors.posCardBg,
        border: Border(bottom: BorderSide(color: AppColors.posDivider)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.spaceMono(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    subtitle,
                  ],
                ),
              ),
              IconButton(
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh, color: Colors.white70),
                tooltip: 'Muat ulang',
              ),
            ],
          ),
          if (bottom != null) ...[const SizedBox(height: 10), bottom!],
        ],
      ),
    );
  }
}

/// Subjudul cabang di bawah judul header.
class ReportSubtitle extends StatelessWidget {
  final String text;

  const ReportSubtitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.inter(
        fontSize: 13,
        color: Colors.white70,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

/// TabBar di dalam [ReportHeader]. Gayanya dikunci di sini agar tab Shift
/// memakai bahasa visual yang sama dengan pil filter Revenue.
class ReportTabBar extends StatelessWidget {
  final TabController controller;
  final List<Widget> tabs;

  const ReportTabBar({super.key, required this.controller, required this.tabs});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: TabBar(
        controller: controller,
        indicatorColor: AppColors.reserve,
        dividerColor: Colors.transparent,
        labelColor: AppColors.reserve,
        unselectedLabelColor: Colors.white70,
        labelStyle: GoogleFonts.inter(
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
        unselectedLabelStyle: GoogleFonts.inter(
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        tabs: tabs,
      ),
    );
  }
}

/// Baris keterangan ringkas di atas isi laporan, mis. "Data 20 Des 2026".
class ReportMetaRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const ReportMetaRow({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: Colors.white54),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.inter(
              color: Colors.white70,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// Kartu permukaan standar: latar posCartBg, garis tepi posDivider, radius 12.
class ReportCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const ReportCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.posCartBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.posDivider),
      ),
      child: child,
    );
  }
}

/// Judul bagian di dalam daftar laporan.
class ReportSectionTitle extends StatelessWidget {
  final String title;

  const ReportSectionTitle(this.title, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: GoogleFonts.inter(
        color: Colors.white,
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

/// Kartu angka utama: label kecil, nominal SpaceMono besar, catatan opsional.
class MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool wide;
  final String? note;

  const MetricCard({
    super.key,
    required this.label,
    required this.value,
    required this.color,
    this.wide = false,
    this.note,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: wide ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.posCartBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.posDivider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: GoogleFonts.spaceMono(
                color: color,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (note != null) ...[
            const SizedBox(height: 4),
            Text(
              note!,
              style: GoogleFonts.inter(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Chip statistik pendukung: "Label: nilai" dalam satu kartu kecil.
class ReportStatChip extends StatelessWidget {
  final String label;
  final String value;

  const ReportStatChip({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.posCartBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.posDivider),
      ),
      child: Text(
        '$label: $value',
        style: GoogleFonts.inter(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Baris kartu dengan bilah warna di kiri sebagai penanda jenis (pemasukan,
/// pengeluaran, kategori) dan nilai opsional di kanan.
class ReportRowCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color color;
  final Widget? trailing;

  const ReportRowCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.color,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.posCartBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.posDivider),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 26,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      ),
    );
  }
}

/// Kotak kosong bergaris tepi dengan satu kalimat penjelas.
class ReportEmptyNote extends StatelessWidget {
  final String text;

  const ReportEmptyNote(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return ReportCard(
      child: Text(
        text,
        style: GoogleFonts.inter(color: Colors.white70, fontSize: 12),
      ),
    );
  }
}

/// Indikator muat untuk halaman dan bagian laporan.
class ReportLoading extends StatelessWidget {
  final EdgeInsetsGeometry padding;

  const ReportLoading({super.key, this.padding = EdgeInsets.zero});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: padding,
        child: const CircularProgressIndicator(
          color: AppColors.reserve,
          strokeWidth: 2,
        ),
      ),
    );
  }
}
