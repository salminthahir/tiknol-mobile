import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/models/revenue.dart';

void main() {
  group('RevenueData parsing', () {
    test('parses summary, chart, payment methods, and expenses', () {
      final data = RevenueData.fromJson({
        'branchId': 'b1',
        'summary': {
          'grossRevenue': 500000,
          'totalFee': 3500,
          'netRevenue': 496500,
          'totalExpense': 35000,
          'netProfit': 461500,
          'totalOrders': 12,
          'avgOrderValue': 41666.67,
        },
        'chartData': [
          {'name': '10:00', 'value': 100000, 'date': '2026-12-18'},
        ],
        'paymentMethods': [
          {'name': 'CASH', 'count': 8, 'gross': 300000, 'fee': 0, 'net': 300000},
        ],
        'topProducts': [
          {'name': 'Americano', 'qty': 5, 'revenue': 110000},
        ],
        'expenses': {
          'total': 35000,
          'entries': [
            {
              'id': 'e1',
              'amount': 35000,
              'category': 'BAHAN_BAKU',
              'note': 'Galon + es batu',
              'cashierName': 'Budi',
              'createdAt': '2026-12-18T10:00:00.000Z',
            },
          ],
        },
      });

      expect(data.summary.netProfit, 461500);
      expect(data.summary.totalExpense, 35000);
      expect(data.chartData.single.value, 100000);
      expect(data.paymentMethods.single.name, 'CASH');
      expect(data.expenses.total, 35000);
      expect(data.expenses.entries.single.categoryLabel, 'Bahan Baku');
    });

    test('missing expense block defaults to zero', () {
      final data = RevenueData.fromJson({
        'summary': {'grossRevenue': 10000},
      });

      expect(data.summary.totalExpense, 0);
      expect(data.summary.netProfit, 0);
      expect(data.expenses.entries, isEmpty);
    });
  });
}
