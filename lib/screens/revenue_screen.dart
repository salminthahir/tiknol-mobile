import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../core/theme.dart';
import '../models/branch.dart';
import '../models/revenue.dart';
import '../providers/auth_provider.dart';
import '../providers/revenue_provider.dart';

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

  Future<void> _pickCustomRange() async {
    final state = ref.read(revenueProvider);
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(start: state.from, end: state.to),
    );
    if (range != null) {
      await ref.read(revenueProvider.notifier).setRange(range.start, range.end);
    }
  }

  void _setToday() {
    final now = DateTime.now();
    ref
        .read(revenueProvider.notifier)
        .setRange(now, now);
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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(revenueProvider);
    final auth = ref.watch(authProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(state, auth),
            Expanded(
              child: state.isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.primary),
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
                      'Revenue Cabang',
                      style: GoogleFonts.spaceMono(
                        fontSize: 20,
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
                          icon: const Icon(Icons.expand_more,
                              color: AppColors.reserve, size: 18),
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.reserve,
                            fontWeight: FontWeight.w600,
                          ),
                          items: state.branches
                              .map((b) => DropdownMenuItem(
                                    value: b.id,
                                    child: Text(b.name),
                                  ))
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
                          fontSize: 12,
                          color: Colors.white70,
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
              _filterChip('Hari Ini', _setToday),
              _filterChip('7 Hari', _setLast7Days),
              _filterChip('Bulan Ini', _setThisMonth),
              _filterChip('Custom', _pickCustomRange),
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

  Widget _filterChip(String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.posBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.posDivider),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Colors.white70,
          ),
        ),
      ),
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
              style: GoogleFonts.inter(color: Colors.white38, fontSize: 11),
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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '${DateFormat('dd MMM yyyy', 'id').format(state.from)}'
          '${state.from != state.to ? ' – ${DateFormat('dd MMM yyyy', 'id').format(state.to)}' : ''}',
          style: GoogleFonts.inter(color: Colors.white54, fontSize: 11),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _metricCard(
                'Omzet Neto',
                'Rp ${f.format(s.netRevenue)}',
                AppColors.success,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _metricCard(
                'Pengeluaran',
                'Rp ${f.format(s.totalExpense)}',
                AppColors.danger,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _metricCard(
          'Laba Operasional',
          'Rp ${f.format(s.netProfit)}',
          AppColors.reserve,
          wide: true,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _smallStat('Omzet Bruto', f.format(s.grossRevenue)),
            _smallStat('Fee QRIS', f.format(s.totalFee)),
            _smallStat('Order', '${s.totalOrders}'),
            _smallStat('Rata-rata', f.format(s.avgOrderValue.round())),
          ],
        ),
        const SizedBox(height: 18),
        _sectionTitle('Grafik Harian'),
        const SizedBox(height: 8),
        _buildChart(data),
        const SizedBox(height: 18),
        _sectionTitle('Metode Pembayaran'),
        const SizedBox(height: 8),
        if (data.paymentMethods.isEmpty)
          _emptyText('Belum ada transaksi.')
        else
          ...data.paymentMethods.map(
            (p) => _rowCard(
              p.name,
              '${p.count}x • bruto Rp ${f.format(p.gross)} • fee Rp ${f.format(p.fee)}',
              AppColors.accent,
            ),
          ),
        const SizedBox(height: 18),
        _sectionTitle('Pengeluaran'),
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
          _sectionTitle('Top Produk'),
          const SizedBox(height: 8),
          ...data.topProducts.take(5).map(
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

  Widget _buildChart(RevenueData data) {
    if (data.chartData.isEmpty) return _emptyText('Belum ada data grafik.');
    final maxValue = data.chartData
        .map((p) => p.value)
        .fold<int>(0, (prev, v) => v > prev ? v : prev);
    return Container(
      height: 150,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.posCardBg,
        borderRadius: BorderRadius.circular(12),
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
                    width: 18,
                    height: (ratio * 95).clamp(2, 95).toDouble(),
                    decoration: BoxDecoration(
                      color: AppColors.reserve,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    p.name,
                    style: GoogleFonts.spaceMono(
                      fontSize: 8,
                      color: Colors.white38,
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
  }) {
    return Container(
      width: wide ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.posCardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: GoogleFonts.spaceMono(
              color: color,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _smallStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.posBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.posDivider),
      ),
      child: Text(
        '$label: $value',
        style: GoogleFonts.inter(
          color: Colors.white70,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _rowCard(String title, String subtitle, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.posCardBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 28,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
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
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      color: Colors.white38,
                      fontSize: 10,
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
        color: Colors.white70,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _emptyText(String text) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.posCardBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(color: Colors.white38, fontSize: 11),
      ),
    );
  }
}
