import 'delivery_platform.dart';

enum OrderStatus {
  completed('completed', 'Completada'),
  cancelled('cancelled', 'Cancelada'),
  refunded('refunded', 'Reembolsada');

  const OrderStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static OrderStatus fromDb(String value) =>
      values.firstWhere((s) => s.dbValue == value);
}

/// Orden de delivery con el desglose completo hasta utilidad neta real.
class OrderModel {
  const OrderModel({
    required this.id,
    required this.branchId,
    required this.platform,
    required this.externalOrderId,
    required this.status,
    required this.grossSubtotal,
    required this.promoDiscount,
    required this.platformCommission,
    required this.refundsAmount,
    required this.totalIngredientCost,
    required this.netPayoutEstimated,
    required this.netProfitReal,
    required this.orderedAt,
    this.items = const [],
  });

  final String id;
  final String branchId;
  final DeliveryPlatform platform;
  final String externalOrderId;
  final OrderStatus status;
  final double grossSubtotal;
  final double promoDiscount;
  final double platformCommission;
  final double refundsAmount;
  final double totalIngredientCost;
  final double netPayoutEstimated;
  final double netProfitReal;
  final DateTime orderedAt;
  final List<OrderItemModel> items;

  factory OrderModel.fromJson(Map<String, dynamic> json) => OrderModel(
        id: json['id'] as String,
        branchId: json['branch_id'] as String,
        platform: DeliveryPlatform.fromDb(json['platform_name'] as String),
        externalOrderId: json['external_order_id'] as String,
        status: OrderStatus.fromDb(json['order_status'] as String),
        grossSubtotal: (json['gross_subtotal'] as num).toDouble(),
        promoDiscount: (json['promo_discount'] as num).toDouble(),
        platformCommission: (json['platform_commission'] as num).toDouble(),
        refundsAmount: (json['refunds_amount'] as num).toDouble(),
        totalIngredientCost: (json['total_ingredient_cost'] as num).toDouble(),
        netPayoutEstimated: (json['net_payout_estimated'] as num).toDouble(),
        netProfitReal: (json['net_profit_real'] as num).toDouble(),
        orderedAt: DateTime.parse(json['ordered_at'] as String).toLocal(),
        items: (json['order_items'] as List<dynamic>? ?? [])
            .map((e) => OrderItemModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// Línea de una orden.
class OrderItemModel {
  const OrderItemModel({
    required this.id,
    required this.orderId,
    required this.menuItemId,
    required this.quantity,
    required this.unitPrice,
    required this.unitIngredientCost,
  });

  final String id;
  final String orderId;
  final String? menuItemId;
  final int quantity;
  final double unitPrice;
  final double unitIngredientCost;

  factory OrderItemModel.fromJson(Map<String, dynamic> json) => OrderItemModel(
        id: json['id'] as String,
        orderId: json['order_id'] as String,
        menuItemId: json['menu_item_id'] as String?,
        quantity: (json['quantity'] as num).toInt(),
        unitPrice: (json['unit_price'] as num).toDouble(),
        unitIngredientCost: (json['unit_ingredient_cost'] as num).toDouble(),
      );
}
