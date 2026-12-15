import '../../../core/export/excel_workbook.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/delivery_platform.dart';
import '../../../models/dashboard_summary_model.dart';
import 'dashboard_repository.dart';

/// Arma el reporte del dashboard con los filtros activos. Usa el repositorio
/// directamente: si Supabase falla, el error se muestra y no se exportan
/// cifras de demostración.
Future<List<ExportSheet>> buildDashboardReport(
  DashboardRepository repo,
  DashboardFilters filters,
) async {
  final branches = await repo.fetchBranches();
  final summary = await repo.fetchSummary(filters);
  final daily = await repo.fetchDailyProfit(filters);
  final margins = await repo.fetchItemMargins(filters);

  final branchSummaries = <_BranchSummary>[];
  for (final branch in branches) {
    final branchSummary =
        await repo.fetchSummary(filters.copyWith(branchId: () => branch.id));
    branchSummaries.add(_BranchSummary(branch.name, branchSummary));
  }

  final selectedMatches = branches.where((b) => b.id == filters.branchId);
  final selectedBranch =
      selectedMatches.isEmpty ? null : selectedMatches.first.name;

  return [
    _resumenSheet(summary, filters, selectedBranch),
    _platformSheet(summary.breakdowns),
    _branchSheet(branchSummaries),
    _dailySheet(daily),
    _marginSheet(margins),
  ];
}

class _BranchSummary {
  const _BranchSummary(this.name, this.summary);
  final String name;
  final DashboardSummaryModel summary;
}

String _platformsLabel(Set<DeliveryPlatform> platforms) =>
    platforms.length == DeliveryPlatform.values.length
        ? 'Todas'
        : platforms.map((p) => p.label).join(', ');

double _marginPct(double netProfit, double grossSales) =>
    grossSales > 0 ? netProfit / grossSales * 100 : 0;

ExportSheet _resumenSheet(
  DashboardSummaryModel summary,
  DashboardFilters filters,
  String? branchName,
) {
  return ExportSheet(
    name: 'Resumen',
    headers: const ['Concepto', 'Valor'],
    rows: [
      ['Periodo desde', filters.from],
      ['Periodo hasta', filters.to],
      ['Sucursal', branchName ?? 'Todas las sucursales'],
      ['Plataformas', _platformsLabel(filters.platforms)],
      ['Órdenes', summary.ordersCount],
      ['Ventas brutas', summary.grossSales],
      ['Comisiones + promociones + reembolsos', summary.commissionsAndPromos],
      ['Costo de insumos', summary.ingredientCost],
      ['Utilidad neta real', summary.netProfit],
      ['Margen neto (%)', summary.netMarginPct],
    ],
  );
}

List<Object?> _breakdownRow(String? prefix, PlatformBreakdown b) => [
      if (prefix != null) prefix,
      b.platform.label,
      b.ordersCount,
      b.grossSales,
      b.promoDiscounts,
      b.commissions,
      b.refunds,
      b.ingredientCost,
      b.netProfit,
      _marginPct(b.netProfit, b.grossSales),
    ];

const _breakdownHeaders = [
  'Plataforma',
  'Órdenes',
  'Ventas brutas',
  'Promociones',
  'Comisiones',
  'Reembolsos',
  'Costo de insumos',
  'Utilidad neta real',
  'Margen (%)',
];

ExportSheet _platformSheet(List<PlatformBreakdown> breakdowns) => ExportSheet(
      name: 'Plataformas',
      headers: _breakdownHeaders,
      rows: [for (final b in breakdowns) _breakdownRow(null, b)],
    );

ExportSheet _branchSheet(List<_BranchSummary> branches) => ExportSheet(
      name: 'Por sucursal',
      headers: ['Sucursal', ..._breakdownHeaders],
      rows: [
        for (final branch in branches)
          for (final b in branch.summary.breakdowns)
            _breakdownRow(branch.name, b),
      ],
    );

ExportSheet _dailySheet(List<DailyProfitPoint> daily) => ExportSheet(
      name: 'Utilidad diaria',
      headers: const ['Día', 'Órdenes', 'Ventas brutas', 'Utilidad neta real'],
      rows: [
        for (final d in daily)
          [d.day, d.ordersCount, d.grossSales, d.netProfit],
      ],
    );

ExportSheet _marginSheet(List<ItemMargin> margins) => ExportSheet(
      name: 'Margen por platillo',
      headers: const [
        'Platillo',
        'Unidades',
        'Ingreso',
        'Comisiones prorrateadas',
        'Costo de insumos',
        'Utilidad neta',
        'Margen (%)',
      ],
      rows: [
        for (final m in margins)
          [
            m.itemName,
            m.unitsSold,
            m.revenue,
            m.allocatedFees,
            m.ingredientCost,
            m.netProfit,
            m.marginPct,
          ],
      ],
    );

/// Nombre de archivo estable con el periodo, p. ej. `dashboard_2026-10-01_2026-10-30.xlsx`.
String dashboardReportFileName(DashboardFilters filters) {
  String iso(DateTime d) => Fmt.isoDate(d);
  return 'dashboard_${iso(filters.from)}_${iso(filters.to)}.xlsx';
}
