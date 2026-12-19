import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import '../core/api_client.dart';
import '../core/branch_time.dart';
import '../models/payment_status.dart';
import '../providers/auth_provider.dart';
import '../services/order_service.dart';

/// Ringkasan cek pending hari ini, dipakai tombol refresh History untuk
/// menentukan isi dan warna SnackBar tanpa membuka tiap order satu per satu.
class PendingCheckSummary {
  final int checked;
  final int paid;
  final int failed;
  final int errors;

  const PendingCheckSummary({
    this.checked = 0,
    this.paid = 0,
    this.failed = 0,
    this.errors = 0,
  });

  int get changed => paid + failed;
}

class HistoryState {
  final List<dynamic> orders;
  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final bool hasMore;
  final DateTime? from;
  final DateTime? to;
  final String? status;
  final String? paymentType;
  final String searchQuery;

  const HistoryState({
    this.orders = const [],
    this.page = 1,
    this.limit = 50,
    this.total = 0,
    this.totalPages = 0,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.hasMore = true,
    this.from,
    this.to,
    this.status,
    this.paymentType,
    this.searchQuery = '',
  });

  HistoryState copyWith({
    List<dynamic>? orders,
    int? page,
    int? limit,
    int? total,
    int? totalPages,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    bool? hasMore,
    DateTime? from,
    DateTime? to,
    String? status,
    String? paymentType,
    String? searchQuery,
    bool clearDates = false,
  }) {
    return HistoryState(
      orders: orders ?? this.orders,
      page: page ?? this.page,
      limit: limit ?? this.limit,
      total: total ?? this.total,
      totalPages: totalPages ?? this.totalPages,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: error,
      hasMore: hasMore ?? this.hasMore,
      from: clearDates ? null : (from ?? this.from),
      to: clearDates ? null : (to ?? this.to),
      status: status ?? this.status,
      paymentType: paymentType ?? this.paymentType,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class HistoryNotifier extends Notifier<HistoryState> {
  bool _checkingPending = false;

  @override
  HistoryState build() => const HistoryState();

  Future<void> fetch() async {
    state = state.copyWith(isLoading: true, error: null, page: 1);
    try {
      final orders = await _fetchPage(1);
      state = state.copyWith(
        orders: orders,
        isLoading: false,
        hasMore: state.page < state.totalPages,
      );
    } on DioException catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.message ?? 'Gagal memuat data',
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore) return;
    final nextPage = state.page + 1;
    state = state.copyWith(isLoadingMore: true);
    try {
      final moreOrders = await _fetchPage(nextPage);
      state = state.copyWith(
        orders: [...state.orders, ...moreOrders],
        page: nextPage,
        isLoadingMore: false,
        hasMore: nextPage < state.totalPages,
      );
    } on DioException catch (e) {
      state = state.copyWith(
        isLoadingMore: false,
        error: e.message ?? 'Gagal memuat data',
      );
    }
  }

  Future<List<dynamic>> _fetchPage(int page) async {
    final auth = ref.read(authProvider);
    final api = ref.read(apiClientProvider);

    final branchId = auth.branchId ?? '';
    final queryParams = <String, String>{
      if (branchId.isNotEmpty) 'branchId': branchId,
      'page': page.toString(),
      'limit': state.limit.toString(),
      if (state.from != null)
        'from': DateFormat('yyyy-MM-dd').format(state.from!),
      if (state.to != null) 'to': DateFormat('yyyy-MM-dd').format(state.to!),
      if (state.status != null && state.status != 'ALL')
        'status': state.status!,
      if (state.paymentType != null && state.paymentType != 'ALL')
        'paymentType': state.paymentType!,
      if (state.searchQuery.isNotEmpty) 'q': state.searchQuery,
    };

    final uri = Uri(
      path: '/api/admin/pos-history',
      queryParameters: queryParams.isNotEmpty ? queryParams : null,
    );

    final response = await api.client.get(uri.toString());

    if (response.statusCode == 200) {
      // New paginated format: { data: [...], meta: {...} }
      if (response.data is Map && response.data['data'] is List) {
        final meta = response.data['meta'] as Map<String, dynamic>? ?? {};
        state = state.copyWith(
          total: (meta['total'] ?? 0) as int,
          totalPages: (meta['totalPages'] ?? 1) as int,
        );
        return response.data['data'] as List<dynamic>;
      }
      // Legacy format: [...] (fallback)
      if (response.data is List) {
        final list = response.data as List<dynamic>;
        state = state.copyWith(total: list.length, totalPages: 1);
        return list;
      }
    }
    return [];
  }

  /// Refresh daftar sekaligus cek semua pembayaran QRIS PENDING hari ini.
  /// Filter layar tidak diubah; kalau ada status yang berubah, daftar diambil
  /// ulang sekali agar badge order ikut segar. Mengembalikan null kalau
  /// pengecekan sebelumnya belum selesai supaya tap beruntun diabaikan.
  Future<PendingCheckSummary?> refreshWithPendingCheck() async {
    if (_checkingPending) return null;
    _checkingPending = true;
    try {
      await fetch();
      final ids = await _fetchPendingTodayIds();
      if (ids.isEmpty) return const PendingCheckSummary();

      final service = ref.read(orderServiceProvider);
      var paid = 0;
      var failed = 0;
      var errors = 0;

      // Lima request paralel per gelombang: jauh lebih cepat dari sekuensial,
      // tapi tetap membatasi beban ke Duitku.
      for (var i = 0; i < ids.length; i += 5) {
        final end = i + 5 > ids.length ? ids.length : i + 5;
        final results = await Future.wait(
          ids.sublist(i, end).map((id) async {
            try {
              return await service.checkPaymentStatus(id);
            } catch (_) {
              return null;
            }
          }),
        );
        for (final status in results) {
          if (status == null) {
            errors++;
          } else if (status == PaymentStatus.paid) {
            paid++;
          } else if (status != PaymentStatus.pending) {
            failed++;
          }
        }
      }

      if (paid + failed > 0) await fetch();
      return PendingCheckSummary(
        checked: ids.length,
        paid: paid,
        failed: failed,
        errors: errors,
      );
    } finally {
      _checkingPending = false;
    }
  }

  /// Ambil id pending hari ini langsung dari endpoint, mengabaikan filter
  /// layar. Hanya QRIS/ONLINE yang punya transaksi Duitku untuk dicek.
  Future<List<String>> _fetchPendingTodayIds() async {
    final auth = ref.read(authProvider);
    final api = ref.read(apiClientProvider);
    // Tanggal bisnis cabang, bukan tanggal perangkat.
    final tz = ref.read(authProvider).branchTimezone;
    final today = DateFormat('yyyy-MM-dd').format(branchToday(tz));
    final branchId = auth.branchId ?? '';
    final params = <String, String>{
      if (branchId.isNotEmpty) 'branchId': branchId,
      'status': 'PENDING',
      'from': today,
      'to': today,
      'page': '1',
      'limit': '200',
    };
    final response = await api.client.get(
      Uri(path: '/api/admin/pos-history', queryParameters: params).toString(),
    );
    final raw = response.data;
    final list = raw is Map ? raw['data'] : raw;
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .where((order) {
          final type = (order['paymentType'] ?? '').toString().toUpperCase();
          return type == 'QRIS' || type == 'ONLINE';
        })
        .map((order) => order['id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toList();
  }

  void setDateRange(DateTime from, DateTime to) {
    state = state.copyWith(from: from, to: to, page: 1);
    fetch();
  }

  void clearDateRange() {
    state = state.copyWith(clearDates: true, page: 1);
    fetch();
  }

  void setStatus(String? s) {
    state = state.copyWith(status: s, page: 1);
    fetch();
  }

  void setPaymentType(String? p) {
    state = state.copyWith(paymentType: p, page: 1);
    fetch();
  }

  void setSearch(String q) {
    state = state.copyWith(searchQuery: q, page: 1);
    fetch();
  }

  void clearSearch() {
    state = state.copyWith(searchQuery: '', page: 1);
    fetch();
  }

  void resetFilters() {
    state = const HistoryState();
    fetch();
  }
}

final historyProvider = NotifierProvider<HistoryNotifier, HistoryState>(
  HistoryNotifier.new,
);
