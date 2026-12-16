import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'delivery_zone_math.dart';

/// Centro por defecto (CDMX) cuando el restaurante aún no tiene ubicación.
const defaultMapCenter = LatLng(19.4326, -99.1332);

const _zoneColors = [
  Color(0xFF2E7D32),
  Color(0xFF1565C0),
  Color(0xFFEF6C00),
  Color(0xFF6A1B9A),
  Color(0xFFC62828),
];

/// Mapa de zonas de reparto: anillos por km desde el restaurante, con toque para
/// fijar un punto (restaurante o cliente).
class DeliveryZoneMap extends StatelessWidget {
  const DeliveryZoneMap({
    super.key,
    this.origin,
    this.customer,
    this.zones = const [],
    this.onTap,
    this.height = 340,
  });

  final LatLng? origin;
  final LatLng? customer;
  final List<DeliveryZone> zones;
  final ValueChanged<LatLng>? onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final center = origin ?? customer ?? defaultMapCenter;
    final sortedZones = [...zones]..sort((a, b) => b.maxKm.compareTo(a.maxKm));

    return SizedBox(
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: FlutterMap(
          options: MapOptions(
            initialCenter: center,
            initialZoom: 13,
            onTap: onTap == null ? null : (_, point) => onTap!(point),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'delivery_profit',
            ),
            if (origin != null && sortedZones.isNotEmpty)
              CircleLayer(
                circles: [
                  for (var i = 0; i < sortedZones.length; i++)
                    CircleMarker(
                      point: origin!,
                      radius: sortedZones[i].maxKm * 1000,
                      useRadiusInMeter: true,
                      color: _zoneColors[zones.indexOf(sortedZones[i]) %
                              _zoneColors.length]
                          .withValues(alpha: .12),
                      borderColor: _zoneColors[
                          zones.indexOf(sortedZones[i]) % _zoneColors.length],
                      borderStrokeWidth: 2,
                    ),
                ],
              ),
            MarkerLayer(
              markers: [
                if (origin != null)
                  Marker(
                    point: origin!,
                    width: 40,
                    height: 40,
                    child: Tooltip(
                      message: 'Restaurante',
                      child: Icon(Icons.storefront,
                          color: scheme.primary, size: 36),
                    ),
                  ),
                if (customer != null)
                  Marker(
                    point: customer!,
                    width: 40,
                    height: 40,
                    child: Tooltip(
                      message: 'Cliente',
                      child: Icon(Icons.location_on,
                          color: scheme.error, size: 36),
                    ),
                  ),
              ],
            ),
            RichAttributionWidget(
              attributions: [
                TextSourceAttribution('© OpenStreetMap contributors'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Leyenda con el color y rango de cada zona.
class DeliveryZoneLegend extends StatelessWidget {
  const DeliveryZoneLegend({super.key, required this.zones});

  final List<DeliveryZone> zones;

  @override
  Widget build(BuildContext context) {
    if (zones.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        for (var i = 0; i < zones.length; i++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: _zoneColors[i % _zoneColors.length],
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text('${zones[i].minKm}–${zones[i].maxKm} km'),
            ],
          ),
      ],
    );
  }
}
