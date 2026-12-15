import 'package:material_ui/material_ui.dart';

import 'excel_download.dart';
import 'excel_workbook.dart';

/// Construye las hojas, genera el `.xlsx` y lo descarga. Muestra el resultado
/// con un SnackBar; si falla, el usuario recibe el motivo sin datos parciales.
Future<void> exportToExcel(
  BuildContext context, {
  required String fileName,
  required Future<List<ExportSheet>> Function() buildSheets,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(
    const SnackBar(content: Text('Generando reporte de Excel…')),
  );
  try {
    final sheets = await buildSheets();
    final bytes = buildExcelBytes(sheets);
    final downloaded = await downloadExcelFile(bytes, fileName);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          downloaded
              ? 'Reporte descargado: $fileName'
              : 'La descarga de Excel está disponible en la versión web.',
        ),
      ),
    );
  } catch (e) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: Colors.red.shade700,
        content: Text('No se pudo generar el reporte: $e'),
      ),
    );
  }
}
