import 'dart:typed_data';

import 'package:excel/excel.dart';

/// Una hoja de un libro Excel: encabezados y filas ya formateadas.
class ExportSheet {
  const ExportSheet({
    required this.name,
    required this.headers,
    required this.rows,
  });

  /// Nombre de la hoja (Excel admite máximo 31 caracteres).
  final String name;
  final List<String> headers;
  final List<List<Object?>> rows;
}

/// Genera los bytes de un `.xlsx` con una hoja por [ExportSheet].
Uint8List buildExcelBytes(List<ExportSheet> sheets) {
  assert(sheets.isNotEmpty, 'Un libro necesita al menos una hoja');
  final excel = Excel.createExcel();
  final headerStyle = CellStyle(bold: true);

  for (final sheetData in sheets) {
    final sheet = excel[sheetData.name];
    sheet.appendRow(
      sheetData.headers.map((h) => TextCellValue(h)).toList(),
    );
    for (var col = 0; col < sheetData.headers.length; col++) {
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 0))
          .cellStyle = headerStyle;
    }
    for (final row in sheetData.rows) {
      sheet.appendRow(row.map(_toCellValue).toList());
    }
  }

  excel.delete('Sheet1');
  final bytes = excel.encode();
  if (bytes == null) {
    throw StateError('No se pudo generar el archivo Excel');
  }
  return Uint8List.fromList(bytes);
}

CellValue? _toCellValue(Object? value) {
  return switch (value) {
    null => null,
    int v => IntCellValue(v),
    double v => DoubleCellValue(v),
    DateTime v => DateCellValue.fromDateTime(v),
    bool v => BoolCellValue(v),
    _ => TextCellValue(value.toString()),
  };
}
