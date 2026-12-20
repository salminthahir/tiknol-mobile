import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../core/theme.dart';
import '../providers/shift_provider.dart';
import '../providers/auth_provider.dart';
import '../services/shift_service.dart' as shift_svc;
import '../models/cash_ledger_entry.dart';
import '../models/shift.dart';
import 'widgets/denomination_input.dart';
import 'widgets/manual_cash_entry_dialog.dart';
import 'widgets/report_kit.dart';

class CloseShiftScreen extends ConsumerStatefulWidget {
  const CloseShiftScreen({super.key});

  @override
  ConsumerState<CloseShiftScreen> createState() => _CloseShiftScreenState();
}

class _CloseShiftScreenState extends ConsumerState<CloseShiftScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _visibleTab = 0;
  int _step = 1;
  int _expectedCash = 0;
  int _difference = 0;
  int _physicalCountStep1 = 0;
  final _notesController = TextEditingController();

  // Rekap data
  ShiftLedger? _ledger;
  bool _ledgerLoading = false;
  String? _ledgerError;

  // Summary data
  ShiftSummary? _summary;
  bool _summaryLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_onTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadLedger();
      _loadSummary();
    });
  }

  /// FAB catat pengeluaran hanya tampil di tab rekap, karena di tab tutup
  /// shift tombol itu akan menutupi CTA hitung fisik.
  void _onTabChanged() {
    if (_tabController.index == _visibleTab) return;
    setState(() => _visibleTab = _tabController.index);
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadLedger() async {
    final shiftState = ref.read(shiftProvider);
    if (!shiftState.hasActiveShift || shiftState.currentShift == null) return;
    setState(() {
      _ledgerLoading = true;
      _ledgerError = null;
    });
    try {
      final svc = ref.read(shift_svc.shiftServiceProvider);
      final ledger = await svc.getShiftLedger(shiftState.currentShift!.id);
      if (mounted) {
        setState(() {
          _ledger = ledger;
          _ledgerLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _ledgerError = e.toString();
          _ledgerLoading = false;
        });
      }
    }
  }

  Future<void> _loadSummary() async {
    final shiftState = ref.read(shiftProvider);
    if (!shiftState.hasActiveShift || shiftState.currentShift == null) return;
    setState(() {
      _summaryLoading = true;
    });
    try {
      final svc = ref.read(shift_svc.shiftServiceProvider);
      final summary = await svc.getShiftSummary(shiftState.currentShift!.id);
      if (mounted) {
        setState(() {
          _summary = summary;
          _summaryLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _summaryLoading = false;
        });
      }
    }
  }

  Future<void> _refreshAll() async {
    ref.read(shiftProvider.notifier).refreshExpectedCash();
    await _loadLedger();
    await _loadSummary();
  }

  Future<void> _submitStep1() async {
    final result = await ref
        .read(shiftProvider.notifier)
        .closeShift(physicalCount: _physicalCountStep1, step: 1);
    if (!mounted) return;
    final shiftError = ref.read(shiftProvider).error;
    if (shiftError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.message?.isNotEmpty == true
                ? result.message!
                : 'Gagal menghitung selisih shift. Coba lagi.',
          ),
          backgroundColor: AppColors.dangerDeep,
        ),
      );
      return;
    }
    setState(() {
      _step = 2;
      _expectedCash = result.expectedCash ?? 0;
      _difference = result.difference ?? 0;
    });
  }

  Future<void> _confirmClose() async {
    // Kirim ulang nilai hitung fisik ASLI dari step 1 (blind count), bukan
    // hasil rekonstruksi dari expectedCash + difference. Merekonstruksi nilai
    // ini berisiko menyimpan angka yang berbeda dari yang benar-benar
    // dihitung kasir di laci kas (mis. jika backend membulatkan difference).
    final physicalCount = _physicalCountStep1;
    final result = await ref
        .read(shiftProvider.notifier)
        .closeShift(
          physicalCount: physicalCount,
          step: 2,
          closingNotes: _notesController.text.isNotEmpty
              ? _notesController.text
              : null,
        );
    if (!mounted) return;
    final isFlagged = result.isFlagged ?? false;
    final diff = result.difference ?? 0;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.posCartBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              isFlagged ? Icons.warning_amber_rounded : Icons.check_circle,
              color: isFlagged ? AppColors.reserve : AppColors.successOnDark,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isFlagged ? 'Shift Ditutup (Selisih)' : 'Shift Ditutup',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isFlagged) ...[
              Text(
                'Selisih: Rp ${NumberFormat('#,###', 'id').format(diff.abs())}',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.reserve,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Shift ditutup dengan selisih melebihi toleransi. Manager perlu review.',
                style: GoogleFonts.inter(color: Colors.white70, fontSize: 13),
              ),
            ] else
              Text(
                'Shift berhasil ditutup tanpa selisih.',
                style: GoogleFonts.inter(color: Colors.white70, fontSize: 13),
              ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/pos');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.successDeep,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'OK',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shiftState = ref.watch(shiftProvider);
    final auth = ref.watch(authProvider);
    final f = NumberFormat('#,###', 'id');

    return Scaffold(
      backgroundColor: AppColors.posBg,
      body: SafeArea(
        child: Column(
          children: [
            ReportHeader(
              title: 'Shift',
              subtitle: ReportSubtitle(auth.branchName ?? 'Cabang'),
              onRefresh: _refreshAll,
              bottom: ReportTabBar(
                controller: _tabController,
                tabs: const [
                  Tab(text: 'Rekap Shift'),
                  Tab(text: 'Tutup Shift'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  // Tab 1: Rekap
                  _buildRekapTab(shiftState, auth, f),
                  // Tab 2: Tutup Shift
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: _step == 1
                          ? _buildStep1(f, shiftState)
                          : _buildStep2(f, shiftState),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: shiftState.hasActiveShift && _visibleTab == 0
          ? FloatingActionButton(
              onPressed: _openCashDialog,
              backgroundColor: AppColors.reserve,
              foregroundColor: Colors.black,
              tooltip: 'Catat pengeluaran',
              child: const Icon(Icons.add, size: 30),
            )
          : null,
    );
  }

  // ─────────────────────────────────────────────
  // Tab 1: Rekap Shift
  // ─────────────────────────────────────────────
  Widget _buildRekapTab(ShiftState shiftState, AuthState auth, NumberFormat f) {
    if (!shiftState.hasActiveShift) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: ReportEmptyNote('Tidak ada shift aktif.'),
      );
    }

    final shift = shiftState.currentShift!;
    final now = DateTime.now();
    final duration = now.difference(shift.startTime);
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;

    return RefreshIndicator(
      onRefresh: _refreshAll,
      color: AppColors.reserve,
      backgroundColor: AppColors.posCardBg,
      child: ListView(
        // Ruang bawah ekstra supaya FAB "+" tidak menutupi CTA terakhir.
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          ReportMetaRow(
            icon: Icons.schedule,
            text:
                '${auth.userName ?? 'Staff'} • Mulai ${DateFormat('HH:mm, dd MMM', 'id').format(shift.startTime)} • ${hours}j ${minutes}m',
          ),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: MetricCard(
                    label: 'Modal Awal',
                    value: 'Rp ${f.format(shift.startCash)}',
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MetricCard(
                    label: 'Expected Kas',
                    value: 'Rp ${f.format(shiftState.expectedCash)}',
                    color: AppColors.reserve,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          MetricCard(
            label: 'Kas Bersih',
            value: 'Rp ${f.format(shiftState.expectedCash - shift.startCash)}',
            color: AppColors.successOnDark,
            wide: true,
            note: 'Expected kas dikurangi modal awal',
          ),

          // Rekap transaksi (Gap 3)
          const SizedBox(height: 18),
          const ReportSectionTitle('Rekap Transaksi'),
          const SizedBox(height: 8),
          if (_summaryLoading)
            const ReportLoading(padding: EdgeInsets.all(16))
          else if (_summary == null)
            const ReportEmptyNote('Gagal memuat rekap transaksi.')
          else ...[
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: MetricCard(
                      label: 'Jumlah Transaksi',
                      value: '${_summary!.totalTransactions}',
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MetricCard(
                      label: 'Total Omzet',
                      value: 'Rp ${f.format(_summary!.totalOmzet)}',
                      color: AppColors.successOnDark,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: MetricCard(
                      label: 'Omzet Cash',
                      value: 'Rp ${f.format(_summary!.totalCash)}',
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MetricCard(
                      label: 'Omzet QRIS',
                      value: 'Rp ${f.format(_summary!.totalQris)}',
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            MetricCard(
              label: 'Omzet Grab / Online',
              value: 'Rp ${f.format(_summary!.totalGrab)}',
              color: Colors.white,
              wide: true,
            ),
            const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: MetricCard(
                      label: 'Pengeluaran',
                      value: 'Rp ${f.format(_summary!.totalExpense)}',
                      color: AppColors.dangerOnDark,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MetricCard(
                      label: 'Fee QRIS',
                      value: 'Rp ${f.format(_summary!.totalFee)}',
                      color: AppColors.dangerOnDark,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            MetricCard(
              label: 'Laba Shift',
              value: 'Rp ${f.format(_summary!.netProfit)}',
              color: AppColors.reserve,
              wide: true,
              note: 'Uang masuk dikurangi pengeluaran',
            ),
          ],

          // Ledger entries
          const SizedBox(height: 18),
          const ReportSectionTitle('Riwayat Kas'),
          const SizedBox(height: 8),

          if (_ledgerLoading)
            const ReportLoading(padding: EdgeInsets.all(24))
          else if (_ledgerError != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ReportEmptyNote('Gagal memuat riwayat kas.'),
                TextButton(
                  onPressed: _loadLedger,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.reserve,
                  ),
                  child: const Text('Coba lagi'),
                ),
              ],
            )
          else if (_ledger == null || _ledger!.entries.isEmpty)
            const ReportEmptyNote('Belum ada mutasi kas manual.')
          else
            ..._ledger!.entries.map((entry) {
              final isOut = entry.type == CashLedgerType.cashOut;
              final color = isOut
                  ? AppColors.dangerOnDark
                  : AppColors.successOnDark;
              return ReportRowCard(
                title: entry.note ?? entry.typeLabel,
                subtitle: [
                  DateFormat('HH:mm', 'id').format(entry.createdAt),
                  if (entry.displayCategory != null)
                    entry.displayCategory!.label,
                ].join(' • '),
                color: color,
                trailing: Text(
                  '${isOut ? '-' : '+'}Rp ${f.format(entry.amount)}',
                  style: GoogleFonts.spaceMono(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              );
            }),

          const SizedBox(height: 16),
          // CTA pindah ke tab tutup shift
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: () => _tabController.animateTo(1),
              icon: const Icon(Icons.logout, size: 16),
              label: Text(
                'Lanjut Tutup Shift',
                style: GoogleFonts.spaceMono(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.dangerOnDark,
                side: const BorderSide(color: AppColors.dangerOnDark),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openCashDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => const ManualCashEntryDialog(),
    );
    if (result == true) {
      ref.read(shiftProvider.notifier).refreshExpectedCash();
      _loadLedger();
      _loadSummary();
    }
  }

  // ─────────────────────────────────────────────
  // Tab 2: Step 1 — Hitung Fisik
  // ─────────────────────────────────────────────
  Widget _buildStep1(NumberFormat f, ShiftState shiftState) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ReportCard(
          child: Row(
            children: [
              Icon(Icons.info_outline, color: AppColors.reserve, size: 18),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Hitung fisik uang di laci kasir tanpa melihat sistem.',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const ReportSectionTitle('Hitung fisik kas Anda'),
        const SizedBox(height: 8),
        Expanded(
          child: ReportCard(
            padding: const EdgeInsets.all(14),
            child: SizedBox.expand(
              child: DenominationInput(
                onTotalChanged: (total) {
                  _physicalCountStep1 = total;
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: _submitStep1,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.reserve,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              'LIHAT SELISIH',
              style: GoogleFonts.spaceMono(
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────
  // Tab 2: Step 2 — Review & Konfirmasi
  // ─────────────────────────────────────────────
  Widget _buildStep2(NumberFormat f, ShiftState shiftState) {
    final isOver = _difference > 0;
    final isUnder = _difference < 0;
    final diffColor = isOver
        ? AppColors.successOnDark
        : isUnder
        ? AppColors.dangerOnDark
        : AppColors.reserve;

    return Column(
      children: [
        // Back button
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _step = 1),
            icon: const Icon(Icons.arrow_back, size: 16, color: Colors.white70),
            label: Text(
              'Hitung ulang',
              style: GoogleFonts.inter(color: Colors.white70, fontSize: 12),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: ReportCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                _reviewRow(
                  'Modal Awal',
                  f.format(shiftState.currentShift?.startCash ?? 0),
                ),
                const Divider(color: AppColors.posDivider),
                _reviewRow(
                  'Kas Sistem (Expected)',
                  f.format(_expectedCash),
                  color: Colors.white70,
                ),
                const Divider(color: AppColors.posDivider),
                _reviewRow(
                  'Kas Fisik (Hitung)',
                  f.format(_physicalCountStep1),
                  color: Colors.white70,
                ),
                const Divider(color: AppColors.posDivider, thickness: 1.5),
                _reviewRow(
                  'SELISIH',
                  f.format(_difference.abs()),
                  color: diffColor,
                  isBold: true,
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: diffColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isOver
                            ? Icons.arrow_upward
                            : isUnder
                            ? Icons.arrow_downward
                            : Icons.check_circle,
                        color: diffColor,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          isOver
                              ? 'Kas LEBIH ${f.format(_difference)} dari expected'
                              : isUnder
                              ? 'Kas KURANG ${f.format(_difference.abs())} dari expected'
                              : 'Kas SESUAI expected',
                          style: GoogleFonts.inter(
                            color: diffColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _notesController,
          maxLines: 2,
          style: GoogleFonts.inter(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Catatan penutupan (opsional)',
            hintStyle: GoogleFonts.inter(color: Colors.white70),
            filled: true,
            fillColor: AppColors.posCardBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.posDivider),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.posDivider),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.reserve),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: _confirmClose,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.dangerDeep,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              'KONFIRMASI TUTUP SHIFT',
              style: GoogleFonts.spaceMono(
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _reviewRow(
    String label,
    String value, {
    Color? color,
    bool isBold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              color: Colors.white70,
              fontSize: 13,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
          Text(
            'Rp $value',
            style: GoogleFonts.spaceMono(
              color: color ?? Colors.white,
              fontSize: 16,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
