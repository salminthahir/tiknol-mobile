import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Menyimpan orderId dari transaksi QRIS yang sedang aktif (screen terbuka).
/// null = tidak ada QRIS yang sedang berlangsung.
/// Diset oleh CartPanel sebelum push QrisPaymentScreen dan
/// dihapus kembali setelah screen di-pop.
final activeQrisProvider = NotifierProvider<ActiveQrisNotifier, String?>(
  ActiveQrisNotifier.new,
);

class ActiveQrisNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setActive(String orderId) => state = orderId;
  void clear() => state = null;
}
