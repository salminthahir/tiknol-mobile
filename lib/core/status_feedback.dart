import 'package:flutter/material.dart';

import '../models/payment_status.dart';
import 'theme.dart';

/// Warna SnackBar untuk hasil cek pembayaran. Amber perlu teks gelap agar
/// terbaca, hijau dan merah memakai varian deep supaya teks putih lolos WCAG.
({Color background, Color foreground}) paymentSnackBarColors(
  PaymentStatus status,
) {
  switch (status) {
    case PaymentStatus.paid:
      return (background: AppColors.successDeep, foreground: Colors.white);
    case PaymentStatus.pending:
      return (background: AppColors.reserve, foreground: AppColors.textPrimary);
    case PaymentStatus.failed:
    case PaymentStatus.cancelled:
    case PaymentStatus.expired:
    case PaymentStatus.unknown:
      return (background: AppColors.dangerDeep, foreground: Colors.white);
  }
}
