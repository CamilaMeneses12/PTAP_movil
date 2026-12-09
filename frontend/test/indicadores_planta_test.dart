import 'package:flutter_test/flutter_test.dart';
import 'package:planta_agua/data/models/caudal_historico_modelo.dart';
import 'package:planta_agua/data/models/medidores_modelos.dart';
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

LecturaMedidor _lectura(String nombre, double anterior, double actual, {String tipo = 'micromedidor'}) =>
    LecturaMedidor(
      medidorId: nombre.hashCode,
      medidorNombre: nombre,
      tipoMedidor: tipo,
      lecturaActual: actual,
      lecturaAnterior: anterior,
      consumo: (actual - anterior).abs(),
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

  group('Bloque B · Balance de agua', () {
    test('captado 66,5 m³ y macro 16 m³ → pérdida de planta ≈ 50,5 m³ (≈ 76 %)', () {
      final b = IndicadoresPlanta.balanceAgua(caudalEntradaLS: 0.77, macroM3: 16, microsM3: 12);
      expect(b.captadoM3, closeTo(66.5, 0.05));
      expect(b.perdidaPlantaM3, closeTo(50.5, 0.05));
      expect(b.perdidaPlantaPct, closeTo(76, 0.5));
      expect(b.perdidaRedM3, closeTo(4, 1e-9));
      expect(b.perdidaRedPct, closeTo(25, 1e-9));
    });

    test('pérdidas siempre en positivo (micros mayores que el macro)', () {
      final b = IndicadoresPlanta.balanceAgua(caudalEntradaLS: 0.1, macroM3: 16.03, microsM3: 18.1621);
      expect(b.perdidaRedM3, closeTo(2.1321, 1e-9));
      expect(b.perdidaRedPct, closeTo(13.3, 0.05));
      expect(b.perdidaPlantaM3! >= 0, isTrue);
    });

    test('sin caudal de entrada o con macro 0 no falla', () {
      final b = IndicadoresPlanta.balanceAgua(caudalEntradaLS: null, macroM3: 0, microsM3: 0);
      expect(b.captadoM3, isNull);
      expect(b.perdidaPlantaM3, isNull);
      expect(b.perdidaPlantaPct, isNull);
      expect(b.perdidaRedPct, isNull);
    });

    test('usa el DO-F-070 del día de la jornada o el anterior más reciente', () {
      final registros = [
        _registro(DateTime(2026, 11, 1), caudal: 0.5),
        _registro(DateTime(2026, 11, 3), caudal: 0.8),
        _registro(DateTime(2026, 11, 9), caudal: 1.0),
        _registro(DateTime(2026, 11, 4)), // sin caudal
      ];
      expect(IndicadoresPlanta.registroCaudalParaFecha(registros, DateTime(2026, 11, 3))!.crudaCaudalEntrada, 0.8);
      expect(IndicadoresPlanta.registroCaudalParaFecha(registros, DateTime(2026, 11, 5))!.crudaCaudalEntrada, 0.8);
      expect(IndicadoresPlanta.registroCaudalParaFecha(registros, DateTime(2026, 10, 1)), isNull);
    });
  });

  group('Bloque B · Consumo por área', () {
    test('participación y ranking de mayor a menor; descarta lecturas menores que la anterior', () {
      final c = IndicadoresPlanta.consumoPorArea([
        _lectura('MACRO MEDIDOR', 100, 116, tipo: 'macromedidor'),
        _lectura('ENCC', 10, 13),
        _lectura('SENNOVA', 5, 6),
        _lectura('CAFETERIA', 20, 26),
        _lectura('PECUARIA', 50, 40), // menor que la anterior
        _lectura('GASTRONOMIA', 7, 0), // sin lectura
      ]);
      expect(c.ranking.map((a) => a.nombre), ['CAFETERIA', 'ENCC', 'SENNOVA']);
      expect(c.totalM3, closeTo(10, 1e-9));
      expect(c.ranking.first.participacionPct, closeTo(60, 1e-9));
      expect(c.ranking.fold<double>(0, (s, a) => s + a.participacionPct), closeTo(100, 1e-9));
      expect(c.descartadas.map((a) => a.nombre), ['PECUARIA', 'GASTRONOMIA']);
      expect(c.descartadas.first.motivo, IndicadoresPlanta.motivoLecturaMenor);
    });

    test('sin lecturas: ranking vacío y total 0', () {
      final c = IndicadoresPlanta.consumoPorArea([]);
      expect(c.ranking, isEmpty);
      expect(c.totalM3, 0);
    });
  });

  group('Bloque C · Eficiencia de la planta', () {
    test('turbidez cruda 27,23 y filtrada 0 → 100 % de remoción', () {
      expect(IndicadoresPlanta.remocionTurbidez(cruda: 27.23, filtrada: 0), closeTo(100, 1e-9));
    });

    test('turbidez cruda 45,41 y filtrada 19,35 → ≈ 57,4 %', () {
      expect(IndicadoresPlanta.remocionTurbidez(cruda: 45.41, filtrada: 19.35), closeTo(57.4, 0.05));
    });

    test('turbidez cruda 0 o sin datos → N/D (null)', () {
      expect(IndicadoresPlanta.remocionTurbidez(cruda: 0, filtrada: 0), isNull);
      expect(IndicadoresPlanta.remocionTurbidez(cruda: null, filtrada: 1), isNull);
      expect(IndicadoresPlanta.remocionTurbidez(cruda: 10, filtrada: null), isNull);
      // Filtrada mayor que la cruda (cruda 0,01 del histórico): no hay remoción que calcular.
      expect(IndicadoresPlanta.remocionTurbidez(cruda: 0.01, filtrada: 1.21), isNull);
    });

    test('dosis de coagulante: número con coma o punto; texto o vacío → — (null)', () {
      expect(IndicadoresPlanta.dosisCoagulante('0,05'), 0.05);
      expect(IndicadoresPlanta.dosisCoagulante('12.5'), 12.5);
      expect(IndicadoresPlanta.dosisCoagulante('minima'), isNull);
      expect(IndicadoresPlanta.dosisCoagulante('0,025mg/l'), isNull);
      expect(IndicadoresPlanta.dosisCoagulante(''), isNull);
      expect(IndicadoresPlanta.dosisCoagulante(null), isNull);
    });

    test('usa el último DO-F-070 con datos; null sin registros', () {
      expect(IndicadoresPlanta.eficienciaPlanta([]), isNull);
      final e = IndicadoresPlanta.eficienciaPlanta([
        _registro(DateTime(2026, 1, 1), turbidezCruda: 27.23, turbidezFiltrada: 0, dosis: '10'),
        _registro(DateTime(2026, 1, 2), turbidezCruda: 45.41, turbidezFiltrada: 19.35, dosis: 'minima'),
        _registro(DateTime(2026, 1, 3)), // vacío: no cuenta
      ])!;
      expect(e.remocionTurbidezPct, closeTo(57.4, 0.05));
      expect(e.dosisCoagulanteMgL, isNull);
    });
  });

  group('Bloque C · Tendencias', () {
    test('pH descarta valores fuera de 0–14 (el 77 histórico) y toma los últimos', () {
      final registros = [
        for (var d = 1; d <= 12; d++) _registro(DateTime(2026, 1, d), phTratada: d == 5 ? 77 : 7.0 + d / 100),
      ];
      final serie = IndicadoresPlanta.tendenciaPh(registros);
      expect(serie, hasLength(10));
      expect(serie.any((p) => p.valor > 14), isFalse);
      expect(serie.last.valor, closeTo(7.12, 1e-9));
    });

    test('turbidez filtrada en orden cronológico', () {
      final serie = IndicadoresPlanta.tendenciaTurbidezFiltrada([
        _registro(DateTime(2026, 1, 2), turbidezFiltrada: 1.5),
        _registro(DateTime(2026, 1, 1), turbidezFiltrada: 0.5),
      ]);
      expect(serie.map((p) => p.valor), [0.5, 1.5]);
    });

    test('caudal de la quebrada: todo el historial ordenado', () {
      final serie = IndicadoresPlanta.tendenciaCaudalQuebrada([
        PuntoCaudal(fecha: DateTime(2026, 10, 1), caudalLS: 8.4, esAforo: false),
        PuntoCaudal(fecha: DateTime(2025, 2, 1), caudalLS: 24, esAforo: false),
      ]);
      expect(serie.map((p) => p.valor), [24, 8.4]);
      expect(IndicadoresPlanta.tendenciaCaudalQuebrada([]), isEmpty);
    });
  });

  group('Detalles de caudal de entrada y eficiencia', () {
    final registros = [
      _registro(DateTime(2026, 1, 1), caudal: 0.5, turbidezCruda: 27.23, turbidezFiltrada: 0),
      _registro(DateTime(2026, 1, 3), caudal: 0.9, turbidezCruda: 45.41, turbidezFiltrada: 19.35, dosis: '10'),
      _registro(DateTime(2026, 1, 2), caudal: 0.015),
      _registro(DateTime(2026, 1, 4)), // sin datos
    ];

    test('historial del caudal de entrada: del más reciente al más antiguo', () {
      final h = IndicadoresPlanta.historialCaudalEntrada(registros);
      expect(h.map((r) => r.crudaCaudalEntrada), [0.9, 0.015, 0.5]);
      expect(IndicadoresPlanta.historialCaudalEntrada(registros, cantidad: 1), hasLength(1));
      expect(IndicadoresPlanta.historialCaudalEntrada([]), isEmpty);
    });

    test('tendencia del caudal de entrada en orden cronológico', () {
      expect(IndicadoresPlanta.tendenciaCaudalEntrada(registros).map((p) => p.valor), [0.5, 0.015, 0.9]);
    });

    test('historial de eficiencia y remoción promedio', () {
      final h = IndicadoresPlanta.historialEficiencia(registros);
      expect(h, hasLength(2));
      expect(h.first.remocionTurbidezPct, closeTo(57.4, 0.05));
      expect(h.first.dosisCoagulanteMgL, 10);
      expect(IndicadoresPlanta.remocionPromedio(h), closeTo((100 + 57.39) / 2, 0.05));
      expect(IndicadoresPlanta.remocionPromedio([]), isNull);
    });
  });
}
