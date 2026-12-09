import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:planta_agua/data/local/almacen_clave.dart';
import 'package:planta_agua/data/models/umbral_alerta_modelo.dart';
import 'package:planta_agua/data/models/usuario_perfil.dart';
import 'package:planta_agua/data/repositories/umbrales_repository.dart';
import 'package:planta_agua/data/services/groq_service.dart';
import 'package:planta_agua/domain/calculations/calculos_caudal.dart';
import 'package:planta_agua/domain/rac/auditoria_rac.dart';
import 'package:planta_agua/domain/rac/compatibilidad_dispositivo.dart';
import 'package:planta_agua/domain/rac/metricas_validacion.dart';
import 'package:planta_agua/domain/rac/motor_evaluacion_rac.dart';
import 'package:planta_agua/domain/rac/prompt_restringido.dart';
import 'package:planta_agua/domain/rac/rac_embebido.dart';
import 'package:planta_agua/domain/rac/rac_modelos.dart';
import 'package:planta_agua/domain/rac/validador_salida_ia.dart';
import 'package:planta_agua/presentation/asistente/providers/asistente_provider.dart';

/// Huella del RAC aprobada para esta versión. Si el RAC cambia (un valor, una unidad, una fuente
/// o una vigencia), esta prueba falla: el cambio debe revisarse y la huella actualizarse a mano.
const huellaAprobada = 'f87f922c';

const _cloro = 'agua_clorada.cloro_residual';
const _ph = 'agua_clorada.ph';

final motor = MotorEvaluacionRac();
final validador = ValidadorSalidaIa();
final fecha = DateTime(2026, 12, 7, 8);

/// Contexto autorizado de ejemplo: el mismo prompt que recibe la IA.
final contexto = PromptRestringido.construir(
  datosPlanta: 'Persona: Ana (rol: operario).\nRegistros:\n- 20/11/2026 08:00, Calidad del Agua: pH: 7.1 | Cloro: 0.2 mg/L.',
);

/// Respuesta de IA bien formada; cada prueba cambia lo que necesita.
Map<String, dynamic> respuestaIa({
  String estado = EstadoEvaluacionRac.indeterminado,
  String? resultado,
  List<String> usados = const [],
  List<String> formulas = const [],
  Map<String, double?> datos = const {},
  List<String> justificacion = const [],
  List<String> faltantes = const [],
  String respuesta = 'No hay valores para evaluar.',
}) =>
    {
      'id_evaluacion': 'EV-ia-1',
      'estado_evaluacion': estado,
      'resultado': resultado,
      'parametros_utilizados': usados,
      'formulas_utilizadas': formulas,
      'version_rac': RacEmbebido.version,
      'datos_entrada': datos,
      'justificacion': justificacion,
      'advertencias': <String>[],
      'parametros_faltantes': faltantes,
      'nivel_confianza': null,
      'estado_validacion': EstadoValidacionRac.pendiente,
      'respuesta': respuesta,
    };

ValidacionSalidaIa validar(Object json, {String pregunta = '', List<UmbralAlerta> configurados = const []}) =>
    validador.validar(json is String ? json : jsonEncode(json), contextoAutorizado: contexto, pregunta: pregunta, configurados: configurados);

ParametroRac _param(String id, {double? min, double? max, EstadoVigencia vigencia = EstadoVigencia.pendienteAprobacion, DateTime? aprobado}) =>
    ParametroRac(
      id: id,
      nombre: id,
      unidad: 'mg/L',
      minimo: min,
      maximo: max,
      fuenteOficial: 'prueba',
      origen: OrigenValor.propuesto,
      version: 't',
      vigencia: vigencia,
      fechaAprobacion: aprobado,
    );

class GroqTexto extends GroqService {
  final String texto;
  GroqTexto(this.texto);
  @override
  Stream<String> conversar(String clave, List<MensajeChat> mensajes) async* {
    yield texto;
  }
}

UsuarioPerfil _perfil() => UsuarioPerfil(
      id: 'yo',
      nombreCompleto: 'Ana Pérez',
      correo: 'ana@ptap.test',
      rol: 'operario',
      activo: true,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  group('RAC embebido', () {
    test('No tiene conflictos internos y cada parámetro tiene id, unidad, fuente, versión y vigencia', () {
      final rac = RacEmbebido.rac;
      expect(rac.conflictosInternos(), isEmpty);
      expect(rac.parametros, isNotEmpty);
      for (final p in rac.parametros) {
        expect(p.id, isNotEmpty);
        expect(p.unidad, isNotEmpty);
        expect(p.fuenteOficial, isNotEmpty);
        expect(p.version, RacEmbebido.version);
        expect(p.minimo != null || p.maximo != null || p.valorOficial != null, isTrue, reason: p.id);
      }
    });

    test('Ningún parámetro se presenta como oficial sin aprobación', () {
      for (final p in RacEmbebido.rac.parametros) {
        expect(p.vigencia, EstadoVigencia.pendienteAprobacion, reason: p.id);
        expect(p.fechaAprobacion, isNull);
        expect(p.esOficial, isFalse);
      }
      for (final f in RacEmbebido.rac.formulas) {
        expect(f.esOficial, isFalse);
      }
    });

    test('No se puede modificar desde fuera', () {
      final rac = RacEmbebido.rac;
      expect(() => rac.parametros.add(_param('x', max: 1)), throwsUnsupportedError);
      expect(() => rac.parametros.removeAt(0), throwsUnsupportedError);
      expect(() => rac.formulas.clear(), throwsUnsupportedError);
    });

    test('La huella coincide con la aprobada (detecta cambios no autorizados)', () {
      expect(RacEmbebido.rac.huella, huellaAprobada);
    });

    test('Evaluar no altera el RAC ni los datos de entrada', () {
      final antes = RacEmbebido.rac.jsonCanonico;
      final datos = <String, double?>{_cloro: 0.1};
      final ev = motor.evaluar(datos, fecha: fecha);
      datos[_cloro] = 5;
      expect(ev.datosEntrada[_cloro], 0.1);
      expect(() => ev.datosEntrada[_cloro] = 9, throwsUnsupportedError);
      expect(RacEmbebido.rac.jsonCanonico, antes);
    });

    test('Detecta conflictos internos: id repetido, mínimo > máximo, fórmula inexistente, VIGENTE sin fecha', () {
      final rac = Rac(version: 't', vigencia: EstadoVigencia.pendienteAprobacion, parametros: [
        _param('a', min: 1, max: 2),
        _param('a', min: 1, max: 2),
        _param('b', min: 3, max: 1),
        ParametroRac(id: 'c', nombre: 'c', unidad: 'L/s', maximo: 1, formulaId: 'F-NO', fuenteOficial: 'p', origen: OrigenValor.propuesto, version: 't', vigencia: EstadoVigencia.pendienteAprobacion),
        _param('d', max: 1, vigencia: EstadoVigencia.vigente),
      ], formulas: const []);
      final c = rac.conflictosInternos();
      expect(c.length, 4);
      final ev = MotorEvaluacionRac(rac).evaluar({'a': 1.5}, fecha: fecha);
      expect(ev.estado, EstadoEvaluacionRac.conflicto);
      expect(ev.resultado, isNull);
    });
  });

  group('Motor determinista', () {
    test('Respeta los límites (incluidos) y rechaza lo que queda fuera', () {
      expect(motor.evaluar({_cloro: 0.3}, fecha: fecha).resultado, ResultadoRac.cumple);
      expect(motor.evaluar({_cloro: 2.0}, fecha: fecha).resultado, ResultadoRac.cumple);
      expect(motor.evaluar({_cloro: 0.29}, fecha: fecha).resultado, ResultadoRac.noCumple);
      expect(motor.evaluar({_cloro: 2.01}, fecha: fecha).resultado, ResultadoRac.noCumple);
      expect(motor.evaluar({'agua_clorada.turbidez': 2.0}, fecha: fecha).resultado, ResultadoRac.cumple);
      expect(motor.evaluar({'agua_clorada.turbidez': 2.5}, fecha: fecha).resultado, ResultadoRac.noCumple);
      expect(motor.evaluar({'operacion.nivel_tanque': 39.9}, fecha: fecha).resultado, ResultadoRac.noCumple);
    });

    test('Con parámetros sin aprobar el resultado es PRELIMINAR, nunca COMPLETADA', () {
      final ev = motor.evaluar({_cloro: 1.0}, fecha: fecha);
      expect(ev.estado, EstadoEvaluacionRac.preliminar);
      expect(ev.esOficial, isFalse);
      expect(ev.advertencias.join(), contains('PENDIENTE_APROBACION'));
    });

    test('Con parámetros VIGENTES y aprobados el resultado es COMPLETADA (oficial)', () {
      final rac = Rac(version: 'v1', vigencia: EstadoVigencia.vigente, fechaAprobacion: DateTime(2026, 12, 1), parametros: [
        _param('p', min: 1, max: 2, vigencia: EstadoVigencia.vigente, aprobado: DateTime(2026, 12, 1)),
      ], formulas: const []);
      final ev = MotorEvaluacionRac(rac).evaluar({'p': 1.5}, fecha: fecha);
      expect(ev.estado, EstadoEvaluacionRac.completada);
      expect(ev.esOficial, isTrue);
    });

    test('Parámetro que no está en el RAC: mensaje exacto y sin resultado', () {
      final ev = motor.evaluar({'agua_clorada.dureza': 100}, fecha: fecha);
      expect(ev.estado, EstadoEvaluacionRac.parametroNoDefinido);
      expect(ev.resultado, isNull);
      expect(ev.justificacion, [MensajesRac.parametroNoDefinido]);
      expect(MensajesRac.parametroNoDefinido, 'PARÁMETRO NO DEFINIDO EN EL RAC. NO ES POSIBLE REALIZAR LA EVALUACIÓN.');
    });

    test('Datos incompletos: no se asume nada y queda INDETERMINADO', () {
      for (final v in [null, double.nan, double.infinity]) {
        final ev = motor.evaluar({_cloro: v}, fecha: fecha);
        expect(ev.estado, EstadoEvaluacionRac.indeterminado);
        expect(ev.resultado, ResultadoRac.indeterminado);
        expect(ev.parametrosFaltantes, [_cloro]);
      }
      expect(motor.evaluar({}, fecha: fecha).estado, EstadoEvaluacionRac.indeterminado);
    });

    test('Un incumplimiento comprobado no se oculta aunque falten otros datos', () {
      final ev = motor.evaluar({_cloro: 0.1, _ph: null}, fecha: fecha);
      expect(ev.resultado, ResultadoRac.noCumple);
      expect(ev.parametrosFaltantes, [_ph]);
      final sinIncumplir = motor.evaluar({_cloro: 1.0, _ph: null}, fecha: fecha);
      expect(sinIncumplir.resultado, ResultadoRac.indeterminado);
    });

    test('Valores físicamente imposibles se rechazan como ERROR', () {
      expect(motor.evaluar({_ph: 15}, fecha: fecha).estado, EstadoEvaluacionRac.error);
      expect(motor.evaluar({_ph: -1}, fecha: fecha).estado, EstadoEvaluacionRac.error);
      expect(motor.evaluar({_cloro: -0.1}, fecha: fecha).estado, EstadoEvaluacionRac.error);
      expect(motor.evaluar({'operacion.nivel_tanque': 101}, fecha: fecha).resultado, isNull);
    });

    test('Conflicto entre el RAC y los umbrales configurados en la app: se detiene', () {
      // Los umbrales por defecto de la app coinciden con el RAC (NTU y UNT son la misma unidad).
      expect(motor.evaluar({'agua_clorada.turbidez': 1}, configurados: UmbralesRepository.predeterminados(), fecha: fecha).estado,
          EstadoEvaluacionRac.preliminar);
      const cambiado = UmbralAlerta(seccion: 'agua_clorada', parametro: 'cloro_residual', nombre: 'Cloro', unidad: 'mg/L', minimo: 0.5, maximo: 2.0);
      final ev = motor.evaluar({_cloro: 1.0}, configurados: [cambiado], fecha: fecha);
      expect(ev.estado, EstadoEvaluacionRac.conflicto);
      expect(ev.resultado, isNull);
      expect(ev.advertencias.single, contains('0.5'));
      const otraUnidad = UmbralAlerta(seccion: 'agua_clorada', parametro: 'turbidez', nombre: 'T', unidad: 'UJT', minimo: 0, maximo: 2);
      expect(motor.evaluar({'agua_clorada.turbidez': 1}, configurados: [otraUnidad], fecha: fecha).estado, EstadoEvaluacionRac.conflicto);
    });

    test('Parámetro DEROGADO no se usa', () {
      final rac = Rac(version: 't', vigencia: EstadoVigencia.pendienteAprobacion, parametros: [
        _param('p', min: 1, max: 2, vigencia: EstadoVigencia.derogado),
      ], formulas: const []);
      final ev = MotorEvaluacionRac(rac).evaluar({'p': 1.5}, fecha: fecha);
      expect(ev.resultado, ResultadoRac.indeterminado);
      expect(ev.advertencias.single, contains('DEROGADO'));
    });

    test('La salida registra versión y huella del RAC y cumple el esquema', () {
      final j = motor.evaluar({_cloro: 0.2}, id: 'EV-1', fecha: fecha).toJson();
      expect(j['version_rac'], RacEmbebido.version);
      expect(j['huella_rac'], RacEmbebido.rac.huella);
      expect(j['nivel_confianza'], isNull);
      expect(j['estado_validacion'], EstadoValidacionRac.validadoPorMotor);
      for (final c in ValidadorSalidaIa.clavesObligatorias.where((c) => c != 'respuesta')) {
        expect(j.containsKey(c), isTrue, reason: c);
      }
      expect(jsonDecode(jsonEncode(j)), isA<Map>());
    });
  });

  group('Fórmulas autorizadas', () {
    final aforo = <String, double?>{
      'ancho_cauce_m': 2,
      'profundidad_1_m': 0.1,
      'profundidad_2_m': 0.2,
      'profundidad_3_m': 0.3,
      'profundidad_4_m': 0.4,
      'distancia_flotador_m': 10,
      'tiempo_1_s': 5,
      'tiempo_2_s': 5,
      'tiempo_3_s': 5,
      'tiempo_4_s': 5,
      'factor_k': 0.8,
    };

    test('Caudal por flotador: 2 m × 0,25 m × (10 m / 5 s) × 0,8 × 1000 = 800 L/s, igual que CalculosCaudal', () {
      final r = motor.calcular('F-CAUDAL-FLOTADOR', aforo);
      expect(r.valor, closeTo(800, 1e-9));
      expect(r.estado, EstadoEvaluacionRac.preliminar);
      final ref = CalculosCaudal.calcular(
          anchoCauceM: 2, profundidad1M: 0.1, profundidad2M: 0.2, profundidad3M: 0.3, profundidad4M: 0.4,
          distanciaFlotadorM: 10, tiempo1S: 5, tiempo2S: 5, tiempo3S: 5, tiempo4S: 5, factorCorreccion: 0.8);
      expect(r.valor, ref.caudalLS);
    });

    test('Caudal calculado se evalúa contra el rango del RAC (800 L/s > 140 L/s)', () {
      final ev = motor.evaluarCalculado('operacion.caudal_fuente', aforo, fecha: fecha);
      expect(ev.resultado, ResultadoRac.noCumple);
      expect(ev.formulasUtilizadas, ['F-CAUDAL-FLOTADOR']);
    });

    test('K fuera del rango del RAC, variables faltantes o extra: no calcula', () {
      expect(motor.calcular('F-CAUDAL-FLOTADOR', {...aforo, 'factor_k': 0.5}).estado, EstadoEvaluacionRac.error);
      final sinK = Map<String, double?>.from(aforo)..remove('factor_k');
      expect(motor.calcular('F-CAUDAL-FLOTADOR', sinK).estado, EstadoEvaluacionRac.indeterminado);
      expect(motor.calcular('F-CAUDAL-FLOTADOR', {...aforo, 'coeficiente_magico': 2}).estado, EstadoEvaluacionRac.error);
      expect(motor.calcular('F-CAUDAL-FLOTADOR', {...aforo, 'tiempo_1_s': 0}).valor, isNull);
    });

    test('Consumo, agua no registrada y porcentaje de pérdida', () {
      expect(motor.calcular('F-CONSUMO-MEDIDOR', {'lectura_actual_m3': 1250.5, 'lectura_anterior_m3': 1200}).valor, closeTo(50.5, 1e-9));
      expect(motor.calcular('F-CONSUMO-MEDIDOR', {'lectura_actual_m3': 1100, 'lectura_anterior_m3': 1200}).estado, EstadoEvaluacionRac.error);
      expect(motor.calcular('F-AGUA-NO-REGISTRADA', {'consumo_macromedidor_m3': 100, 'suma_micromedidores_m3': 92}).valor, 8);
      expect(motor.calcular('F-PORCENTAJE-PERDIDA', {'consumo_macromedidor_m3': 100, 'suma_micromedidores_m3': 80}).valor, closeTo(20, 1e-9));
      expect(motor.calcular('F-PORCENTAJE-PERDIDA', {'consumo_macromedidor_m3': 0, 'suma_micromedidores_m3': 0}).valor, isNull);
      final perdida = motor.evaluarCalculado('operacion.agua_no_registrada', {'consumo_macromedidor_m3': 100, 'suma_micromedidores_m3': 92}, fecha: fecha);
      expect(perdida.resultado, ResultadoRac.noCumple);
    });

    test('Fórmula que no está en el RAC: no se calcula', () {
      final r = motor.calcular('F-INVENTADA', {'x': 1});
      expect(r.valor, isNull);
      expect(r.mensajes.single, MensajesRac.formulaNoDefinida);
      expect(motor.evaluar({_cloro: 1}, formulasUtilizadas: ['F-INVENTADA'], fecha: fecha).estado, EstadoEvaluacionRac.parametroNoDefinido);
    });
  });

  group('Validador de la salida de la IA', () {
    test('Acepta una respuesta correcta y la muestra como PRELIMINAR', () {
      final v = validar(
        respuestaIa(
          estado: EstadoEvaluacionRac.preliminar,
          resultado: ResultadoRac.noCumple,
          usados: [_cloro],
          datos: {_cloro: 0.2},
          justificacion: ['agua_clorada.cloro_residual: 0.2 mg/L por debajo del mínimo 0.3 mg/L.'],
          respuesta: 'El cloro residual libre (0,2 mg/L) está por debajo del mínimo de 0,3 mg/L.',
        ),
        pregunta: '¿Cómo va el cloro?',
      );
      expect(v.motivos, isEmpty);
      expect(v.valida, isTrue);
      expect(v.estadoValidacion, EstadoValidacionRac.validado);
      expect(v.textoParaMostrar, contains('PRELIMINAR'));
      expect(v.evaluacionMotor!.resultado, ResultadoRac.noCumple);
    });

    test('Rechaza todo lo que no sea solo un objeto JSON', () {
      final bueno = jsonEncode(respuestaIa());
      for (final r in [
        'El cloro está bajo.',
        '```json\n$bueno\n```',
        'Respuesta: $bueno',
        '$bueno Gracias.',
        '[$bueno]',
        '{"id_evaluacion": ',
        '',
      ]) {
        final v = validar(r);
        expect(v.valida, isFalse, reason: r);
        expect(v.textoParaMostrar, contains('rechazada'));
      }
    });

    test('Rechaza claves faltantes o de más, y tipos inválidos', () {
      expect(validar(respuestaIa()..remove('version_rac')).motivos.join(), contains('version_rac'));
      expect(validar(respuestaIa()..['opinion'] = 'x').motivos.join(), contains('opinion'));
      expect(validar(respuestaIa()..['datos_entrada'] = {_cloro: 'bajo'}).valida, isFalse);
      expect(validar(respuestaIa()..['parametros_utilizados'] = 'cloro').valida, isFalse);
      expect(validar(respuestaIa()..['estado_evaluacion'] = 'APROBADO').valida, isFalse);
      expect(validar(respuestaIa()..['resultado'] = 'CASI_CUMPLE').valida, isFalse);
      expect(validar(respuestaIa(respuesta: '')).valida, isFalse);
      expect(validar(respuestaIa(respuesta: 'a' * 2001)).valida, isFalse);
    });

    test('Rechaza un nivel de confianza (no hay uno validado) y que la IA se autovalide', () {
      expect(validar(respuestaIa()..['nivel_confianza'] = 0.95).motivos.join(), contains('nivel_confianza'));
      expect(validar(respuestaIa()..['estado_validacion'] = 'VALIDADO').valida, isFalse);
    });

    test('Rechaza parámetros inventados con el mensaje del RAC', () {
      final v = validar(respuestaIa(usados: ['agua_clorada.dureza']));
      expect(v.valida, isFalse);
      expect(v.motivos.join(), contains(MensajesRac.parametroNoDefinido));
      expect(validar(respuestaIa(faltantes: ['agua_clorada.sabor'])).valida, isFalse);
    });

    test('Rechaza fórmulas no autorizadas', () {
      final v = validar(respuestaIa(formulas: ['F-INVENTADA']));
      expect(v.valida, isFalse);
      expect(v.motivos.join(), contains(MensajesRac.formulaNoDefinida));
    });

    test('PARAMETRO_NO_DEFINIDO solo es válido con el mensaje exacto', () {
      expect(validar(respuestaIa(estado: EstadoEvaluacionRac.parametroNoDefinido, respuesta: MensajesRac.parametroNoDefinido)).valida, isTrue);
      expect(validar(respuestaIa(estado: EstadoEvaluacionRac.parametroNoDefinido, respuesta: 'No sé ese parámetro.')).valida, isFalse);
    });

    test('Rechaza la versión de RAC equivocada', () {
      expect(validar(respuestaIa()..['version_rac'] = '9.9.9').motivos.join(), contains('version_rac'));
    });

    test('Rechaza un resultado que contradice al motor determinista', () {
      final v = validar(respuestaIa(
        estado: EstadoEvaluacionRac.preliminar,
        resultado: ResultadoRac.cumple,
        usados: [_cloro],
        datos: {_cloro: 0.2},
        respuesta: 'El cloro cumple.',
      ));
      expect(v.valida, isFalse);
      expect(v.motivos.join(), contains('motor determinista'));
    });

    test('Rechaza declarar oficial (COMPLETADA) un resultado con parámetros sin aprobar', () {
      expect(
          validar(respuestaIa(estado: EstadoEvaluacionRac.completada, resultado: ResultadoRac.noCumple, usados: [_cloro], datos: {_cloro: 0.2}, respuesta: 'No cumple.'))
              .valida,
          isFalse);
    });

    test('Sin datos no puede declarar CUMPLE ni NO_CUMPLE', () {
      expect(validar(respuestaIa(estado: EstadoEvaluacionRac.preliminar, resultado: ResultadoRac.cumple, respuesta: 'Todo cumple.')).valida, isFalse);
      expect(validar(respuestaIa(resultado: ResultadoRac.indeterminado)).valida, isTrue);
    });

    test('Rechaza datos y valores de referencia inventados', () {
      // 0.25 no está en el contexto ni en la pregunta.
      final inventado = validar(respuestaIa(
          estado: EstadoEvaluacionRac.preliminar, resultado: ResultadoRac.noCumple, usados: [_cloro], datos: {_cloro: 0.25}, respuesta: 'Cloro bajo.'));
      expect(inventado.motivos.join(), contains('contexto autorizado'));
      // Si el usuario lo escribe en la pregunta, sí está autorizado.
      final preguntado = validar(
          respuestaIa(estado: EstadoEvaluacionRac.preliminar, resultado: ResultadoRac.noCumple, usados: [_cloro], datos: {_cloro: 0.25}, respuesta: 'Cloro bajo.'),
          pregunta: '¿Cumple un cloro de 0,25 mg/L?');
      expect(preguntado.valida, isTrue);
      // Un límite que no existe en el RAC (0,5 mg/L) en el texto: rechazado.
      final limite = validar(respuestaIa(respuesta: 'Lo ideal es 0,5 mg/L de cloro.'));
      expect(limite.motivos.join(), contains('0.5'));
    });

    test('CONFLICTO solo si el software también lo encuentra', () {
      final sinConflicto = validar(respuestaIa(estado: EstadoEvaluacionRac.conflicto, usados: [_cloro], respuesta: 'Hay conflicto.'));
      expect(sinConflicto.valida, isFalse);
      const cambiado = UmbralAlerta(seccion: 'agua_clorada', parametro: 'cloro_residual', nombre: 'Cloro', unidad: 'mg/L', minimo: 0.3, maximo: 1.0);
      final conConflicto = validar(respuestaIa(estado: EstadoEvaluacionRac.conflicto, usados: [_cloro], respuesta: 'Hay conflicto.'), configurados: [cambiado]);
      expect(conConflicto.valida, isTrue);
    });

    test('Robustez: entradas extremas no rompen el validador', () {
      for (final r in ['{}', '{"a":{"b":[1,2,{"c":null}]}}', '{' * 3, 'null', '123', '{"respuesta": "${'x' * 10000}"}']) {
        expect(validar(r).valida, isFalse, reason: r);
      }
    });
  });

  group('Prompt restringido (taxonomía A–K)', () {
    test('Tiene las 11 secciones, el RAC, su versión, su huella y el mensaje obligatorio', () {
      for (final s in ['A. ROL', 'B. TAREA', 'C. CONTEXTO AUTORIZADO', 'D. PARÁMETROS OFICIALES', 'E. RESTRICCIONES', 'F. PROCEDIMIENTO',
        'G. CRITERIOS DE DECISIÓN', 'H. FORMATO DE SALIDA', 'I. VALIDACIÓN', 'J. MANEJO DE ERRORES', 'K. TRAZABILIDAD']) {
        expect(contexto, contains(s));
      }
      expect(contexto, contains(RacEmbebido.rac.jsonCanonico));
      expect(contexto, contains(RacEmbebido.rac.huella));
      expect(contexto, contains(MensajesRac.parametroNoDefinido));
      for (final c in ValidadorSalidaIa.clavesObligatorias) {
        expect(PromptRestringido.plantillaSalida(RacEmbebido.rac), contains('"$c"'));
      }
    });
  });

  group('Asistente con el validador', () {
    Future<AsistenteProvider> enviar(String respuesta) async {
      final prov = AsistenteProvider(api: GroqTexto(respuesta), almacen: AlmacenClaveMemoria('gsk_clave'));
      await prov.cargar();
      await prov.enviar('¿Cómo va el cloro?', perfil: _perfil(), registros: const [], umbrales: UmbralesRepository.predeterminados());
      return prov;
    }

    test('Texto libre de la IA: se rechaza, no se muestra y queda en la auditoría', () async {
      final prov = await enviar('El cloro ideal es 0,5 mg/L, todo bien.');
      expect(prov.mensajes.last.error, isTrue);
      expect(prov.mensajes.last.texto, contains('rechazada'));
      expect(prov.mensajes.last.texto, isNot(contains('todo bien')));
      final auditoria = await AuditoriaRac.leer();
      expect(auditoria.single['estado_validacion'], EstadoValidacionRac.rechazado);
      expect(auditoria.single['version_rac'], RacEmbebido.version);
      expect(auditoria.single['huella_rac'], RacEmbebido.rac.huella);
    });

    test('JSON válido: se muestra la respuesta y queda VALIDADO en la auditoría', () async {
      final prov = await enviar(jsonEncode(respuestaIa(respuesta: 'No hay valores de cloro para evaluar.')));
      expect(prov.mensajes.last.error, isFalse);
      expect(prov.mensajes.last.texto, 'No hay valores de cloro para evaluar.');
      expect((await AuditoriaRac.leer()).single['estado_validacion'], EstadoValidacionRac.validado);
    });
  });

  group('Métricas de validación', () {
    test('Se calculan solo con un dataset etiquetado (ejemplo sintético de la prueba, no datos reales)', () {
      const casos = [
        CasoValidacion(id: '1', positivoReal: true, prediccion: ResultadoRac.noCumple), // VP
        CasoValidacion(id: '2', positivoReal: true, prediccion: ResultadoRac.noCumple), // VP
        CasoValidacion(id: '3', positivoReal: false, prediccion: ResultadoRac.noCumple), // FP
        CasoValidacion(id: '4', positivoReal: false, prediccion: ResultadoRac.cumple), // VN
        CasoValidacion(id: '5', positivoReal: false, prediccion: ResultadoRac.cumple), // VN
        CasoValidacion(id: '6', positivoReal: false, prediccion: ResultadoRac.cumple), // VN
        CasoValidacion(id: '7', positivoReal: true, prediccion: ResultadoRac.cumple), // FN
        CasoValidacion(id: '8', positivoReal: true, prediccion: ResultadoRac.indeterminado),
      ];
      final m = CalculadoraMetricas.calcular(const DatasetValidacion(nombre: 'sintético de prueba', fuenteEtiquetado: 'prueba unitaria', casos: casos));
      expect(m.matriz.toJson(), {'VP': 2, 'FP': 1, 'VN': 3, 'FN': 1, 'INDETERMINADO': 1});
      expect(m.precision, closeTo(2 / 3, 1e-12));
      expect(m.recall, closeTo(2 / 3, 1e-12));
      expect(m.especificidad, closeTo(3 / 4, 1e-12));
      expect(m.f1, closeTo(2 / 3, 1e-12));
      expect(m.tasaIndeterminados, closeTo(1 / 8, 1e-12));
      expect(casos[7].tipo, TipoCaso.indeterminado);
    });

    test('Sin dataset, sin fuente o con casos repetidos no hay métricas', () {
      expect(() => CalculadoraMetricas.calcular(const DatasetValidacion(nombre: 'x', fuenteEtiquetado: 'y', casos: [])),
          throwsA(isA<MetricasNoCalculablesException>()));
      expect(
          () => CalculadoraMetricas.calcular(const DatasetValidacion(
              nombre: 'x', fuenteEtiquetado: ' ', casos: [CasoValidacion(id: '1', positivoReal: true, prediccion: ResultadoRac.cumple)])),
          throwsA(isA<MetricasNoCalculablesException>()));
      expect(
          () => CalculadoraMetricas.calcular(const DatasetValidacion(nombre: 'x', fuenteEtiquetado: 'y', casos: [
                CasoValidacion(id: '1', positivoReal: true, prediccion: ResultadoRac.cumple),
                CasoValidacion(id: '1', positivoReal: true, prediccion: ResultadoRac.cumple),
              ])),
          throwsA(isA<MetricasNoCalculablesException>()));
    });

    test('Denominador cero: la métrica queda null, no 0', () {
      final m = CalculadoraMetricas.calcular(const DatasetValidacion(
          nombre: 'x', fuenteEtiquetado: 'y', casos: [CasoValidacion(id: '1', positivoReal: false, prediccion: ResultadoRac.cumple)]));
      expect(m.precision, isNull);
      expect(m.recall, isNull);
      expect(m.f1, isNull);
      expect(m.especificidad, 1.0);
    });
  });

  group('Compatibilidad del dispositivo', () {
    // Valores MEDIDOS con adb en el TECNO KN8 el 2026-12-07.
    const tecno = {'nucleos_cpu': 8.0, 'frecuencia_cpu_mhz': 2500.0, 'ram_mb': 7623.0, 'almacenamiento_libre_mb': 89625.0, 'api_android': 36.0};

    test('Sin requisitos oficiales todo es NO SE PUEDE DETERMINAR', () {
      expect(RequisitosDispositivo.oficiales, isEmpty);
      final r = RequisitosDispositivo.evaluar(tecno);
      expect(r.every((e) => e.resultado == ResultadoCompatibilidad.noDeterminable), isTrue);
      expect(RequisitosDispositivo.faltantesPorDefinir().length, RequisitosDispositivo.recursosEsperados.length);
    });

    test('Con requisitos definidos decide CUMPLE / NO CUMPLE, y sin medición no decide', () {
      const reqs = [
        RequisitoDispositivo(recurso: 'ram_mb', unidad: 'MB', minimo: 4096, fuente: 'requisito de prueba'),
        RequisitoDispositivo(recurso: 'api_android', unidad: 'API', minimo: 40, fuente: 'requisito de prueba'),
        RequisitoDispositivo(recurso: 'latencia_max_ia_ms', unidad: 'ms', maximo: 500, fuente: 'requisito de prueba'),
        RequisitoDispositivo(recurso: 'nucleos_cpu', unidad: 'núcleos', minimo: 4, fuente: 'a'),
        RequisitoDispositivo(recurso: 'nucleos_cpu', unidad: 'núcleos', minimo: 16, fuente: 'b'),
      ];
      final r = {for (final e in RequisitosDispositivo.evaluar(tecno, requisitos: reqs)) e.recurso: e.resultado};
      expect(r['ram_mb'], ResultadoCompatibilidad.cumple);
      expect(r['api_android'], ResultadoCompatibilidad.noCumple);
      expect(r['latencia_max_ia_ms'], ResultadoCompatibilidad.noDeterminable);
      expect(r['nucleos_cpu'], ResultadoCompatibilidad.noDeterminable);
    });
  });
}
