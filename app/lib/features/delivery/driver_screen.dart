import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/widgets/app_page_header.dart';
import '../../core/widgets/app_state_panel.dart';
import '../dashboard/providers/dashboard_providers.dart';

/// Vista del repartidor, abierta desde su enlace con el token (sin cuenta).
class DriverScreen extends ConsumerStatefulWidget {
  const DriverScreen({super.key, required this.token});

  final String token;

  @override
  ConsumerState<DriverScreen> createState() => _DriverScreenState();
}

class _DriverScreenState extends ConsumerState<DriverScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await ref
        .read(supabaseClientProvider)
        .rpc('driver_deliveries', params: {'p_token': widget.token});
    return (rows as List).cast<Map<String, dynamic>>();
  }

  void _refresh() => setState(() => _future = _load());

  Future<void> _accept(String deliveryId) async {
    await _run(
      () => ref.read(supabaseClientProvider).rpc(
        'driver_accept_delivery',
        params: {'p_token': widget.token, 'p_delivery_id': deliveryId},
      ),
      'Esta entrega ya fue tomada por otro repartidor',
    );
  }

  Future<void> _advance(String deliveryId, String status) async {
    await _run(
      () => ref.read(supabaseClientProvider).rpc(
        'driver_update_delivery',
        params: {
          'p_token': widget.token,
          'p_delivery_id': deliveryId,
          'p_status': status,
        },
      ),
      'No se pudo actualizar la entrega',
    );
  }

  Future<void> _run(Future<dynamic> Function() action, String failMsg) async {
    try {
      final ok = await action();
      if (ok != true && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failMsg)));
      }
    } on PostgrestException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enlace de repartidor inválido')),
        );
      }
    }
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mis entregas')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return AppStatePanel(
              icon: Icons.link_off,
              title: 'Enlace no válido',
              message: 'Pide a tu restaurante un enlace nuevo.',
              isError: true,
            );
          }
          final list = snap.data ?? const [];
          if (list.isEmpty) {
            return const AppStatePanel(
              icon: Icons.delivery_dining_outlined,
              title: 'Sin entregas por ahora',
              message: 'Aquí aparecerán los pedidos disponibles para tomar.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final d = list[i];
              final id = d['delivery_id'] as String;
              final status = d['delivery_status'] as String;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppPageHeader(
                        title: 'Pedido ${d['external_order_id']}',
                        subtitle: _statusText(status),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: _actionFor(id, status),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget? _actionFor(String id, String status) {
    switch (status) {
      case 'pending':
        return FilledButton.icon(
          onPressed: () => _accept(id),
          icon: const Icon(Icons.check),
          label: const Text('Aceptar'),
        );
      case 'accepted':
        return OutlinedButton.icon(
          onPressed: () => _advance(id, 'picked_up'),
          icon: const Icon(Icons.shopping_bag_outlined),
          label: const Text('Recogido'),
        );
      case 'picked_up':
        return FilledButton.icon(
          onPressed: () => _advance(id, 'delivered'),
          icon: const Icon(Icons.done_all),
          label: const Text('Entregado'),
        );
      default:
        return null;
    }
  }

  String _statusText(String status) {
    switch (status) {
      case 'pending':
        return 'Disponible';
      case 'accepted':
        return 'Aceptado, pasa por el pedido';
      case 'picked_up':
        return 'En camino';
      case 'delivered':
        return 'Entregado';
      default:
        return status;
    }
  }
}
