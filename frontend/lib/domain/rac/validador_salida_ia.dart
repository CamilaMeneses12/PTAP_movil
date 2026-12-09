import 'dart:convert';

import '../../data/models/umbral_alerta_modelo.dart';
import 'motor_evaluacion_rac.dart';
import 'rac_embebido.dart';
import 'rac_modelos.dart';

/// Resultado de validar una respuesta de la IA.
class ValidacionSalidaIa {
  final bool valida;
  final List<String> motivos;

  /// El JSON de la IA tal como llegó (null si ni siquiera era JSON).
  final Map<String, dynamic>? json;

  /// La evaluación que hizo el motor determinista con los mismos datos, si los había.
  final EvaluacionRac? evaluacionMotor;

  const ValidacionSalidaIa({required this.valida, required this.motivos, this.json, this.evaluacionMotor});

  String get estadoValidacion => valida ? EstadoValidacionRac.validado : EstadoValidacionRac.rechazado;

  /// Texto que ve el usuario. Solo sale de campos ya validados del JSON.
  String get textoParaMostrar {
    if (!valida) {
      return 'Respuesta de la IA rechazada por el validador del RAC: ${motivos.join(' ')}';
    }
    final j = json!;
    final partes = <String>[j['respuesta'] as String];
    if (j['estado_evaluacion'] == EstadoEvaluacionRac.preliminar) {
      partes.add('Resultado PRELIMINAR: usa parámetros del RAC ${j['version_rac']} que aún no están aprobados; no es un resultado oficial.');
    }
    final faltantes = (j['parametros_faltantes'] as List).cast<String>();
    if (faltantes.isNotEmpty) partes.add('Parámetros faltantes: ${faltantes.join(', ')}.');
    final advertencias = (j['advertencias'] as List).cast<String>();
    if (advertencias.isNotEmpty) partes.add('Advertencias: ${advertencias.join(' ')}');
    return partes.join('\n\n');
  }
}

/// Valida por software (no por prompt) que la respuesta de la IA cumple el esquema y el RAC.
///
/// Reglas (docs/RAC.md, sección "Validación"):
/// 1. Solo un objeto JSON, sin texto antes ni después, con exactamente las claves del esquema.
/// 2. Tipos y valores permitidos en cada campo; `nivel_confianza` debe ser null (no hay uno validado).
/// 3. `version_rac` igual a la del RAC embebido.
/// 4. Parámetros y fórmulas solo del RAC.
/// 5. Si hay datos de entrada, el motor determinista evalúa los mismos datos y la IA debe coincidir
///    en estado y resultado; sin datos, la IA no puede declarar CUMPLE ni NO_CUMPLE.
/// 6. Ningún número que la IA mencione puede salir de la nada: debe estar en el contexto autorizado,
///    en la pregunta del usuario, en el RAC o en la evaluación del motor.
class ValidadorSalidaIa {
  static const List<String> clavesObligatorias = [
    'id_evaluacion',
    'estado_evaluacion',
    'resultado',
    'parametros_utilizados',
    'formulas_utilizadas',
    'version_rac',
    'datos_entrada',
    'justificacion',
    'advertencias',
    'parametros_faltantes',
    'nivel_confianza',
    'estado_validacion',
    'respuesta',
  ];

  static const int maxLongitudRespuesta = 2000;

  final Rac rac;
  final MotorEvaluacionRac motor;

  ValidadorSalidaIa([Rac? rac])
      : rac = rac ?? RacEmbebido.rac,
        motor = MotorEvaluacionRac(rac ?? RacEmbebido.rac);

  static final RegExp _numero = RegExp(r'\d+(?:[.,]\d+)?');

  /// Números que aparecen en un texto (coma o punto decimal).
  static Set<double> numerosEn(String texto) => {
        for (final m in _numero.allMatches(texto)) double.parse(m.group(0)!.replaceAll(',', '.')),
      };

  static bool _contiene(Set<double> conjunto, double v) => conjunto.any((n) => (n - v).abs() < 1e-9);

  ValidacionSalidaIa validar(
    String respuestaCruda, {
    required String contextoAutorizado,
    String pregunta = '',
    List<UmbralAlerta> configurados = const [],
  }) {
    final motivos = <String>[];
    ValidacionSalidaIa rechazo([Map<String, dynamic>? json, EvaluacionRac? ev]) =>
        ValidacionSalidaIa(valida: false, motivos: List.unmodifiable(motivos), json: json, evaluacionMotor: ev);

    final texto = respuestaCruda.trim();
    if (!texto.startsWith('{') || !texto.endsWith('}')) {
      motivos.add('La respuesta no es únicamente un objeto JSON.');
      return rechazo();
    }
    final Object? decodificado;
    try {
      decodificado = jsonDecode(texto);
    } on FormatException {
      motivos.add('La respuesta no es un JSON válido.');
      return rechazo();
    }
    if (decodificado is! Map<String, dynamic>) {
      motivos.add('La respuesta no es un objeto JSON.');
      return rechazo();
    }
    final j = decodificado;

    final faltan = clavesObligatorias.where((c) => !j.containsKey(c)).toList();
    final sobran = j.keys.where((c) => !clavesObligatorias.contains(c)).toList();
    if (faltan.isNotEmpty) motivos.add('Faltan campos del esquema: ${faltan.join(', ')}.');
    if (sobran.isNotEmpty) motivos.add('Campos no permitidos por el esquema: ${sobran.join(', ')}.');
    if (motivos.isNotEmpty) return rechazo(j);

    // --- Tipos ---
    bool listaDeTextos(Object? v) => v is List && v.every((e) => e is String);
    final id = j['id_evaluacion'];
    if (id is! String || id.trim().isEmpty) motivos.add('id_evaluacion debe ser un texto no vacío.');
    final estado = j['estado_evaluacion'];
    if (estado is! String || !EstadoEvaluacionRac.todos.contains(estado)) motivos.add('estado_evaluacion no es un valor permitido.');
    final resultado = j['resultado'];
    if (resultado != null && (resultado is! String || !ResultadoRac.todos.contains(resultado))) {
      motivos.add('resultado no es un valor permitido.');
    }
    for (final c in ['parametros_utilizados', 'formulas_utilizadas', 'justificacion', 'advertencias', 'parametros_faltantes']) {
      if (!listaDeTextos(j[c])) motivos.add('$c debe ser una lista de textos.');
    }
    if (j['version_rac'] is! String) motivos.add('version_rac debe ser un texto.');
    final datos = j['datos_entrada'];
    if (datos is! Map || datos.values.any((v) => v != null && v is! num)) {
      motivos.add('datos_entrada debe ser un objeto de números o null.');
    }
    if (j['nivel_confianza'] != null) {
      motivos.add('nivel_confianza debe ser null: no hay un nivel de confianza definido y validado.');
    }
    if (j['estado_validacion'] != EstadoValidacionRac.pendiente) {
      motivos.add('estado_validacion debe ser ${EstadoValidacionRac.pendiente}: la validación la hace el software.');
    }
    final respuesta = j['respuesta'];
    if (respuesta is! String || respuesta.trim().isEmpty) {
      motivos.add('respuesta debe ser un texto no vacío.');
    } else if (respuesta.length > maxLongitudRespuesta) {
      motivos.add('respuesta supera $maxLongitudRespuesta caracteres.');
    }
    if (motivos.isNotEmpty) return rechazo(j);

    // --- RAC ---
    if (j['version_rac'] != rac.version) {
      motivos.add('version_rac (${j['version_rac']}) no coincide con el RAC embebido (${rac.version}).');
    }
    final usados = (j['parametros_utilizados'] as List).cast<String>();
    final formulas = (j['formulas_utilizadas'] as List).cast<String>();
    final faltantes = (j['parametros_faltantes'] as List).cast<String>();
    final datosEntrada = <String, double?>{
      for (final e in (datos as Map).entries) e.key.toString(): (e.value as num?)?.toDouble(),
    };
    final noDefinidos = {...usados, ...faltantes, ...datosEntrada.keys}.where((p) => rac.parametro(p) == null).toList();
    if (noDefinidos.isNotEmpty) {
      motivos.add('${MensajesRac.parametroNoDefinido} (${noDefinidos.join(', ')})');
    }
    final formulasNoDefinidas = formulas.where((f) => rac.formula(f) == null).toList();
    if (formulasNoDefinidas.isNotEmpty) {
      motivos.add('${MensajesRac.formulaNoDefinida} (${formulasNoDefinidas.join(', ')})');
    }
    if (estado == EstadoEvaluacionRac.parametroNoDefinido) {
      if (!(respuesta as String).contains(MensajesRac.parametroNoDefinido)) {
        motivos.add('Con PARAMETRO_NO_DEFINIDO la respuesta debe decir exactamente: "${MensajesRac.parametroNoDefinido}"');
      }
      if (resultado != null) motivos.add('Con PARAMETRO_NO_DEFINIDO el resultado debe ser null.');
    }
    if (motivos.isNotEmpty) return rechazo(j);

    // --- Coincidencia con el motor determinista ---
    EvaluacionRac? ev;
    if (datosEntrada.isNotEmpty) {
      if (!datosEntrada.keys.every(usados.contains)) {
        motivos.add('Cada dato de entrada debe figurar en parametros_utilizados.');
      }
      ev = motor.evaluar(datosEntrada, configurados: configurados, id: id as String);
      if (ev.estado != estado || ev.resultado != resultado) {
        motivos.add('La IA declara $estado/$resultado pero el motor determinista obtiene ${ev.estado}/${ev.resultado} con los mismos datos.');
      }
    } else {
      const sinDatos = [EstadoEvaluacionRac.indeterminado, EstadoEvaluacionRac.parametroNoDefinido, EstadoEvaluacionRac.conflicto];
      if (!sinDatos.contains(estado)) motivos.add('Sin datos de entrada el estado solo puede ser ${sinDatos.join(', ')}.');
      if (resultado != null && resultado != ResultadoRac.indeterminado) {
        motivos.add('Sin datos de entrada no se puede declarar $resultado.');
      }
      if (estado == EstadoEvaluacionRac.conflicto && motor.conflictosConConfiguracion(usados, configurados).isEmpty && rac.conflictosInternos().isEmpty) {
        motivos.add('La IA declara CONFLICTO, pero el software no encuentra ninguno.');
      }
    }

    // --- Ningún dato ni número inventado ---
    // Los datos de entrada solo pueden salir del contexto o de la pregunta (no del RAC ni del
    // motor, que repite los mismos datos que recibe).
    final fuentesDeDatos = {...numerosEn(contextoAutorizado), ...numerosEn(pregunta)};
    final datosNoAutorizados = datosEntrada.entries.where((e) => e.value != null && !_contiene(fuentesDeDatos, e.value!.abs())).toList();
    final autorizados = {
      ...fuentesDeDatos,
      ...numerosEn(rac.jsonCanonico),
      if (ev != null) ...numerosEn(jsonEncode(ev.toJson())),
    };
    if (datosNoAutorizados.isNotEmpty) {
      motivos.add('Datos de entrada que no están en el contexto autorizado ni en la pregunta: '
          '${datosNoAutorizados.map((e) => '${e.key}=${e.value}').join(', ')}.');
    }
    final textoIa = [respuesta as String, ...(j['justificacion'] as List).cast<String>(), ...(j['advertencias'] as List).cast<String>()].join(' ');
    final inventados = numerosEn(textoIa).where((n) => !_contiene(autorizados, n)).toList();
    if (inventados.isNotEmpty) {
      motivos.add('La respuesta menciona valores que no están autorizados: ${inventados.join(', ')}.');
    }

    if (motivos.isNotEmpty) return rechazo(j, ev);
    return ValidacionSalidaIa(valida: true, motivos: const [], json: j, evaluacionMotor: ev);
  }
}
