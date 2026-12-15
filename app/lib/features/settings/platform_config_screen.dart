import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/export/export_action.dart';
import '../../core/export/excel_workbook.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/input_formatters.dart';
import '../../core/widgets/app_page_header.dart';
import '../../core/widgets/app_state_panel.dart';
import '../../models/platform_config_model.dart';
import '../dashboard/providers/dashboard_providers.dart';

final platformConfigsProvider =
    FutureProvider.autoDispose<List<PlatformConfigModel>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final rows = await client
      .from('platform_configs')
      .select()
      .order('platform_name', ascending: true);
  return (rows as List<dynamic>)
      .map((e) => PlatformConfigModel.fromJson(e as Map<String, dynamic>))
      .toList();
});

/// Sucursales reales (sin datos demo) para etiquetar las comisiones exportadas.
Future<Map<String, String>> _branchNames(WidgetRef ref) async {
  final branches = await ref.read(dashboardRepositoryProvider).fetchBranches();
  return {for (final b in branches) b.id: b.name};
}

ExportSheet _commissionSheet(
  List<PlatformConfigModel> configs,
  Map<String, String> branchNames,
) =>
    ExportSheet(
      name: 'Comisiones',
      headers: const [
        'Sucursal',
        'Plataforma',
        'Comisión (%)',
        'Cuota fija por orden',
        'Activa',
      ],
      rows: [
        for (final c in configs)
          [
            branchNames[c.branchId] ?? 'Sucursal',
            c.platform.label,
            c.commissionRatePct,
            c.fixedFee,
            c.isActive ? 'Sí' : 'No',
          ],
      ],
    );

/// Configuración de % de comisión y cuota fija por plataforma y sucursal.
class PlatformConfigScreen extends ConsumerWidget {
  const PlatformConfigScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final configs = ref.watch(platformConfigsProvider);
    final branches = ref.watch(branchesProvider);

    return configs.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => AppStatePanel(
        icon: Icons.cloud_off_outlined,
        title: 'No pudimos cargar la configuración',
        message: 'Revisa tu conexión e inténtalo nuevamente.',
        isError: true,
        action: FilledButton.icon(
          onPressed: () => ref.invalidate(platformConfigsProvider),
          icon: const Icon(Icons.refresh),
          label: const Text('Reintentar'),
        ),
      ),
      data: (list) {
        final branchNames = {
          for (final b in branches.asData?.value ?? []) b.id: b.name,
        };
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            AppPageHeader(
              title: 'Configuración',
              subtitle: 'Personaliza la apariencia y los costos por plataforma',
              action: OutlinedButton.icon(
                onPressed: () => exportToExcel(
                  context,
                  fileName: 'comisiones_${Fmt.isoDate(DateTime.now())}.xlsx',
                  buildSheets: () async => [
                    _commissionSheet(
                      await ref.read(platformConfigsProvider.future),
                      await _branchNames(ref),
                    ),
                  ],
                ),
                icon: const Icon(Icons.table_chart_outlined, size: 18),
                label: const Text('Exportar Excel'),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Apariencia',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
            const _ThemeModeSelector(),
            const SizedBox(height: 16),
            const _ThemeSelector(),
            const SizedBox(height: 24),
            Text(
              'Comisiones por plataforma',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Estos valores se usan para estimar la comisión cuando la '
              'plataforma no la reporta en el webhook.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            if (list.isEmpty)
              const AppStatePanel(
                icon: Icons.tune_outlined,
                title: 'Sin plataformas configuradas',
                message:
                    'Las comisiones aparecerán aquí cuando exista una configuración para la sucursal.',
              )
            else
              for (final cfg in list)
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          cfg.platform.color.withValues(alpha: .15),
                      child: Icon(Icons.delivery_dining,
                          color: cfg.platform.color),
                    ),
                    title: Text(
                      '${cfg.platform.label} · '
                      '${branchNames[cfg.branchId] ?? 'Sucursal'}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Comisión ${Fmt.pct(cfg.commissionRatePct)} · '
                      'Cuota fija ${Fmt.money(cfg.fixedFee)}'
                      '${cfg.isActive ? '' : ' · INACTIVA'}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Editar',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _edit(context, ref, cfg),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }

  Future<void> _edit(
      BuildContext context, WidgetRef ref, PlatformConfigModel cfg) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfigDialog(cfg: cfg),
    );
    if (saved == true) ref.invalidate(platformConfigsProvider);
  }
}

class _ThemeModeSelector extends ConsumerWidget {
  const _ThemeModeSelector();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return SegmentedButton<ThemeMode>(
      segments: const [
        ButtonSegment(
          value: ThemeMode.dark,
          icon: Icon(Icons.dark_mode_outlined),
          label: Text('Oscuro'),
        ),
        ButtonSegment(
          value: ThemeMode.light,
          icon: Icon(Icons.light_mode_outlined),
          label: Text('Claro'),
        ),
      ],
      selected: {mode},
      onSelectionChanged: (value) =>
          ref.read(themeModeProvider.notifier).select(value.first),
    );
  }
}

class _ThemeSelector extends ConsumerWidget {
  const _ThemeSelector();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(themeProvider);
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final preset in AppThemePreset.values)
          Semantics(
            button: true,
            selected: selected == preset,
            label: 'Tema ${preset.label}',
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => ref.read(themeProvider.notifier).select(preset),
              child: Container(
                width: 132,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected == preset
                        ? preset.color
                        : Theme.of(context).dividerColor,
                    width: selected == preset ? 2 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: preset.color,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: selected == preset
                          ? const Icon(Icons.check,
                              color: Colors.white, size: 18)
                          : null,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        preset.label,
                        style: TextStyle(
                          fontWeight: selected == preset
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ConfigDialog extends ConsumerStatefulWidget {
  const _ConfigDialog({required this.cfg});

  final PlatformConfigModel cfg;

  @override
  ConsumerState<_ConfigDialog> createState() => _ConfigDialogState();
}

class _ConfigDialogState extends ConsumerState<_ConfigDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _rate;
  late final TextEditingController _fee;
  late bool _active;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _rate = TextEditingController(
        text: widget.cfg.commissionRatePct.toStringAsFixed(2));
    _fee = TextEditingController(text: widget.cfg.fixedFee.toStringAsFixed(2));
    _active = widget.cfg.isActive;
  }

  @override
  void dispose() {
    _rate.dispose();
    _fee.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(supabaseClientProvider).from('platform_configs').update({
        'commission_rate_pct': Fmt.parseDecimal(_rate.text)!,
        'fixed_fee': Fmt.parseDecimal(_fee.text)!,
        'is_active': _active,
      }).eq('id', widget.cfg.id);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error al guardar: $e')));
      }
    }
  }

  String? _pctValidator(String? v) {
    final parsed = Fmt.parseDecimal(v ?? '');
    if (parsed == null) return 'Número inválido';
    if (parsed < 0 || parsed > 100) return 'Debe estar entre 0 y 100';
    return null;
  }

  String? _feeValidator(String? v) {
    final parsed = Fmt.parseDecimal(v ?? '');
    if (parsed == null) return 'Número inválido';
    if (parsed < 0) return 'No puede ser negativa';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Comisión de ${widget.cfg.platform.label}'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _rate,
                autofocus: true,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Comisión (%)',
                  suffixText: '%',
                  helperText: 'Porcentaje que cobra la plataforma, de 0 a 100',
                ),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [decimalInputFormatter],
                validator: _pctValidator,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _fee,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Cuota fija por orden',
                  prefixText: r'$ ',
                  helperText:
                      'Cargo fijo adicional por cada orden (0 si no aplica)',
                ),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [decimalInputFormatter],
                validator: _feeValidator,
                onFieldSubmitted: (_) => _saving ? null : _save(),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Plataforma activa'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
            ],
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
