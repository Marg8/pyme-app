import 'package:delivery_profit/core/export/excel_workbook.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('genera una hoja por ExportSheet con encabezados y valores tipados', () {
    final bytes = buildExcelBytes([
      const ExportSheet(
        name: 'Plataformas',
        headers: ['Plataforma', 'Ventas'],
        rows: [
          ['DiDi Food', 1234.5],
        ],
      ),
      const ExportSheet(
        name: 'Órdenes',
        headers: ['Total'],
        rows: [
          [7],
        ],
      ),
    ]);

    final excel = Excel.decodeBytes(bytes);
    expect(excel.tables.keys, containsAll(['Plataformas', 'Órdenes']));
    expect(excel.tables.keys, isNot(contains('Sheet1')));

    final platforms = excel['Plataformas'].rows;
    expect(
      platforms.first.map((c) => c?.value.toString()),
      ['Plataforma', 'Ventas'],
    );
    expect(platforms[1][1]?.value, DoubleCellValue(1234.5));
    expect(excel['Órdenes'].rows[1][0]?.value, IntCellValue(7));
  });

  test('escribe fechas como celdas de fecha y no como texto', () {
    final bytes = buildExcelBytes([
      ExportSheet(
        name: 'Utilidad diaria',
        headers: const ['Día'],
        rows: [
          [DateTime(2026, 11, 25)],
        ],
      ),
    ]);
    final cell = Excel.decodeBytes(bytes)['Utilidad diaria'].rows[1][0];
    expect(cell?.value, isA<DateCellValue>());
  });
}
