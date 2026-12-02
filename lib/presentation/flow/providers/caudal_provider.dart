import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import '../../../data/models/aforo_caudal_modelo.dart';
import '../../../data/models/caudal_historico_modelo.dart';
import '../../../data/repositories/caudal_repository.dart';

/// Proveedor de estado para el monitoreo y cálculo de Caudal en la Quebrada La Seca
class CaudalProvider extends ChangeNotifier {
  final CaudalRepository _repositorio;

  List<AforoCaudal> _aforos = [];
  bool _cargando = false;
  String? _mensajeError;

  List<AforoCaudal> get aforos => _aforos;
  bool get cargando => _cargando;

  int _pendientes = 0;

  /// Registros guardados en el celular que aún no se suben a Supabase.
  int get pendientes => _pendientes;

  /// true si lo último que se guardó quedó en el celular esperando conexión.
  bool get ultimoGuardadoPendiente => _repositorio.ultimoGuardadoPendiente;

  /// Sube lo pendiente y recarga. Devuelve el error si algo no se pudo subir.
  Future<String?> sincronizar() async {
    final error = await _repositorio.subirPendientes();
    await cargarAforos();
    return error;
  }
  String? get mensajeError => _mensajeError;

  CaudalProvider({CaudalRepository? repositorio})
      : _repositorio = repositorio ?? CaudalRepository() {
    cargarAforos();
  }

  List<CaudalHistorico> _historico = [];

  /// Caudales históricos del Excel (solo L/s, sin mediciones de aforo).
  List<CaudalHistorico> get historico => _historico;

  /// Aforos y caudales históricos juntos, del más antiguo al más reciente (gráfica e indicadores).
  List<PuntoCaudal> get serie {
    final puntos = [
      for (final h in _historico) PuntoCaudal(fecha: h.fecha, caudalLS: h.caudalLS, esAforo: false),
      for (final a in _aforos) PuntoCaudal(fecha: a.fecha, caudalLS: a.caudalLS, esAforo: true),
    ]..sort((a, b) => a.fecha.compareTo(b.fecha));
    return puntos;
  }

  /// Último aforo registrado (con mediciones).
  AforoCaudal? get ultimoAforo => _aforos.isNotEmpty ? _aforos.last : null;

  /// Caudal promedio de toda la serie (aforos e históricos) en L/s.
  double get caudalPromedioLS {
    final s = serie;
    if (s.isEmpty) return 0.0;
    return s.fold<double>(0.0, (acc, p) => acc + p.caudalLS) / s.length;
  }

  double get caudalMaximoLS {
    final s = serie;
    return s.isEmpty ? 0.0 : s.map((p) => p.caudalLS).reduce((a, b) => a > b ? a : b);
  }

  double get caudalMinimoLS {
    final s = serie;
    return s.isEmpty ? 0.0 : s.map((p) => p.caudalLS).reduce((a, b) => a < b ? a : b);
  }

  /// Puntos de la gráfica de líneas (índice en [serie], caudal en L/s).
  List<FlSpot> get spotsGrafica {
    final s = serie;
    return [for (int i = 0; i < s.length; i++) FlSpot(i.toDouble(), s[i].caudalLS)];
  }
  /// Carga todos los aforos
  Future<void> cargarAforos() async {
    _cargando = true;
    _mensajeError = null;
    notifyListeners();

    try {
      _aforos = await _repositorio.obtenerAforos();
      _historico = await _repositorio.obtenerHistorico();
      _pendientes = await _repositorio.contarPendientes();
    } catch (e) {
      _mensajeError = 'Error al cargar aforos: $e';
    } finally {
      _cargando = false;
      notifyListeners();
    }
  }

  /// Guarda un nuevo aforo
  Future<bool> guardarAforo(AforoCaudal aforo) async {
    _cargando = true;
    _mensajeError = null;
    notifyListeners();

    try {
      final exito = await _repositorio.guardarAforo(aforo);
      if (exito) {
        await cargarAforos();
        return true;
      }
      return false;
    } catch (e) {
      _mensajeError = 'Error al registrar aforo: $e';
      return false;
    } finally {
      _cargando = false;
      notifyListeners();
    }
  }
}
