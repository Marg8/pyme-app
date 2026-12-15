import 'package:delivery_profit/features/accounting/accounting_provider.dart';
import 'package:delivery_profit/features/accounting/accounting_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pumpAccounting(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    const ProviderScope(
      child: MaterialApp(home: Scaffold(body: AccountingScreen())),
    ),
  );
}

void main() {
  testWidgets('el formulario de gasto no guarda datos inválidos',
      (tester) async {
    await _pumpAccounting(tester);
    await tester.tap(find.text('Registrar gasto').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe un concepto'), findsOneWidget);
    expect(find.text('Escribe un monto válido'), findsOneWidget);
    expect(find.text('Nuevo gasto'), findsOneWidget);

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Concepto'), 'Gas');
    await tester.enterText(find.widgetWithText(TextFormField, 'Monto'), '0');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('El monto debe ser mayor a cero'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Monto'),
      '1500,50',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Nuevo gasto'), findsNothing);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AccountingScreen)),
    );
    final expenses = container.read(accountingProvider).expenses;
    expect(expenses.last.name, 'Gas');
    expect(expenses.last.amount, 1500.5);
  });

  testWidgets('el filtro de estado deja solo los gastos del estado elegido',
      (tester) async {
    await _pumpAccounting(tester);
    await tester.tap(find.text('Gastos'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Vencidos (1)'));
    await tester.pumpAndSettle();

    final expensesList = find.byKey(const ValueKey('expenses-list'));
    expect(
      find.descendant(
        of: expensesList,
        matching: find.text('Mantenimiento cocina'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: expensesList, matching: find.text('Nómina base')),
      findsNothing,
    );
  });
}
