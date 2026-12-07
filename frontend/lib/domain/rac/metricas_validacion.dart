import 'motor_evaluacion_rac.dart';

/// Clasificación de un caso de validación. "Positivo" = NO_CUMPLE (el sistema da la alerta).
enum TipoCaso {
  verdaderoPositivo('VP'),
  falsoPositivo('FP'),
  verdaderoNegativo('VN'),
  falsoNegativo('FN'),
  indeterminado('INDETERMINADO');

  final String codigo;
  const TipoCaso(this.codigo);
}

/// Un caso del conjunto de validación: la etiqueta real la pone una persona (no el sistema).
class CasoValidacion {
  final String id;

  /// true = el caso realmente NO cumple (positivo), según la etiqueta humana.
  final bool positivoReal;

  /// Lo que dijo el sistema: CUMPLE, NO_CUMPLE o INDETERMINADO.
  final String prediccion;

  const CasoValidacion({required this.id, required this.positivoReal, required this.prediccion});

  TipoCaso get tipo {
    if (prediccion == ResultadoRac.noCumple) return positivoReal ? TipoCaso.verdaderoPositivo : TipoCaso.falsoPositivo;
    if (prediccion == ResultadoRac.cumple) return positivoReal ? TipoCaso.falsoNegativo : TipoCaso.verdaderoNegativo;
    return TipoCaso.indeterminado;
  }
}

/// Conjunto de validación real y etiquetado. Sin fuente ni casos no se calcula nada.
class DatasetValidacion {
  final String nombre;

  /// Quién etiquetó y con qué criterio (obligatorio: sin esto no es un dataset válido).
  final String fuenteEtiquetado;
  final List<CasoValidacion> casos;

  const DatasetValidacion({required this.nombre, required this.fuenteEtiquetado, required this.casos});
}

class MatrizConfusion {
  final int vp, fp, vn, fn, indeterminados;
  const MatrizConfusion({required this.vp, required this.fp, required this.vn, required this.fn, required this.indeterminados});

  int get decididos => vp + fp + vn + fn;
  int get total => decididos + indeterminados;

  Map<String, int> toJson() => {'VP': vp, 'FP': fp, 'VN': vn, 'FN': fn, 'INDETERMINADO': indeterminados};
}

/// Métricas medidas. Un valor null significa "no se puede calcular" (denominador cero), nunca 0.
class MetricasValidacion {
  final String dataset;
  final MatrizConfusion matriz;
  final double? precision;
  final double? recall;
  final double? especificidad;
  final double? f1;

  /// Proporción de casos en que el sistema se abstuvo (INDETERMINADO). No entra en las métricas.
  final double? tasaIndeterminados;

  const MetricasValidacion({
    required this.dataset,
    required this.matriz,
    required this.precision,
    required this.recall,
    required this.especificidad,
    required this.f1,
    required this.tasaIndeterminados,
  });

  Map<String, dynamic> toJson() => {
        'dataset': dataset,
        'matriz_confusion': matriz.toJson(),
        'precision': precision,
        'recall': recall,
        'especificidad': especificidad,
        'f1': f1,
        'tasa_indeterminados': tasaIndeterminados,
      };
}

class MetricasNoCalculablesException implements Exception {
  final String mensaje;
  const MetricasNoCalculablesException(this.mensaje);
  @override
  String toString() => mensaje;
}

class CalculadoraMetricas {
  static double? _division(int a, int b) => b == 0 ? null : a / b;

  /// Calcula las métricas. Lanza [MetricasNoCalculablesException] si el dataset no es válido:
  /// no se devuelven métricas inventadas ni por defecto.
  static MetricasValidacion calcular(DatasetValidacion dataset) {
    if (dataset.fuenteEtiquetado.trim().isEmpty) {
      throw const MetricasNoCalculablesException('El dataset no indica quién lo etiquetó: no se calculan métricas.');
    }
    if (dataset.casos.isEmpty) {
      throw const MetricasNoCalculablesException('El dataset no tiene casos: no se calculan métricas.');
    }
    final ids = <String>{};
    for (final c in dataset.casos) {
      if (!ids.add(c.id)) throw MetricasNoCalculablesException('Caso repetido en el dataset: ${c.id}.');
      if (!ResultadoRac.todos.contains(c.prediccion)) {
        throw MetricasNoCalculablesException('Predicción no válida en ${c.id}: ${c.prediccion}.');
      }
    }
    int contar(TipoCaso t) => dataset.casos.where((c) => c.tipo == t).length;
    final m = MatrizConfusion(
      vp: contar(TipoCaso.verdaderoPositivo),
      fp: contar(TipoCaso.falsoPositivo),
      vn: contar(TipoCaso.verdaderoNegativo),
      fn: contar(TipoCaso.falsoNegativo),
      indeterminados: contar(TipoCaso.indeterminado),
    );
    final precision = _division(m.vp, m.vp + m.fp);
    final recall = _division(m.vp, m.vp + m.fn);
    final especificidad = _division(m.vn, m.vn + m.fp);
    final f1 = (precision == null || recall == null || precision + recall == 0) ? null : 2 * precision * recall / (precision + recall);
    return MetricasValidacion(
      dataset: dataset.nombre,
      matriz: m,
      precision: precision,
      recall: recall,
      especificidad: especificidad,
      f1: f1,
      tasaIndeterminados: _division(m.indeterminados, m.total),
    );
  }
}
