import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/core/branch_time.dart';
import 'package:tiknol_reserve_mobile/models/branch.dart';

void main() {
  group('branch_time', () {
    test('offset mengikuti zona waktu cabang', () {
      expect(branchOffsetHours('Asia/Jakarta'), 7);
      expect(branchOffsetHours('Asia/Makassar'), 8);
      expect(branchOffsetHours('Asia/Jayapura'), 9);
      expect(branchOffsetHours(null), 7);
    });

    test('format jam memakai zona waktu cabang, bukan UTC', () {
      // 2026-12-19T23:30Z = 06:30 WIB esok hari, 08:30 WIT esok hari.
      final instant = DateTime.parse('2026-12-19T23:30:00.000Z');
      expect(formatInBranchTz(instant, 'Asia/Jakarta', 'yyyy-MM-dd HH:mm'),
          '2026-12-20 06:30');
      expect(formatInBranchTz(instant, 'Asia/Jayapura', 'yyyy-MM-dd HH:mm'),
          '2026-12-20 08:30');
    });

    test('branchToday tidak memakai tanggal perangkat', () {
      final today = branchToday('Asia/Jayapura');
      final nowWit = nowInBranch('Asia/Jayapura');
      expect(today.year, nowWit.year);
      expect(today.month, nowWit.month);
      expect(today.day, nowWit.day);
      expect(today.hour, 0);
    });
  });

  group('BranchOption timezone/today', () {
    test('mem-parse timezone dan tanggal bisnis dari server', () {
      final branch = BranchOption.fromJson({
        'id': 'b1',
        'code': 'TTE',
        'name': 'Titik Nol Ternate',
        'isActive': true,
        'timezone': 'Asia/Jayapura',
        'today': '2026-12-20',
      });

      expect(branch.timezone, 'Asia/Jayapura');
      expect(branch.todayDate, DateTime(2026, 12, 20));
    });

    test('mendukung response lama tanpa timezone/today', () {
      final branch = BranchOption.fromJson({'id': 'b1', 'name': 'Lama'});

      expect(branch.timezone, 'Asia/Jakarta');
      expect(branch.todayDate, isNull);
    });
  });
}
