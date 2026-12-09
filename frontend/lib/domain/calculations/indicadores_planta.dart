import '../../data/models/registro_fisicoquimico.dart';
import '../alertas/catalogo_parametros_alerta.dart';
import '../validators/validador_rangos.dart';
import 'resumen_inicio.dart';

/// Estado del caudal de la quebrada frente al rango configurado (10,0–140,0 L/s).
enum EstadoRangoCaudal { bajoRango, enRango, sobreRango }

/// Caudal de entrada a la PTAP (agua cruda del DO-F-070): último valor y estadísticas.
class ResumenCaudalEntrada {
  /// Registro DO-F-070 más reciente que trae caudal de entrada.
  final RegistroFisicoquimico ultimoRegistro;
  final double ultimoLS;
  final double horasOperacion;
  final double promedioLS;
  final double minimoLS;
  final double maximoLS;
  final int cantidad;

  const ResumenCaudalEntrada({
    required this.ultimoRegistro,
    required this.ultimoLS,
    required this.horasOperacion,
    required this.promedioLS,
    required this.minimoLS,
    required this.maximoLS,
    required this.cantidad,
  });
}

/// Indicadores del dashboard calculados con los registros del operario.
///
/// Son funciones puras (sin Flutter ni providers) para poder probarlas: toda división está
/// protegida contra cero y, si no hay datos, devuelven null en lugar de fallar.
class IndicadoresPlanta {
  /// Horas de operación que se asumen cuando el registro no las trae.
  static const double horasOperacionPorDefecto = 24.0;

  /// 1 L/s durante 1 hora = 3,6 m³.
  static const double factorLsHoraAM3 = 3.6;

  /// Un caudal de entrada por debajo de esta fracción del promedio tratado (0,77 L/s) es atípico.
  static const double fraccionAtipicaDelPromedio = 0.25;

  /// Agua captada en m³: caudal de entrada (L/s) × horas de operación × 3,6.
  static double volumenCaptadoM3({required double caudalLS, double horas = horasOperacionPorDefecto}) {
    if (caudalLS <= 0 || horas <= 0) return 0.0;
    return caudalLS * horas * factorLsHoraAM3;
  }

  /// Porcentaje de la quebrada que se capta: entrada ÷ quebrada × 100. Null si falta un dato
  /// o el caudal de la quebrada es 0.
  static double? porcentajeCaptado({required double? caudalEntradaLS, required double? caudalQuebradaLS}) {
    if (caudalEntradaLS == null || caudalQuebradaLS == null || caudalQuebradaLS <= 0) return null;
    if (caudalEntradaLS < 0) return null;
    return caudalEntradaLS / caudalQuebradaLS * 100;
  }

  /// Las pérdidas siempre se muestran en positivo (macro − micros puede salir negativo).
  static double positivo(double valor) => valor.abs();

  /// Estado del caudal de la quebrada frente al rango configurado.
  static EstadoRangoCaudal estadoCaudalQuebrada(
    double caudalLS, {
    double minimo = CatalogoParametrosAlerta.caudalFuenteMinLS,
    double maximo = CatalogoParametrosAlerta.caudalFuenteMaxLS,
  }) {
    if (caudalLS < minimo) return EstadoRangoCaudal.bajoRango;
    if (caudalLS > maximo) return EstadoRangoCaudal.sobreRango;
    return EstadoRangoCaudal.enRango;
  }

  /// Caudal de entrada fuera de lo habitual: por encima del máximo que recibe la planta o muy
  /// por debajo del promedio tratado (p. ej. 0,015 L/s). No se bloquea: se pide confirmar.
  static bool caudalEntradaAtipico(double? caudalLS) {
    if (caudalLS == null) return false;
    return caudalLS > ValidadorRangos.caudalEntradaMax ||
        caudalLS < ValidadorRangos.caudalEntradaPromedio * fraccionAtipicaDelPromedio;
  }

  /// Último caudal de entrada, promedio, mínimo y máximo de los DO-F-070 que lo traen.
  static ResumenCaudalEntrada? resumenCaudalEntrada(List<RegistroFisicoquimico> registros) {
    final conCaudal = [
      for (final r in registros)
        if (r.crudaCaudalEntrada != null && r.crudaCaudalEntrada! > 0) r,
    ]..sort((a, b) => momentoRegistro(a.fecha, a.hora).compareTo(momentoRegistro(b.fecha, b.hora)));
    if (conCaudal.isEmpty) return null;
    final valores = conCaudal.map((r) => r.crudaCaudalEntrada!).toList();
    final ultimo = conCaudal.last;
    return ResumenCaudalEntrada(
      ultimoRegistro: ultimo,
      ultimoLS: ultimo.crudaCaudalEntrada!,
      horasOperacion: ultimo.horasOperacion,
      promedioLS: valores.reduce((a, b) => a + b) / valores.length,
      minimoLS: valores.reduce((a, b) => a < b ? a : b),
      maximoLS: valores.reduce((a, b) => a > b ? a : b),
      cantidad: valores.length,
    );
  }
}
