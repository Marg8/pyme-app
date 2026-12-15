import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../models/branch_model.dart';
import '../../../models/dashboard_summary_model.dart';
import '../../../models/delivery_platform.dart';

/// Filtros activos del dashboard.
class DashboardFilters {
  const DashboardFilters({
    required this.from,
    required this.to,
    this.branchId,
    this.platforms = const {
      DeliveryPlatform.didi,
      DeliveryPlatform.rappi,
      DeliveryPlatform.uberEats,
    },
  });

  final DateTime from;
  final DateTime to;
  final String? branchId; // null = todas las sucursales
  final Set<DeliveryPlatform> platforms;

  DashboardFilters copyWith({
    DateTime? from,
    DateTime? to,
    String? Function()? branchId,
    Set<DeliveryPlatform>? platforms,
  }) =>
      DashboardFilters(
        from: from ?? this.from,
        to: to ?? this.to,
        branchId: branchId != null ? branchId() : this.branchId,
        platforms: platforms ?? this.platforms,
      );

  Map<String, dynamic> toRpcParams() => {
        'p_from': from.toUtc().toIso8601String(),
        // `to` es inclusivo en la UI; la RPC usa `<`, así que sumamos un día.
        'p_to': to.add(const Duration(days: 1)).toUtc().toIso8601String(),
        'p_branch_id': branchId,
        'p_platforms': platforms.length == DeliveryPlatform.values.length
            ? null
            : platforms.map((p) => p.dbValue).toList(),
      };

  @override
  bool operator ==(Object other) =>
      other is DashboardFilters &&
      other.from == from &&
      other.to == to &&
      other.branchId == branchId &&
      other.platforms.length == platforms.length &&
      other.platforms.containsAll(platforms);

  @override
  int get hashCode => Object.hash(from, to, branchId, platforms.length);
}

/// Acceso a datos del dashboard vía RPCs de Supabase (respetan RLS).
class DashboardRepository {
  DashboardRepository(this._client);

  final SupabaseClient _client;

  Future<List<BranchModel>> fetchBranches() async {
    final rows = await _client.from('branches').select().order('name');
    return (rows as List<dynamic>)
        .map((e) => BranchModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<DashboardSummaryModel> fetchSummary(DashboardFilters f) async {
    final rows = await _client.rpc<List<dynamic>>(
      'dashboard_summary',
      params: f.toRpcParams(),
    );
    return DashboardSummaryModel(
      breakdowns: rows
          .map((e) => PlatformBreakdown.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<List<DailyProfitPoint>> fetchDailyProfit(DashboardFilters f) async {
    final rows = await _client.rpc<List<dynamic>>(
      'profit_by_day',
      params: f.toRpcParams(),
    );
    return rows
        .map((e) => DailyProfitPoint.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<ItemMargin>> fetchItemMargins(DashboardFilters f) async {
    final rows = await _client.rpc<List<dynamic>>(
      'margin_by_item',
      params: f.toRpcParams(),
    );
    return rows
        .map((e) => ItemMargin.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
