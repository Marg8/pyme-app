import 'dart:math' as math;

/// Zona de reparto por kilómetros desde la sucursal.
class DeliveryZone {
  const DeliveryZone({
    required this.minKm,
    required this.maxKm,
    required this.cost,
  });

  final double minKm;
  final double maxKm;
  final double cost;

  bool contains(double km) => km >= minKm && km < maxKm;
}

/// Distancia en km entre dos coordenadas (Haversine). Igual que `haversine_km` en SQL.
double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const earthRadiusKm = 6371.0;
  double rad(double deg) => deg * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * earthRadiusKm * math.asin(math.sqrt(a));
}

/// Costo de envío para una distancia, o null si queda fuera de todas las zonas.
/// Redondea la distancia a 2 decimales como hace el trigger de la base de datos.
double? zoneCostFor(double km, List<DeliveryZone> zones) {
  final rounded = double.parse(km.toStringAsFixed(2));
  DeliveryZone? match;
  for (final z in zones) {
    if (z.contains(rounded) && (match == null || z.minKm > match.minKm)) {
      match = z;
    }
  }
  return match?.cost;
}
