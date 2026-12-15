import 'package:delivery_profit/features/dashboard/providers/dashboard_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 25, 15, 30);

  test('los rangos rápidos son inclusivos y parten del día actual', () {
    expect(
      dateRangeFor(DateRangePreset.today, now),
      (from: DateTime(2026, 11, 25), to: DateTime(2026, 11, 25)),
    );
    expect(
      dateRangeFor(DateRangePreset.last7, now).from,
      DateTime(2026, 11, 19),
    );
    expect(
      dateRangeFor(DateRangePreset.last30, now).from,
      DateTime(2026, 10, 27),
    );
    expect(
      dateRangeFor(DateRangePreset.thisMonth, now).from,
      DateTime(2026, 11, 1),
    );
  });

  test('marca el preset activo y ninguno tras un rango personalizado', () {
    final filters = defaultDashboardFilters(now);
    expect(matchingDatePreset(filters, now), DateRangePreset.last30);

    final custom = filters.copyWith(from: DateTime(2026, 11, 3));
    expect(matchingDatePreset(custom, now), isNull);
  });
}
