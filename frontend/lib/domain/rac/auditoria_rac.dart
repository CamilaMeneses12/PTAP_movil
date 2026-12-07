import 'package:flutter/foundation.dart';

import '../../data/local/almacen_local.dart';
import 'rac_embebido.dart';

/// Registro de trazabilidad de cada evaluación (del motor o de la IA), guardado en el
/// almacenamiento local del celular (colección `auditoria_rac`). No toca Supabase ni el backend.
class AuditoriaRac {
  static const String coleccion = 'auditoria_rac';

  /// Se guardan las últimas N entradas para que el archivo no crezca sin límite.
  static const int maximoEntradas = 500;

  static Future<void> registrar({
    required String idEvaluacion,
    required String origen, // 'motor' | 'ia'
    required String estadoEvaluacion,
    String? resultado,
    required String estadoValidacion,
    List<String> parametros = const [],
    List<String> formulas = const [],
    List<String> motivosRechazo = const [],
    DateTime? fecha,
  }) async {
    try {
      final almacen = AlmacenLocal.instancia;
      final lista = await almacen.leerLista(coleccion);
      lista.add({
        'id_evaluacion': idEvaluacion,
        'fecha': (fecha ?? DateTime.now()).toIso8601String(),
        'origen': origen,
        'version_rac': RacEmbebido.rac.version,
        'huella_rac': RacEmbebido.rac.huella,
        'estado_evaluacion': estadoEvaluacion,
        'resultado': resultado,
        'estado_validacion': estadoValidacion,
        'parametros_utilizados': parametros,
        'formulas_utilizadas': formulas,
        'motivos_rechazo': motivosRechazo,
      });
      final recortada = lista.length > maximoEntradas ? lista.sublist(lista.length - maximoEntradas) : lista;
      await almacen.guardarLista(coleccion, recortada);
    } catch (e) {
      debugPrint('No se pudo registrar la auditoría del RAC: $e');
    }
  }

  static Future<List<Map<String, dynamic>>> leer() => AlmacenLocal.instancia.leerLista(coleccion);
}
