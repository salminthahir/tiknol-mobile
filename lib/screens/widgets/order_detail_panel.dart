import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import '../../core/branch_time.dart';
import '../../core/pricing.dart';
import '../../core/status_feedback.dart';
import '../../core/theme.dart';
import '../../models/cart_item.dart';
import '../../models/payment_status.dart';
import '../../models/product.dart';
import '../../providers/active_qris_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/history_provider.dart';
import '../../services/order_service.dart';
import '../../services/pending_payment_service.dart';
import '../../services/printer_service.dart';
import '../qris_payment_screen.dart';
import '../../services/receipt_service.dart';
import '../../services/receipt_template_service.dart';

class OrderDetailPanel extends ConsumerStatefulWidget {
  final Map<String, dynamic> order;
  final ScrollController? scrollController;
  const OrderDetailPanel({
    super.key,
    required this.order,
    this.scrollController,
  });

  @override
  ConsumerState<OrderDetailPanel> createState() => _OrderDetailPanelState();
}

class _OrderDetailPanelState extends ConsumerState<OrderDetailPanel> {
  // State lokal untuk pending QRIS — menggantikan FutureBuilder agar bisa di-refresh
  PendingPayment? _pendingPayment;
  bool _pendingLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadPendingPayment();
  }

  @override
  void didUpdateWidget(OrderDetailPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reload state jika order yang dipilih berubah (untuk tablet layout)
    if (oldWidget.order['id'] != widget.order['id'] ||
        oldWidget.order['status'] != widget.order['status']) {
      setState(() {
        _pendingLoaded = false;
        _pendingPayment = null;
      });
      _loadPendingPayment();
    }
  }

  Future<void> _loadPendingPayment() async {
    final id = widget.order['id']?.toString() ?? '';
    final status = widget.order['status']?.toString() ?? '';
    if (status != 'PENDING' || id.isEmpty) {
      if (mounted) setState(() => _pendingLoaded = true);
      return;
    }
    final pending = await PendingPaymentService.getPendingPayment(id);
    if (mounted) {
      setState(() {
        _pendingPayment = pending;
        _pendingLoaded = true;
      });
    }
  }

  Future<void> _openQrisScreen() async {
    final pending = _pendingPayment;
    if (pending == null) return;

    // Tandai QRIS aktif agar ShellScreen bisa intercept navigasi/logout
    ref.read(activeQrisProvider.notifier).setActive(pending.orderId);

    final String? result;
    try {
      result = await Navigator.push<String?>(
        context,
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => QrisPaymentScreen(
            orderId: pending.orderId,
            qrString: pending.qrString,
            amount: pending.amount,
            expiryMinutes: pending.expiryMinutes,
            customerName: pending.customerName,
          ),
        ),
      );
    } finally {
      ref.read(activeQrisProvider.notifier).clear();
    }

    if (!mounted) return;

    if (result == 'paid') {
      // Pembayaran sukses — hapus dari pending storage, refresh history
      await PendingPaymentService.removePendingPayment(pending.orderId);
      setState(() => _pendingPayment = null);
      ref.read(historyProvider.notifier).fetch();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pembayaran berhasil dikonfirmasi.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } else if (result == 'cancelled') {
      // Dibatalkan — hapus dari pending storage, refresh history
      await PendingPaymentService.removePendingPayment(pending.orderId);
      setState(() => _pendingPayment = null);
      ref.read(historyProvider.notifier).fetch();
    } else if (result == 'pending') {
      // Ditunda lagi — data masih ada di storage, tombol tetap tampil
      // Reload untuk memastikan data fresh (misalnya timestamp diperbarui)
      await _loadPendingPayment();
    } else {
      // null atau hasil lain — refresh saja untuk sinkronisasi
      await _loadPendingPayment();
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,###', 'id');
    final dateFmt = DateFormat('dd MMM yyyy, HH:mm');

    final id = widget.order['id']?.toString() ?? '-';
    final total = _parseNum(widget.order['totalAmount']);
    final subtotal = _parseNum(widget.order['subtotal']);
    final discount = _parseNum(widget.order['discountAmount']);
    final status = widget.order['status']?.toString() ?? '';
    final payment = widget.order['paymentType']?.toString() ?? '-';
    final customer = widget.order['customerName']?.toString() ?? 'Customer';
    final cashier = widget.order['cashierName']?.toString();
    final orderType = widget.order['orderType']?.toString() ?? 'DINE_IN';
    final createdRaw = widget.order['createdAt']?.toString();
    final parsedCreatedAt =
        createdRaw != null ? DateTime.tryParse(createdRaw) : null;
    // Tampilkan waktu transaksi dalam zona waktu cabang, bukan perangkat.
    final createdAt = parsedCreatedAt != null
        ? toBranchTime(parsedCreatedAt, ref.read(authProvider).branchTimezone)
        : null;
    final items = _parseItems(widget.order['items']);
    final voucher = widget.order['voucher'] as Map<String, dynamic>?;

    final statusInfo = _getStatusInfo(status);
    final payInfo = _getPaymentInfo(payment);

    return RefreshIndicator(
      onRefresh: _handlePullRefresh,
      child: SingleChildScrollView(
        controller: widget.scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ═══ HEADER CARD ═══
            _buildHeaderCard(id, statusInfo, createdAt, dateFmt),
            const SizedBox(height: 16),

            // ═══ INFO GRID ═══
            _buildInfoCard(customer, orderType, payInfo, cashier, voucher),
            const SizedBox(height: 16),

            // ═══ ITEMS CARD ═══
            _buildItemsCard(items, fmt),
            const SizedBox(height: 16),

            // ═══ SUMMARY CARD ═══
            _buildSummaryCard(subtotal, discount, voucher, total, fmt),
            const SizedBox(height: 24),

            // ═══ ACTION BUTTON ═══
            if (status == 'PENDING')
              _buildPendingActions(id, total.toInt())
            else
              _buildReprintButton(),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════
  // PENDING ACTIONS — state-driven, no FutureBuilder
  // ═══════════════════════════════════════════════
  Widget _buildPendingActions(String orderId, int total) {
    // Tampilkan loading kecil selagi cek SharedPreferences pertama kali
    if (!_pendingLoaded) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    return Column(
      children: [
        if (_pendingPayment != null) ...[
          _buildContinuePaymentButton(),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(child: _buildCheckStatusButton(orderId)),
            const SizedBox(width: 8),
            Expanded(child: _buildManualConfirmButton(orderId, total)),
          ],
        ),
        const SizedBox(height: 12),
        _buildReprintButton(),
      ],
    );
  }

  // ═══════════════════════════════════════════════
  // HEADER CARD
  // ═══════════════════════════════════════════════
  Widget _buildHeaderCard(
    String id,
    _StatusInfo status,
    DateTime? createdAt,
    DateFormat dateFmt,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200, width: 1),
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
                      'Order #${id.length > 8 ? id.substring(id.length - 8) : id}',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      createdAt != null ? dateFmt.format(createdAt) : '-',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: status.bgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  status.label,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: status.textColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════
  // INFO CARD — Grid layout
  // ═══════════════════════════════════════════════
  Widget _buildInfoCard(
    String customer,
    String orderType,
    _PaymentInfo payInfo,
    String? cashier,
    Map<String, dynamic>? voucher,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade100, width: 1),
      ),
      child: Column(
        children: [
          _infoRow(LucideIcons.user, 'Customer', customer),
          const SizedBox(height: 10),
          _infoRow(
            LucideIcons.store,
            'Order Type',
            orderType == 'DINE_IN' ? 'Dine In' : 'Take Away',
          ),
          const SizedBox(height: 10),
          _infoRow(payInfo.icon, 'Payment', payInfo.label),
          if (cashier != null && cashier.isNotEmpty) ...[
            const SizedBox(height: 10),
            _infoRow(LucideIcons.userCheck, 'Cashier', cashier),
          ],
          if (voucher != null) ...[
            const SizedBox(height: 10),
            _infoRow(
              LucideIcons.tag,
              'Voucher',
              voucher['code']?.toString() ?? '-',
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, size: 13, color: AppColors.textSecondary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 10,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                value,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════
  // ITEMS CARD
  // ═══════════════════════════════════════════════
  Widget _buildItemsCard(List<Map<String, dynamic>> items, NumberFormat fmt) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade100, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Items (${items.length})',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          ...items.map((item) {
            final name = item['name']?.toString() ?? '-';
            final qty = (item['qty'] ?? 1) as num;
            final price = _parseNum(item['price']);
            final lineTotal = qty * price;
            final temp = item['temp']?.toString();
            final size = item['size']?.toString();
            final notesRaw = item['notes']?.toString().trim();
            final notes =
                (notesRaw == null || notesRaw.isEmpty) ? null : notesRaw;
            // Order GRAB bisa memakai harga POS untuk item yang harga Grab-nya
            // belum diatur. Tanpa penanda ini, omzet Grab terlihat lebih kecil
            // dari seharusnya tanpa penjelasan.
            final isPosFallback =
                priceSourceFromString(item['priceSource']?.toString()) ==
                PriceSource.posFallback;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FA),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Quantity badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      '${qty}x',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (temp != null || size != null || notes != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            [
                              temp,
                              size,
                              if (notes != null) 'Catatan: $notes',
                            ].nonNulls.join(' · '),
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                        if (isPosFallback) ...[
                          const SizedBox(height: 3),
                          Text(
                            'Harga Grab belum diatur · ditagih harga POS',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              color: AppColors.warning,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Rp ${fmt.format(lineTotal)}',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════
  // SUMMARY CARD
  // ═══════════════════════════════════════════════
  Widget _buildSummaryCard(
    num subtotal,
    num discount,
    Map<String, dynamic>? voucher,
    num total,
    NumberFormat fmt,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200, width: 1),
      ),
      child: Column(
        children: [
          _summaryRow('Subtotal', subtotal, fmt),
          if (discount > 0) ...[
            const SizedBox(height: 8),
            _summaryRow('Discount', -discount, fmt, isDiscount: true),
          ],
          if (voucher != null) ...[
            const SizedBox(height: 8),
            _summaryRow(
              'Voucher (${voucher['code']})',
              -discount,
              fmt,
              isDiscount: true,
            ),
          ],
          const SizedBox(height: 12),
          Container(height: 1, color: Colors.grey.shade200),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                'Rp ${fmt.format(total)}',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primary,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(
    String label,
    num value,
    NumberFormat fmt, {
    bool isDiscount = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          '${isDiscount ? '- ' : ''}Rp ${fmt.format(value.abs())}',
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isDiscount ? AppColors.danger : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════
  // REPRINT BUTTON
  // ═══════════════════════════════════════════════
  Widget _buildReprintButton() {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton.icon(
        onPressed: () async {
          final printer = PrinterService();
          if (!printer.isConnected) {
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Printer tidak terhubung. Atur printer di menu Printer.',
                ),
                backgroundColor: AppColors.danger,
              ),
            );
            return;
          }

          try {
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Mencetak ulang struk...'),
                backgroundColor: AppColors.primary,
              ),
            );

            final template = await ReceiptTemplateService.load();
            final rawItems = _parseItems(widget.order['items']);
            final items = rawItems.map((raw) {
              final custom = raw['custom'] as Map<String, dynamic>?;
              final product = Product(
                id: raw['productId']?.toString() ?? raw['id']?.toString() ?? '',
                name: raw['name']?.toString() ?? '',
                price: _parseNum(raw['price']).toInt(),
                category: 'OTHER',
              );
              final noteRaw = raw['notes']?.toString().trim();
              return CartItem(
                product: product,
                qty: _parseNum(raw['qty']).toInt(),
                selectedTemp:
                    custom?['temp']?.toString() ?? raw['temp']?.toString(),
                selectedSize:
                    custom?['size']?.toString() ?? raw['size']?.toString(),
                note: (noteRaw == null || noteRaw.isEmpty) ? null : noteRaw,
              );
            }).toList();

            final branch = widget.order['branch'] as Map<String, dynamic>?;
            final branchName = branch?['name']?.toString() ?? '';
            // Harga tersimpan sudah harga final (harga Grab atau fallback POS).
            // Peta ini memastikan reprint tidak kembali memakai harga dasar produk
            // bila suatu saat `price` dan `unitPrice` berbeda.
            final unitPrices = <String, int>{
              for (final raw in rawItems)
                if (raw['id'] != null || raw['productId'] != null)
                  (raw['productId'] ?? raw['id']).toString(): _parseNum(
                    raw['unitPrice'] ?? raw['price'],
                  ).toInt(),
            };
            final fallbackItemCount = rawItems
                .where(
                  (raw) =>
                      priceSourceFromString(raw['priceSource']?.toString()) ==
                      PriceSource.posFallback,
                )
                .length;

            final bytes = await ReceiptGenerator.generateEscPosBytes(
              orderId: widget.order['id']?.toString() ?? '',
              items: items,
              unitPrices: unitPrices,
              fallbackItemCount: fallbackItemCount,
              subtotal: _parseNum(widget.order['subtotal']).toInt(),
              discount: _parseNum(widget.order['discountAmount']).toInt(),
              total: _parseNum(widget.order['totalAmount']).toInt(),
              paymentType: widget.order['paymentType']?.toString() ?? '',
              cashierName: widget.order['cashierName']?.toString() ?? '',
              branchName: branchName,
              customerName: widget.order['customerName']?.toString(),
              template: template,
            );
            await printer.sendBytes(bytes.toList());

            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Struk berhasil dicetak ulang'),
                backgroundColor: AppColors.success,
                duration: Duration(seconds: 2),
              ),
            );
          } catch (e) {
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Gagal cetak ulang: $e'),
                backgroundColor: AppColors.danger,
              ),
            );
          }
        },
        icon: const Icon(LucideIcons.printer, size: 16, color: Colors.white),
        label: Text(
          'REPRINT RECEIPT',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w800,
            fontSize: 13,
            letterSpacing: 0.5,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════
  // CONTINUE PAYMENT BUTTON — state-driven
  // ═══════════════════════════════════════════════
  Widget _buildContinuePaymentButton() {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton.icon(
        onPressed: _openQrisScreen,
        icon: const Icon(LucideIcons.qrCode, size: 16, color: Colors.white),
        label: Text(
          'LANJUTKAN PEMBAYARAN',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w800,
            fontSize: 13,
            letterSpacing: 0.5,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }

  /// Pull-to-refresh: order pending dicek status pembayarannya, order lain
  /// cukup memuat ulang daftar. Spinner RefreshIndicator menjadi indikatornya.
  Future<void> _handlePullRefresh() async {
    final id = widget.order['id']?.toString() ?? '';
    final status = widget.order['status']?.toString() ?? '';
    if (status == 'PENDING' && id.isNotEmpty) {
      await _checkStatus(id, showProgress: false);
      return;
    }
    await ref.read(historyProvider.notifier).fetch();
  }

  Future<PaymentStatus?> _checkStatus(
    String orderId, {
    bool showProgress = true,
  }) async {
    if (showProgress) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Memeriksa status...'),
          duration: Duration(seconds: 1),
        ),
      );
    }

    try {
      final orderService = ref.read(orderServiceProvider);
      final status = await orderService.checkPaymentStatus(orderId);

      if (!mounted) return null;

      final colors = paymentSnackBarColors(status);
      final isPaid = status == PaymentStatus.paid;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isPaid
                ? 'Status: SUDAH DIBAYAR!'
                : 'Status: ${status.name.toUpperCase()}',
            style: TextStyle(color: colors.foreground),
          ),
          backgroundColor: colors.background,
        ),
      );
      // Status final selain pending berarti data di daftar sudah basi.
      if (status != PaymentStatus.pending) {
        ref.read(historyProvider.notifier).fetch();
      }
      return status;
    } catch (e) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memeriksa: $e'),
          backgroundColor: AppColors.dangerDeep,
        ),
      );
      return null;
    }
  }

  Widget _buildCheckStatusButton(String orderId) {
    return SizedBox(
      height: 48,
      child: OutlinedButton.icon(
        onPressed: () => _checkStatus(orderId),
        icon: const Icon(LucideIcons.refreshCw, size: 16),
        label: Text(
          'CEK STATUS',
          style: GoogleFonts.inter(fontWeight: FontWeight.w800, fontSize: 12),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }

  Widget _buildManualConfirmButton(String orderId, int amount) {
    return SizedBox(
      height: 48,
      child: OutlinedButton.icon(
        onPressed: () async {
          final noteController = TextEditingController();
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.orange.shade800,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Konfirmasi Manual',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pastikan Anda telah melihat bukti transfer dari pelanggan.',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Order ID: $orderId',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    'Total: Rp ${NumberFormat('#,###', 'id').format(amount)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (opsional)',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 2,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Konfirmasi Pembayaran'),
                ),
              ],
            ),
          );

          if (confirmed == true && context.mounted) {
            try {
              final orderService = ref.read(orderServiceProvider);
              await orderService.manuallyConfirmPayment(
                orderId: orderId,
                note: noteController.text,
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('✅ Pembayaran dikonfirmasi manual'),
                  backgroundColor: AppColors.success,
                ),
              );
              ref.read(historyProvider.notifier).fetch();
            } catch (e) {
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Gagal konfirmasi: ${e.toString().replaceAll('Exception: ', '')}',
                  ),
                  backgroundColor: AppColors.danger,
                ),
              );
            }
          }
        },
        icon: const Icon(Icons.help_outline, size: 16),
        label: Text(
          'MANUAL',
          style: GoogleFonts.inter(fontWeight: FontWeight.w800, fontSize: 12),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textSecondary,
          side: BorderSide(color: Colors.grey.shade400),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════
  // HELPERS
  // ═══════════════════════════════════════════════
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

  static num _parseNum(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v;
    if (v is String) return num.tryParse(v) ?? 0;
    return 0;
  }

  static List<Map<String, dynamic>> _parseItems(dynamic raw) {
    if (raw is List) return raw.cast<Map<String, dynamic>>();
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) return decoded.cast<Map<String, dynamic>>();
      } catch (_) {}
    }
    return [];
  }
}

// ═══════════════════════════════════════════════
// DATA CLASSES
// ═══════════════════════════════════════════════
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
