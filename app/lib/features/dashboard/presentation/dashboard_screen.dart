import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/export/export_action.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_page_header.dart';
import '../../../models/dashboard_summary_model.dart';
import '../data/dashboard_report.dart';
import '../providers/dashboard_providers.dart';
import 'widgets/charts.dart';
import 'widgets/filters_bar.dart';
import 'widgets/item_margin_table.dart';
import 'widgets/kpi_card.dart';

/// Dashboard principal: KPIs, comparativa por plataforma, tendencia
/// diaria de utilidad y margen por platillo. Responsive web/móvil.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(dashboardSummaryProvider);
    final daily = ref.watch(dailyProfitProvider);
    final margins = ref.watch(itemMarginsProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(dashboardSummaryProvider);
        ref.invalidate(dailyProfitProvider);
        ref.invalidate(itemMarginsProvider);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 1120;
          final pagePadding =
              constraints.maxWidth < 600 ? 16.0 : (isWide ? 28.0 : 20.0);
          return ListView(
            padding: EdgeInsets.fromLTRB(
              pagePadding,
              pagePadding,
              pagePadding,
              28,
            ),
            children: [
              AppPageHeader(
                title: 'Resumen financiero',
                subtitle: 'Rentabilidad real de tus operaciones',
                action: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => exportToExcel(
                        context,
                        fileName: dashboardReportFileName(
                          ref.read(dashboardFiltersProvider),
                        ),
                        buildSheets: () => buildDashboardReport(
                          ref.read(dashboardRepositoryProvider),
                          ref.read(dashboardFiltersProvider),
                        ),
                      ),
                      icon: const Icon(Icons.table_chart_outlined, size: 18),
                      label: const Text('Exportar Excel'),
                    ),
                    if (isWide)
                      FilledButton.icon(
                        onPressed: () {
                          ref.invalidate(dashboardSummaryProvider);
                          ref.invalidate(dailyProfitProvider);
                          ref.invalidate(itemMarginsProvider);
                        },
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Actualizar'),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 16),
              const FiltersBar(),
              const SizedBox(height: 16),

              // --- Tarjetas KPI -------------------------------------------
              summary.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => const _ErrorBox(
                  'No pudimos cargar los indicadores. Intenta actualizar.',
                ),
                data: (s) => _KpiGrid(summary: s, isWide: isWide),
              ),
              const SizedBox(height: 16),

              // --- Gráficas -----------------------------------------------
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _platformCard(summary)),
                    const SizedBox(width: 16),
                    Expanded(child: _dailyCard(daily)),
                  ],
                )
              else ...[
                _platformCard(summary),
                const SizedBox(height: 16),
                _dailyCard(daily),
              ],
              const SizedBox(height: 16),

              // --- Margen por platillo ------------------------------------
              _ChartCard(
                title: 'Margen por platillo (tras comisiones e insumos)',
                footer: '* Comisiones, promociones y reembolsos prorrateados '
                    'por el ingreso de cada platillo.',
                child: margins.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, __) => const _ErrorBox(
                    'No pudimos cargar los márgenes. Intenta actualizar.',
                  ),
                  data: (list) => ItemMarginTable(items: list),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _platformCard(AsyncValue<DashboardSummaryModel> summary) => _ChartCard(
        title: 'Ventas vs. utilidad por plataforma',
        child: SizedBox(
          height: 280,
          child: summary.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) =>
                const _ErrorBox('La comparación no está disponible.'),
            data: (s) => PlatformBarChart(breakdowns: s.breakdowns),
          ),
        ),
      );

  Widget _dailyCard(AsyncValue<List<DailyProfitPoint>> daily) => _ChartCard(
        title: 'Utilidad neta por día',
        child: SizedBox(
          height: 280,
          child: daily.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) =>
                const _ErrorBox('La tendencia no está disponible.'),
            data: (points) => DailyProfitLineChart(points: points),
          ),
        ),
      );
}

/// Grid de 4 KPIs: Ventas Brutas, Comisiones+Promos, Food Cost y
/// Utilidad Neta Real.
class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.summary, required this.isWide});

  final DashboardSummaryModel summary;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final cards = [
      KpiCard(
        title: 'Ventas Brutas',
        value: summary.grossSales,
        icon: Icons.point_of_sale,
        subtitle: '${summary.ordersCount} órdenes',
      ),
      KpiCard(
        title: 'Comisiones + Promos',
        value: summary.commissionsAndPromos,
        icon: Icons.percent,
        subtitle: 'Incluye reembolsos',
      ),
      KpiCard(
        title: 'Costo de Insumos',
        value: summary.ingredientCost,
        icon: Icons.restaurant,
        subtitle: 'Food cost',
      ),
      KpiCard(
        title: 'Utilidad Neta Real',
        value: summary.netProfit,
        icon: Icons.trending_up,
        subtitle: 'Margen ${Fmt.pct(summary.netMarginPct)}',
        highlight: true,
      ),
    ];

    if (isWide) {
      return Row(
        children: [
          for (final c in cards) ...[
            Expanded(child: c),
            if (c != cards.last) const SizedBox(width: 16),
          ],
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final singleColumn = constraints.maxWidth < 520;
        return GridView.count(
          crossAxisCount: singleColumn ? 1 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: singleColumn ? 3.2 : 1.65,
          children: cards,
        );
      },
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, required this.child, this.footer});

  final String title;
  final Widget child;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
            child,
            if (footer != null) ...[
              const SizedBox(height: 8),
              Text(
                footer!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Semantics(
        liveRegion: true,
        label: message,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.info_outline,
              size: 18,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
