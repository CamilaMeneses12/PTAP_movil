import 'package:flutter_test/flutter_test.dart';
import 'package:planta_agua/data/models/aforo_caudal_modelo.dart';
import 'package:planta_agua/data/repositories/caudal_repository.dart';
import 'package:planta_agua/presentation/flow/providers/caudal_provider.dart';

void main() {
  group('Módulo de Caudal Quebrada La Seca (Formato Excel)', () {
    test('AforoCaudal serializa y deserializa fielmente', () {
      final ahora = DateTime(2026, 10, 23);
      final aforo = AforoCaudal(
        id: 'test-aforo-1',
        fecha: ahora,
        hora: '10:00',
        anchoCauceM: 0.41,
        profundidad1M: 0.09,
        profundidad2M: 0.06,
        profundidad3M: 0.05,
        profundidad4M: 0.06,
        distanciaFlotadorM: 3.0,
        tiempo1S: 7.55,
        tiempo2S: 5.66,
        tiempo3S: 8.59,
        tiempo4S: 7.03,
        profundidadPromedioM: 0.065,
        areaSeccionM2: 0.02665,
        tiempoPromedioS: 7.2075,
        velocidadSuperficialMS: 0.4162,
        velocidadCorregidaMS: 0.3330,
        caudalM3S: 0.00887,
        caudalM3H: 31.94,
        caudalLS: 8.87,
        caudalLH: 31946.7,
        createdBy: 'user-01',
        createdAt: ahora,
      );

      final mapa = aforo.toMap();
      expect(mapa['id'], 'test-aforo-1');
      expect(mapa['caudal_l_s'], 8.87);

      final deserializado = AforoCaudal.fromMap(mapa);
      expect(deserializado.id, aforo.id);
      expect(deserializado.anchoCauceM, 0.41);
      expect(deserializado.caudalLS, 8.87);
    });

    test('El histórico mensual del Excel no se presenta como aforos inventados', () async {
      final repo = CaudalRepository();
      final aforos = await repo.obtenerAforos();
      final historico = await repo.obtenerHistorico();

      // Solo el aforo completo del 23/10/2026, con sus mediciones reales.
      expect(aforos, hasLength(1));
      expect(aforos.single.fecha, DateTime(2026, 10, 23));
      expect(aforos.single.tiempo1S, 7.55);
      expect(aforos.single.caudalLS, closeTo(8.874, 0.001));

      // Los caudales mensuales van aparte, solo con fecha y L/s.
      expect(historico, hasLength(25));
      expect(historico.first.fecha, DateTime(2025, 2, 1));
      expect(historico.first.caudalLS, 24.0);
    });

    test('CaudalProvider calcula estadísticas y spots con aforos e histórico', () async {
      final provider = CaudalProvider();
      await provider.cargarAforos();

      expect(provider.aforos, hasLength(1));
      expect(provider.serie, hasLength(26));
      expect(provider.serie.where((p) => p.esAforo), hasLength(1));
      // El promedio en el Excel es 19.36 L/s (26 valores)
      expect(provider.caudalPromedioLS, closeTo(19.36, 0.05));
      expect(provider.caudalMaximoLS, 32.0);
      expect(provider.caudalMinimoLS, 8.4);

      final spots = provider.spotsGrafica;
      expect(spots.length, provider.serie.length);
      expect(spots.first.y, 24.0);
      expect(spots.last.y, closeTo(8.874, 0.001));
    });
  });
}
