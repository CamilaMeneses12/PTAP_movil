import '../../data/models/umbral_alerta_modelo.dart';
import '../calculations/calculos_caudal.dart';
import 'rac_embebido.dart';
import 'rac_modelos.dart';

/// Estados posibles de una evaluación (mismos valores en el motor y en la salida de la IA).
class EstadoEvaluacionRac {
  /// Todos los parámetros usados están VIGENTES: resultado oficial.
  static const completada = 'COMPLETADA';

  /// Resultado calculado con parámetros aún no aprobados: NO es oficial.
  static const preliminar = 'PRELIMINAR';

  /// Faltan datos o no se cumplen los criterios para decidir: no hay resultado.
  static const indeterminado = 'INDETERMINADO';

  /// Contradicción entre parámetros (RAC interno o RAC frente a lo configurado): se detiene.
  static const conflicto = 'CONFLICTO';

  /// Dato de entrada inválido (NaN, fuera de los límites físicos…).
  static const error = 'ERROR';

  /// Se pidió un parámetro o una fórmula que no está en el RAC.
  static const parametroNoDefinido = 'PARAMETRO_NO_DEFINIDO';

  static const todos = [completada, preliminar, indeterminado, conflicto, error, parametroNoDefinido];
}

class ResultadoRac {
  static const cumple = 'CUMPLE';
  static const noCumple = 'NO_CUMPLE';
  static const indeterminado = 'INDETERMINADO';

  static const todos = [cumple, noCumple, indeterminado];
}

class EstadoValidacionRac {
  /// Resultado producido por el motor determinista (no por la IA).
  static const validadoPorMotor = 'VALIDADO_POR_MOTOR';

  /// Lo que la IA debe poner: el software es quien valida.
  static const pendiente = 'PENDIENTE_VALIDACION';

  /// Respuesta de la IA que pasó todas las reglas del validador.
  static const validado = 'VALIDADO';

  /// Respuesta de la IA rechazada por el validador.
  static const rechazado = 'RECHAZADO';
}

/// Mensajes obligatorios del prompt maestro (texto exacto).
class MensajesRac {
  static const parametroNoDefinido = 'PARÁMETRO NO DEFINIDO EN EL RAC. NO ES POSIBLE REALIZAR LA EVALUACIÓN.';
  static const formulaNoDefinida = 'FÓRMULA NO DEFINIDA EN EL RAC. NO ES POSIBLE REALIZAR EL CÁLCULO.';
}

/// Resultado de evaluar un parámetro.
class DetalleParametroRac {
  final String parametroId;
  final double? valor;
  final String resultado;
  final String regla;

  const DetalleParametroRac({required this.parametroId, required this.valor, required this.resultado, required this.regla});

  Map<String, dynamic> toJson() => {'parametro': parametroId, 'valor': valor, 'resultado': resultado, 'regla': regla};
}

/// Salida estructurada de una evaluación. Su JSON sigue el esquema de docs/RAC.md.
class EvaluacionRac {
  final String id;
  final String estado;
  final String? resultado;
  final List<String> parametrosUtilizados;
  final List<String> formulasUtilizadas;
  final String versionRac;
  final String huellaRac;
  final Map<String, double?> datosEntrada;
  final List<String> justificacion;
  final List<String> advertencias;
  final List<String> parametrosFaltantes;
  final String estadoValidacion;
  final List<DetalleParametroRac> detalle;
  final DateTime fecha;

  const EvaluacionRac({
    required this.id,
    required this.estado,
    required this.resultado,
    required this.parametrosUtilizados,
    required this.formulasUtilizadas,
    required this.versionRac,
    required this.huellaRac,
    required this.datosEntrada,
    required this.justificacion,
    required this.advertencias,
    required this.parametrosFaltantes,
    required this.estadoValidacion,
    required this.detalle,
    required this.fecha,
  });

  bool get esOficial => estado == EstadoEvaluacionRac.completada;

  Map<String, dynamic> toJson() => {
        'id_evaluacion': id,
        'estado_evaluacion': estado,
        'resultado': resultado,
        'parametros_utilizados': parametrosUtilizados,
        'formulas_utilizadas': formulasUtilizadas,
        'version_rac': versionRac,
        'huella_rac': huellaRac,
        'datos_entrada': datosEntrada,
        'justificacion': justificacion,
        'advertencias': advertencias,
        'parametros_faltantes': parametrosFaltantes,
        // No hay un nivel de confianza definido ni validado para estas reglas: siempre null.
        'nivel_confianza': null,
        'estado_validacion': estadoValidacion,
        'detalle': [for (final d in detalle) d.toJson()],
        'fecha': fecha.toIso8601String(),
      };
}

/// Resultado de una fórmula del RAC.
class ResultadoFormulaRac {
  final String formulaId;
  final String estado;
  final double? valor;
  final String unidad;
  final List<String> mensajes;

  const ResultadoFormulaRac({required this.formulaId, required this.estado, this.valor, this.unidad = '', this.mensajes = const []});

  bool get calculada => valor != null;
}

/// Motor determinista: aplica el RAC sin IA. Mismas entradas → mismo resultado, siempre.
///
/// Reglas (docs/RAC.md, sección "Criterios de decisión"):
/// - Parámetro que no está en el RAC → PARAMETRO_NO_DEFINIDO con el mensaje exacto.
/// - Valor faltante (null, NaN, infinito) → no se asume nada: queda en `parametros_faltantes`.
/// - Valor fuera de los límites físicos → ERROR (dato inválido), sin resultado.
/// - Umbral configurado en la app distinto del RAC → CONFLICTO, sin resultado.
/// - CUMPLE si mínimo ≤ valor ≤ máximo (límites incluidos, tolerancia aprobada o 0).
/// - Resultado global: NO_CUMPLE si algún parámetro no cumple (un incumplimiento comprobado no
///   se oculta aunque falten otros datos); CUMPLE solo si todos cumplen y no falta ninguno;
///   en otro caso INDETERMINADO.
/// - COMPLETADA solo si todos los parámetros usados están VIGENTES; si no, PRELIMINAR.
class MotorEvaluacionRac {
  final Rac rac;
  MotorEvaluacionRac([Rac? rac]) : rac = rac ?? RacEmbebido.rac;

  static int _contador = 0;
  static String nuevoId(DateTime fecha) => 'EV-${fecha.millisecondsSinceEpoch}-${++_contador}';

  static bool _numeroValido(double? v) => v != null && v.isFinite;

  /// UNT y NTU son la misma unidad (Unidades Nefelométricas de Turbiedad) en español e inglés.
  static String _unidadNormalizada(String u) {
    final t = u.trim().toUpperCase();
    return t == 'NTU' ? 'UNT' : t;
  }

  static bool _iguales(double? a, double? b) {
    if (a == null || b == null) return a == b;
    return (a - b).abs() < 1e-9;
  }

  /// Contradicciones entre el RAC y los umbrales configurados en la app (Perfil / Supabase).
  List<String> conflictosConConfiguracion(Iterable<String> ids, List<UmbralAlerta> configurados) {
    final conflictos = <String>[];
    for (final id in ids) {
      final p = rac.parametro(id);
      if (p == null) continue;
      for (final u in configurados.where((u) => u.clave == id)) {
        // El mínimo 0 de la tabla de umbrales significa "sin mínimo" para turbidez y color.
        final minConfig = (u.minimo == 0 && (p.minimo == null || p.minimo == 0)) ? p.minimo : u.minimo;
        if (!_iguales(minConfig, p.minimo) || !_iguales(u.maximo, p.maximo)) {
          conflictos.add('$id: el RAC fija ${_rango(p.minimo, p.maximo, p.unidad)} pero la app tiene configurado '
              '${_rango(u.minimo, u.maximo, u.unidad)}.');
        }
        if (u.unidad.isNotEmpty && _unidadNormalizada(u.unidad) != _unidadNormalizada(p.unidad)) {
          conflictos.add('$id: el RAC usa la unidad ${p.unidad} pero la app tiene configurado ${u.unidad}.');
        }
      }
    }
    return conflictos;
  }

  static String _rango(double? min, double? max, String unidad) =>
      'mínimo ${min ?? 'sin límite'} y máximo ${max ?? 'sin límite'} $unidad'.trim();

  EvaluacionRac evaluar(
    Map<String, double?> datos, {
    List<UmbralAlerta> configurados = const [],
    List<String> formulasUtilizadas = const [],
    String? id,
    DateTime? fecha,
  }) {
    final momento = fecha ?? DateTime.now();
    final idEval = id ?? nuevoId(momento);
    final datosCopia = Map<String, double?>.unmodifiable(datos);

    EvaluacionRac salida({
      required String estado,
      String? resultado,
      List<String> usados = const [],
      List<String> justificacion = const [],
      List<String> advertencias = const [],
      List<String> faltantes = const [],
      List<DetalleParametroRac> detalle = const [],
    }) =>
        EvaluacionRac(
          id: idEval,
          estado: estado,
          resultado: resultado,
          parametrosUtilizados: List.unmodifiable(usados),
          formulasUtilizadas: List.unmodifiable(formulasUtilizadas),
          versionRac: rac.version,
          huellaRac: rac.huella,
          datosEntrada: datosCopia,
          justificacion: List.unmodifiable(justificacion),
          advertencias: List.unmodifiable(advertencias),
          parametrosFaltantes: List.unmodifiable(faltantes),
          estadoValidacion: EstadoValidacionRac.validadoPorMotor,
          detalle: List.unmodifiable(detalle),
          fecha: momento,
        );

    final internos = rac.conflictosInternos();
    if (internos.isNotEmpty) {
      return salida(estado: EstadoEvaluacionRac.conflicto, justificacion: ['El RAC tiene conflictos internos: evaluación detenida.'], advertencias: internos);
    }
    if (datos.isEmpty) {
      return salida(
        estado: EstadoEvaluacionRac.indeterminado,
        resultado: ResultadoRac.indeterminado,
        justificacion: ['No se recibieron datos de entrada: no es posible evaluar.'],
      );
    }

    final noDefinidos = datos.keys.where((k) => rac.parametro(k) == null).toList();
    if (noDefinidos.isNotEmpty) {
      return salida(
        estado: EstadoEvaluacionRac.parametroNoDefinido,
        justificacion: [MensajesRac.parametroNoDefinido],
        advertencias: ['Parámetros no definidos en el RAC: ${noDefinidos.join(', ')}.'],
      );
    }

    for (final fId in formulasUtilizadas) {
      if (rac.formula(fId) == null) {
        return salida(estado: EstadoEvaluacionRac.parametroNoDefinido, justificacion: [MensajesRac.formulaNoDefinida], advertencias: ['Fórmula no definida: $fId.']);
      }
    }

    final usados = datos.keys.toList();
    final conflictos = conflictosConConfiguracion(usados, configurados);
    if (conflictos.isNotEmpty) {
      return salida(
        estado: EstadoEvaluacionRac.conflicto,
        usados: usados,
        justificacion: ['Hay contradicción entre el RAC y los umbrales configurados en la app: evaluación detenida.'],
        advertencias: conflictos,
      );
    }

    final faltantes = <String>[];
    final advertencias = <String>[];
    final justificacion = <String>[];
    final detalle = <DetalleParametroRac>[];
    final errores = <String>[];

    for (final entrada in datos.entries) {
      final p = rac.parametro(entrada.key)!;
      final v = entrada.value;
      if (p.vigencia == EstadoVigencia.derogado) {
        faltantes.add(p.id);
        advertencias.add('${p.id} está DEROGADO en el RAC ${rac.version}: no se puede usar.');
        detalle.add(DetalleParametroRac(parametroId: p.id, valor: v, resultado: ResultadoRac.indeterminado, regla: 'parámetro derogado'));
        continue;
      }
      if (!_numeroValido(v)) {
        faltantes.add(p.id);
        detalle.add(DetalleParametroRac(parametroId: p.id, valor: null, resultado: ResultadoRac.indeterminado, regla: 'dato faltante: no se asume ningún valor'));
        continue;
      }
      final valor = v!;
      if ((p.limiteFisicoMin != null && valor < p.limiteFisicoMin!) || (p.limiteFisicoMax != null && valor > p.limiteFisicoMax!)) {
        errores.add('${p.id}: el valor $valor ${p.unidad} está fuera de los límites físicos '
            '(${p.limiteFisicoMin ?? '-∞'} a ${p.limiteFisicoMax ?? '∞'}): dato inválido.');
        continue;
      }
      final tol = p.tolerancia ?? 0;
      final String resultado;
      final String regla;
      if (p.minimo == null && p.maximo == null) {
        final oficial = p.valorOficial!;
        resultado = (valor - oficial).abs() <= tol ? ResultadoRac.cumple : ResultadoRac.noCumple;
        regla = 'valor = $oficial ${p.unidad} (tolerancia $tol)';
      } else {
        final okMin = p.minimo == null || valor >= p.minimo! - tol;
        final okMax = p.maximo == null || valor <= p.maximo! + tol;
        resultado = okMin && okMax ? ResultadoRac.cumple : ResultadoRac.noCumple;
        regla = '${p.minimo ?? '-∞'} ≤ valor ≤ ${p.maximo ?? '∞'} ${p.unidad}';
      }
      detalle.add(DetalleParametroRac(parametroId: p.id, valor: valor, resultado: resultado, regla: regla));
      justificacion.add('${p.id}: $valor ${p.unidad} → $resultado (regla: $regla).');
      if (!p.esOficial) {
        advertencias.add('${p.id} está ${p.vigencia.codigo} en el RAC ${rac.version}: el resultado no es oficial.');
      }
    }

    if (errores.isNotEmpty) {
      return salida(estado: EstadoEvaluacionRac.error, usados: usados, justificacion: ['Datos de entrada inválidos: evaluación rechazada.'], advertencias: errores, detalle: detalle);
    }

    final hayNoCumple = detalle.any((d) => d.resultado == ResultadoRac.noCumple);
    final String resultado;
    final String estado;
    final todosOficiales = usados.every((id) => rac.parametro(id)!.esOficial) &&
        formulasUtilizadas.every((f) => rac.formula(f)!.esOficial);
    if (hayNoCumple) {
      resultado = ResultadoRac.noCumple;
      estado = todosOficiales ? EstadoEvaluacionRac.completada : EstadoEvaluacionRac.preliminar;
      if (faltantes.isNotEmpty) {
        advertencias.add('Faltan datos de ${faltantes.join(', ')}; el incumplimiento de los demás ya está comprobado.');
      }
    } else if (faltantes.isNotEmpty) {
      resultado = ResultadoRac.indeterminado;
      estado = EstadoEvaluacionRac.indeterminado;
      justificacion.add('Faltan datos: no se puede declarar que cumple.');
    } else {
      resultado = ResultadoRac.cumple;
      estado = todosOficiales ? EstadoEvaluacionRac.completada : EstadoEvaluacionRac.preliminar;
    }

    return salida(
      estado: estado,
      resultado: resultado,
      usados: usados,
      justificacion: justificacion,
      advertencias: advertencias,
      faltantes: faltantes,
      detalle: detalle,
    );
  }

  /// Calcula una fórmula del RAC con código determinista. La IA nunca calcula.
  ResultadoFormulaRac calcular(String formulaId, Map<String, double?> entradas) {
    final f = rac.formula(formulaId);
    if (f == null) {
      return ResultadoFormulaRac(formulaId: formulaId, estado: EstadoEvaluacionRac.parametroNoDefinido, mensajes: const [MensajesRac.formulaNoDefinida]);
    }
    final extra = entradas.keys.where((k) => !f.variables.containsKey(k)).toList();
    if (extra.isNotEmpty) {
      return ResultadoFormulaRac(
          formulaId: f.id, estado: EstadoEvaluacionRac.error, unidad: f.unidadResultado, mensajes: ['Variables no autorizadas para ${f.id}: ${extra.join(', ')}.']);
    }
    final faltan = f.variables.keys.where((k) => !_numeroValido(entradas[k])).toList();
    if (faltan.isNotEmpty) {
      return ResultadoFormulaRac(
          formulaId: f.id, estado: EstadoEvaluacionRac.indeterminado, unidad: f.unidadResultado, mensajes: ['Faltan variables: ${faltan.join(', ')}.']);
    }
    double x(String k) => entradas[k]!;
    ResultadoFormulaRac error(String m) =>
        ResultadoFormulaRac(formulaId: f.id, estado: EstadoEvaluacionRac.error, unidad: f.unidadResultado, mensajes: [m]);
    final estadoOk = f.esOficial ? EstadoEvaluacionRac.completada : EstadoEvaluacionRac.preliminar;

    switch (f.id) {
      case 'F-CAUDAL-FLOTADOR':
        final k = rac.parametro('operacion.factor_k');
        final kv = x('factor_k');
        if (k == null) return error(MensajesRac.parametroNoDefinido);
        if ((k.minimo != null && kv < k.minimo!) || (k.maximo != null && kv > k.maximo!)) {
          return error('El factor K ($kv) está fuera del rango del RAC (${k.minimo}–${k.maximo}).');
        }
        if (x('ancho_cauce_m') <= 0 || x('distancia_flotador_m') <= 0) return error('El ancho y la distancia deben ser mayores que cero.');
        for (var i = 1; i <= 4; i++) {
          if (x('profundidad_${i}_m') < 0) return error('Las profundidades no pueden ser negativas.');
          if (x('tiempo_${i}_s') <= 0) return error('Los tiempos deben ser mayores que cero.');
        }
        final r = CalculosCaudal.calcular(
          anchoCauceM: x('ancho_cauce_m'),
          profundidad1M: x('profundidad_1_m'),
          profundidad2M: x('profundidad_2_m'),
          profundidad3M: x('profundidad_3_m'),
          profundidad4M: x('profundidad_4_m'),
          distanciaFlotadorM: x('distancia_flotador_m'),
          tiempo1S: x('tiempo_1_s'),
          tiempo2S: x('tiempo_2_s'),
          tiempo3S: x('tiempo_3_s'),
          tiempo4S: x('tiempo_4_s'),
          factorCorreccion: kv,
        );
        return ResultadoFormulaRac(formulaId: f.id, estado: estadoOk, valor: r.caudalLS, unidad: f.unidadResultado);
      case 'F-CONSUMO-MEDIDOR':
        final d = x('lectura_actual_m3') - x('lectura_anterior_m3');
        if (d < 0) {
          return error('La lectura actual es menor que la anterior: el RAC no tiene regla aprobada para el reinicio del contador.');
        }
        return ResultadoFormulaRac(formulaId: f.id, estado: estadoOk, valor: d, unidad: f.unidadResultado);
      case 'F-AGUA-NO-REGISTRADA':
        if (x('consumo_macromedidor_m3') < 0 || x('suma_micromedidores_m3') < 0) return error('Los consumos no pueden ser negativos.');
        return ResultadoFormulaRac(
            formulaId: f.id, estado: estadoOk, valor: x('consumo_macromedidor_m3') - x('suma_micromedidores_m3'), unidad: f.unidadResultado);
      case 'F-PORCENTAJE-PERDIDA':
        final macro = x('consumo_macromedidor_m3');
        if (macro <= 0) return error('El consumo del macromedidor debe ser mayor que cero.');
        if (x('suma_micromedidores_m3') < 0) return error('Los consumos no pueden ser negativos.');
        return ResultadoFormulaRac(
            formulaId: f.id, estado: estadoOk, valor: (macro - x('suma_micromedidores_m3')) / macro * 100, unidad: f.unidadResultado);
    }
    // Fórmula descrita en el RAC pero sin implementación determinista: no se calcula.
    return error('La fórmula ${f.id} no tiene implementación determinista aprobada.');
  }

  /// Calcula la fórmula asociada a un parámetro y evalúa el resultado contra su rango.
  EvaluacionRac evaluarCalculado(String parametroId, Map<String, double?> entradasFormula,
      {List<UmbralAlerta> configurados = const [], String? id, DateTime? fecha}) {
    final p = rac.parametro(parametroId);
    if (p == null) return evaluar({parametroId: null}, id: id, fecha: fecha);
    final fId = p.formulaId;
    if (fId == null) {
      return evaluar({}, id: id, fecha: fecha);
    }
    final r = calcular(fId, entradasFormula);
    if (!r.calculada) {
      final base = evaluar({parametroId: null}, configurados: configurados, formulasUtilizadas: [fId], id: id, fecha: fecha);
      final estado = r.estado == EstadoEvaluacionRac.indeterminado ? EstadoEvaluacionRac.indeterminado : r.estado;
      return EvaluacionRac(
        id: base.id,
        estado: estado,
        resultado: estado == EstadoEvaluacionRac.indeterminado ? ResultadoRac.indeterminado : null,
        parametrosUtilizados: base.parametrosUtilizados,
        formulasUtilizadas: base.formulasUtilizadas,
        versionRac: base.versionRac,
        huellaRac: base.huellaRac,
        datosEntrada: Map.unmodifiable(entradasFormula),
        justificacion: List.unmodifiable(r.mensajes),
        advertencias: base.advertencias,
        parametrosFaltantes: base.parametrosFaltantes,
        estadoValidacion: base.estadoValidacion,
        detalle: base.detalle,
        fecha: base.fecha,
      );
    }
    return evaluar({parametroId: r.valor}, configurados: configurados, formulasUtilizadas: [fId], id: id, fecha: fecha);
  }
}
