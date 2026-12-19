import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import '../core/branch_time.dart';
import '../core/theme.dart';
import '../core/date_picker_theme.dart';
import '../core/status_feedback.dart';
import '../models/payment_status.dart';
import '../providers/auth_provider.dart';
import '../providers/history_provider.dart';
import 'widgets/filter_chip.dart';
import 'widgets/order_detail_panel.dart';
import 'widgets/skeleton_screens.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  String? _selectedOrderId;
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(historyProvider.notifier).fetch();
    });
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      ref.read(historyProvider.notifier).loadMore();
    }
  }

  /// Refresh daftar lalu cek pending hari ini lewat satu tombol. Ringkasannya
  /// ditampilkan sekali, bukan satu SnackBar per order.
  Future<void> _refreshWithPendingCheck() async {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Memeriksa pembayaran pending...'),
          duration: Duration(seconds: 1),
        ),
      );

    final PendingCheckSummary? summary;
    try {
      summary = await ref
          .read(historyProvider.notifier)
          .refreshWithPendingCheck();
    } catch (e) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Gagal memeriksa pending: $e'),
            backgroundColor: AppColors.dangerDeep,
          ),
        );
      return;
    }

    if (summary == null || !mounted) return;

    final PaymentStatus category;
    if (summary.paid > 0) {
      category = PaymentStatus.paid;
    } else if (summary.failed > 0) {
      category = PaymentStatus.failed;
    } else {
      category = PaymentStatus.pending;
    }
    final colors = paymentSnackBarColors(category);

    final String text;
    if (summary.checked == 0) {
      text = 'Tidak ada pembayaran pending hari ini.';
    } else {
      final parts = <String>['${summary.checked} pending diperiksa'];
      if (summary.changed > 0) parts.add('${summary.changed} berubah');
      if (summary.errors > 0) parts.add('${summary.errors} gagal dicek');
      text = '${parts.join(', ')}.';
    }

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text, style: TextStyle(color: colors.foreground)),
          backgroundColor: colors.background,
        ),
      );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(historyProvider);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isTablet = screenWidth > 700;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(history),
            _buildFilters(history),
            Expanded(
              child: isTablet
                  ? _buildTabletLayout(history)
                  : _buildPhoneLayout(history),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════
  // HEADER — Clean & Minimal
  // ═══════════════════════════════════════════════
  Widget _buildHeader(HistoryState history) {
    final hasSearch = history.searchQuery.isNotEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade200, width: 1),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Order History',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  history.from != null && history.to != null
                      ? '${DateFormat('dd MMM', 'id').format(history.from!)} - ${DateFormat('dd MMM yyyy', 'id').format(history.to!)} · ${history.total} orders'
                      : '${history.total} orders',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          // Search
          _iconButton(
            hasSearch ? LucideIcons.searchX : LucideIcons.search,
            hasSearch ? AppColors.primary : AppColors.textSecondary,
            () => _showSearchDialog(),
          ),
          const SizedBox(width: 4),
          // Refresh
          _iconButton(
            LucideIcons.refreshCw,
            AppColors.textSecondary,
            () => _refreshWithPendingCheck(),
          ),
        ],
      ),
    );
  }

  Widget _iconButton(IconData icon, Color color, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 18, color: color),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════
  // FILTERS — Pill-shaped, minimal
  // ═══════════════════════════════════════════════
  Widget _buildFilters(HistoryState history) {
    // Tanggal bisnis cabang, bukan tanggal perangkat.
    final today = branchToday(ref.read(authProvider).branchTimezone);
    // Urutan dan rentangnya disamakan dengan pil tanggal Revenue supaya
    // kasir tidak perlu menghafal dua susunan berbeda. "7 Hari" dihitung
    // inklusif (hari ini + 6 hari ke belakang), bukan 8 hari seperti versi lama.
    final datePresets = [
      const _DatePreset(label: 'Semua'),
      _DatePreset(label: 'Hari Ini', from: today, to: today),
      _DatePreset(
        label: 'Kemarin',
        from: today.subtract(const Duration(days: 1)),
        to: today.subtract(const Duration(days: 1)),
      ),
      _DatePreset(
        label: '7 Hari',
        from: today.subtract(const Duration(days: 6)),
        to: today,
      ),
      _DatePreset(
        label: 'Bulan Ini',
        from: DateTime(today.year, today.month, 1),
        to: today,
      ),
    ];

    bool isDateSelected(_DatePreset preset) {
      if (preset.from == null) {
        return history.from == null && history.to == null;
      }
      if (history.from == null || history.to == null) return false;
      return _isSameDay(preset.from!, history.from!) &&
          _isSameDay(preset.to!, history.to!);
    }

    final customActive =
        history.from != null &&
        history.to != null &&
        !datePresets.any(isDateSelected);

    final statusOptions = [
      _StatusOption(label: 'All', value: 'ALL'),
      _StatusOption(label: 'Paid', value: 'PAID'),
      _StatusOption(label: 'Pending', value: 'PENDING'),
      // Data pos-history menyimpan transaksi batal sebagai CANCELLED. Status
      // FAILED tidak dipakai, jadi pil "Failed" memakai nilai CANCELLED.
      _StatusOption(label: 'Failed', value: 'CANCELLED'),
    ];

    return Container(
      // Wrap mengecil ke lebar baris terpanjang. Tanpa lebar penuh, Container
      // ini ikut aturan crossAxisAlignment.center milik Column induk dan seluruh
      // baris filter bergeser ke tengah layar.
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ...datePresets.map((preset) {
                return AppFilterChip(
                  label: preset.label,
                  active: isDateSelected(preset),
                  onTap: () {
                    if (preset.from == null) {
                      ref.read(historyProvider.notifier).clearDateRange();
                    } else {
                      ref
                          .read(historyProvider.notifier)
                          .setDateRange(preset.from!, preset.to!);
                    }
                  },
                );
              }),
              AppFilterChip(
                label: 'Rentang',
                active: customActive,
                onTap: _showDateRangePicker,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: statusOptions.map((option) {
              final active =
                  (history.status == option.value) ||
                  (history.status == null && option.value == 'ALL');
              return AppFilterChip(
                label: option.label,
                active: active,
                onTap: () =>
                    ref.read(historyProvider.notifier).setStatus(option.value),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════
  // TABLET LAYOUT
  // ═══════════════════════════════════════════════
  Widget _buildTabletLayout(HistoryState history) {
    if (history.isLoading && history.orders.isEmpty) {
      return const HistorySkeleton();
    }

    if (history.error != null && history.orders.isEmpty) {
      return _buildError(history.error!);
    }

    final selected = history.orders.cast<Map<String, dynamic>>().firstWhere(
      (o) => o['id'] == _selectedOrderId,
      orElse: () => history.orders.isNotEmpty
          ? history.orders.first as Map<String, dynamic>
          : {},
    );

    return Row(
      children: [
        Container(
          width: 380,
          decoration: BoxDecoration(
            color: const Color(0xFFF8F9FA),
            border: Border(
              right: BorderSide(color: Colors.grey.shade200, width: 1),
            ),
          ),
          child: _buildOrderList(history, isTablet: true),
        ),
        Expanded(
          child: selected.isNotEmpty
              ? Container(
                  color: Colors.white,
                  child: OrderDetailPanel(order: selected),
                )
              : _buildEmptyDetail(),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════
  // PHONE LAYOUT
  // ═══════════════════════════════════════════════
  Widget _buildPhoneLayout(HistoryState history) {
    return _buildOrderList(history, isTablet: false);
  }

  // ═══════════════════════════════════════════════
  // ORDER LIST — Card-based, breathable
  // ═══════════════════════════════════════════════
  Widget _buildOrderList(HistoryState history, {required bool isTablet}) {
    if (history.isLoading && history.orders.isEmpty) {
      return const HistorySkeleton();
    }

    if (history.error != null && history.orders.isEmpty) {
      return _buildError(history.error!);
    }

    if (history.orders.isEmpty) {
      return _buildEmpty();
    }

    final formatter = NumberFormat('#,###', 'id');
    // Jam transaksi ditampilkan dalam zona waktu cabang, bukan perangkat.
    final branchTz = ref.read(authProvider).branchTimezone;

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(12),
      itemCount: history.orders.length + (history.hasMore ? 1 : 0),
      itemBuilder: (_, i) {
        if (i >= history.orders.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        final order = history.orders[i] as Map<String, dynamic>;
        final id = (order['id'] ?? '').toString();
        final total = order['totalAmount'] ?? 0;
        final status = order['status'] ?? '';
        final payment = order['paymentType'] ?? '';
        final customer = order['customerName'] ?? 'Customer';
        final createdAtRaw = order['createdAt']?.toString();
        final createdAt = createdAtRaw != null
            ? DateTime.tryParse(createdAtRaw)
            : null;
        final isSelected = _selectedOrderId == id;

        final statusInfo = _getStatusInfo(status);
        final payInfo = _getPaymentInfo(payment);

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: isSelected ? const Color(0xFFF0EEF7) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                if (isTablet) {
                  setState(() => _selectedOrderId = id);
                } else {
                  _showPhoneDetail(order);
                }
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: isSelected
                      ? Border.all(
                          color: AppColors.primary.withValues(alpha: 0.3),
                          width: 1.5,
                        )
                      : Border.all(color: Colors.grey.shade100, width: 1),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        // Time badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            createdAt != null
                                ? formatInBranchTz(createdAt, branchTz, 'HH:mm')
                                : '--:--',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Order ID
                        Expanded(
                          child: Text(
                            '#${id.length > 8 ? id.substring(id.length - 8) : id}',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: AppColors.textPrimary,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        // Status
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: statusInfo.bgColor,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            statusInfo.label,
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: statusInfo.textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                customer,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Icon(
                                    payInfo.icon,
                                    size: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    payInfo.label,
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'Rp ${formatter.format(total)}',
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════
  // HELPERS
  // ═══════════════════════════════════════════════
  Widget _buildError(String error) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(LucideIcons.alertCircle, size: 40, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(
            error,
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade500,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: () => ref.read(historyProvider.notifier).fetch(),
            icon: const Icon(LucideIcons.refreshCw, size: 14),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(LucideIcons.receipt, size: 40, color: Colors.grey.shade300),
          const SizedBox(height: 12),
          Text(
            'No transactions yet',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade400,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyDetail() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.mousePointerClick,
            size: 40,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 12),
          Text(
            'Select an order to view details',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade400,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  _StatusInfo _getStatusInfo(String status) {
    switch (status) {
      case 'COMPLETED':
      case 'PAID':
        return _StatusInfo('Paid', AppColors.success, const Color(0xFFE8F5EE));
      case 'FAILED':
      case 'CANCELLED':
        return _StatusInfo('Failed', AppColors.danger, const Color(0xFFFFEBE8));
      case 'PREPARING':
        return _StatusInfo('Preparing', Colors.blue, const Color(0xFFE8F0FE));
      case 'READY':
        return _StatusInfo('Ready', AppColors.accent, const Color(0xFFFFF4E0));
      case 'PENDING':
        return _StatusInfo('Pending', Colors.orange, const Color(0xFFFFF3E0));
      default:
        return _StatusInfo(status, Colors.grey, Colors.grey.shade100);
    }
  }

  _PaymentInfo _getPaymentInfo(String payment) {
    switch (payment) {
      case 'CASH':
        return _PaymentInfo('Cash', LucideIcons.banknote);
      case 'QRIS':
      case 'ONLINE':
        return _PaymentInfo('QRIS', LucideIcons.qrCode);
      case 'GRAB':
        return _PaymentInfo('Grab', Icons.delivery_dining);
      default:
        return _PaymentInfo(payment, LucideIcons.wallet);
    }
  }

  // ═══════════════════════════════════════════════
  // BOTTOM SHEET (Phone)
  // ═══════════════════════════════════════════════
  void _showPhoneDetail(Map<String, dynamic> order) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        // Dikunci di tinggi awal supaya tarik ke bawah di posisi atas langsung
        // memicu pull-to-refresh, bukan mengecilkan sheet lebih dulu.
        minChildSize: 0.85,
        expand: false,
        builder: (ctx, scrollCtrl) => ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          child: Scaffold(
            backgroundColor: Colors.white,
            appBar: AppBar(
              backgroundColor: Colors.white,
              elevation: 0,
              automaticallyImplyLeading: false,
              title: Text(
                'Order Details',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              centerTitle: true,
              actions: [
                IconButton(
                  icon: const Icon(LucideIcons.x, size: 20),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            body: OrderDetailPanel(order: order, scrollController: scrollCtrl),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════
  // SEARCH DIALOG
  // ═══════════════════════════════════════════════
  void _showSearchDialog() {
    final history = ref.read(historyProvider);
    _searchController.text = history.searchQuery;

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Search Orders',
            style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          content: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Order ID or customer name',
              hintStyle: GoogleFonts.inter(color: Colors.grey.shade400),
              prefixIcon: Icon(
                LucideIcons.search,
                size: 18,
                color: Colors.grey.shade400,
              ),
              filled: true,
              fillColor: const Color(0xFFF8F9FA),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
            autofocus: true,
            style: GoogleFonts.inter(fontSize: 14),
            onSubmitted: (val) {
              ref.read(historyProvider.notifier).setSearch(val.trim());
              Navigator.pop(ctx);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Cancel',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
            ),
            FilledButton(
              onPressed: () {
                ref
                    .read(historyProvider.notifier)
                    .setSearch(_searchController.text.trim());
                Navigator.pop(ctx);
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                'Search',
                style: GoogleFonts.inter(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );
  }

  // ═══════════════════════════════════════════════
  // DATE RANGE PICKER
  // ═══════════════════════════════════════════════
  Future<void> _showDateRangePicker() async {
    final today = branchToday(ref.read(authProvider).branchTimezone);
    final firstDate = DateTime(today.year - 1, today.month, today.day);
    final state = ref.read(historyProvider);

    // Rentang tersimpan bisa jatuh di luar batas picker setelah beberapa bulan,
    // dan initialDateRange di luar firstDate..lastDate membuat dialog gagal
    // dibuka. Kirim hanya kalau masih di dalam batas.
    DateTimeRange? initial;
    if (state.from != null && state.to != null) {
      final start = state.from!;
      final end = state.to!;
      if (!start.isBefore(firstDate) && !end.isAfter(today)) {
        initial = DateTimeRange(start: start, end: end);
      }
    }

    final picked = await showDateRangePicker(
      context: context,
      firstDate: firstDate,
      lastDate: today,
      initialDateRange: initial,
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
          Theme(data: AppDatePickerTheme.light(Theme.of(ctx)), child: child!),
    );
    if (picked != null) {
      ref.read(historyProvider.notifier).setDateRange(picked.start, picked.end);
    }
  }
}

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

// ═══════════════════════════════════════════════
// DATA CLASSES
// ═══════════════════════════════════════════════
class _DatePreset {
  final String label;
  final DateTime? from;
  final DateTime? to;
  const _DatePreset({required this.label, this.from, this.to});
}

class _StatusOption {
  final String label;
  final String value;
  _StatusOption({required this.label, required this.value});
}

class _StatusInfo {
  final String label;
  final Color textColor;
  final Color bgColor;
  _StatusInfo(this.label, this.textColor, this.bgColor);
}

class _PaymentInfo {
  final String label;
  final IconData icon;
  _PaymentInfo(this.label, this.icon);
}
