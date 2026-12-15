enum ExpenseKind { fixed, variable }

enum ExpenseStatus { pending, paid, overdue }

enum TransactionKind { income, expense }

enum PayrollStatus { draft, approved, paid }

enum ObligationKind { tax, loan, lease, supplier, service }

class ExpenseRecord {
  const ExpenseRecord({
    required this.id,
    required this.name,
    required this.category,
    required this.amount,
    required this.kind,
    required this.status,
    required this.dueDate,
  });

  final String id;
  final String name;
  final String category;
  final double amount;
  final ExpenseKind kind;
  final ExpenseStatus status;
  final DateTime dueDate;
}

class PayrollRecord {
  const PayrollRecord({
    required this.id,
    required this.employee,
    required this.position,
    required this.grossSalary,
    required this.deductions,
    required this.benefits,
    required this.status,
  });

  final String id;
  final String employee;
  final String position;
  final double grossSalary;
  final double deductions;
  final double benefits;
  final PayrollStatus status;

  double get netSalary => grossSalary - deductions + benefits;
  double get employerCost => grossSalary + benefits;
}

class ObligationRecord {
  const ObligationRecord({
    required this.id,
    required this.name,
    required this.kind,
    required this.totalAmount,
    required this.paidAmount,
    required this.monthlyPayment,
    required this.nextPayment,
  });

  final String id;
  final String name;
  final ObligationKind kind;
  final double totalAmount;
  final double paidAmount;
  final double monthlyPayment;
  final DateTime nextPayment;

  double get balance => totalAmount - paidAmount;
  double get progress =>
      totalAmount > 0 ? (paidAmount / totalAmount).clamp(0, 1) : 0;
}

class CashTransaction {
  const CashTransaction({
    required this.id,
    required this.description,
    required this.category,
    required this.amount,
    required this.kind,
    required this.date,
  });

  final String id;
  final String description;
  final String category;
  final double amount;
  final TransactionKind kind;
  final DateTime date;
}

class CashAccount {
  const CashAccount({
    required this.id,
    required this.name,
    required this.bank,
    required this.balance,
  });

  final String id;
  final String name;
  final String bank;
  final double balance;
}
