/// Validación de lo que el operario escribe en los campos numéricos de los formularios.
///
/// Acepta coma o punto decimal ("0,77" o "0.77") y rechaza texto: en el Excel histórico hay
/// valores como "0,025mg/l" o "minima" que no son números y no deben guardarse así.
/// Cada función devuelve el mensaje de error para el [TextFormField] o null si el valor sirve.
class ValidadorCampos {
  static final _numero = RegExp(r'^[+-]?(\d+([.,]\d*)?|[.,]\d+)$');

  /// Convierte el texto en número; null si está vacío o no es un número (con coma o punto).
  static double? parsear(String? texto) {
    final t = (texto ?? '').trim();
    if (t.isEmpty || !_numero.hasMatch(t)) return null;
    return double.tryParse(t.replaceAll(',', '.'));
  }

  /// Campo numérico general. Vacío es válido salvo que sea [requerido].
  static String? numero(
    String? texto, {
    bool requerido = false,
    bool permitirNegativo = false,
  }) {
    final t = (texto ?? '').trim();
    if (t.isEmpty) return requerido ? 'Requerido' : null;
    final v = parsear(t);
    if (v == null) return 'Escriba solo números (use coma o punto decimal)';
    if (!permitirNegativo && v < 0) return 'El valor no puede ser negativo';
    return null;
  }

  /// pH: escala física de 0 a 14. Un 77 (dato histórico erróneo) no se deja guardar.
  static String? ph(String? texto, {bool requerido = false}) {
    final error = numero(texto, requerido: requerido, permitirNegativo: true);
    if (error != null) return error;
    final v = parsear(texto);
    if (v != null && (v < 0 || v > 14)) return 'El pH debe estar entre 0 y 14';
    return null;
  }

  /// Horas de operación de la planta en el día: más de 0 y máximo 24.
  static String? horasOperacion(String? texto) {
    final error = numero(texto);
    if (error != null) return error;
    final v = parsear(texto);
    if (v != null && (v <= 0 || v > 24)) return 'Las horas de operación van de 0 a 24';
    return null;
  }
}
