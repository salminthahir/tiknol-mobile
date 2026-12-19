import 'package:intl/intl.dart';

/// Offset tetap zona waktu cabang (Indonesia tidak memakai DST).
int branchOffsetHours(String? timezone) {
  switch (timezone) {
    case 'Asia/Makassar':
      return 8; // WITA
    case 'Asia/Jayapura':
      return 9; // WIT
    case 'Asia/Jakarta':
    default:
      return 7; // WIB
  }
}

/// Geser sebuah instant ke zona waktu cabang. Komponen tanggal/jam pada hasil
/// bisa diformat langsung dengan DateFormat.
DateTime toBranchTime(DateTime instant, String? timezone) {
  final shifted =
      instant.toUtc().add(Duration(hours: branchOffsetHours(timezone)));
  return DateTime.utc(
    shifted.year,
    shifted.month,
    shifted.day,
    shifted.hour,
    shifted.minute,
    shifted.second,
    shifted.millisecond,
  );
}

/// "Sekarang" dalam zona waktu cabang, direpresentasikan sebagai UTC yang
/// sudah digeser. Komponen tanggal/jamnya bisa langsung diformat dengan
/// DateFormat tanpa konversi ke zona waktu perangkat.
DateTime nowInBranch(String? timezone) => toBranchTime(DateTime.now(), timezone);

/// Tanggal bisnis hari ini (tanpa jam) di zona waktu cabang.
DateTime branchToday(String? timezone) {
  final now = nowInBranch(timezone);
  return DateTime(now.year, now.month, now.day);
}

/// Format sebuah instant (UTC/local, sama saja) ke pola tertentu dalam zona
/// waktu cabang. Contoh: formatInBranchTz(utc, 'Asia/Jayapura', 'HH:mm').
String formatInBranchTz(DateTime instant, String? timezone, String pattern) {
  return DateFormat(pattern).format(toBranchTime(instant, timezone));
}
