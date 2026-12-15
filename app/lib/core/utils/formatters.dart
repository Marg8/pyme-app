import 'package:intl/intl.dart';

/// Formateadores compartidos para moneda, porcentajes y fechas.
abstract final class Fmt {
  static final NumberFormat _currency =
      NumberFormat.currency(locale: 'es_MX', symbol: r'$');
  static final NumberFormat _compact =
      NumberFormat.compactCurrency(locale: 'es_MX', symbol: r'$');
  static final DateFormat _day = DateFormat('d MMM');
  static final DateFormat _isoDay = DateFormat('yyyy-MM-dd');

  static String money(num value) => _currency.format(value);

  static String moneyCompact(num value) => _compact.format(value);

  static String pct(num value) => '${value.toStringAsFixed(1)}%';

  static String day(DateTime date) => _day.format(date);

  static String isoDate(DateTime date) => _isoDay.format(date);

  /// Parsea decimales escritos con punto o coma (teclado es-MX).
  static double? parseDecimal(String raw) =>
      double.tryParse(raw.trim().replaceAll(',', '.'));
}
