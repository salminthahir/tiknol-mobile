import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../models/branch.dart';

final branchServiceProvider = Provider((ref) => BranchService(ref));

class BranchService {
  final Ref ref;
  BranchService(this.ref);

  ApiClient get _api => ref.read(apiClientProvider);

  Future<List<BranchOption>> getBranches() async {
    final response = await _api.client.get('/api/admin/branches');
    if (response.statusCode == 200) {
      final data = response.data as List<dynamic>;
      return data
          .map((e) => BranchOption.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    throw Exception(response.data['error'] ?? 'Gagal memuat daftar cabang');
  }
}
