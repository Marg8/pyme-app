import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/accounting_models.dart';
import '../dashboard/providers/dashboard_providers.dart';

class AccountingState {
  const AccountingState({
    required this.expenses,
    required this.payroll,
    required this.obligations,
    required this.transactions,
    required this.accounts,
  });

  final List<ExpenseRecord> expenses;
  final List<PayrollRecord> payroll;
  final List<ObligationRecord> obligations;
  final List<CashTransaction> transactions;
  final List<CashAccount> accounts;

  double get fixedExpenses => expenses
      .where((e) => e.kind == ExpenseKind.fixed)
      .fold(0, (sum, e) => sum + e.amount);

  double get variableExpenses => expenses
      .where((e) => e.kind == ExpenseKind.variable)
      .fold(0, (sum, e) => sum + e.amount);

  double get payrollCost => payroll.fold(0, (sum, p) => sum + p.employerCost);

  double get obligationsMonthly =>
      obligations.fold(0, (sum, o) => sum + o.monthlyPayment);

  double get cashIncome => transactions
      .where((t) => t.kind == TransactionKind.income)
      .fold(0, (sum, t) => sum + t.amount);

  double get cashExpense => transactions
      .where((t) => t.kind == TransactionKind.expense)
      .fold(0, (sum, t) => sum + t.amount);

  double get cashFlow => cashIncome - cashExpense;

  double get totalCash =>
      accounts.fold(0, (sum, account) => sum + account.balance);
}

class AccountingController extends Notifier<AccountingState> {
  @override
  AccountingState build() {
    final now = DateTime.now();
    return AccountingState(
      expenses: [
        ExpenseRecord(
          id: 'rent',
          name: 'Renta sucursal Centro',
          category: 'Arriendo',
          amount: 48500,
          kind: ExpenseKind.fixed,
          status: ExpenseStatus.paid,
          dueDate: DateTime(now.year, now.month, 3),
        ),
        ExpenseRecord(
          id: 'payroll',
          name: 'Nómina base',
          category: 'Personal',
          amount: 78450,
          kind: ExpenseKind.fixed,
          status: ExpenseStatus.pending,
          dueDate: DateTime(now.year, now.month, 28),
        ),
        ExpenseRecord(
          id: 'software',
          name: 'Software y servicio',
          category: 'Operación',
          amount: 6200,
          kind: ExpenseKind.fixed,
          status: ExpenseStatus.paid,
          dueDate: DateTime(now.year, now.month, 8),
        ),
        ExpenseRecord(
          id: 'ingredients',
          name: 'Compra de insumos',
          category: 'Food cost',
          amount: 46820,
          kind: ExpenseKind.variable,
          status: ExpenseStatus.paid,
          dueDate: now.subtract(const Duration(days: 2)),
        ),
        ExpenseRecord(
          id: 'delivery',
          name: 'Packing y bolsas',
          category: 'Delivery',
          amount: 12490,
          kind: ExpenseKind.variable,
          status: ExpenseStatus.pending,
          dueDate: now,
        ),
        ExpenseRecord(
          id: 'maintenance',
          name: 'Mantenimiento cocina',
          category: 'Mantenimiento',
          amount: 8400,
          kind: ExpenseKind.variable,
          status: ExpenseStatus.overdue,
          dueDate: now.subtract(const Duration(days: 5)),
        ),
      ],
      payroll: [
        const PayrollRecord(
          id: 'p1',
          employee: 'María López',
          position: 'Gerente sucursal',
          grossSalary: 18800,
          deductions: 2760,
          benefits: 4200,
          status: PayrollStatus.approved,
        ),
        const PayrollRecord(
          id: 'p2',
          employee: 'Carlos Ruiz',
          position: 'Chef',
          grossSalary: 16200,
          deductions: 2380,
          benefits: 3200,
          status: PayrollStatus.approved,
        ),
        const PayrollRecord(
          id: 'p3',
          employee: 'Ana Torres',
          position: 'Cajera',
          grossSalary: 10500,
          deductions: 1540,
          benefits: 2100,
          status: PayrollStatus.draft,
        ),
      ],
      obligations: [
        ObligationRecord(
          id: 'o1',
          name: 'SAT mensual',
          kind: ObligationKind.tax,
          totalAmount: 27400,
          paidAmount: 0,
          monthlyPayment: 27400,
          nextPayment: DateTime(now.year, now.month, 17),
        ),
        ObligationRecord(
          id: 'o2',
          name: 'Crédito equipo cocina',
          kind: ObligationKind.loan,
          totalAmount: 180000,
          paidAmount: 72000,
          monthlyPayment: 8500,
          nextPayment: DateTime(now.year, now.month, 22),
        ),
        ObligationRecord(
          id: 'o3',
          name: 'Renta local Narvarte',
          kind: ObligationKind.lease,
          totalAmount: 48500,
          paidAmount: 48500,
          monthlyPayment: 48500,
          nextPayment: DateTime(now.year, now.month, 3),
        ),
      ],
      transactions: [
        CashTransaction(
          id: 't1',
          description: 'Ventas plataforma',
          category: 'Ventas',
          amount: 42611.45,
          kind: TransactionKind.income,
          date: now,
        ),
        CashTransaction(
          id: 't2',
          description: 'Pago a proveedores',
          category: 'Insumos',
          amount: 46820,
          kind: TransactionKind.expense,
          date: now.subtract(const Duration(days: 1)),
        ),
        CashTransaction(
          id: 't3',
          description: 'Rappi settlements',
          category: 'Liquidaciones',
          amount: 21840,
          kind: TransactionKind.income,
          date: now.subtract(const Duration(days: 2)),
        ),
      ],
      accounts: const [
        CashAccount(
          id: 'bbva',
          name: 'Operativa BBVA',
          bank: 'BBVA',
          balance: 184320,
        ),
        CashAccount(
          id: 'banorte',
          name: 'Reservas Banorte',
          bank: 'Banorte',
          balance: 96500,
        ),
        CashAccount(
          id: 'cash',
          name: 'Caja sucursal',
          bank: 'Efectivo',
          balance: 18740,
        ),
      ],
    );
  }

  void addExpense(ExpenseRecord expense) {
    state = AccountingState(
      expenses: [...state.expenses, expense],
      payroll: state.payroll,
      obligations: state.obligations,
      transactions: state.transactions,
      accounts: state.accounts,
    );
  }

  void updateExpenseStatus(String id, ExpenseStatus status) {
    state = AccountingState(
      expenses: [
        for (final expense in state.expenses)
          if (expense.id == id)
            ExpenseRecord(
              id: expense.id,
              name: expense.name,
              category: expense.category,
              amount: expense.amount,
              kind: expense.kind,
              status: status,
              dueDate: expense.dueDate,
            )
          else
            expense,
      ],
      payroll: state.payroll,
      obligations: state.obligations,
      transactions: state.transactions,
      accounts: state.accounts,
    );
  }

  void updatePayrollStatus(String id, PayrollStatus status) {
    state = AccountingState(
      expenses: state.expenses,
      payroll: [
        for (final record in state.payroll)
          if (record.id == id)
            PayrollRecord(
              id: record.id,
              employee: record.employee,
              position: record.position,
              grossSalary: record.grossSalary,
              deductions: record.deductions,
              benefits: record.benefits,
              status: status,
            )
          else
            record,
      ],
      obligations: state.obligations,
      transactions: state.transactions,
      accounts: state.accounts,
    );
  }
}

final accountingProvider =
    NotifierProvider<AccountingController, AccountingState>(
  AccountingController.new,
);

final supabaseAccountingAvailableProvider = Provider<bool>(
  (ref) => ref.watch(supabaseClientProvider).auth.currentSession != null,
);
