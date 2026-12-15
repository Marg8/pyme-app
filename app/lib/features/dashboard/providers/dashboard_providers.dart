import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../models/branch_model.dart';
import '../../../models/dashboard_summary_model.dart';
import '../../../models/delivery_platform.dart';
import '../data/dashboard_repository.dart';

final supabaseClientProvider =
    Provider<SupabaseClient>((ref) => Supabase.instance.client);

final dashboardRepositoryProvider = Provider<DashboardRepository>(
  (ref) => DashboardRepository(ref.watch(supabaseClientProvider)),
);

/// Rangos rápidos de fecha para los filtros del dashboard.
enum DateRangePreset {
  today('Hoy'),
  last7('7 días'),
  last30('30 días'),
  thisMonth('Este mes');

  const DateRangePreset(this.label);
  final String label;
}

typedef DateRange = ({DateTime from, DateTime to});

/// Calcula el rango inclusivo de [preset] tomando [now] como día actual.
DateRange dateRangeFor(DateRangePreset preset, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  // Aritmética de calendario (no Duration): evita desfase de hora en cambios
  // de horario de verano.
  DateTime daysAgo(int days) =>
      DateTime(today.year, today.month, today.day - days);
  return switch (preset) {
    DateRangePreset.today => (from: today, to: today),
    DateRangePreset.last7 => (from: daysAgo(6), to: today),
    DateRangePreset.last30 => (from: daysAgo(29), to: today),
    DateRangePreset.thisMonth => (
        from: DateTime(now.year, now.month),
        to: today
      ),
  };
}

/// Filtros por defecto: últimos 30 días, todas las sucursales y plataformas.
DashboardFilters defaultDashboardFilters(DateTime now) {
  final range = dateRangeFor(DateRangePreset.last30, now);
  return DashboardFilters(from: range.from, to: range.to);
}

/// Devuelve el preset que coincide exactamente con el rango de [filters].
DateRangePreset? matchingDatePreset(DashboardFilters filters, DateTime now) {
  for (final preset in DateRangePreset.values) {
    final range = dateRangeFor(preset, now);
    if (range.from == filters.from && range.to == filters.to) return preset;
  }
  return null;
}

/// Estado de los filtros (rango de fechas, sucursal y plataformas).
class DashboardFiltersNotifier extends Notifier<DashboardFilters> {
  @override
  DashboardFilters build() => defaultDashboardFilters(DateTime.now());

  void setDateRange(DateTime from, DateTime to) {
    state = state.copyWith(from: from, to: to);
  }

  void applyPreset(DateRangePreset preset) {
    final range = dateRangeFor(preset, DateTime.now());
    state = state.copyWith(from: range.from, to: range.to);
  }

  void resetFilters() {
    state = defaultDashboardFilters(DateTime.now());
  }

  void setBranch(String? branchId) {
    state = state.copyWith(branchId: () => branchId);
  }

  void togglePlatform(DeliveryPlatform platform) {
    final next = {...state.platforms};
    if (next.contains(platform)) {
      // Siempre debe quedar al menos una plataforma seleccionada.
      if (next.length > 1) next.remove(platform);
    } else {
      next.add(platform);
    }
    state = state.copyWith(platforms: next);
  }
}

final dashboardFiltersProvider =
    NotifierProvider<DashboardFiltersNotifier, DashboardFilters>(
        DashboardFiltersNotifier.new);

final branchesProvider = FutureProvider<List<BranchModel>>(
  (ref) async {
    try {
      return await ref.watch(dashboardRepositoryProvider).fetchBranches();
    } catch (_) {
      return const [
        BranchModel(
          id: 'demo-centro',
          restaurantId: 'demo',
          name: 'Sucursal Centro',
          address: 'CDMX',
        ),
        BranchModel(
          id: 'demo-narvarte',
          restaurantId: 'demo',
          name: 'Sucursal Narvarte',
          address: 'CDMX',
        ),
      ];
    }
  },
);

final dashboardSummaryProvider =
    FutureProvider.autoDispose<DashboardSummaryModel>((ref) {
  final filters = ref.watch(dashboardFiltersProvider);
  return ref
      .watch(dashboardRepositoryProvider)
      .fetchSummary(filters)
      .catchError(
        (_) => DashboardSummaryModel(
          breakdowns: const [
            PlatformBreakdown(
              platform: DeliveryPlatform.didi,
              ordersCount: 486,
              grossSales: 18240,
              promoDiscounts: 1450,
              commissions: 5107,
              refunds: 620,
              ingredientCost: 4865,
              netProfit: 6198,
            ),
            PlatformBreakdown(
              platform: DeliveryPlatform.rappi,
              ordersCount: 624,
              grossSales: 23820,
              promoDiscounts: 2100,
              commissions: 7146,
              refunds: 980,
              ingredientCost: 6358,
              netProfit: 7236,
            ),
            PlatformBreakdown(
              platform: DeliveryPlatform.uberEats,
              ordersCount: 518,
              grossSales: 19640,
              promoDiscounts: 1700,
              commissions: 5985,
              refunds: 760,
              ingredientCost: 5242,
              netProfit: 5953,
            ),
          ],
        ),
      );
});

final dailyProfitProvider =
    FutureProvider.autoDispose<List<DailyProfitPoint>>((ref) {
  final filters = ref.watch(dashboardFiltersProvider);
  return ref
      .watch(dashboardRepositoryProvider)
      .fetchDailyProfit(filters)
      .catchError(
    (_) {
      final now = DateTime.now();
      final values = [760, 845, 812, 910, 1024, 940, 1180];
      return [
        for (var i = 0; i < values.length; i++)
          DailyProfitPoint(
            day: now.subtract(Duration(days: values.length - i - 1)),
            grossSales: values[i] * 3.2,
            netProfit: values[i].toDouble(),
            ordersCount: 48 + i * 6,
          ),
      ];
    },
  );
});

final itemMarginsProvider = FutureProvider.autoDispose<List<ItemMargin>>((ref) {
  final filters = ref.watch(dashboardFiltersProvider);
  return ref
      .watch(dashboardRepositoryProvider)
      .fetchItemMargins(filters)
      .catchError(
        (_) => const [
          ItemMargin(
            menuItemId: 'demo-1',
            itemName: 'Hamburguesa doble',
            unitsSold: 184,
            revenue: 32936,
            allocatedFees: 9841,
            ingredientCost: 9568,
            netProfit: 13527,
            marginPct: 41.1,
          ),
          ItemMargin(
            menuItemId: 'demo-2',
            itemName: 'Alitas BBQ',
            unitsSold: 142,
            revenue: 21158,
            allocatedFees: 6328,
            ingredientCost: 6674,
            netProfit: 8156,
            marginPct: 38.5,
          ),
          ItemMargin(
            menuItemId: 'demo-3',
            itemName: 'Papas gajo',
            unitsSold: 268,
            revenue: 18492,
            allocatedFees: 5520,
            ingredientCost: 3752,
            netProfit: 9220,
            marginPct: 49.9,
          ),
          ItemMargin(
            menuItemId: 'demo-4',
            itemName: 'Boneless',
            unitsSold: 96,
            revenue: 16224,
            allocatedFees: 4850,
            ingredientCost: 5280,
            netProfit: 6094,
            marginPct: 37.6,
          ),
        ],
      );
});
