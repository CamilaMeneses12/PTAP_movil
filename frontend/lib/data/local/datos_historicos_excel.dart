import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/medidores_modelos.dart';
import '../models/registro_fisicoquimico.dart';

/// Registros reales de los Excel de la carpeta formatos/ (DO-F-070 y medidores), empaquetados
/// en la app. Solo se usan cuando la app funciona sin Supabase; con Supabase los mismos datos
/// están en la base (database/importacion_excel_*.sql). Se generan con database/importar_formatos_excel.py.
class DatosHistoricosExcel {
  static const String archivo = 'assets/datos/historico_excel.json';

  static Future<_Datos>? _carga;
  static String? _jsonPrueba;

  /// Para pruebas: usa [json] en vez del archivo de la app (o vuelve al archivo si es null).
  /// La lectura se hace al primer uso, dentro de la zona de la prueba (importante con FakeAsync).
  @visibleForTesting
  static void reiniciar([String? json]) {
    _jsonPrueba = json;
    _carga = null;
  }

  static Future<_Datos> _datos() => _carga ??= () async {
        try {
          return _Datos.desde(_jsonPrueba ?? await rootBundle.loadString(archivo));
        } catch (e) {
          debugPrint('No se pudieron leer los registros históricos del Excel: $e');
          return const _Datos([], []);
        }
      }();

  static Future<List<RegistroFisicoquimico>> fisicoquimicos() async => (await _datos()).fisicoquimicos;

  static Future<List<JornadaMedidores>> jornadas() async => (await _datos()).jornadas;
}

class _Datos {
  final List<RegistroFisicoquimico> fisicoquimicos;
  final List<JornadaMedidores> jornadas;

  const _Datos(this.fisicoquimicos, this.jornadas);

  factory _Datos.desde(String json) {
    final datos = jsonDecode(json) as Map<String, dynamic>;
    final fisico = [
      for (final m in (datos['fisicoquimicos'] as List? ?? const []).cast<Map<String, dynamic>>())
        RegistroFisicoquimico.fromMap(
          m,
          puntos: [
            for (final p in (m['puntos'] as List? ?? const []).cast<Map<String, dynamic>>()) MedicionPuntoControl.fromMap(p),
          ],
        ),
    ];
    final jornadas = [
      for (final m in (datos['jornadas_medidores'] as List? ?? const []).cast<Map<String, dynamic>>())
        JornadaMedidores.fromMap(
          m,
          lecturas: [
            for (final l in (m['lecturas'] as List? ?? const []).cast<Map<String, dynamic>>()) LecturaMedidor.fromMap(l),
          ],
        ),
    ];
    return _Datos(fisico, jornadas);
  }
}
