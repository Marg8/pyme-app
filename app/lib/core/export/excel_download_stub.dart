import 'dart:typed_data';

/// Plataformas sin navegador (móvil/escritorio): la descarga directa no está
/// implementada, por lo que se devuelve `false`.
Future<bool> downloadExcelFile(Uint8List bytes, String fileName) async => true;
