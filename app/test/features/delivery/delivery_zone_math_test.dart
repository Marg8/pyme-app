import 'package:flutter_test/flutter_test.dart';
import 'package:delivery_profit/features/delivery/delivery_zone_math.dart';

void main() {
  const zones = [
    DeliveryZone(minKm: 0, maxKm: 3, cost: 25),
    DeliveryZone(minKm: 3, maxKm: 6, cost: 45),
  ];

  test('la distancia entre dos puntos iguales es 0', () {
    expect(haversineKm(19.4326, -99.1332, 19.4326, -99.1332), closeTo(0, 1e-9));
  });

  test('un grado de latitud equivale a ~111 km', () {
    expect(haversineKm(0, 0, 1, 0), closeTo(111.19, 0.05));
  });

  test('asigna el costo de la zona que contiene la distancia', () {
    expect(zoneCostFor(1.5, zones), 25);
    expect(zoneCostFor(4, zones), 45);
  });

  test('el límite superior de una zona pertenece a la siguiente', () {
    expect(zoneCostFor(3, zones), 45);
  });

  test('fuera de todas las zonas regresa null', () {
    expect(zoneCostFor(6, zones), isNull);
    expect(zoneCostFor(12, zones), isNull);
  });
}
