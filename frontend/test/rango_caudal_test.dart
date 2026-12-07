import 'package:flutter_test/flutter_test.dart';
import 'package:planta_agua/data/repositories/umbrales_repository.dart';
import 'package:planta_agua/domain/calculations/datos_planta.dart';
import 'package:planta_agua/data/models/registro_fisicoquimico.dart';
import 'package:planta_agua/domain/validators/validador_rangos.dart';

void main() {
  group('Caudal de entrada de la PTAP La Salada (0,015–1,4 L/s, promedio 0,77)', () {
    test('Los valores reales y los límites están dentro del rango', () {
      for (final v in [0.015, 0.3, 0.77, 1.4]) {
        expect(ValidadorRangos.validarCaudalEntrada(v).cumple, isTrue, reason: '$v L/s');
      }
    });

    test('Por debajo del mínimo avisa sin redondear el límite', () {
      final e = ValidadorRangos.validarCaudalEntrada(0.01);
      expect(e.cumple, isFalse);
      expect(e.tipo, 'por_debajo');
      expect(e.severidad, 'advertencia');
      expect(e.mensajeCompleto, contains('0,015'));
      expect(e.mensajeCompleto, contains('0,77'));
    });

    test('Por encima del máximo que recibe la planta es crítico', () {
      final e = ValidadorRangos.validarCaudalEntrada(1.5);
      expect(e.cumple, isFalse);
      expect(e.tipo, 'por_encima');
      expect(e.severidad, 'critica');
      expect(e.mensajeCompleto, contains('1,4 L/s'));
    });

    test('El formulario y el umbral muestran el rango con 3 decimales', () {
      expect(ValidadorRangos.rangoCaudalEntradaTexto, '0,015–1,4 L/s · prom. 0,77');
      final umbral = UmbralesRepository.predeterminados().firstWhere((u) => u.parametro == 'caudal_entrada');
      expect(umbral.rangoTexto, '0,015–1,4 L/s');
    });

    test('Los caudales del histórico ya no salen fuera de rango por el caudal', () {
      final dia = DateTime(2026, 6, 18);
      final r = RegistroFisicoquimico(
        id: 'r', fecha: dia, hora: '08:00', crudaCaudalEntrada: 0.7, cloradaCloroResidual: 1.0,
        responsableNombre: 'O', createdBy: 'x', createdAt: dia,
      );
      expect(DiaPlanta(dia: dia, calidad: [r]).fueraDeRango, isFalse);
    });
  });
}
