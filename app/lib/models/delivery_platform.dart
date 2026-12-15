import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

/// Plataformas de delivery soportadas. `dbValue` coincide con el enum
/// `platform_name` de PostgreSQL.
enum DeliveryPlatform {
  didi('didi', 'DiDi Food', AppTheme.didiColor),
  rappi('rappi', 'Rappi', AppTheme.rappiColor),
  uberEats('uber_eats', 'Uber Eats', AppTheme.uberEatsColor);

  const DeliveryPlatform(this.dbValue, this.label, this.color);

  final String dbValue;
  final String label;
  final Color color;

  static DeliveryPlatform fromDb(String value) =>
      values.firstWhere((p) => p.dbValue == value);
}
