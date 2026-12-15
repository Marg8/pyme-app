import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/export/export_action.dart';
import '../../core/export/excel_workbook.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/input_formatters.dart';
import '../../core/widgets/app_page_header.dart';
import '../../core/widgets/app_state_panel.dart';
import '../../models/menu_item_model.dart';
import '../dashboard/providers/dashboard_providers.dart';

/// Restaurante activo del usuario autenticado (el primero que posee).
final restaurantIdProvider = FutureProvider<String>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final row = await client.from('restaurants').select('id').limit(1).single();
  return row['id'] as String;
});

final menuItemsProvider =
    FutureProvider.autoDispose<List<MenuItemModel>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final rows =
      await client.from('menu_items').select().order('name', ascending: true);
  return (rows as List<dynamic>)
      .map((e) => MenuItemModel.fromJson(e as Map<String, dynamic>))
      .toList();
});

/// Texto de búsqueda del menú (nombre o SKU).
final menuSearchProvider = StateProvider.autoDispose<String>((ref) => '');

/// Menú filtrado por la búsqueda activa; conserva loading/error del origen.
final visibleMenuItemsProvider =
    Provider.autoDispose<AsyncValue<List<MenuItemModel>>>((ref) {
  final query = ref.watch(menuSearchProvider).trim().toLowerCase();
  return ref.watch(menuItemsProvider).whenData(
        (all) => query.isEmpty
            ? all
            : all
                .where((i) =>
                    i.name.toLowerCase().contains(query) ||
                    i.sku.toLowerCase().contains(query))
                .toList(),
      );
});

/// Alta/edición de platillos y su costo de receta (food cost).
class MenuScreen extends ConsumerWidget {
  const MenuScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(visibleMenuItemsProvider);
    final query = ref.watch(menuSearchProvider).trim();

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo platillo'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: AppPageHeader(
              title: 'Menú',
              subtitle: 'Platillos, precios y costo de insumos',
              action: OutlinedButton.icon(
                onPressed: () => exportToExcel(
                  context,
                  fileName: 'menu_${Fmt.isoDate(DateTime.now())}.xlsx',
                  buildSheets: () async => [
                    _menuSheet(await ref.read(
                      menuItemsProvider.future,
                    ))
                  ],
                ),
                icon: const Icon(Icons.table_chart_outlined, size: 18),
                label: const Text('Exportar Excel'),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: TextField(
              onChanged: (value) =>
                  ref.read(menuSearchProvider.notifier).state = value,
              decoration: const InputDecoration(
                labelText: 'Buscar por nombre o SKU',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: items.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => AppStatePanel(
                icon: Icons.cloud_off_outlined,
                title: 'No pudimos cargar el menú',
                message: 'Revisa tu conexión e inténtalo nuevamente.',
                isError: true,
                action: FilledButton.icon(
                  onPressed: () => ref.invalidate(menuItemsProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                ),
              ),
              data: (list) => list.isEmpty
                  ? AppStatePanel(
                      icon: query.isEmpty
                          ? Icons.restaurant_menu_outlined
                          : Icons.search_off,
                      title: query.isEmpty
                          ? 'Tu menú está vacío'
                          : 'Sin resultados para "$query"',
                      message: query.isEmpty
                          ? 'Registra tu primer platillo para empezar a calcular su margen.'
                          : 'Revisa el nombre o SKU, o limpia la búsqueda.',
                      action: query.isEmpty
                          ? FilledButton.icon(
                              onPressed: () => _openForm(context, ref),
                              icon: const Icon(Icons.add),
                              label: const Text('Nuevo platillo'),
                            )
                          : OutlinedButton.icon(
                              onPressed: () => ref
                                  .read(menuSearchProvider.notifier)
                                  .state = '',
                              icon: const Icon(Icons.clear),
                              label: const Text('Limpiar búsqueda'),
                            ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final item = list[i];
                        final foodCostColor = item.foodCostPct <= 35
                            ? AppTheme.profitColor
                            : AppTheme.lossColor;
                        return Card(
                          child: ListTile(
                            title: Text(item.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            subtitle: Text(
                              'SKU ${item.sku} · ${Fmt.money(item.basePrice)} · '
                              'Insumos ${Fmt.money(item.ingredientCost)} '
                              '(${Fmt.pct(item.foodCostPct)}) · '
                              '${item.prepTimeMin} min',
                              style: TextStyle(color: foodCostColor),
                            ),
                            leading: CircleAvatar(
                              child: Text(item.name.isNotEmpty
                                  ? item.name[0].toUpperCase()
                                  : '?'),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Editar',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () =>
                                      _openForm(context, ref, item: item),
                                ),
                                IconButton(
                                  tooltip: 'Eliminar',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _delete(context, ref, item),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openForm(BuildContext context, WidgetRef ref,
      {MenuItemModel? item}) async {
    final String restaurantId;
    try {
      restaurantId = await ref.read(restaurantIdProvider.future);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No encontramos tu restaurante. Revisa tu sesión.'),
          ),
        );
      }
      return;
    }
    if (!context.mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _MenuItemDialog(restaurantId: restaurantId, item: item),
    );
    if (saved == true) ref.invalidate(menuItemsProvider);
  }

  Future<void> _delete(
      BuildContext context, WidgetRef ref, MenuItemModel item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar platillo'),
        content: Text(
          '¿Eliminar "${item.name}" del menú? Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      final client = ref.read(supabaseClientProvider);
      await client.from('menu_items').delete().eq('id', item.id);
      ref.invalidate(menuItemsProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text('No se pudo eliminar el platillo: $e'),
          ),
        );
      }
    }
  }
}

ExportSheet _menuSheet(List<MenuItemModel> items) => ExportSheet(
      name: 'Menú',
      headers: const [
        'SKU',
        'Nombre',
        'Precio de venta',
        'Costo de insumos',
        'Food cost (%)',
        'Margen bruto por platillo',
        'Tiempo de preparación (min)',
        'Activo',
      ],
      rows: [
        for (final i in items)
          [
            i.sku,
            i.name,
            i.basePrice,
            i.ingredientCost,
            i.foodCostPct,
            i.basePrice - i.ingredientCost,
            i.prepTimeMin,
            i.isActive ? 'Sí' : 'No',
          ],
      ],
    );

/// Formulario de alta/edición de un platillo.
class _MenuItemDialog extends ConsumerStatefulWidget {
  const _MenuItemDialog({required this.restaurantId, this.item});

  final String restaurantId;
  final MenuItemModel? item;

  @override
  ConsumerState<_MenuItemDialog> createState() => _MenuItemDialogState();
}

class _MenuItemDialogState extends ConsumerState<_MenuItemDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _sku;
  late final TextEditingController _name;
  late final TextEditingController _price;
  late final TextEditingController _cost;
  late final TextEditingController _prep;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _sku = TextEditingController(text: it?.sku ?? '');
    _name = TextEditingController(text: it?.name ?? '');
    _price =
        TextEditingController(text: it?.basePrice.toStringAsFixed(2) ?? '');
    _cost = TextEditingController(
        text: it?.ingredientCost.toStringAsFixed(2) ?? '');
    _prep = TextEditingController(text: '${it?.prepTimeMin ?? 10}');
  }

  @override
  void dispose() {
    for (final c in [_sku, _name, _price, _cost, _prep]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _parseMoney(String raw) => Fmt.parseDecimal(raw);

  String? _moneyValidator(String? v) {
    if (v == null || v.trim().isEmpty) return 'Requerido';
    final parsed = _parseMoney(v);
    if (parsed == null) return 'Número inválido';
    if (parsed < 0) return 'No puede ser negativo';
    return null;
  }

  String? _prepValidator(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    final parsed = int.tryParse(v.trim());
    if (parsed == null) return 'Usa minutos enteros';
    if (parsed < 0) return 'No puede ser negativo';
    return null;
  }

  /// Food cost en vivo; `null` mientras los montos no sean válidos.
  double? get _liveFoodCostPct {
    final price = _parseMoney(_price.text);
    final cost = _parseMoney(_cost.text);
    if (price == null || cost == null || price <= 0) return null;
    return cost / price * 100;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final client = ref.read(supabaseClientProvider);
    final payload = {
      'restaurant_id': widget.restaurantId,
      'sku': _sku.text.trim(),
      'name': _name.text.trim(),
      'base_price': _parseMoney(_price.text)!,
      'ingredient_cost': _parseMoney(_cost.text)!,
      'prep_time_min': int.tryParse(_prep.text.trim()) ?? 0,
    };
    try {
      if (widget.item == null) {
        await client.from('menu_items').insert(payload);
      } else {
        await client
            .from('menu_items')
            .update(payload)
            .eq('id', widget.item!.id);
      }
      if (mounted) Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        final duplicate = e.code == '23505';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(duplicate
                ? 'Ya existe un platillo con el SKU "${_sku.text.trim()}".'
                : 'Error al guardar: ${e.message}'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al guardar: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.item == null ? 'Nuevo platillo' : 'Editar platillo'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _sku,
                  autofocus: widget.item == null,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'SKU',
                    helperText: 'Código único del platillo, p. ej. BUR-003',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _price,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                      labelText: 'Precio de venta', prefixText: r'$ '),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [decimalInputFormatter],
                  validator: _moneyValidator,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _cost,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                      labelText: 'Costo de insumos (receta)',
                      prefixText: r'$ '),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [decimalInputFormatter],
                  validator: _moneyValidator,
                ),
                const SizedBox(height: 8),
                _FoodCostPreview(
                  foodCostPct: _liveFoodCostPct,
                  price: _parseMoney(_price.text),
                  cost: _parseMoney(_cost.text),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _prep,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                      labelText: 'Tiempo de preparación (min)'),
                  keyboardType: TextInputType.number,
                  inputFormatters: [digitsInputFormatter],
                  validator: _prepValidator,
                  onFieldSubmitted: (_) => _saving ? null : _save(),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Guardar'),
        ),
      ],
    );
  }
}

/// Muestra el food cost mientras el usuario escribe precio y costo.
class _FoodCostPreview extends StatelessWidget {
  const _FoodCostPreview({
    required this.foodCostPct,
    required this.price,
    required this.cost,
  });

  final double? foodCostPct;
  final double? price;
  final double? cost;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    if (foodCostPct == null || price == null || cost == null) {
      return Text(
        'Captura precio y costo para ver el food cost.',
        style: style,
      );
    }
    if (cost! > price!) {
      return Text(
        'El costo supera el precio de venta: revisa la receta.',
        style: style?.copyWith(
          color: AppTheme.lossColor,
          fontWeight: FontWeight.w600,
        ),
      );
    }
    final onTarget = foodCostPct! <= 35;
    return Text(
      'Food cost estimado: ${Fmt.pct(foodCostPct!)} (meta ≤ 35%)',
      style: style?.copyWith(
        color: onTarget ? AppTheme.profitColor : Colors.orange.shade800,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
