/// Platillo del menú con su costo de receta (food cost).
class MenuItemModel {
  const MenuItemModel({
    required this.id,
    required this.restaurantId,
    required this.sku,
    required this.name,
    required this.basePrice,
    required this.ingredientCost,
    required this.prepTimeMin,
    this.isActive = true,
  });

  final String id;
  final String restaurantId;
  final String sku;
  final String name;
  final double basePrice;
  final double ingredientCost;
  final int prepTimeMin;
  final bool isActive;

  /// Porcentaje del precio que se va en insumos.
  double get foodCostPct =>
      basePrice > 0 ? ingredientCost / basePrice * 100 : 0;

  factory MenuItemModel.fromJson(Map<String, dynamic> json) => MenuItemModel(
        id: json['id'] as String,
        restaurantId: json['restaurant_id'] as String,
        sku: json['sku'] as String,
        name: json['name'] as String,
        basePrice: (json['base_price'] as num).toDouble(),
        ingredientCost: (json['ingredient_cost'] as num).toDouble(),
        prepTimeMin: (json['prep_time_min'] as num).toInt(),
        isActive: json['is_active'] as bool? ?? true,
      );

  /// Payload para insertar/actualizar en Supabase (sin `id` autogenerado).
  Map<String, dynamic> toInsertJson() => {
        'restaurant_id': restaurantId,
        'sku': sku,
        'name': name,
        'base_price': basePrice,
        'ingredient_cost': ingredientCost,
        'prep_time_min': prepTimeMin,
        'is_active': isActive,
      };
}
