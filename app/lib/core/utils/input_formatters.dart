import 'package:flutter/services.dart';

/// Permite dígitos con punto o coma decimal (teclado es-MX). La validación
/// fina (rango, negativos) la hace cada formulario.
final decimalInputFormatter =
    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'));

/// Solo dígitos enteros (p. ej. minutos de preparación).
final digitsInputFormatter = FilteringTextInputFormatter.digitsOnly;
