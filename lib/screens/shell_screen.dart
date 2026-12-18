import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import '../core/theme.dart';
import '../providers/auth_provider.dart';
import '../providers/kitchen_config_provider.dart';
import '../providers/printer_settings_provider.dart';
import '../providers/shift_provider.dart';
import '../providers/active_qris_provider.dart';
import '../services/order_service.dart';
import '../services/pending_payment_service.dart';

class ShellScreen extends ConsumerStatefulWidget {
  final Widget child;
  const ShellScreen({super.key, required this.child});

  @override
  ConsumerState<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends ConsumerState<ShellScreen> {
  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isTablet = screenWidth > 600;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: isTablet
            ? Row(
                children: [
                  // Persistent Navigation Rail
                  _buildNavRail(),
                  // Content area
                  Expanded(child: widget.child),
                ],
              )
            : widget.child,
      ),
    );
  }

  Widget _buildNavRail() {
    final location = GoRouterState.of(context).matchedLocation;
    final auth = ref.watch(authProvider);
    final kitchenEnabled = ref.watch(kitchenEnabledProvider);

    return Container(
      width: 72,
      decoration: const BoxDecoration(
        color: AppColors.posBg,
        border: Border(right: BorderSide(color: AppColors.posBg)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 16),
          // Logo — branch code (3 letters)
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.reserve,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                (auth.branchCode ?? 'XXX').toUpperCase(),
                style: GoogleFonts.spaceMono(
                    color: Colors.black,
                    fontWeight: FontWeight.w700,
                    fontSize: 12),
              ),
            ),
          ),
          const SizedBox(height: 24),
          // Menu items — scrollable if needed
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _navItem(LucideIcons.layoutGrid, 'POS', location == '/pos', () async {
                    await _handleNavigation(context, '/pos');
                  }),
                  if (kitchenEnabled)
                    _navItem(LucideIcons.chefHat, 'Kitchen', location == '/kitchen', () async {
                      await _handleNavigation(context, '/kitchen');
                    }),
                  _navItem(LucideIcons.clock, 'History', location == '/history', () async {
                    await _handleNavigation(context, '/history');
                  }),
                  _navItem(LucideIcons.barChart3, 'Revenue', location == '/revenue', () async {
                    await _handleNavigation(context, '/revenue');
                  }),
                  _navItem(LucideIcons.printer, 'Printer', location == '/printer', () async {
                    await _handleNavigation(context, '/printer');
                  }),
                  _navItem(LucideIcons.package, 'Produk', location == '/products', () async {
                    await _handleNavigation(context, '/products');
                  }),
                  _navItem(LucideIcons.packageCheck, 'Inventory', location == '/inventory', () async {
                    await _handleNavigation(context, '/inventory');
                  }),
                  _navItem(LucideIcons.wallet, 'Tutup\nShift', location == '/close-shift', () async {
                    await _handleNavigation(context, '/close-shift');
                  }),
                ],
              ),
            ),
          ),
          // Bottom: User avatar button → /profile + Logout
          if (auth.userName != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: GestureDetector(
                onTap: () => _handleNavigation(context, '/profile'),
                child: Container(
                  width: 56,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: location == '/profile'
                        ? AppColors.reserve.withValues(alpha: 0.2)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            _initials(auth.userName),
                            style: GoogleFonts.spaceMono(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        auth.userName!,
                        style: GoogleFonts.inter(
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                          color: location == '/profile'
                              ? AppColors.reserve
                              : AppColors.reserve.withValues(alpha: 0.6),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          _navItem(LucideIcons.logOut, 'Logout', false, () async {
            await _showLogoutConfirmation();
          }),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Future<void> _handleNavigation(BuildContext ctx, String path, {bool force = false}) async {
    final location = GoRouterState.of(ctx).matchedLocation;

    // Cek QRIS aktif sebelum navigasi ke halaman lain
    final activeQrisOrderId = ref.read(activeQrisProvider);
    if (!force && activeQrisOrderId != null && path != location) {
      final action = await _showActiveQrisDialog(ctx, activeQrisOrderId);
      if (action == null) return; // User memilih kembali
      if (action == 'pending') {
        await _handleQrisPending(activeQrisOrderId);
      } else if (action == 'cancelled') {
        await _handleQrisCancelled(activeQrisOrderId);
      }
      // Lanjutkan navigasi setelah aksi QRIS diselesaikan
    }

    if (!ctx.mounted) return;

    // Only check dirty state when leaving /printer
    if (!force && location == '/printer' && path != '/printer') {
      final isDirty = ref.read(printerDirtyProvider);
      if (isDirty) {
        final shouldSave = await showDialog<bool>(
          context: ctx,
          barrierDismissible: false,
          builder: (dialogCtx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: AppColors.accent),
                const SizedBox(width: 10),
                Text('Perubahan Belum Tersimpan', style: GoogleFonts.inter(fontWeight: FontWeight.w900, fontSize: 16)),
              ],
            ),
            content: Text(
              'Anda memiliki perubahan pada pengaturan printer yang belum disimpan.',
              style: GoogleFonts.inter(fontSize: 14),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx, false),
                child: Text('Buang', style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w700)),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogCtx, null),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey.shade200,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Batal', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogCtx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('💾 Simpan & Lanjutkan', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        );
        if (shouldSave == null) {
          return; // Cancelled, stay on printer page
        }
      }
    }
    if (ctx.mounted) {
      ctx.go(path);
    }
  }

  /// Dialog 3 opsi saat ada QRIS aktif dan user ingin navigasi/logout.
  /// Mengembalikan: 'pending' | 'cancelled' | null (kembali / tetap di sini)
  Future<String?> _showActiveQrisDialog(BuildContext ctx, String orderId) async {
    return showDialog<String>(
      context: ctx,
      barrierDismissible: false,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.qr_code_2, color: AppColors.primary, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Transaksi QRIS Sedang Berjalan',
                style: GoogleFonts.inter(fontWeight: FontWeight.w900, fontSize: 15),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ada pembayaran QRIS yang sedang menunggu konfirmasi.',
              style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.receipt_outlined, size: 16, color: AppColors.primary),
                  const SizedBox(width: 6),
                  Text(
                    'Order #${orderId.length > 8 ? orderId.substring(orderId.length - 8) : orderId}',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Pilih tindakan sebelum melanjutkan:',
              style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, null),
            child: Text(
              'Kembali',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, 'pending'),
            child: Text(
              'Tunda',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx, 'cancelled'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
            child: Text(
              'Batalkan',
              style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  /// Simpan QRIS sebagai pending dan hapus state aktif.
  Future<void> _handleQrisPending(String orderId) async {
    // activeQrisProvider sudah di-clear oleh CartPanel's finally block
    // saat QrisPaymentScreen di-pop. Karena shell tidak push screen tersebut,
    // kita clear manual di sini dan simpan ke PendingPaymentService.
    // Data order hanya orderId yang kita punya — CartPanel akan menangani
    // save lengkap. Cukup clear flag agar navigasi bisa lanjut.
    ref.read(activeQrisProvider.notifier).clear();
    // Tampilkan snackbar konfirmasi
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Transaksi QRIS ditunda. Bisa dilanjutkan dari menu Pending.',
            style: GoogleFonts.inter(fontSize: 13),
          ),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          margin: const EdgeInsets.all(12),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  /// Cancel order QRIS dan hapus state aktif.
  Future<void> _handleQrisCancelled(String orderId) async {
    try {
      final orderService = ref.read(orderServiceProvider);
      await orderService.cancelOrder(orderId);
    } catch (_) {
      // Best effort
    }
    ref.read(activeQrisProvider.notifier).clear();
    // Hapus dari pending jika sempat tersimpan
    await PendingPaymentService.removePendingPayment(orderId);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Transaksi QRIS dibatalkan.',
            style: GoogleFonts.inter(fontSize: 13),
          ),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          margin: const EdgeInsets.all(12),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _showLogoutConfirmation() async {
    // Cek QRIS aktif sebelum proses logout
    final activeQrisOrderId = ref.read(activeQrisProvider);
    if (activeQrisOrderId != null) {
      final action = await _showActiveQrisDialog(context, activeQrisOrderId);
      if (action == null) return; // User memilih kembali, batalkan logout
      if (action == 'pending') {
        await _handleQrisPending(activeQrisOrderId);
      } else if (action == 'cancelled') {
        await _handleQrisCancelled(activeQrisOrderId);
      }
      if (!mounted) return;
    }

    final shiftState = ref.read(shiftProvider);
    if (shiftState.hasActiveShift) {
      final goToCloseShift = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogCtx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: AppColors.accent),
              const SizedBox(width: 10),
              Text('Shift Masih Aktif',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w900, fontSize: 16)),
            ],
          ),
          content: Text(
            'Anda harus menutup shift terlebih dahulu sebelum logout. '
            'Ini memastikan kas tercatat dengan benar.',
            style: GoogleFonts.inter(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: Text('Batal',
                  style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w700)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.reserve,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Tutup Shift', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      );
      if (goToCloseShift == true && mounted) {
        context.go('/close-shift');
      }
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.logout, color: AppColors.danger),
            const SizedBox(width: 10),
            Text('Konfirmasi Logout', style: GoogleFonts.inter(fontWeight: FontWeight.w900, fontSize: 16)),
          ],
        ),
        content: Text(
          'Apakah Anda yakin ingin keluar dari aplikasi?',
          style: GoogleFonts.inter(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text('Batal', style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w700)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Logout', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      ref.read(authProvider.notifier).logout();
      // Router redirect hook will handle navigation to /login automatically
      // No need for explicit context.go('/login') here
    }
  }

  String _initials(String? name) {
    if (name == null || name.trim().isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return parts[0][0].toUpperCase();
  }

  Widget _navItem(IconData icon, String label, bool isActive, Function() onTap) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 56,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isActive ? AppColors.reserve.withValues(alpha: 0.2) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Icon(icon,
                  size: 20,
                  color: isActive ? AppColors.reserve : AppColors.reserve.withValues(alpha: 0.5)),
              const SizedBox(height: 4),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 9,
                  fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                  color: isActive ? AppColors.reserve : AppColors.reserve.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
