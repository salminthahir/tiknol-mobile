import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/branch.dart';
import '../models/revenue.dart';
import '../providers/auth_provider.dart';
import '../services/branch_service.dart';
import '../services/revenue_service.dart';

final revenueProvider =
    NotifierProvider<RevenueNotifier, RevenueState>(RevenueNotifier.new);

class RevenueState {
  final DateTime from;
  final DateTime to;
  final String? selectedBranchId;
  final List<BranchOption> branches;
  final RevenueData? data;
  final bool isLoading;
  final String? error;

  const RevenueState({
    required this.from,
    required this.to,
    this.selectedBranchId,
    this.branches = const [],
    this.data,
    this.isLoading = false,
    this.error,
  });

  factory RevenueState.initial() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return RevenueState(from: today, to: today);
  }

  RevenueState copyWith({
    DateTime? from,
    DateTime? to,
    String? selectedBranchId,
    List<BranchOption>? branches,
    RevenueData? data,
    bool? isLoading,
    String? error,
    bool clearData = false,
  }) {
    return RevenueState(
      from: from ?? this.from,
      to: to ?? this.to,
      selectedBranchId: selectedBranchId ?? this.selectedBranchId,
      branches: branches ?? this.branches,
      data: clearData ? null : (data ?? this.data),
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class RevenueNotifier extends Notifier<RevenueState> {
  @override
  RevenueState build() => RevenueState.initial();

  Future<void> fetch() async {
    final auth = ref.read(authProvider);
    final branchId = auth.isGlobalAccess
        ? (state.selectedBranchId ?? auth.branchId)
        : auth.branchId;

    state = state.copyWith(
      selectedBranchId: branchId,
      isLoading: true,
      error: null,
    );

    // Daftar cabang hanya relevan untuk user global. Kegagalan memuat daftar
    // tidak boleh memblokir layar; dropdown cukup disembunyikan.
    if (auth.isGlobalAccess && state.branches.isEmpty) {
      try {
        final branches = await ref.read(branchServiceProvider).getBranches();
        state = state.copyWith(branches: branches);
      } catch (_) {
        // biarkan daftar kosong
      }
    }

    if (branchId == null || branchId.isEmpty) {
      state = state.copyWith(
        isLoading: false,
        error: 'Sesi tidak memiliki cabang',
      );
      return;
    }

    try {
      final data = await ref.read(revenueServiceProvider).getRevenue(
            branchId: branchId,
            from: state.from,
            to: state.to,
          );
      state = state.copyWith(data: data, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> setRange(DateTime from, DateTime to) async {
    state = state.copyWith(
      from: DateTime(from.year, from.month, from.day),
      to: DateTime(to.year, to.month, to.day),
      clearData: true,
    );
    await fetch();
  }

  Future<void> setBranch(String branchId) async {
    final auth = ref.read(authProvider);
    if (!auth.isGlobalAccess || branchId == state.selectedBranchId) return;
    state = state.copyWith(
      selectedBranchId: branchId,
      clearData: true,
    );
    await fetch();
  }

  Future<void> refresh() => fetch();
}
