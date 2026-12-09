import 'package:flutter_test/flutter_test.dart';
import 'package:planta_agua/data/models/registro_fisicoquimico.dart';
import 'package:planta_agua/domain/calculations/indicadores_planta.dart';
import 'package:planta_agua/domain/validators/validador_campos.dart';

RegistroFisicoquimico _registro(
  DateTime fecha, {
  String hora = '08:00',
  double? caudal,
  double horas = 24,
  double? turbidezCruda,
  double? turbidezFiltrada,
  double? phTratada,
  String? dosis,
}) =>
    RegistroFisicoquimico(
      id: 'r-${fecha.toIso8601String()}-$hora',
      fecha: fecha,
      hora: hora,
      crudaCaudalEntrada: caudal,
      horasOperacion: horas,
      crudaTurbidez: turbidezCruda,
      filtradaTurbidez: turbidezFiltrada,
      cloradaPh: phTratada,
      crudaDosisCoagulante: dosis,
      responsableNombre: 'Operario',
      createdBy: 'operario',
      createdAt: fecha,
    );

void main() {
  group('Bloque A · Caudal de entrada', () {
    test('quebrada 8,87 L/s y entrada 0,77 L/s → 8,7 % captado y ≈ 66,5 m³/día', () {
      final pct = IndicadoresPlanta.porcentajeCaptado(caudalEntradaLS: 0.77, caudalQuebradaLS: 8.87)!;
      expect(pct, closeTo(8.68, 0.01));
      expect(pct.toStringAsFixed(1), '8.7');
      expect(IndicadoresPlanta.volumenCaptadoM3(caudalLS: 0.77), closeTo(66.5, 0.05));
    });

    test('% captado protege la división por cero y los datos que faltan', () {
      expect(IndicadoresPlanta.porcentajeCaptado(caudalEntradaLS: 0.77, caudalQuebradaLS: 0), isNull);
      expect(IndicadoresPlanta.porcentajeCaptado(caudalEntradaLS: 0.77, caudalQuebradaLS: null), isNull);
      expect(IndicadoresPlanta.porcentajeCaptado(caudalEntradaLS: null, caudalQuebradaLS: 8.87), isNull);
    });

    test('volumen captado usa las horas de operación', () {
      expect(IndicadoresPlanta.volumenCaptadoM3(caudalLS: 1, horas: 10), closeTo(36, 1e-9));
      expect(IndicadoresPlanta.volumenCaptadoM3(caudalLS: 1, horas: 0), 0);
      expect(IndicadoresPlanta.volumenCaptadoM3(caudalLS: -1), 0);
    });

    test('resumen: último, promedio, mínimo y máximo; null sin datos', () {
      expect(IndicadoresPlanta.resumenCaudalEntrada([]), isNull);
      expect(IndicadoresPlanta.resumenCaudalEntrada([_registro(DateTime(2026, 1, 1))]), isNull);
      final r = IndicadoresPlanta.resumenCaudalEntrada([
        _registro(DateTime(2026, 1, 3), caudal: 0.9, horas: 20),
        _registro(DateTime(2026, 1, 1), caudal: 0.015),
        _registro(DateTime(2026, 1, 2), caudal: 1.4),
        _registro(DateTime(2026, 1, 4)), // sin caudal: no cuenta
      ])!;
      expect(r.ultimoLS, 0.9);
      expect(r.horasOperacion, 20);
      expect(r.minimoLS, 0.015);
      expect(r.maximoLS, 1.4);
      expect(r.promedioLS, closeTo((0.9 + 0.015 + 1.4) / 3, 1e-9));
      expect(r.cantidad, 3);
    });

    test('horas de operación: 24 por defecto en el modelo y en los datos viejos', () {
      final r = RegistroFisicoquimico.fromMap({'id': 'x', 'fecha': '2026-01-01', 'cruda_caudal_entrada': 0.7});
      expect(r.horasOperacion, 24);
      expect(r.toMap()['horas_operacion'], 24);
    });

    test('caudal de entrada atípico se marca, no se bloquea', () {
      expect(IndicadoresPlanta.caudalEntradaAtipico(0.015), isTrue);
      expect(IndicadoresPlanta.caudalEntradaAtipico(2.0), isTrue);
      expect(IndicadoresPlanta.caudalEntradaAtipico(0.77), isFalse);
      expect(IndicadoresPlanta.caudalEntradaAtipico(null), isFalse);
    });
  });

  group('Bloque A · Correcciones', () {
    test('pérdidas en positivo', () {
      expect(IndicadoresPlanta.positivo(-13.3), 13.3);
      expect(IndicadoresPlanta.positivo(-2.13), 2.13);
      expect(IndicadoresPlanta.positivo(4.0), 4.0);
    });

    test('caudal de la quebrada 8,87 L/s está bajo el rango 10,0–140,0 L/s', () {
      expect(IndicadoresPlanta.estadoCaudalQuebrada(8.87), EstadoRangoCaudal.bajoRango);
      expect(IndicadoresPlanta.estadoCaudalQuebrada(19.36), EstadoRangoCaudal.enRango);
      expect(IndicadoresPlanta.estadoCaudalQuebrada(150), EstadoRangoCaudal.sobreRango);
    });
  });

  group('Validación de campos', () {
    test('acepta coma o punto decimal y rechaza texto', () {
      expect(ValidadorCampos.parsear('0,77'), 0.77);
      expect(ValidadorCampos.parsear('0.77'), 0.77);
      expect(ValidadorCampos.parsear(' 7 '), 7);
      expect(ValidadorCampos.parsear('0,025mg/l'), isNull);
      expect(ValidadorCampos.parsear('minima'), isNull);
      expect(ValidadorCampos.numero('minima'), isNotNull);
      expect(ValidadorCampos.numero(''), isNull);
      expect(ValidadorCampos.numero('', requerido: true), 'Requerido');
    });

    test('turbidez, cloro, color y caudales no pueden ser negativos', () {
      expect(ValidadorCampos.numero('-0,5'), 'El valor no puede ser negativo');
      expect(ValidadorCampos.numero('0'), isNull);
    });

    test('pH entre 0 y 14 (el 77 histórico es un error)', () {
      expect(ValidadorCampos.ph('77'), 'El pH debe estar entre 0 y 14');
      expect(ValidadorCampos.ph('-1'), 'El pH debe estar entre 0 y 14');
      expect(ValidadorCampos.ph('7,2'), isNull);
      expect(ValidadorCampos.ph('14'), isNull);
      expect(ValidadorCampos.ph(''), isNull);
    });

    test('horas de operación entre 0 y 24', () {
      expect(ValidadorCampos.horasOperacion('24'), isNull);
      expect(ValidadorCampos.horasOperacion('25'), isNotNull);
      expect(ValidadorCampos.horasOperacion('0'), isNotNull);
    });
  });
}
