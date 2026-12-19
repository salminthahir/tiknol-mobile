class BranchOption {
  final String id;
  final String code;
  final String name;
  final bool isActive;
  final String timezone;
  final String? today;

  const BranchOption({
    required this.id,
    this.code = '',
    this.name = '',
    this.isActive = true,
    this.timezone = 'Asia/Jakarta',
    this.today,
  });

  /// Tanggal bisnis hari ini versi cabang (dari server), null bila response
  /// lama belum menyertakannya.
  DateTime? get todayDate {
    final raw = today;
    if (raw == null || raw.isEmpty) return null;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  factory BranchOption.fromJson(Map<String, dynamic> json) {
    return BranchOption(
      id: (json['id'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      isActive: json['isActive'] ?? true,
      timezone: (json['timezone'] ?? 'Asia/Jakarta').toString(),
      today: json['today']?.toString(),
    );
  }
}
