import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_page_header.dart';
import '../../core/widgets/app_state_panel.dart';
import '../dashboard/providers/dashboard_providers.dart';
import '../menu/menu_screen.dart';
import 'delivery_zones_tab.dart';

final driversProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>(
  (ref) async {
    final client = ref.watch(supabaseClientProvider);
    final rows = await client.from('drivers').select().order('name');
    return (rows as List).cast<Map<String, dynamic>>();
  },
);

final deliveriesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final rows = await client
      .from('deliveries')
      .select(
          'id, status, distance_km, delivery_cost, created_at, order:orders(external_order_id, ordered_at), driver:drivers(name)')
      .order('created_at', ascending: false)
      .limit(50);
  return (rows as List).cast<Map<String, dynamic>>();
});

/// Sucursal principal: se usa para la ubicación y las zonas de reparto.
final primaryBranchProvider =
    FutureProvider.autoDispose<Map<String, dynamic>?>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final rows = await client
      .from('branches')
      .select('id, name, latitude, longitude')
      .order('created_at')
      .limit(1);
  final list = (rows as List).cast<Map<String, dynamic>>();
  return list.isEmpty ? null : list.first;
});

final deliveryZonesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final branch = await ref.watch(primaryBranchProvider.future);
  if (branch == null) return const [];
  final rows = await ref
      .watch(supabaseClientProvider)
      .from('delivery_zones')
      .select()
      .eq('branch_id', branch['id'])
      .order('min_km');
  return (rows as List).cast<Map<String, dynamic>>();
});

/// Pedidos recientes que todavía no tienen reparto asignado.
final ordersWithoutDeliveryProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final rows = await client
      .from('orders')
      .select(
          'id, external_order_id, gross_subtotal, ordered_at, deliveries(id)')
      .order('ordered_at', ascending: false)
      .limit(100);
  return (rows as List)
      .cast<Map<String, dynamic>>()
      .where((o) => (o['deliveries'] as List).isEmpty)
      .toList();
});

const _statusLabels = {
  'pending': 'Esperando repartidor',
  'accepted': 'Aceptado',
  'picked_up': 'En camino',
  'delivered': 'Entregado',
  'cancelled': 'Cancelado',
};

/// Repartidores propios y entregas. Sin comisión de plataforma.
class DeliveryScreen extends ConsumerWidget {
  const DeliveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: AppPageHeader(
              title: 'Repartidores',
              subtitle:
                  'Tus choferes, zonas de envío y entregas, sin comisión de plataforma',
            ),
          ),
          const TabBar(tabs: [
            Tab(text: 'Repartidores'),
            Tab(text: 'Entregas'),
            Tab(text: 'Zonas'),
          ]),
          const Expanded(
            child: TabBarView(children: [
              _DriversTab(),
              _DeliveriesTab(),
              DeliveryZonesTab()
            ]),
          ),
        ],
      ),
    );
  }
}

class _DriversTab extends ConsumerWidget {
  const _DriversTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drivers = ref.watch(driversProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addDriver(context, ref),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Nuevo repartidor'),
      ),
      body: drivers.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => AppStatePanel(
          icon: Icons.cloud_off_outlined,
          title: 'No pudimos cargar los repartidores',
          message: 'Revisa tu conexión e inténtalo nuevamente.',
          isError: true,
          action: FilledButton.icon(
            onPressed: () => ref.invalidate(driversProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'),
          ),
        ),
        data: (list) => list.isEmpty
            ? const AppStatePanel(
                icon: Icons.two_wheeler_outlined,
                title: 'Aún no tienes repartidores',
                message:
                    'Da de alta a tu primer chofer con su nombre y teléfono.',
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final d = list[i];
                  final active = d['is_active'] as bool;
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Text((d['name'] as String)[0].toUpperCase()),
                      ),
                      title: Text(d['name'] as String,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '${d['phone']} · ${active ? 'Activo' : 'Inactivo'}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Copiar enlace del repartidor',
                            icon: const Icon(Icons.link),
                            onPressed: () =>
                                _copyLink(context, d['access_token'] as String),
                          ),
                          Switch(
                            value: active,
                            onChanged: (value) =>
                                _setActive(ref, d['id'] as String, value),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _addDriver(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final restaurantId = await ref.read(restaurantIdProvider.future);

    if (!context.mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nuevo repartidor'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Nombre'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Requerido' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration:
                    const InputDecoration(labelText: 'Teléfono (10 dígitos)'),
                validator: (v) =>
                    RegExp(r'^[0-9]{10,15}$').hasMatch((v ?? '').trim())
                        ? null
                        : 'Solo dígitos, 10 a 15',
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
    if (saved != true) return;

    try {
      await ref.read(supabaseClientProvider).from('drivers').insert({
        'restaurant_id': restaurantId,
        'name': nameCtrl.text.trim(),
        'phone': phoneCtrl.text.trim(),
      });
      ref.invalidate(driversProvider);
    } on PostgrestException catch (e) {
      if (!context.mounted) return;
      final msg = e.code == '23505'
          ? 'Ya existe un repartidor con ese teléfono'
          : 'No se pudo guardar el repartidor';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _setActive(WidgetRef ref, String id, bool value) async {
    await ref
        .read(supabaseClientProvider)
        .from('drivers')
        .update({'is_active': value}).eq('id', id);
    ref.invalidate(driversProvider);
  }

  void _copyLink(BuildContext context, String token) {
    final link = Uri.base.replace(queryParameters: {'driver': token});
    Clipboard.setData(ClipboardData(text: link.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Enlace copiado. Envíalo al repartidor.')),
    );
  }
}

class _DeliveriesTab extends ConsumerWidget {
  const _DeliveriesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deliveries = ref.watch(deliveriesProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createDelivery(context, ref),
        icon: const Icon(Icons.delivery_dining),
        label: const Text('Enviar pedido a reparto'),
      ),
      body: deliveries.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => AppStatePanel(
          icon: Icons.cloud_off_outlined,
          title: 'No pudimos cargar las entregas',
          message: 'Revisa tu conexión e inténtalo nuevamente.',
          isError: true,
          action: FilledButton.icon(
            onPressed: () => ref.invalidate(deliveriesProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'),
          ),
        ),
        data: (list) => list.isEmpty
            ? const AppStatePanel(
                icon: Icons.delivery_dining_outlined,
                title: 'Sin entregas',
                message:
                    'Envía un pedido a reparto para que un chofer lo acepte.',
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final d = list[i];
                  final order = d['order'] as Map<String, dynamic>?;
                  final driver = d['driver'] as Map<String, dynamic>?;
                  final status = d['status'] as String;
                  return Card(
                    child: ListTile(
                      title: Text(
                        'Pedido ${order?['external_order_id'] ?? '-'}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${_statusLabels[status] ?? status}'
                        '${driver != null ? ' · ${driver['name']}' : ''}'
                        '${d['distance_km'] != null ? ' · ${d['distance_km']} km' : ''}'
                        ' · Envío ${Fmt.money((d['delivery_cost'] as num).toDouble())}',
                      ),
                      leading: Icon(
                        status == 'delivered'
                            ? Icons.check_circle_outline
                            : Icons.schedule,
                        color:
                            status == 'delivered' ? AppTheme.profitColor : null,
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _createDelivery(BuildContext context, WidgetRef ref) async {
    final orders = await ref.read(ordersWithoutDeliveryProvider.future);
    if (!context.mounted) return;
    if (orders.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay pedidos pendientes de reparto')),
      );
      return;
    }

    final orderId = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Elige el pedido'),
        children: [
          for (final o in orders)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, o['id'] as String),
              child: Text(
                '${o['external_order_id']} · '
                '${Fmt.money((o['gross_subtotal'] as num).toDouble())}',
              ),
            ),
        ],
      ),
    );
    if (orderId == null || !context.mounted) return;

    final coords = await pickCustomerLocation(context, ref);
    if (coords == null) return;

    try {
      await ref.read(supabaseClientProvider).from('deliveries').insert({
        'order_id': orderId,
        'customer_lat': coords.$1,
        'customer_lng': coords.$2,
      });
    } on PostgrestException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    ref.invalidate(deliveriesProvider);
    ref.invalidate(ordersWithoutDeliveryProvider);
  }
}
