import 'package:flutter/foundation.dart';
import '../../core/utils/mapa_supabase.dart';
import '../../core/utils/supabase_config.dart';
import '../local/almacen_local.dart';
import '../local/cache_sincronizable.dart';
import '../local/serializacion_local.dart';
import '../models/aforo_caudal_modelo.dart';
import '../models/caudal_historico_modelo.dart';

/// Repositorio para la gestión de aforos de caudal de la quebrada La Seca
class CaudalRepository {
  /// Caudales mensuales reales del Excel "Tabla de Calculo Caudal Quebrada la seca - V4".
  /// En Supabase están en la tabla caudales_historicos (database/importacion_excel_1_caudal.sql);
  /// esta copia solo se usa si la app funciona sin Supabase.
  static final List<CaudalHistorico> historicoExcel = [
    for (final (anio, mes, dia, ls) in const [
      (2025, 2, 1, 24.0), (2025, 3, 1, 29.2), (2025, 4, 1, 30.0), (2025, 5, 1, 23.0), (2025, 6, 1, 28.0),
      (2025, 7, 1, 32.0), (2025, 8, 1, 21.0), (2025, 9, 1, 22.0), (2025, 10, 1, 21.0), (2025, 11, 1, 21.0),
      (2025, 12, 1, 22.0), (2026, 2, 1, 26.0), (2026, 3, 1, 21.0), (2026, 4, 1, 27.2), (2026, 5, 6, 19.2),
      (2026, 5, 29, 16.0), (2026, 6, 1, 14.0), (2026, 6, 30, 11.0), (2026, 7, 1, 17.0), (2026, 7, 31, 11.0),
      (2026, 8, 1, 14.0), (2026, 8, 28, 18.0), (2026, 9, 1, 8.6), (2026, 9, 25, 10.0), (2026, 10, 1, 8.4),
    ])
      CaudalHistorico(fecha: DateTime(anio, mes, dia), caudalLS: ls),
  ];

  /// Único aforo completo del Excel (23/10/2026), con sus mediciones reales.
  static final AforoCaudal aforoExcel = () {
    const ancho = 0.41, dist = 3.0, factor = 0.80;
    const p = [0.09, 0.06, 0.05, 0.06];
    const t = [7.55, 5.66, 8.59, 7.03];
    final profProm = p.reduce((a, b) => a + b) / 4;
    final tiempoProm = t.reduce((a, b) => a + b) / 4;
    final area = ancho * profProm;
    final velSup = dist / tiempoProm;
    final velCor = velSup * factor;
    final q = area * velCor;
    return AforoCaudal(
      id: 'aforo-excel-2026-10-23',
      fecha: DateTime(2026, 10, 23),
      hora: '00:00',
      anchoCauceM: ancho,
      profundidad1M: p[0],
      profundidad2M: p[1],
      profundidad3M: p[2],
      profundidad4M: p[3],
      distanciaFlotadorM: dist,
      tiempo1S: t[0],
      tiempo2S: t[1],
      tiempo3S: t[2],
      tiempo4S: t[3],
      factorCorreccion: factor,
      profundidadPromedioM: profProm,
      areaSeccionM2: area,
      tiempoPromedioS: tiempoProm,
      velocidadSuperficialMS: velSup,
      velocidadCorregidaMS: velCor,
      caudalM3S: q,
      caudalM3H: q * 3600,
      caudalLS: q * 1000,
      caudalLH: q * 1000 * 3600,
      observaciones: 'Aforo de la Tabla de Cálculo Caudal Quebrada La Seca V4 (Excel). La hora no quedó registrada.',
      createdBy: 'excel',
      createdAt: DateTime(2026, 10, 23),
    );
  }();

  static const _coleccionHistorico = 'caudales_historicos';

  /// Caudales históricos (solo L/s). Sin conexión, la última copia guardada en el celular.
  Future<List<CaudalHistorico>> obtenerHistorico() async {
    if (!SupabaseConfig.estaInicializado) return historicoExcel;
    try {
      final res = await SupabaseConfig.cliente
          .from('caudales_historicos')
          .select('fecha, caudal_l_s')
          .order('fecha', ascending: true);
      final lista = (res as List).map((m) => CaudalHistorico.fromMap(m as Map<String, dynamic>)).toList();
      await AlmacenLocal.instancia.guardarLista(_coleccionHistorico, [for (final h in lista) h.toMap()]);
      return lista;
    } catch (e) {
      debugPrint('No se pudo leer el caudal histórico de Supabase, se usa la copia del celular: $e');
      try {
        final guardados = await AlmacenLocal.instancia.leerLista(_coleccionHistorico);
        return [for (final m in guardados) CaudalHistorico.fromMap(Map<String, dynamic>.from(m))];
      } catch (_) {
        return const [];
      }
    }
  }

  CacheSincronizable<AforoCaudal> get _cache => CacheSincronizable.de<AforoCaudal>(
        'aforos_caudal',
        aMapa: SerializacionLocal.aforoAMapa,
        deMapa: SerializacionLocal.aforoDeMapa,
        idDe: (a) => a.id,
      );

  /// true si el último aforo guardado quedó en el celular esperando conexión.
  bool ultimoGuardadoPendiente = false;

  static List<AforoCaudal> _cronologico(Iterable<AforoCaudal> lista) => lista.toList()
    ..sort((a, b) {
      final f = a.fecha.compareTo(b.fecha);
      return f != 0 ? f : a.hora.compareTo(b.hora);
    });

  /// Obtiene los aforos ordenados cronológicamente.
  /// Sin conexión devuelve la última copia guardada en el celular más lo pendiente de subir.
  Future<List<AforoCaudal>> obtenerAforos() async {
    if (!SupabaseConfig.estaInicializado) {
      return _cronologico([aforoExcel, ...await _cache.todos()]);
    }

    try {
      final res = await SupabaseConfig.cliente
          .from('aforos_caudal')
          .select()
          .order('fecha', ascending: true);

      final lista = (res as List)
          .map((m) => AforoCaudal.fromMap(m as Map<String, dynamic>))
          .toList();
      await _cache.reemplazarSincronizados(lista);
    } catch (e) {
      debugPrint('Sin conexión con Supabase, se muestran los aforos guardados en el celular: $e');
    }
    // Solo aforos reales: el histórico mensual (sin mediciones) va aparte, en obtenerHistorico().
    return _cronologico(await _cache.todos());
  }

  /// Guarda primero en el celular y luego intenta subirlo. Sin conexión queda pendiente.
  Future<bool> guardarAforo(AforoCaudal aforo) async {
    await _cache.agregarPendiente(aforo);
    ultimoGuardadoPendiente = true;
    if (!SupabaseConfig.estaInicializado) return true;

    try {
      await _subir(aforo);
      await _cache.marcarSincronizado(aforo.id);
      ultimoGuardadoPendiente = false;
    } catch (e) {
      debugPrint('Aforo guardado en el celular; se subirá cuando haya conexión: $e');
    }
    return true;
  }

  Future<void> _subir(AforoCaudal aforo) async {
    final mapa = paraInsertarEnSupabase(aforo.toMap());
    final tabla = SupabaseConfig.cliente.from('aforos_caudal');
    if (mapa.containsKey('id')) {
      await tabla.upsert(mapa, onConflict: 'id', ignoreDuplicates: true);
    } else {
      await tabla.insert(mapa);
    }
  }

  Future<int> contarPendientes() async =>
      SupabaseConfig.estaInicializado ? await _cache.contarPendientes() : 0;

  /// Sube lo que quedó guardado sin conexión. Devuelve el error del primer aforo que falle.
  Future<String?> subirPendientes() async {
    if (!SupabaseConfig.estaInicializado) return null;
    String? error;
    for (final a in await _cache.pendientes()) {
      try {
        await _subir(a);
        await _cache.marcarSincronizado(a.id);
      } catch (e) {
        error ??= '$e';
      }
    }
    return error;
  }
}
