import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/export/export_action.dart';
import '../../core/export/excel_workbook.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/input_formatters.dart';
import '../../models/accounting_models.dart';
import '../../core/widgets/app_page_header.dart';
import 'accounting_provider.dart';

final _mxn = NumberFormat.currency(locale: 'es_MX', symbol: r'$');

class AccountingScreen extends ConsumerStatefulWidget {
  const AccountingScreen({super.key});

  @override
  ConsumerState<AccountingScreen> createState() => _AccountingScreenState();
}

class _AccountingScreenState extends ConsumerState<AccountingScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(accountingProvider);
    final compact = MediaQuery.sizeOf(context).width < 800;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: compact
          ? FloatingActionButton.extended(
              onPressed: () => _openExpenseDialog(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Registrar gasto'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: AppPageHeader(
              title: 'Contabilidad',
              subtitle: 'Control integral de operaciones financieras',
              compact: compact,
              action: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => exportToExcel(
                      context,
                      fileName:
                          'contabilidad_${Fmt.isoDate(DateTime.now())}.xlsx',
                      buildSheets: () async =>
                          _accountingSheets(ref.read(accountingProvider)),
                    ),
                    icon: const Icon(Icons.table_chart_outlined, size: 18),
                    label: const Text('Exportar Excel'),
                  ),
                  if (!compact)
                    FilledButton.icon(
                      onPressed: () => _openExpenseDialog(context, ref),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Registrar gasto'),
                    ),
                ],
              ),
            ),
          ),
          TabBar(
            controller: _tabs,
            isScrollable: true,
            tabs: const [
              Tab(text: 'Visión general'),
              Tab(text: 'Gastos'),
              Tab(text: 'Nómina'),
              Tab(text: 'Cuotas y obligaciones'),
              Tab(text: 'Caja y bancos'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _OverviewTab(state: state),
                _ExpensesTab(state: state),
                _PayrollTab(state: state),
                _ObligationsTab(state: state),
                _CashTab(state: state),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openExpenseDialog(BuildContext context, WidgetRef ref) async {
    final expense = await showDialog<ExpenseRecord>(
      context: context,
      builder: (_) => const _ExpenseDialog(),
    );
    if (expense != null) {
      ref.read(accountingProvider.notifier).addExpense(expense);
    }
  }
}

/// Alta de gasto con validación visible; no cierra con datos inválidos.
class _ExpenseDialog extends StatefulWidget {
  const _ExpenseDialog();

  @override
  State<_ExpenseDialog> createState() => _ExpenseDialogState();
}

class _ExpenseDialogState extends State<_ExpenseDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _category = TextEditingController(text: 'Operación');
  final _amount = TextEditingController();
  ExpenseKind _kind = ExpenseKind.variable;
  ExpenseStatus _status = ExpenseStatus.pending;
  DateTime _dueDate = DateTime.now();

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Fecha de vencimiento',
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      ExpenseRecord(
        id: 'e-${DateTime.now().millisecondsSinceEpoch}',
        name: _name.text.trim(),
        category: _category.text.trim(),
        amount: Fmt.parseDecimal(_amount.text)!,
        kind: _kind,
        status: _status,
        dueDate: _dueDate,
      ),
    );
  }

  String? _amountValidator(String? v) {
    final parsed = Fmt.parseDecimal(v ?? '');
    if (parsed == null) return 'Escribe un monto válido';
    if (parsed <= 0) return 'El monto debe ser mayor a cero';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nuevo gasto'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Concepto',
                    hintText: 'Ej. Renta sucursal Centro',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Escribe un concepto'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _category,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Categoría',
                    helperText: 'Ej. Arriendo, Personal, Food cost',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Escribe una categoría'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [decimalInputFormatter],
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Monto',
                    prefixText: r'$ ',
                  ),
                  validator: _amountValidator,
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 12),
                SegmentedButton<ExpenseKind>(
                  segments: const [
                    ButtonSegment(
                        value: ExpenseKind.fixed, label: Text('Fijo')),
                    ButtonSegment(
                        value: ExpenseKind.variable, label: Text('Variable')),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (value) =>
                      setState(() => _kind = value.first),
                ),
                const SizedBox(height: 12),
                SegmentedButton<ExpenseStatus>(
                  segments: const [
                    ButtonSegment(
                        value: ExpenseStatus.pending, label: Text('Pendiente')),
                    ButtonSegment(
                        value: ExpenseStatus.paid, label: Text('Pagado')),
                    ButtonSegment(
                        value: ExpenseStatus.overdue, label: Text('Vencido')),
                  ],
                  selected: {_status},
                  onSelectionChanged: (value) =>
                      setState(() => _status = value.first),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _pickDueDate,
                    icon: const Icon(Icons.event, size: 18),
                    label: Text('Vence: ${Fmt.day(_dueDate)}'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

/// Filtro por estado de gasto (null = todos).
final _expenseFilterProvider =
    StateProvider.autoDispose<ExpenseStatus?>((ref) => null);

String _expenseStatusLabel(ExpenseStatus? status) => switch (status) {
      null => 'Todos',
      ExpenseStatus.pending => 'Pendientes',
      ExpenseStatus.paid => 'Pagados',
      ExpenseStatus.overdue => 'Vencidos',
    };

String _statusName(ExpenseStatus status) => switch (status) {
      ExpenseStatus.pending => 'Pendiente',
      ExpenseStatus.paid => 'Pagado',
      ExpenseStatus.overdue => 'Vencido',
    };

/// Hojas Excel con todos los datos de Contabilidad de la sesión actual.
List<ExportSheet> _accountingSheets(AccountingState state) => [
      const ExportSheet(
        name: 'Nota',
        headers: ['Aviso'],
        rows: [
          [
            'Datos registrados en esta sesión. Contabilidad aún no se '
                'sincroniza con Supabase.'
          ],
        ],
      ),
      ExportSheet(
        name: 'Gastos',
        headers: const [
          'Concepto',
          'Categoría',
          'Tipo',
          'Monto',
          'Estado',
          'Vence',
        ],
        rows: [
          for (final e in state.expenses)
            [
              e.name,
              e.category,
              e.kind == ExpenseKind.fixed ? 'Fijo' : 'Variable',
              e.amount,
              _statusName(e.status),
              e.dueDate,
            ],
        ],
      ),
      ExportSheet(
        name: 'Nómina',
        headers: const [
          'Empleado',
          'Cargo',
          'Salario bruto',
          'Deducciones',
          'Beneficios',
          'Costo empleador',
          'Estado',
        ],
        rows: [
          for (final p in state.payroll)
            [
              p.employee,
              p.position,
              p.grossSalary,
              p.deductions,
              p.benefits,
              p.employerCost,
              switch (p.status) {
                PayrollStatus.draft => 'Borrador',
                PayrollStatus.approved => 'Aprobada',
                PayrollStatus.paid => 'Pagada',
              },
            ],
        ],
      ),
      ExportSheet(
        name: 'Obligaciones',
        headers: const [
          'Nombre',
          'Tipo',
          'Total',
          'Pagado',
          'Saldo',
          'Pago mensual',
          'Próximo pago',
        ],
        rows: [
          for (final o in state.obligations)
            [
              o.name,
              switch (o.kind) {
                ObligationKind.tax => 'Impuesto',
                ObligationKind.loan => 'Préstamo',
                ObligationKind.lease => 'Renta',
                ObligationKind.supplier => 'Proveedor',
                ObligationKind.service => 'Servicio',
              },
              o.totalAmount,
              o.paidAmount,
              o.balance,
              o.monthlyPayment,
              o.nextPayment,
            ],
        ],
      ),
      ExportSheet(
        name: 'Caja',
        headers: const ['Descripción', 'Categoría', 'Tipo', 'Monto', 'Fecha'],
        rows: [
          for (final t in state.transactions)
            [
              t.description,
              t.category,
              t.kind == TransactionKind.income ? 'Ingreso' : 'Egreso',
              t.amount,
              t.date,
            ],
        ],
      ),
      ExportSheet(
        name: 'Cuentas',
        headers: const ['Cuenta', 'Banco', 'Saldo'],
        rows: [
          for (final a in state.accounts) [a.name, a.bank, a.balance],
        ],
      ),
    ];

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.state});
  final AccountingState state;

  @override
  Widget build(BuildContext context) {
    final salary = state.payrollCost;
    final operatingCost = state.fixedExpenses + state.variableExpenses + salary;
    final forecast = state.cashFlow - state.obligationsMonthly;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        final kpis = [
          _KpiData('Saldo disponible', state.totalCash, Icons.account_balance,
              positive: true),
          _KpiData('Gastos operativos', operatingCost, Icons.payments_outlined,
              positive: false),
          _KpiData('Nómina mensual', salary, Icons.badge_outlined,
              positive: false),
          _KpiData('Flujo proyectado', forecast, Icons.trending_up,
              positive: forecast >= 0),
        ];

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (isWide)
              Row(
                children: [
                  for (var i = 0; i < kpis.length; i++) ...[
                    Expanded(child: _AccountingKpi(kpis[i])),
                    if (i != kpis.length - 1) const SizedBox(width: 12),
                  ],
                ],
              )
            else
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: constraints.maxWidth < 520 ? 1 : 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 2,
                children: kpis.map((item) => _AccountingKpi(item)).toList(),
              ),
            const SizedBox(height: 16),
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: _CostBreakdown(state: state)),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: _UpcomingPayments(state: state)),
                ],
              )
            else ...[
              _CostBreakdown(state: state),
              const SizedBox(height: 16),
              _UpcomingPayments(state: state),
            ],
          ],
        );
      },
    );
  }
}

class _KpiData {
  const _KpiData(this.label, this.value, this.icon, {required this.positive});
  final String label;
  final double value;
  final IconData icon;
  final bool positive;
}

class _AccountingKpi extends StatelessWidget {
  const _AccountingKpi(this.data);
  final _KpiData data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color =
        data.positive ? const Color(0xFF16835B) : const Color(0xFFC56B43);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(data.icon, size: 17, color: scheme.primary),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    data.label,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _mxn.format(data.value),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CostBreakdown extends StatelessWidget {
  const _CostBreakdown({required this.state});
  final AccountingState state;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ('Gastos fijos', state.fixedExpenses, const Color(0xFF2367A9)),
      ('Gastos variables', state.variableExpenses, const Color(0xFFEF9F3C)),
      ('Nómina', state.payrollCost, const Color(0xFF7C3AED)),
      ('Cuotas mensuales', state.obligationsMonthly, const Color(0xFFDC7180)),
    ];
    final total = rows.fold<double>(0, (sum, row) => sum + row.$2);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Estructura de costos',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 16),
            ...rows.map((row) {
              final pct = total > 0 ? row.$2 / total : 0.0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(row.$1)),
                        Text(
                          _mxn.format(row.$2),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 46,
                          child: Text(
                            '${(pct * 100).toStringAsFixed(1)}%',
                            textAlign: TextAlign.right,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: pct,
                        minHeight: 8,
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        color: row.$3,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _UpcomingPayments extends StatelessWidget {
  const _UpcomingPayments({required this.state});
  final AccountingState state;

  @override
  Widget build(BuildContext context) {
    final pending = [
      ...state.expenses
          .where((e) => e.status != ExpenseStatus.paid)
          .map((e) => (e.name, e.amount, e.dueDate, e.status)),
      ...state.obligations.map((o) =>
          (o.name, o.monthlyPayment, o.nextPayment, ExpenseStatus.pending)),
    ]..sort((a, b) => a.$3.compareTo(b.$3));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Próximos pagos',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 10),
            for (final item in pending.take(6))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor:
                      Theme.of(context).colorScheme.primaryContainer,
                  child: Icon(
                    item.$4 == ExpenseStatus.overdue
                        ? Icons.warning_amber
                        : Icons.calendar_month,
                    size: 18,
                  ),
                ),
                title: Text(item.$1),
                subtitle: Text(DateFormat('d MMM').format(item.$3)),
                trailing: Text(
                  _mxn.format(item.$2),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ExpensesTab extends ConsumerWidget {
  const _ExpensesTab({required this.state});
  final AccountingState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(_expenseFilterProvider);
    final visible = filter == null
        ? state.expenses
        : state.expenses.where((e) => e.status == filter).toList();

    int countFor(ExpenseStatus? status) => status == null
        ? state.expenses.length
        : state.expenses.where((e) => e.status == status).length;

    return ListView(
      key: const ValueKey('expenses-list'),
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            Expanded(
              child: _MiniSummary(
                'Gastos fijos',
                state.fixedExpenses,
                const Color(0xFF2367A9),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MiniSummary(
                'Gastos variables',
                state.variableExpenses,
                const Color(0xFFEF9F3C),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in <ExpenseStatus?>[
              null,
              ...ExpenseStatus.values,
            ])
              ChoiceChip(
                label: Text(
                  '${_expenseStatusLabel(option)} (${countFor(option)})',
                ),
                selected: filter == option,
                onSelected: (_) =>
                    ref.read(_expenseFilterProvider.notifier).state = option,
              ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              if (visible.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No hay gastos con este estado.'),
                ),
              for (final expense in visible)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: expense.kind == ExpenseKind.fixed
                        ? const Color(0xFFE5EFF8)
                        : const Color(0xFFFFEED7),
                    child: Icon(
                      expense.kind == ExpenseKind.fixed
                          ? Icons.lock_outline
                          : Icons.auto_graph,
                      color: expense.kind == ExpenseKind.fixed
                          ? const Color(0xFF2367A9)
                          : const Color(0xFFC56B43),
                    ),
                  ),
                  title: Text(expense.name),
                  subtitle: Text(
                    '${expense.category} · ${DateFormat('d MMM').format(expense.dueDate)}',
                  ),
                  trailing: SizedBox(
                    width: 200,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          _mxn.format(expense.amount),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 8),
                        PopupMenuButton<ExpenseStatus>(
                          tooltip: 'Cambiar estado',
                          icon: Icon(
                            expense.status == ExpenseStatus.paid
                                ? Icons.check_circle
                                : expense.status == ExpenseStatus.overdue
                                    ? Icons.warning_amber
                                    : Icons.pending_outlined,
                            color: expense.status == ExpenseStatus.paid
                                ? const Color(0xFF16835B)
                                : expense.status == ExpenseStatus.overdue
                                    ? const Color(0xFFC43D3D)
                                    : const Color(0xFFC56B43),
                          ),
                          onSelected: (status) => ref
                              .read(accountingProvider.notifier)
                              .updateExpenseStatus(expense.id, status),
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                                value: ExpenseStatus.pending,
                                child: Text('Pendiente')),
                            PopupMenuItem(
                                value: ExpenseStatus.paid,
                                child: Text('Pagado')),
                            PopupMenuItem(
                                value: ExpenseStatus.overdue,
                                child: Text('Vencido')),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PayrollTab extends ConsumerWidget {
  const _PayrollTab({required this.state});
  final AccountingState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _MiniSummary(
          'Costo total empleador',
          state.payrollCost,
          const Color(0xFF7C3AED),
        ),
        const SizedBox(height: 14),
        Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Empleado')),
                DataColumn(label: Text('Cargo')),
                DataColumn(label: Text('Salario bruto'), numeric: true),
                DataColumn(label: Text('Deducciones'), numeric: true),
                DataColumn(label: Text('Beneficios'), numeric: true),
                DataColumn(label: Text('Costo empleador'), numeric: true),
                DataColumn(label: Text('Estado')),
              ],
              rows: [
                for (final p in state.payroll)
                  DataRow(cells: [
                    DataCell(Text(p.employee)),
                    DataCell(Text(p.position)),
                    DataCell(Text(_mxn.format(p.grossSalary))),
                    DataCell(Text(_mxn.format(p.deductions))),
                    DataCell(Text(_mxn.format(p.benefits))),
                    DataCell(Text(_mxn.format(p.employerCost))),
                    DataCell(
                      DropdownButton<PayrollStatus>(
                        value: p.status,
                        underline: const SizedBox.shrink(),
                        onChanged: (status) {
                          if (status != null) {
                            ref
                                .read(accountingProvider.notifier)
                                .updatePayrollStatus(p.id, status);
                          }
                        },
                        items: const [
                          DropdownMenuItem(
                              value: PayrollStatus.draft,
                              child: Text('Borrador')),
                          DropdownMenuItem(
                              value: PayrollStatus.approved,
                              child: Text('Aprobada')),
                          DropdownMenuItem(
                              value: PayrollStatus.paid, child: Text('Pagada')),
                        ],
                      ),
                    ),
                  ]),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ObligationsTab extends StatelessWidget {
  const _ObligationsTab({required this.state});
  final AccountingState state;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        for (final obligation in state.obligations)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          obligation.name,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Text(
                        _mxn.format(obligation.monthlyPayment),
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: obligation.progress,
                      minHeight: 8,
                      backgroundColor:
                          Theme.of(context).colorScheme.surfaceContainerHighest,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pagado ${_mxn.format(obligation.paidAmount)} '
                    'de ${_mxn.format(obligation.totalAmount)} · '
                    'Saldo ${_mxn.format(obligation.balance)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _CashTab extends StatelessWidget {
  const _CashTab({required this.state});
  final AccountingState state;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            Expanded(
              child: _MiniSummary(
                  'Ingresos', state.cashIncome, const Color(0xFF16835B)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MiniSummary(
                  'Egresos', state.cashExpense, const Color(0xFFC56B43)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MiniSummary(
                  'Saldo neto', state.cashFlow, const Color(0xFF2367A9)),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cuentas y conciliación',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                for (final account in state.accounts)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      child: Icon(Icons.account_balance, size: 18),
                    ),
                    title: Text(account.name),
                    subtitle: Text(account.bank),
                    trailing: Text(
                      _mxn.format(account.balance),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniSummary extends StatelessWidget {
  const _MiniSummary(this.label, this.value, this.color);
  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 42,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 4),
                  Text(
                    _mxn.format(value),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
