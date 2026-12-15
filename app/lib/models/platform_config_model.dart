import 'delivery_platform.dart';

/// Configuración de comisiones de una plataforma para una sucursal.
class PlatformConfigModel {
  const PlatformConfigModel({
    required this.id,
    required this.branchId,
    required this.platform,
    required this.commissionRatePct,
    required this.fixedFee,
    required this.isActive,
  });

  final String id;
  final String branchId;
  final DeliveryPlatform platform;
  final double commissionRatePct;
  final double fixedFee;
  final bool isActive;

  factory PlatformConfigModel.fromJson(Map<String, dynamic> json) =>
      PlatformConfigModel(
        id: json['id'] as String,
        branchId: json['branch_id'] as String,
        platform: DeliveryPlatform.fromDb(json['platform_name'] as String),
        commissionRatePct: (json['commission_rate_pct'] as num).toDouble(),
        fixedFee: (json['fixed_fee'] as num).toDouble(),
        isActive: json['is_active'] as bool,
      );

  Map<String, dynamic> toUpdateJson() => {
        'commission_rate_pct': commissionRatePct,
        'fixed_fee': fixedFee,
        'is_active': isActive,
      };
}
