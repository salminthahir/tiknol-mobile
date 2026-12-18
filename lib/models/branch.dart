class BranchOption {
  final String id;
  final String code;
  final String name;
  final bool isActive;

  const BranchOption({
    required this.id,
    this.code = '',
    this.name = '',
    this.isActive = true,
  });

  factory BranchOption.fromJson(Map<String, dynamic> json) {
    return BranchOption(
      id: (json['id'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      isActive: json['isActive'] ?? true,
    );
  }
}
