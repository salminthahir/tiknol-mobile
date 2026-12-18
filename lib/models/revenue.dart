class RevenueSummary {
  final int grossRevenue;
  final int totalFee;
  final int netRevenue;
  final int totalExpense;
  final int netProfit;
  final int totalOrders;
  final double avgOrderValue;

  const RevenueSummary({
    this.grossRevenue = 0,
    this.totalFee = 0,
    this.netRevenue = 0,
    this.totalExpense = 0,
    this.netProfit = 0,
    this.totalOrders = 0,
    this.avgOrderValue = 0,
  });

  factory RevenueSummary.fromJson(Map<String, dynamic> json) {
    int asInt(String key) => (json[key] as num?)?.toInt() ?? 0;
    return RevenueSummary(
      grossRevenue: asInt('grossRevenue'),
      totalFee: asInt('totalFee'),
      netRevenue: asInt('netRevenue'),
      totalExpense: asInt('totalExpense'),
      netProfit: asInt('netProfit'),
      totalOrders: asInt('totalOrders'),
      avgOrderValue: (json['avgOrderValue'] as num?)?.toDouble() ?? 0,
    );
  }
}

class RevenueChartPoint {
  final String name;
  final int value;
  final String? date;

  const RevenueChartPoint({required this.name, required this.value, this.date});

  factory RevenueChartPoint.fromJson(Map<String, dynamic> json) {
    return RevenueChartPoint(
      name: (json['name'] ?? '').toString(),
      value: (json['value'] as num?)?.toInt() ?? 0,
      date: json['date'] as String?,
    );
  }
}

class PaymentMethodStat {
  final String name;
  final int count;
  final int gross;
  final int fee;
  final int net;

  const PaymentMethodStat({
    required this.name,
    this.count = 0,
    this.gross = 0,
    this.fee = 0,
    this.net = 0,
  });

  factory PaymentMethodStat.fromJson(Map<String, dynamic> json) {
    return PaymentMethodStat(
      name: (json['name'] ?? '').toString(),
      count: (json['count'] as num?)?.toInt() ?? 0,
      gross: (json['gross'] as num?)?.toInt() ?? 0,
      fee: (json['fee'] as num?)?.toInt() ?? 0,
      net: (json['net'] as num?)?.toInt() ?? 0,
    );
  }
}

class TopProductStat {
  final String name;
  final int qty;
  final int revenue;

  const TopProductStat({
    required this.name,
    this.qty = 0,
    this.revenue = 0,
  });

  factory TopProductStat.fromJson(Map<String, dynamic> json) {
    return TopProductStat(
      name: (json['name'] ?? '').toString(),
      qty: (json['qty'] as num?)?.toInt() ?? 0,
      revenue: (json['revenue'] as num?)?.toInt() ?? 0,
    );
  }
}

class RevenueExpense {
  final String id;
  final int amount;
  final String category;
  final String? note;
  final String? cashierName;
  final DateTime? createdAt;

  const RevenueExpense({
    required this.id,
    required this.amount,
    required this.category,
    this.note,
    this.cashierName,
    this.createdAt,
  });

  factory RevenueExpense.fromJson(Map<String, dynamic> json) {
    final rawDate = json['createdAt'] as String?;
    return RevenueExpense(
      id: (json['id'] ?? '').toString(),
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      category: (json['category'] ?? 'LAINNYA').toString(),
      note: json['note'] as String?,
      cashierName: json['cashierName'] as String?,
      createdAt: rawDate != null ? DateTime.tryParse(rawDate) : null,
    );
  }

  String get categoryLabel {
    switch (category) {
      case 'BAHAN_BAKU':
        return 'Bahan Baku';
      case 'OPERASIONAL':
        return 'Operasional';
      default:
        return 'Lainnya';
    }
  }
}

class RevenueExpenseSummary {
  final int total;
  final List<RevenueExpense> entries;

  const RevenueExpenseSummary({this.total = 0, this.entries = const []});

  factory RevenueExpenseSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const RevenueExpenseSummary();
    return RevenueExpenseSummary(
      total: (json['total'] as num?)?.toInt() ?? 0,
      entries: (json['entries'] as List<dynamic>?)
              ?.map((e) => RevenueExpense.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}

class RevenueData {
  final String? branchId;
  final RevenueSummary summary;
  final List<RevenueChartPoint> chartData;
  final List<PaymentMethodStat> paymentMethods;
  final List<TopProductStat> topProducts;
  final RevenueExpenseSummary expenses;

  const RevenueData({
    this.branchId,
    this.summary = const RevenueSummary(),
    this.chartData = const [],
    this.paymentMethods = const [],
    this.topProducts = const [],
    this.expenses = const RevenueExpenseSummary(),
  });

  factory RevenueData.fromJson(Map<String, dynamic> json) {
    return RevenueData(
      branchId: json['branchId'] as String?,
      summary: RevenueSummary.fromJson(
        (json['summary'] as Map<String, dynamic>?) ?? const {},
      ),
      chartData: (json['chartData'] as List<dynamic>?)
              ?.map((e) => RevenueChartPoint.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      paymentMethods: (json['paymentMethods'] as List<dynamic>?)
              ?.map((e) => PaymentMethodStat.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      topProducts: (json['topProducts'] as List<dynamic>?)
              ?.map((e) => TopProductStat.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      expenses: RevenueExpenseSummary.fromJson(
        json['expenses'] as Map<String, dynamic>?,
      ),
    );
  }
}
