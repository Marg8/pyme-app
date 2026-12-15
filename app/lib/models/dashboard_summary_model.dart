import 'delivery_platform.dart';

/// KPIs agregados de una plataforma (fila de la RPC `dashboard_summary`).
class PlatformBreakdown {
  const PlatformBreakdown({
    required this.platform,
    required this.ordersCount,
    required this.grossSales,
    required this.promoDiscounts,
    required this.commissions,
    required this.refunds,
    required this.ingredientCost,
    required this.netProfit,
  });

  final DeliveryPlatform platform;
  final int ordersCount;
  final double grossSales;
  final double promoDiscounts;
  final double commissions;
  final double refunds;
  final double ingredientCost;
  final double netProfit;

  factory PlatformBreakdown.fromJson(Map<String, dynamic> json) =>
      PlatformBreakdown(
        platform: DeliveryPlatform.fromDb(json['platform'] as String),
        ordersCount: (json['orders_count'] as num).toInt(),
        grossSales: (json['gross_sales'] as num).toDouble(),
        promoDiscounts: (json['promo_discounts'] as num).toDouble(),
        commissions: (json['commissions'] as num).toDouble(),
        refunds: (json['refunds'] as num).toDouble(),
        ingredientCost: (json['ingredient_cost'] as num).toDouble(),
        netProfit: (json['net_profit'] as num).toDouble(),
      );
}

/// Resumen total del dashboard: suma de todas las plataformas visibles.
class DashboardSummaryModel {
  const DashboardSummaryModel({required this.breakdowns});

  final List<PlatformBreakdown> breakdowns;

  int get ordersCount => breakdowns.fold(0, (acc, b) => acc + b.ordersCount);
  double get grossSales => breakdowns.fold(0, (acc, b) => acc + b.grossSales);
  double get commissionsAndPromos => breakdowns.fold(
      0, (acc, b) => acc + b.commissions + b.promoDiscounts + b.refunds);
  double get ingredientCost =>
      breakdowns.fold(0, (acc, b) => acc + b.ingredientCost);
  double get netProfit => breakdowns.fold(0, (acc, b) => acc + b.netProfit);

  /// Margen neto global sobre ventas brutas.
  double get netMarginPct => grossSales > 0 ? netProfit / grossSales * 100 : 0;
}

/// Punto de la serie diaria de utilidad (RPC `profit_by_day`).
class DailyProfitPoint {
  const DailyProfitPoint({
    required this.day,
    required this.grossSales,
    required this.netProfit,
    required this.ordersCount,
  });

  final DateTime day;
  final double grossSales;
  final double netProfit;
  final int ordersCount;

  factory DailyProfitPoint.fromJson(Map<String, dynamic> json) =>
      DailyProfitPoint(
        day: DateTime.parse(json['day'] as String),
        grossSales: (json['gross_sales'] as num).toDouble(),
        netProfit: (json['net_profit'] as num).toDouble(),
        ordersCount: (json['orders_count'] as num).toInt(),
      );
}

/// Margen por platillo (RPC `margin_by_item`).
class ItemMargin {
  const ItemMargin({
    required this.menuItemId,
    required this.itemName,
    required this.unitsSold,
    required this.revenue,
    required this.allocatedFees,
    required this.ingredientCost,
    required this.netProfit,
    required this.marginPct,
  });

  final String menuItemId;
  final String itemName;
  final int unitsSold;
  final double revenue;
  final double allocatedFees;
  final double ingredientCost;
  final double netProfit;
  final double marginPct;

  factory ItemMargin.fromJson(Map<String, dynamic> json) => ItemMargin(
        menuItemId: json['menu_item_id'] as String,
        itemName: json['item_name'] as String,
        unitsSold: (json['units_sold'] as num).toInt(),
        revenue: (json['revenue'] as num).toDouble(),
        allocatedFees: (json['allocated_fees'] as num).toDouble(),
        ingredientCost: (json['ingredient_cost'] as num).toDouble(),
        netProfit: (json['net_profit'] as num).toDouble(),
        marginPct: (json['margin_pct'] as num).toDouble(),
      );
}
