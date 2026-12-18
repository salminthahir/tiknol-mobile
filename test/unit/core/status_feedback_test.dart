import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/core/status_feedback.dart';
import 'package:tiknol_reserve_mobile/core/theme.dart';
import 'package:tiknol_reserve_mobile/models/payment_status.dart';

void main() {
  test('paid memakai hijau dengan teks putih', () {
    final colors = paymentSnackBarColors(PaymentStatus.paid);
    expect(colors.background, AppColors.successDeep);
    expect(colors.foreground, Colors.white);
  });

  test('pending memakai amber dengan teks gelap', () {
    final colors = paymentSnackBarColors(PaymentStatus.pending);
    expect(colors.background, AppColors.reserve);
    expect(colors.foreground, AppColors.textPrimary);
  });

  test('failed, cancelled, dan expired memakai merah', () {
    for (final status in [
      PaymentStatus.failed,
      PaymentStatus.cancelled,
      PaymentStatus.expired,
    ]) {
      final colors = paymentSnackBarColors(status);
      expect(colors.background, AppColors.dangerDeep, reason: '$status');
      expect(colors.foreground, Colors.white, reason: '$status');
    }
  });
}
