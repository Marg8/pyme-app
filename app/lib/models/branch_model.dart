/// Sucursal de un restaurante.
class BranchModel {
  const BranchModel({
    required this.id,
    required this.restaurantId,
    required this.name,
    this.address,
  });

  final String id;
  final String restaurantId;
  final String name;
  final String? address;

  factory BranchModel.fromJson(Map<String, dynamic> json) => BranchModel(
        id: json['id'] as String,
        restaurantId: json['restaurant_id'] as String,
        name: json['name'] as String,
        address: json['address'] as String?,
      );
}
