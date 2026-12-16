import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/app_state_panel.dart';
import '../dashboard/providers/dashboard_providers.dart';
import 'delivery_map.dart';
import 'delivery_screen.dart';
import 'delivery_zone_math.dart';

String _errorDetail(Object e) {
  if (e is PostgrestException) {
    final code = e.code == null ? '' : ' (${e.code})';
    return '${e.message}$code. Si falta una tabla o columna, aplica las '
        'migraciones pendientes en Supabase.';
  }
  return 'Revisa tu conexión e inténtalo nuevamente.';
}

List<DeliveryZone> _zonesFromRows(List<Map<String, dynamic>> rows) => [
      for (final z in rows)
        DeliveryZone(
          minKm: (z['min_km'] as num).toDouble(),
          maxKm: (z['max_km'] as num).toDouble(),
          cost: (z['cost'] as num).toDouble(),
        ),
    ];

LatLng? _originOf(Map<String, dynamic>? branch) {
  final lat = branch?['latitude'] as num?;
  final lng = branch?['longitude'] as num?;
  return lat == null || lng == null
      ? null
      : LatLng(lat.toDouble(), lng.toDouble());
}

/// Mapa + zonas. Tocar el mapa fija el restaurante (modo "fijar") o muestra
/// la distancia y el costo de envío en ese punto.
class DeliveryZonesTab extends ConsumerStatefulWidget {
  const DeliveryZonesTab({super.key});

  @override
  ConsumerState<DeliveryZonesTab> createState() => _DeliveryZonesTabState();
}

class _DeliveryZonesTabState extends ConsumerState<DeliveryZonesTab> {
  bool _settingOrigin = false;
  LatLng? _preview;

  @override
  Widget build(BuildContext context) {
    final branch = ref.watch(primaryBranchProvider);
    final zones = ref.watch(deliveryZonesProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addZone(context),
        icon: const Icon(Icons.add),
        label: const Text('Nueva zona'),
      ),
      body: branch.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppStatePanel(
          icon: Icons.cloud_off_outlined,
          title: 'No pudimos cargar las zonas',
          message: _errorDetail(e),
          isError: true,
        ),
        data: (b) {
          if (b == null) {
            return const AppStatePanel(
              icon: Icons.storefront_outlined,
              title: 'Sin sucursal',
              message: 'Crea una sucursal antes de definir zonas de reparto.',
            );
          }
          final origin = _originOf(b);
          return zones.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => AppStatePanel(
              icon: Icons.cloud_off_outlined,
              title: 'No pudimos cargar las zonas',
              message: _errorDetail(e),
              isError: true,
            ),
            data: (rows) => _buildContent(context, b, origin, rows),
          );
        },
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    Map<String, dynamic> branch,
    LatLng? origin,
    List<Map<String, dynamic>> rows,
  ) {
    final zones = _zonesFromRows(rows);
    final theme = Theme.of(context);
    final quote = _preview == null || origin == null
        ? null
        : _quoteText(_preview!, origin, zones);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _settingOrigin
                            ? 'Toca el mapa para fijar tu local'
                            : origin == null
                                ? 'Fija la ubicación de tu local para calcular envíos'
                                : 'Toca el mapa para ver el costo de envío en un punto',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonalIcon(
                      onPressed: () =>
                          setState(() => _settingOrigin = !_settingOrigin),
                      icon: Icon(_settingOrigin
                          ? Icons.close
                          : Icons.storefront_outlined),
                      label: Text(_settingOrigin ? 'Cancelar' : 'Fijar local'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DeliveryZoneMap(
                  origin: origin,
                  zones: zones,
                  customer: _settingOrigin ? null : _preview,
                  onTap: (point) => _settingOrigin
                      ? _saveOrigin(branch, point)
                      : setState(() => _preview = point),
                ),
                const SizedBox(height: 10),
                DeliveryZoneLegend(zones: zones),
                if (quote != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(quote,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Define zonas por kilómetros con su costo, por ejemplo 0–3 km por \$25.',
              textAlign: TextAlign.center,
            ),
          )
        else
          for (final z in rows)
            Card(
              child: ListTile(
                leading: const Icon(Icons.route_outlined),
                title: Text('${z['min_km']} – ${z['max_km']} km',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                    'Costo de envío ${Fmt.money((z['cost'] as num).toDouble())}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Editar zona',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _editZone(context, z),
                    ),
                    IconButton(
                      tooltip: 'Eliminar zona',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _deleteZone(z['id'] as String),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  String _quoteText(LatLng point, LatLng origin, List<DeliveryZone> zones) {
    final km = haversineKm(
        origin.latitude, origin.longitude, point.latitude, point.longitude);
    final cost = zoneCostFor(km, zones);
    final distance = '${km.toStringAsFixed(2)} km';
    return cost == null
        ? '$distance · Fuera de zona de reparto'
        : '$distance · Envío ${Fmt.money(cost)}';
  }

  Future<void> _saveOrigin(Map<String, dynamic> branch, LatLng point) async {
    await ref.read(supabaseClientProvider).from('branches').update({
      'latitude': point.latitude,
      'longitude': point.longitude,
    }).eq('id', branch['id']);
    ref.invalidate(primaryBranchProvider);
    if (mounted) setState(() => _settingOrigin = false);
  }

  Future<void> _addZone(BuildContext context) async {
    final branch = await ref.read(primaryBranchProvider.future);
    if (branch == null || !context.mounted) return;
    final values = await _zoneDialog(context, title: 'Nueva zona de reparto');
    if (values == null || !context.mounted) return;
    await _writeZone(
        context,
        () => ref
            .read(supabaseClientProvider)
            .from('delivery_zones')
            .insert({'branch_id': branch['id'], ...values}));
  }

  Future<void> _editZone(BuildContext context, Map<String, dynamic> z) async {
    final values = await _zoneDialog(
      context,
      title: 'Editar zona',
      minKm: (z['min_km'] as num).toDouble(),
      maxKm: (z['max_km'] as num).toDouble(),
      cost: (z['cost'] as num).toDouble(),
    );
    if (values == null || !context.mounted) return;
    await _writeZone(
        context,
        () => ref
            .read(supabaseClientProvider)
            .from('delivery_zones')
            .update(values)
            .eq('id', z['id']));
  }

  Future<void> _writeZone(
      BuildContext context, Future<dynamic> Function() write) async {
    try {
      await write();
      ref.invalidate(deliveryZonesProvider);
    } on PostgrestException catch (e) {
      if (!context.mounted) return;
      final msg = e.code == '23514'
          ? 'Hasta debe ser mayor que Desde'
          : 'Ya existe una zona que empieza en ese kilómetro';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _deleteZone(String id) async {
    await ref
        .read(supabaseClientProvider)
        .from('delivery_zones')
        .delete()
        .eq('id', id);
    ref.invalidate(deliveryZonesProvider);
  }
}

Future<Map<String, double>?> _zoneDialog(
  BuildContext context, {
  required String title,
  double minKm = 0,
  double? maxKm,
  double? cost,
}) async {
  final minCtrl = TextEditingController(text: minKm.toString());
  final maxCtrl = TextEditingController(text: maxKm?.toString() ?? '');
  final costCtrl = TextEditingController(text: cost?.toString() ?? '');
  final formKey = GlobalKey<FormState>();
  const keyboard = TextInputType.numberWithOptions(decimal: true);

  String? numberOr(String? v) =>
      double.tryParse((v ?? '').trim()) == null ? 'Número inválido' : null;

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: minCtrl,
              keyboardType: keyboard,
              decoration: const InputDecoration(labelText: 'Desde (km)'),
              validator: numberOr,
            ),
            TextFormField(
              controller: maxCtrl,
              keyboardType: keyboard,
              decoration: const InputDecoration(labelText: 'Hasta (km)'),
              validator: numberOr,
            ),
            TextFormField(
              controller: costCtrl,
              keyboardType: keyboard,
              decoration: const InputDecoration(labelText: 'Costo de envío'),
              validator: numberOr,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
          },
          child: const Text('Guardar'),
        ),
      ],
    ),
  );
  if (saved != true) return null;
  return {
    'min_km': double.parse(minCtrl.text.trim()),
    'max_km': double.parse(maxCtrl.text.trim()),
    'cost': double.parse(costCtrl.text.trim()),
  };
}

/// Selector de ubicación del cliente sobre el mapa. Muestra el costo de envío
/// en vivo y solo confirma si el punto está dentro de una zona.
Future<(double, double)?> pickCustomerLocation(
    BuildContext context, WidgetRef ref) async {
  final branch = await ref.read(primaryBranchProvider.future);
  final origin = _originOf(branch);
  if (origin == null) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Fija la ubicación de tu local en Zonas primero'),
      ));
    }
    return null;
  }
  final rows = await ref.read(deliveryZonesProvider.future);
  final zones = _zonesFromRows(rows);
  if (!context.mounted) return null;

  LatLng? picked;
  return showDialog<(double, double)>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) {
        final cost = picked == null
            ? null
            : zoneCostFor(
                haversineKm(origin.latitude, origin.longitude, picked!.latitude,
                    picked!.longitude),
                zones,
              );
        final km = picked == null
            ? null
            : haversineKm(origin.latitude, origin.longitude, picked!.latitude,
                picked!.longitude);
        final canConfirm = picked != null && cost != null;

        return AlertDialog(
          title: const Text('Ubicación del cliente'),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DeliveryZoneMap(
                  origin: origin,
                  zones: zones,
                  customer: picked,
                  height: 320,
                  onTap: (p) => setDialog(() => picked = p),
                ),
                const SizedBox(height: 10),
                DeliveryZoneLegend(zones: zones),
                const SizedBox(height: 8),
                Text(
                  picked == null
                      ? 'Toca el mapa para ubicar al cliente.'
                      : cost == null
                          ? '${km!.toStringAsFixed(2)} km · Fuera de zona de reparto'
                          : '${km!.toStringAsFixed(2)} km · Envío ${Fmt.money(cost)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: canConfirm || picked == null
                        ? null
                        : Theme.of(ctx).colorScheme.error,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: canConfirm
                  ? () =>
                      Navigator.pop(ctx, (picked!.latitude, picked!.longitude))
                  : null,
              child: const Text('Confirmar y enviar'),
            ),
          ],
        );
      },
    ),
  );
}
