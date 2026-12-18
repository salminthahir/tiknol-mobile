import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/api_client.dart';
import '../models/revenue.dart';

final revenueServiceProvider = Provider((ref) => RevenueService(ref));

class RevenueService {
  final Ref ref;
  RevenueService(this.ref);

  ApiClient get _api => ref.read(apiClientProvider);

  Future<RevenueData> getRevenue({
    required String branchId,
    required DateTime from,
    required DateTime to,
  }) async {
    final dateFormat = DateFormat('yyyy-MM-dd');
    final response = await _api.client.get(
      '/api/admin/revenue',
      queryParameters: {
        if (branchId.isNotEmpty) 'branchId': branchId,
        'startDate': dateFormat.format(from),
        'endDate': dateFormat.format(to),
      },
    );

    if (response.statusCode == 200) {
      return RevenueData.fromJson(response.data as Map<String, dynamic>);
    }
    throw Exception(response.data['error'] ?? 'Gagal memuat revenue');
  }
}
