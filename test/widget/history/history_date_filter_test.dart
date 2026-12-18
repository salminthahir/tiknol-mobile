// test/widget/history/history_date_filter_test.dart
// Widget tests untuk pil filter tanggal di layar Riwayat:
// - label berbahasa Indonesia, bukan All/Today/Yesterday/7 Days/This Month
// - "7 Hari" inklusif 7 hari (hari ini + 6 hari ke belakang), sama seperti
//   Revenue Cabang
// - bentuk pil (radius 8, teks 11 w700) dan penanda aktif mengikuti Revenue,
//   dengan teks aktif amber gelap agar tetap terbaca di atas latar putih
// - "Rentang" menyala saat rentang tidak cocok dengan preset mana pun

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:tiknol_reserve_mobile/core/theme.dart';
import 'package:tiknol_reserve_mobile/providers/history_provider.dart';
import 'package:tiknol_reserve_mobile/screens/history_screen.dart';

class _FakeHistoryNotifier extends HistoryNotifier {
  DateTime? requestedFrom;
  DateTime? requestedTo;
  String? requestedStatus;
  PendingCheckSummary? summary;
  int clearCalls = 0;

  @override
  HistoryState build() => const HistoryState();

  @override
  Future<void> fetch() async {}

  @override
  Future<void> loadMore() async {}

  @override
  Future<PendingCheckSummary?> refreshWithPendingCheck() async => summary;

  @override
  void setStatus(String? s) {
    requestedStatus = s;
    state = state.copyWith(status: s);
  }

  @override
  void setDateRange(DateTime from, DateTime to) {
    requestedFrom = from;
    requestedTo = to;
    state = state.copyWith(from: from, to: to);
  }

  @override
  void clearDateRange() {
    clearCalls++;
    requestedFrom = null;
    requestedTo = null;
    state = state.copyWith(clearDates: true);
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id', null);
  });

  Future<_FakeHistoryNotifier> pumpHistory(WidgetTester tester) async {
    final fake = _FakeHistoryNotifier();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [historyProvider.overrideWith(() => fake)],
        child: MaterialApp(theme: AppTheme.light, home: const HistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('pil tanggal memakai label bahasa Indonesia', (tester) async {
    await pumpHistory(tester);

    for (final label in [
      'Semua',
      'Hari Ini',
      'Kemarin',
      '7 Hari',
      'Bulan Ini',
      'Rentang',
    ]) {
      expect(find.text(label), findsOneWidget, reason: 'label $label hilang');
    }
    // "All" tidak diuji: itu label baris status, bukan pilihan tanggal.
    for (final label in [
      'Today',
      'Yesterday',
      '7 Days',
      'This Month',
      'Custom',
    ]) {
      expect(
        find.text(label),
        findsNothing,
        reason: 'label lama $label masih ada',
      );
    }
  });

  testWidgets('pil aktif ditandai amber, bukan blok ungu penuh', (
    tester,
  ) async {
    await pumpHistory(tester);

    // Awal: tidak ada rentang, jadi "Semua" yang menyala.
    final semua = tester.widget<Text>(find.text('Semua'));
    expect(semua.style?.color, AppColors.warning);
    expect(semua.style?.fontSize, 11);
    expect(semua.style?.fontWeight, FontWeight.w700);

    final hariIni = tester.widget<Text>(find.text('Hari Ini'));
    expect(hariIni.style?.color, AppColors.textSecondary);

    final pill = tester.widget<Material>(
      find
          .ancestor(of: find.text('Hari Ini'), matching: find.byType(Material))
          .first,
    );
    expect(pill.borderRadius, BorderRadius.circular(8));
  });

  testWidgets('7 Hari memilih hari ini dan 6 hari sebelumnya', (tester) async {
    final fake = await pumpHistory(tester);

    await tester.tap(find.text('7 Hari'));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    expect(fake.requestedTo, today);
    expect(fake.requestedFrom, today.subtract(const Duration(days: 6)));
    expect(
      tester.widget<Text>(find.text('7 Hari')).style?.color,
      AppColors.warning,
    );
  });

  testWidgets('Semua menghapus rentang tanggal', (tester) async {
    final fake = await pumpHistory(tester);

    await tester.tap(find.text('Hari Ini'));
    await tester.pumpAndSettle();
    expect(fake.requestedFrom, isNotNull);

    await tester.tap(find.text('Semua'));
    await tester.pumpAndSettle();

    expect(fake.clearCalls, 1);
    expect(fake.requestedFrom, isNull);
  });

  testWidgets('Rentang menyala untuk tanggal di luar preset', (tester) async {
    final fake = await pumpHistory(tester);

    final old = DateTime(2024, 3, 4);
    fake.state = fake.state.copyWith(from: old, to: old);
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.text('Rentang')).style?.color,
      AppColors.warning,
    );
    expect(
      tester.widget<Text>(find.text('Semua')).style?.color,
      AppColors.textSecondary,
    );
  });

  testWidgets('filter status Failed memakai nilai CANCELLED', (tester) async {
    final fake = await pumpHistory(tester);

    expect(find.text('Cancelled'), findsNothing);
    expect(find.text('Failed'), findsOneWidget);

    await tester.tap(find.text('Failed'));
    await tester.pumpAndSettle();

    expect(fake.requestedStatus, 'CANCELLED');
    expect(
      tester.widget<Text>(find.text('Failed')).style?.color,
      AppColors.warning,
    );
  });

  testWidgets('refresh menampilkan ringkasan pending berwarna', (tester) async {
    final fake = await pumpHistory(tester);
    fake.summary = const PendingCheckSummary(checked: 2, paid: 1);

    await tester.tap(find.byIcon(LucideIcons.refreshCw));
    await tester.pumpAndSettle();

    expect(find.textContaining('2 pending diperiksa'), findsOneWidget);
    final snack = tester.widget<SnackBar>(find.byType(SnackBar).last);
    expect(snack.backgroundColor, AppColors.successDeep);
  });

  testWidgets('enam pil tanggal muat di layar ponsel tanpa meluber', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await pumpHistory(tester);

    // Wrap membungkus ke baris kedua; yang penting tidak ada RenderFlex
    // overflow di layar 390dp.
    expect(tester.takeException(), isNull);
    expect(find.text('Rentang'), findsOneWidget);

    // Baris filter harus menempel ke kiri. Wrap yang mengecil di dalam Column
    // bisa membuat seluruh baris ikut ke tengah kalau Container tidak penuh.
    expect(tester.getRect(find.byType(Wrap).first).left, 16.0);
  });
}
