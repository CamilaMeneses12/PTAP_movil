import 'dart:convert';

/// Modelos del RAC embebido (repositorio oficial de parámetros de la PTAP).
///
/// Todo es inmutable: los objetos son `const`, las listas se exponen sin posibilidad de
/// modificarse y no existe ningún método para escribir en el RAC. La IA nunca recibe un
/// objeto de estas clases, solo un texto JSON con su contenido.

/// Estado de vigencia de un parámetro, de una fórmula o del RAC completo.
enum EstadoVigencia {
  /// Aprobado por la planta, con fuente y fecha de aprobación: sus resultados son oficiales.
  vigente('VIGENTE'),

  /// Tomado del código o de la configuración actual, todavía sin aprobación formal.
  /// Sus resultados se marcan PRELIMINAR y nunca se presentan como oficiales.
  pendienteAprobacion('PENDIENTE_APROBACION'),

  /// Ya no aplica: no se puede usar para evaluar.
  derogado('DEROGADO');

  final String codigo;
  const EstadoVigencia(this.codigo);
}

/// De dónde sale cada valor (pedido del prompt maestro: no mezclar valores medidos con propuestos).
enum OrigenValor {
  medido('VALOR_MEDIDO'),
  documentado('VALOR_DOCUMENTADO'),
  configurado('VALOR_CONFIGURADO'),
  propuesto('VALOR_PROPUESTO'),
  noVerificado('VALOR_NO_VERIFICADO');

  final String codigo;
  const OrigenValor(this.codigo);
}

/// Un parámetro del RAC: rango permitido, unidad, fuente y vigencia.
class ParametroRac {
  /// Identificador único. Coincide con la clave `seccion.parametro` de la tabla de umbrales,
  /// para poder detectar conflictos entre el RAC y lo configurado en la app.
  final String id;
  final String nombre;
  final String unidad;

  /// Valor oficial puntual, cuando la norma fija un valor y no un rango.
  final double? valorOficial;
  final double? minimo;
  final double? maximo;

  /// Límites físicos del dato de entrada (pH 0–14, valores no negativos…). Un dato fuera de
  /// ellos no se evalúa: es un error de captura.
  final double? limiteFisicoMin;
  final double? limiteFisicoMax;

  /// Tolerancia aprobada alrededor de los límites. null = no hay tolerancia aprobada (cero).
  final double? tolerancia;

  /// Fórmula del RAC con la que se obtiene el valor, si no se mide directamente.
  final String? formulaId;
  final String fuenteOficial;
  final OrigenValor origen;
  final String version;
  final DateTime? fechaAprobacion;
  final EstadoVigencia vigencia;

  /// Lo que falta para poder aprobarlo (artículo de la norma, unidad en discusión…).
  final String? pendiente;

  const ParametroRac({
    required this.id,
    required this.nombre,
    required this.unidad,
    this.valorOficial,
    this.minimo,
    this.maximo,
    this.limiteFisicoMin,
    this.limiteFisicoMax,
    this.tolerancia,
    this.formulaId,
    required this.fuenteOficial,
    required this.origen,
    required this.version,
    this.fechaAprobacion,
    required this.vigencia,
    this.pendiente,
  });

  bool get esOficial => vigencia == EstadoVigencia.vigente && fechaAprobacion != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'unidad': unidad,
        'valor_oficial': valorOficial,
        'minimo': minimo,
        'maximo': maximo,
        'limite_fisico_min': limiteFisicoMin,
        'limite_fisico_max': limiteFisicoMax,
        'tolerancia': tolerancia,
        'formula_id': formulaId,
        'fuente_oficial': fuenteOficial,
        'origen': origen.codigo,
        'version': version,
        'fecha_aprobacion': fechaAprobacion?.toIso8601String().substring(0, 10),
        'vigencia': vigencia.codigo,
        'pendiente': pendiente,
      };
}

/// Una fórmula autorizada. Su cálculo lo hace el código determinista ([MotorEvaluacionRac]),
/// nunca la IA: aquí solo se describe.
class FormulaRac {
  final String id;
  final String nombre;

  /// Expresión legible, tal como se documenta.
  final String expresion;

  /// Variables de entrada obligatorias (nombre → unidad).
  final Map<String, String> variables;
  final String unidadResultado;
  final String fuenteOficial;
  final OrigenValor origen;
  final String version;
  final DateTime? fechaAprobacion;
  final EstadoVigencia vigencia;
  final String? pendiente;

  const FormulaRac({
    required this.id,
    required this.nombre,
    required this.expresion,
    required this.variables,
    required this.unidadResultado,
    required this.fuenteOficial,
    required this.origen,
    required this.version,
    this.fechaAprobacion,
    required this.vigencia,
    this.pendiente,
  });

  bool get esOficial => vigencia == EstadoVigencia.vigente && fechaAprobacion != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'expresion': expresion,
        'variables': variables,
        'unidad_resultado': unidadResultado,
        'fuente_oficial': fuenteOficial,
        'origen': origen.codigo,
        'version': version,
        'fecha_aprobacion': fechaAprobacion?.toIso8601String().substring(0, 10),
        'vigencia': vigencia.codigo,
        'pendiente': pendiente,
      };
}

/// El RAC completo. Solo se construye en código (`rac_embebido.dart`): no hay lectura desde
/// la red, desde Supabase ni desde la IA.
class Rac {
  final String version;
  final DateTime? fechaAprobacion;
  final String? aprobadoPor;
  final EstadoVigencia vigencia;
  final List<ParametroRac> _parametros;
  final List<FormulaRac> _formulas;

  const Rac({
    required this.version,
    this.fechaAprobacion,
    this.aprobadoPor,
    required this.vigencia,
    required this._parametros,
    required this._formulas,
  });

  /// Copias sin posibilidad de modificarse: quien las reciba no puede cambiar el RAC.
  List<ParametroRac> get parametros => List.unmodifiable(_parametros);
  List<FormulaRac> get formulas => List.unmodifiable(_formulas);

  ParametroRac? parametro(String id) {
    for (final p in _parametros) {
      if (p.id == id) return p;
    }
    return null;
  }

  FormulaRac? formula(String id) {
    for (final f in _formulas) {
      if (f.id == id) return f;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'fecha_aprobacion': fechaAprobacion?.toIso8601String().substring(0, 10),
        'aprobado_por': aprobadoPor,
        'vigencia': vigencia.codigo,
        'parametros': [for (final p in _parametros) p.toJson()],
        'formulas': [for (final f in _formulas) f.toJson()],
      };

  /// JSON canónico (orden fijo de claves, sin espacios): lo que recibe la IA y lo que se firma.
  String get jsonCanonico => jsonEncode(toJson());

  /// Huella FNV-1a de 32 bits del JSON canónico. Cualquier cambio en un valor, unidad, fuente o
  /// vigencia cambia la huella; la prueba `rac_test.dart` la compara con la aprobada.
  String get huella {
    var h = 0x811c9dc5;
    for (final b in utf8.encode(jsonCanonico)) {
      h ^= b;
      h = (h * 0x01000193) & 0xffffffff;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }

  /// Conflictos internos del RAC (ids repetidos, mínimo mayor que máximo, fórmula inexistente…).
  /// Con cualquier conflicto el motor no evalúa: responde CONFLICTO.
  List<String> conflictosInternos() {
    final conflictos = <String>[];
    final ids = <String>{};
    for (final p in _parametros) {
      if (!ids.add(p.id)) conflictos.add('El parámetro ${p.id} está definido más de una vez.');
      final min = p.minimo, max = p.maximo;
      if (min != null && max != null && min > max) {
        conflictos.add('El parámetro ${p.id} tiene mínimo ($min) mayor que máximo ($max).');
      }
      if (min == null && max == null && p.valorOficial == null) {
        conflictos.add('El parámetro ${p.id} no tiene valor oficial, mínimo ni máximo.');
      }
      if (p.formulaId != null && formula(p.formulaId!) == null) {
        conflictos.add('El parámetro ${p.id} usa la fórmula ${p.formulaId}, que no está en el RAC.');
      }
      if (p.vigencia == EstadoVigencia.vigente && p.fechaAprobacion == null) {
        conflictos.add('El parámetro ${p.id} figura como VIGENTE sin fecha de aprobación.');
      }
    }
    final idsFormula = <String>{};
    for (final f in _formulas) {
      if (!idsFormula.add(f.id)) conflictos.add('La fórmula ${f.id} está definida más de una vez.');
    }
    return conflictos;
  }
}
