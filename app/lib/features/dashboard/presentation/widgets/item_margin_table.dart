import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../models/dashboard_summary_model.dart';

/// Tabla de margen por platillo tras descontar comisiones prorrateadas
/// e insumos: detecta qué productos dejan más o menos ganancia.
class ItemMarginTable extends StatelessWidget {
  const ItemMarginTable({super.key, required this.items});

  final List<ItemMargin> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('Sin ventas de platillos en el periodo'),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Platillo')),
          DataColumn(label: Text('Unidades'), numeric: true),
          DataColumn(label: Text('Ingreso'), numeric: true),
          DataColumn(label: Text('Comisiones*'), numeric: true),
          DataColumn(label: Text('Insumos'), numeric: true),
          DataColumn(label: Text('Utilidad'), numeric: true),
          DataColumn(label: Text('Margen'), numeric: true),
        ],
        rows: [
          for (final it in items)
            DataRow(cells: [
              DataCell(Text(it.itemName)),
              DataCell(Text('${it.unitsSold}')),
              DataCell(Text(Fmt.money(it.revenue))),
              DataCell(Text(Fmt.money(it.allocatedFees))),
              DataCell(Text(Fmt.money(it.ingredientCost))),
              DataCell(Text(
                Fmt.money(it.netProfit),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: it.netProfit >= 0
                      ? AppTheme.profitColor
                      : AppTheme.lossColor,
                ),
              )),
              DataCell(_MarginBadge(pct: it.marginPct)),
            ]),
        ],
      ),
    );
  }
}

class _MarginBadge extends StatelessWidget {
  const _MarginBadge({required this.pct});

  final double pct;

  @override
  Widget build(BuildContext context) {
    final color = pct >= 25
        ? AppTheme.profitColor
        : pct >= 10
            ? Colors.orange.shade700
            : AppTheme.lossColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        Fmt.pct(pct),
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}
