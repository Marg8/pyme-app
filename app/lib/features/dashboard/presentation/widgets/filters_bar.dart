import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/formatters.dart';
import '../../../../models/delivery_platform.dart';
import '../../providers/dashboard_providers.dart';

/// Barra de filtros: sucursal, plataformas, rangos rápidos y rango personal.
class FiltersBar extends ConsumerWidget {
  const FiltersBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(dashboardFiltersProvider);
    final notifier = ref.read(dashboardFiltersProvider.notifier);
    final branches = ref.watch(branchesProvider);
    final activePreset = matchingDatePreset(filters, DateTime.now());

    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // --- Sucursal ----------------------------------------------------
        branches.when(
          loading: () => const SizedBox(
            width: 180,
            child: LinearProgressIndicator(minHeight: 2),
          ),
          error: (e, _) => const Text('No se pudieron cargar las sucursales'),
          data: (list) => SizedBox(
            width: 220,
            child: DropdownButtonFormField<String?>(
              // La key fuerza la actualización visual al restablecer filtros.
              key: ValueKey('branch-${filters.branchId}'),
              initialValue: filters.branchId,
              decoration: const InputDecoration(labelText: 'Sucursal'),
              items: [
                const DropdownMenuItem(
                    value: null, child: Text('Todas las sucursales')),
                for (final b in list)
                  DropdownMenuItem(value: b.id, child: Text(b.name)),
              ],
              onChanged: notifier.setBranch,
            ),
          ),
        ),
        // --- Plataformas ---------------------------------------------------
        for (final p in DeliveryPlatform.values)
          Tooltip(
            message:
                filters.platforms.length == 1 && filters.platforms.contains(p)
                    ? 'Debe quedar al menos una plataforma'
                    : 'Mostrar u ocultar ${p.label}',
            child: FilterChip(
              label: Text(p.label),
              selected: filters.platforms.contains(p),
              selectedColor: p.color.withValues(alpha: 0.2),
              checkmarkColor: p.color,
              onSelected: (_) => notifier.togglePlatform(p),
            ),
          ),
        // --- Rangos rápidos ------------------------------------------------
        for (final preset in DateRangePreset.values)
          ChoiceChip(
            label: Text(preset.label),
            selected: activePreset == preset,
            onSelected: (_) => notifier.applyPreset(preset),
          ),
        // --- Rango personalizado -------------------------------------------
        OutlinedButton.icon(
          icon: const Icon(Icons.date_range, size: 18),
          label: Text('${Fmt.day(filters.from)} – ${Fmt.day(filters.to)}'),
          onPressed: () async {
            final now = DateTime.now();
            final picked = await showDateRangePicker(
              context: context,
              firstDate: now.subtract(const Duration(days: 365)),
              lastDate: now,
              initialDateRange:
                  DateTimeRange(start: filters.from, end: filters.to),
            );
            if (picked != null) {
              notifier.setDateRange(picked.start, picked.end);
            }
          },
        ),
        TextButton.icon(
          icon: const Icon(Icons.restart_alt, size: 18),
          label: const Text('Restablecer'),
          onPressed: notifier.resetFilters,
        ),
      ],
    );
  }
}
