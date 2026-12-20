// test/widget/revenue/revenue_screen_test.dart
// Widget tests untuk RevenueScreen — regression guard untuk kontras:
// - latar layar harus gelap (posBg), bukan krem, agar teks tidak menghilang
// - nominal memakai token OnDark yang lolos WCAG AA di kartu gelap
// - pil rentang menandai pilihan aktif dan pemilih tanggal ikut tema gelap

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:tiknol_reserve_mobile/core/theme.dart';
import 'package:tiknol_reserve_mobile/models/branch.dart';
import 'package:tiknol_reserve_mobile/models/revenue.dart';
import 'package:tiknol_reserve_mobile/providers/auth_provider.dart';
import 'package:tiknol_reserve_mobile/providers/revenue_provider.dart';
import 'package:tiknol_reserve_mobile/screens/revenue_screen.dart';
import '../../helpers/tablet_viewport.dart';

class _TestAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    userName: 'Kasir Test',
    branchId: 'B1',
    branchName: 'HQ',
    isGlobalAccess: true,
  );
}

class _FakeRevenueNotifier extends RevenueNotifier {
  DateTime? requestedFrom;
  DateTime? requestedTo;

  @override
  RevenueState build() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return RevenueState(
      from: today,
      to: today,
      today: today,
      selectedBranchId: 'B1',
      branches: const [BranchOption(id: 'B1', name: 'HQ')],
      data: const RevenueData(
        summary: RevenueSummary(
          grossRevenue: 150000,
          totalFee: 3000,
          netRevenue: 147000,
          totalExpense: 20000,
          netProfit: 127000,
          totalOrders: 5,
          avgOrderValue: 29400,
        ),
        chartData: [
          RevenueChartPoint(name: '18', value: 50000),
          RevenueChartPoint(name: '19', value: 97000),
        ],
        paymentMethods: [
          PaymentMethodStat(name: 'CASH', count: 3, gross: 90000, net: 90000),
        ],
        topProducts: [TopProductStat(name: 'Latte', qty: 4, revenue: 80000)],
        expenses: RevenueExpenseSummary(
          total: 20000,
          entries: [
            RevenueExpense(
              id: 'e1',
              amount: 20000,
              category: 'BAHAN_BAKU',
              note: 'Susu',
              cashierName: 'Kasir',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Future<void> fetch() async {}

  @override
  Future<void> setRange(DateTime from, DateTime to) async {
    requestedFrom = from;
    requestedTo = to;
    state = state.copyWith(
      from: DateTime(from.year, from.month, from.day),
      to: DateTime(to.year, to.month, to.day),
    );
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id', null);
  });

  Future<_FakeRevenueNotifier> pumpRevenue(WidgetTester tester) async {
    setTabletViewport(tester);
    final fake = _FakeRevenueNotifier();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(_TestAuthNotifier.new),
          revenueProvider.overrideWith(() => fake),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const RevenueScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('latar gelap dan nominal memakai token kontras', (tester) async {
    await pumpRevenue(tester);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, AppColors.posBg);

    final neto = tester.widget<Text>(find.text('Rp 147.000'));
    expect(neto.style?.color, AppColors.successOnDark);

    final expense = tester.widget<Text>(find.text('Rp 20.000').first);
    expect(expense.style?.color, AppColors.dangerOnDark);

    // Judul seksi tampil di atas latar gelap, bukan putih di krem.
    final sectionTitle = tester.widget<Text>(find.text('Grafik Per Jam'));
    expect(sectionTitle.style?.color, Colors.white);

    // Nominal neto di Metode Pembayaran harus menonjol: token kontras tinggi
    // dan ukuran font lebih besar dari keterangan pendukung.
    final cashNet = tester.widget<Text>(find.text('Rp 90.000'));
    expect(cashNet.style?.color, AppColors.successOnDark);
    expect(cashNet.style!.fontSize! >= 18, isTrue);
  });

  testWidgets('pil rentang menandai pilihan aktif', (tester) async {
    final fake = await pumpRevenue(tester);

    expect(
      tester.widget<Text>(find.text('Hari Ini')).style?.color,
      AppColors.reserve,
    );

    await tester.tap(find.text('7 Hari'));
    await tester.pumpAndSettle();

    expect(fake.requestedFrom, isNotNull);
    expect(fake.requestedTo, isNotNull);
    expect(
      tester.widget<Text>(find.text('7 Hari')).style?.color,
      AppColors.reserve,
    );
    expect(find.text('Grafik Harian'), findsOneWidget);
    expect(find.text('Rincian Per Hari'), findsOneWidget);
    expect(find.text('Rp 50.000'), findsOneWidget);
    expect(find.text('Rp 97.000'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Hari Ini')).style?.color,
      Colors.white70,
    );
  });

  testWidgets('pilih satu tanggal memuat data hari itu saja', (tester) async {
    final fake = await pumpRevenue(tester);

    await tester.tap(find.text('Tanggal'));
    await tester.pumpAndSettle();

    final helpText = find.text('Pilih satu tanggal');
    expect(helpText, findsOneWidget);
    expect(
      Theme.of(tester.element(helpText)).datePickerTheme.backgroundColor,
      AppColors.posCartBg,
    );

    // Mundur satu bulan supaya tanggal yang dipilih pasti bukan hari ini.
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilih'));
    await tester.pumpAndSettle();

    expect(fake.requestedFrom, isNotNull);
    expect(fake.requestedFrom, fake.requestedTo);
    expect(
      tester.widget<Text>(find.text('Tanggal')).style?.color,
      AppColors.reserve,
    );
    expect(find.text('Grafik Per Jam'), findsOneWidget);
    expect(find.text('Rincian Per Hari'), findsNothing);
    expect(find.textContaining('Data '), findsOneWidget);
    expect(find.textContaining('–'), findsNothing);
  });

  testWidgets('pemilih rentang ikut tema gelap dan bisa ditutup', (
    tester,
  ) async {
    await pumpRevenue(tester);

    await tester.tap(find.text('Rentang'));
    await tester.pumpAndSettle();

    final helpText = find.text('Pilih rentang tanggal');
    expect(helpText, findsOneWidget);

    final dialogTheme = Theme.of(tester.element(helpText)).datePickerTheme;
    expect(dialogTheme.backgroundColor, AppColors.posCartBg);
    expect(dialogTheme.rangePickerHeaderBackgroundColor, AppColors.posBg);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih rentang tanggal'), findsNothing);
  });
}
