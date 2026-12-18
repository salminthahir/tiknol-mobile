import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../core/date_picker_theme.dart';
import '../core/theme.dart';
import '../models/branch.dart';
import '../models/revenue.dart';
import '../providers/auth_provider.dart';
import '../providers/revenue_provider.dart';
import 'widgets/filter_chip.dart';

class RevenueScreen extends ConsumerStatefulWidget {
  const RevenueScreen({super.key});

  @override
  ConsumerState<RevenueScreen> createState() => _RevenueScreenState();
}

class _RevenueScreenState extends ConsumerState<RevenueScreen> {
  final _formatter = NumberFormat('#,###', 'id');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(revenueProvider.notifier).fetch();
    });
  }

  /// Memilih satu tanggal. Backend sudah memperlakukan start == end sebagai
  /// satu hari: grafik dipecah per jam dan seluruh transaksi hari itu dikirim.
  Future<void> _pickSingleDay() async {
    final state = ref.read(revenueProvider);
    final now = DateTime.now();
    final lastDate = DateTime(now.year, now.month, now.day);
    final initial = state.from.isAfter(lastDate) ? lastDate : state.from;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: lastDate,
      helpText: 'Pilih satu tanggal',
      cancelText: 'Batal',
      confirmText: 'Pilih',
      fieldLabelText: 'Tanggal',
      fieldHintText: 'hh/bb/tttt',
      errorFormatText: 'Format tanggal tidak dikenali',
      errorInvalidText: 'Tanggal di luar rentang yang tersedia',
      builder: (ctx, child) =>
          Theme(data: AppDatePickerTheme.dark(Theme.of(ctx)), child: child!),
    );
    if (picked != null) {
      await ref.read(revenueProvider.notifier).setRange(picked, picked);
    }
  }

  Future<void> _pickCustomRange() async {
    final state = ref.read(revenueProvider);
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: DateTimeRange(start: state.from, end: state.to),
      helpText: 'Pilih rentang tanggal',
      cancelText: 'Batal',
      saveText: 'Terapkan',
      confirmText: 'Terapkan',
      fieldStartLabelText: 'Dari',
      fieldEndLabelText: 'Sampai',
      fieldStartHintText: 'hh/bb/tttt',
      fieldEndHintText: 'hh/bb/tttt',
      errorFormatText: 'Format tanggal tidak dikenali',
      errorInvalidText: 'Tanggal di luar rentang yang tersedia',
      errorInvalidRangeText: 'Tanggal akhir lebih awal dari tanggal mulai',
      builder: (ctx, child) =>
          Theme(data: AppDatePickerTheme.dark(Theme.of(ctx)), child: child!),
    );
    if (range != null) {
      await ref.read(revenueProvider.notifier).setRange(range.start, range.end);
    }
  }

  void _setToday() {
    final now = DateTime.now();
    ref.read(revenueProvider.notifier).setRange(now, now);
  }

  void _setLast7Days() {
    final now = DateTime.now();
    ref
        .read(revenueProvider.notifier)
        .setRange(now.subtract(const Duration(days: 6)), now);
  }

  void _setThisMonth() {
    final now = DateTime.now();
    ref
        .read(revenueProvider.notifier)
        .setRange(DateTime(now.year, now.month, 1), now);
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Menentukan pil rentang mana yang sedang aktif. Tanpa ini kasir tidak punya
  /// penanda bahwa filter "Hari Ini" masih menyala setelah memilih Custom.
  String _activePreset(RevenueState state) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_sameDay(state.from, today) && _sameDay(state.to, today)) {
      return 'today';
    }
    if (_sameDay(state.from, today.subtract(const Duration(days: 6))) &&
        _sameDay(state.to, today)) {
      return '7d';
    }
    if (_sameDay(state.from, DateTime(now.year, now.month, 1)) &&
        _sameDay(state.to, today)) {
      return 'month';
    }
    if (_sameDay(state.from, state.to)) {
      return 'day';
    }
    return 'range';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(revenueProvider);
    final auth = ref.watch(authProvider);

    return Scaffold(
      backgroundColor: AppColors.posBg,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(state, auth),
            Expanded(
              child: state.isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    )
                  : state.error != null
                  ? _buildError(state)
                  : _buildBody(state),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(RevenueState state, AuthState auth) {
    final selectedBranch = state.branches.firstWhere(
      (b) => b.id == state.selectedBranchId,
      orElse: () => state.branches.isNotEmpty
          ? state.branches.first
          : _fallbackBranch(auth),
    );
    final showSwitcher = auth.isGlobalAccess && state.branches.isNotEmpty;
    final preset = _activePreset(state);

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
                      'Revenue',
                      style: GoogleFonts.spaceMono(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (showSwitcher)
                      DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: selectedBranch.id,
                          dropdownColor: AppColors.posCardBg,
                          icon: const Icon(
                            Icons.expand_more,
                            color: AppColors.reserve,
                            size: 18,
                          ),
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: AppColors.reserve,
                            fontWeight: FontWeight.w600,
                          ),
                          items: state.branches
                              .map(
                                (b) => DropdownMenuItem(
                                  value: b.id,
                                  child: Text(b.name),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              ref
                                  .read(revenueProvider.notifier)
                                  .setBranch(value);
                            }
                          },
                        ),
                      )
                    else
                      Text(
                        auth.branchName ?? 'Cabang',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: Colors.white70,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => ref.read(revenueProvider.notifier).refresh(),
                icon: const Icon(Icons.refresh, color: Colors.white70),
                tooltip: 'Muat ulang',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AppFilterChip(
                label: 'Hari Ini',
                onTap: _setToday,
                active: preset == 'today',
                dark: true,
              ),
              AppFilterChip(
                label: '7 Hari',
                onTap: _setLast7Days,
                active: preset == '7d',
                dark: true,
              ),
              AppFilterChip(
                label: 'Bulan Ini',
                onTap: _setThisMonth,
                active: preset == 'month',
                dark: true,
              ),
              AppFilterChip(
                label: 'Tanggal',
                onTap: _pickSingleDay,
                active: preset == 'day',
                dark: true,
              ),
              AppFilterChip(
                label: 'Rentang',
                onTap: _pickCustomRange,
                active: preset == 'range',
                dark: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  BranchOption _fallbackBranch(AuthState auth) {
    return BranchOption(
      id: auth.branchId ?? '',
      name: auth.branchName ?? 'Cabang',
    );
  }

  Widget _buildError(RevenueState state) {
    final isUnauthorized = state.error!.contains('401');
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: AppColors.danger, size: 40),
            const SizedBox(height: 12),
            Text(
              isUnauthorized
                  ? 'Sesi habis. Silakan login ulang.'
                  : 'Gagal memuat revenue.',
              style: GoogleFonts.inter(color: Colors.white, fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              state.error!,
              style: GoogleFonts.inter(color: Colors.white54, fontSize: 11),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => ref.read(revenueProvider.notifier).refresh(),
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(RevenueState state) {
    final data = state.data;
    if (data == null) {
      return const Center(
        child: Text('Belum ada data', style: TextStyle(color: Colors.white54)),
      );
    }
    final s = data.summary;
    final f = _formatter;
    final singleDay = _sameDay(state.from, state.to);
    final startLabel = DateFormat('dd MMM yyyy', 'id').format(state.from);
    final periodLabel = singleDay
        ? startLabel
        : '$startLabel – ${DateFormat('dd MMM yyyy', 'id').format(state.to)}';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            const Icon(Icons.event, size: 14, color: Colors.white54),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Data $periodLabel',
                style: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _metricCard(
                  'Uang Masuk',
                  'Rp ${f.format(s.netRevenue)}',
                  AppColors.successOnDark,
                  note: 'Sudah dipotong biaya pembayaran',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _metricCard(
                  'Pengeluaran',
                  'Rp ${f.format(s.totalExpense)}',
                  AppColors.dangerOnDark,
                  note: 'Dari catatan pengeluaran',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _metricCard(
          'Untung',
          'Rp ${f.format(s.netProfit)}',
          AppColors.reserve,
          wide: true,
          note: 'Uang masuk dikurangi pengeluaran',
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _smallStat('Penjualan', f.format(s.grossRevenue)),
            _smallStat('Biaya Pembayaran', f.format(s.totalFee)),
            _smallStat('Transaksi', '${s.totalOrders}'),
            _smallStat('Rata-rata / Transaksi', f.format(s.avgOrderValue.round())),
          ],
        ),
        const SizedBox(height: 18),
        _sectionTitle(singleDay ? 'Grafik Per Jam' : 'Grafik Harian'),
        const SizedBox(height: 8),
        _buildChart(data),
        if (!singleDay) ...[
          const SizedBox(height: 18),
          _sectionTitle('Rincian Per Hari'),
          const SizedBox(height: 4),
          Text(
            'Penjualan tiap tanggal. Biaya dan untung hanya dihitung untuk total periode.',
            style: GoogleFonts.inter(color: Colors.white70, fontSize: 11),
          ),
          const SizedBox(height: 8),
          _buildDailyBreakdown(data),
        ],
        const SizedBox(height: 18),
        _sectionTitle('Metode Pembayaran'),
        const SizedBox(height: 8),
        if (data.paymentMethods.isEmpty)
          _emptyText('Belum ada transaksi.')
        else
          ...data.paymentMethods.map(_paymentMethodCard),
        const SizedBox(height: 18),
        _sectionTitle('Rincian Pengeluaran'),
        const SizedBox(height: 8),
        if (data.expenses.entries.isEmpty)
          _emptyText('Tidak ada pengeluaran pada rentang ini.')
        else
          ...data.expenses.entries.map(
            (e) => _rowCard(
              '${e.categoryLabel} • Rp ${f.format(e.amount)}',
              [
                if (e.note != null && e.note!.isNotEmpty) e.note!,
                if (e.createdAt != null)
                  DateFormat('dd/MM HH:mm', 'id').format(e.createdAt!),
                if (e.cashierName != null) e.cashierName!,
              ].join(' • '),
              AppColors.danger,
            ),
          ),
        if (data.topProducts.isNotEmpty) ...[
          const SizedBox(height: 18),
          _sectionTitle('Produk Terlaris'),
          const SizedBox(height: 8),
          ...data.topProducts
              .take(5)
              .map(
                (p) => _rowCard(
                  p.name,
                  '${p.qty}x • Rp ${f.format(p.revenue)}',
                  AppColors.reserve,
                ),
              ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }

  String _dayLabel(RevenueChartPoint p) {
    final parsed = p.date != null ? DateTime.tryParse(p.date!) : null;
    if (parsed == null) return p.name;
    return DateFormat('EEE, dd MMM', 'id').format(parsed);
  }

  /// Rincian penjualan per tanggal, diambil dari chartData. Endpoint hanya
  /// memecah penjualan per hari; biaya, untung, dan jumlah transaksi tetap
  /// total periode, jadi angka itu tidak ditampilkan per baris agar tidak
  /// menebak.
  Widget _buildDailyBreakdown(RevenueData data) {
    final points = data.chartData;
    if (points.isEmpty) return _emptyText('Belum ada data harian.');

    final active = points.where((p) => p.value > 0).toList();
    if (active.isEmpty) {
      return _emptyText('Tidak ada transaksi pada rentang ini.');
    }

    final f = _formatter;
    final maxValue = active
        .map((p) => p.value)
        .fold<int>(0, (a, b) => b > a ? b : a);
    final emptyDays = points.length - active.length;

    return Column(
      children: [
        ...active.map((p) {
          final ratio = maxValue == 0 ? 0.0 : p.value / maxValue;
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.posCartBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.posDivider),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _dayLabel(p),
                        style: GoogleFonts.inter(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 3,
                          backgroundColor: AppColors.posBg,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.reserve,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Rp ${f.format(p.value)}',
                  style: GoogleFonts.spaceMono(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          );
        }),
        if (emptyDays > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '$emptyDays hari tanpa transaksi tidak ditampilkan.',
              style: GoogleFonts.inter(color: Colors.white54, fontSize: 11),
            ),
          ),
      ],
    );
  }

  Widget _buildChart(RevenueData data) {
    if (data.chartData.isEmpty) return _emptyText('Belum ada data grafik.');
    final maxValue = data.chartData
        .map((p) => p.value)
        .fold<int>(0, (prev, v) => v > prev ? v : prev);
    return Container(
      height: 150,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.posCartBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.posDivider),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: data.chartData.map((p) {
            final ratio = maxValue == 0 ? 0.0 : p.value / maxValue;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    width: 14,
                    height: 95,
                    alignment: Alignment.bottomCenter,
                    decoration: BoxDecoration(
                      color: AppColors.posBg,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Container(
                      width: 14,
                      height: (ratio * 91).clamp(3, 91).toDouble(),
                      decoration: BoxDecoration(
                        color: AppColors.reserve.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    p.name,
                    style: GoogleFonts.spaceMono(
                      fontSize: 10,
                      color: Colors.white54,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _metricCard(
    String label,
    String value,
    Color color, {
    bool wide = false,
    String? note,
  }) {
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
              note,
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

  Widget _smallStat(String label, String value) {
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

  /// Kartu metode pembayaran: nominal yang diterima (setelah biaya) jadi angka
  /// utama supaya mudah dicocokkan saat tutup buku. Total tagihan, biaya, dan
  /// jumlah transaksi jadi keterangan pendukung.
  Widget _paymentMethodCard(PaymentMethodStat p) {
    final f = _formatter;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.posCartBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.posDivider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${p.count} transaksi',
                      style: GoogleFonts.inter(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Rp ${f.format(p.net)}',
                    style: GoogleFonts.spaceMono(
                      color: AppColors.successOnDark,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'DITERIMA',
                    style: GoogleFonts.inter(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(height: 1, color: AppColors.posDivider),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              _paymentMeta('Total', 'Rp ${f.format(p.gross)}', Colors.white70),
              _paymentMeta(
                'Biaya',
                'Rp ${f.format(p.fee)}',
                p.fee > 0 ? AppColors.dangerOnDark : Colors.white70,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _paymentMeta(String label, String value, Color valueColor) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label ',
            style: GoogleFonts.inter(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          TextSpan(
            text: value,
            style: GoogleFonts.spaceMono(
              color: valueColor,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowCard(String title, String subtitle, Color color) {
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
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.inter(
        color: Colors.white,
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _emptyText(String text) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.posCartBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.posDivider),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(color: Colors.white70, fontSize: 12),
      ),
    );
  }
}
