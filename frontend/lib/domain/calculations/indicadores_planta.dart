import '../../data/models/caudal_historico_modelo.dart';
import '../../data/models/medidores_modelos.dart';
import '../../data/models/registro_fisicoquimico.dart';
import '../alertas/catalogo_parametros_alerta.dart';
import '../validators/validador_campos.dart';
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

/// Balance de agua de una jornada: captado → macromedidor → suma de micromedidores.
/// Todas las pérdidas se expresan en positivo.
class BalanceAgua {
  /// Caudal de entrada usado para lo captado (L/s); null si no hay DO-F-070 con caudal.
  final double? caudalEntradaLS;
  final double horasOperacion;
  final double macroM3;
  final double microsM3;

  const BalanceAgua({
    required this.caudalEntradaLS,
    required this.horasOperacion,
    required this.macroM3,
    required this.microsM3,
  });

  /// Captado (m³) = caudal de entrada (L/s) × horas de operación × 3,6.
  double? get captadoM3 => caudalEntradaLS == null
      ? null
      : IndicadoresPlanta.volumenCaptadoM3(caudalLS: caudalEntradaLS!, horas: horasOperacion);

  /// Pérdida de planta = captado − macromedidor.
  double? get perdidaPlantaM3 => captadoM3 == null ? null : (captadoM3! - macroM3).abs();

  double? get perdidaPlantaPct {
    final c = captadoM3;
    return c == null || c <= 0 ? null : perdidaPlantaM3! / c * 100;
  }

  /// Pérdida de red = macromedidor − suma de micromedidores.
  double get perdidaRedM3 => (macroM3 - microsM3).abs();

  double? get perdidaRedPct => macroM3 <= 0 ? null : perdidaRedM3 / macroM3 * 100;
}

/// Consumo de un micromedidor (área) en la jornada.
class ConsumoArea {
  final String nombre;
  final double consumoM3;
  final double participacionPct;

  /// Motivo por el que no entra al cálculo (lectura menor que la anterior o sin lectura).
  final String? motivo;

  const ConsumoArea({required this.nombre, required this.consumoM3, this.participacionPct = 0, this.motivo});

  bool get descartada => motivo != null;
}

/// Participación de cada área en el consumo y ranking de mayor a menor.
class ConsumoPorArea {
  final List<ConsumoArea> ranking;
  final List<ConsumoArea> descartadas;

  const ConsumoPorArea({required this.ranking, required this.descartadas});

  double get totalM3 => ranking.fold(0.0, (s, a) => s + a.consumoM3);
}

/// Eficiencia de la planta con el último DO-F-070: remoción de turbidez y dosis de coagulante.
class EficienciaPlanta {
  final RegistroFisicoquimico registro;
  final double? turbidezCruda;
  final double? turbidezFiltrada;

  /// Remoción de turbidez (%); null = "N/D" (turbidez cruda 0 o sin datos).
  final double? remocionTurbidezPct;

  /// Dosis de coagulante en mg/L; null = "—" (vacía o escrita como texto, p. ej. "mínima").
  final double? dosisCoagulanteMgL;

  const EficienciaPlanta({
    required this.registro,
    required this.turbidezCruda,
    required this.turbidezFiltrada,
    required this.remocionTurbidezPct,
    required this.dosisCoagulanteMgL,
  });
}

/// Un punto de una tendencia (mismo formato que la tendencia de cloro).
typedef PuntoTendencia = ({DateTime momento, double valor});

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

  /// Motivo para una lectura menor que la anterior.
  static const String motivoLecturaMenor = 'lectura menor que la anterior: posible error o cambio de medidor';

  /// Consumo por área de los micromedidores de una jornada. Consumo = lectura actual − anterior.
  /// Una lectura menor que la anterior se marca y no entra al cálculo, igual que una sin lectura.
  static ConsumoPorArea consumoPorArea(List<LecturaMedidor> lecturas) {
    final validas = <({String nombre, double consumo})>[];
    final descartadas = <ConsumoArea>[];
    for (final l in lecturas.where((l) => l.tipoMedidor != 'macromedidor')) {
      if (l.lecturaActual <= 0) {
        descartadas.add(ConsumoArea(nombre: l.medidorNombre, consumoM3: 0, motivo: 'sin lectura'));
      } else if (l.lecturaActual < l.lecturaAnterior) {
        descartadas.add(ConsumoArea(nombre: l.medidorNombre, consumoM3: 0, motivo: motivoLecturaMenor));
      } else {
        validas.add((nombre: l.medidorNombre, consumo: l.lecturaActual - l.lecturaAnterior));
      }
    }
    final total = validas.fold<double>(0, (s, v) => s + v.consumo);
    final ranking = [
      for (final v in validas)
        ConsumoArea(nombre: v.nombre, consumoM3: v.consumo, participacionPct: total > 0 ? v.consumo / total * 100 : 0),
    ]..sort((a, b) => b.consumoM3.compareTo(a.consumoM3));
    return ConsumoPorArea(ranking: ranking, descartadas: descartadas);
  }

  /// Balance de agua de una jornada.
  static BalanceAgua balanceAgua({
    required double? caudalEntradaLS,
    double horasOperacion = horasOperacionPorDefecto,
    required double macroM3,
    required double microsM3,
  }) =>
      BalanceAgua(
        caudalEntradaLS: caudalEntradaLS != null && caudalEntradaLS > 0 ? caudalEntradaLS : null,
        horasOperacion: horasOperacion,
        macroM3: macroM3.abs(),
        microsM3: microsM3.abs(),
      );

  /// DO-F-070 con caudal de entrada para el balance de una jornada: el del mismo día; si no hay,
  /// el más reciente anterior a esa fecha. Null si no hay ninguno.
  static RegistroFisicoquimico? registroCaudalParaFecha(List<RegistroFisicoquimico> registros, DateTime fecha) {
    final dia = DateTime(fecha.year, fecha.month, fecha.day);
    final candidatos = [
      for (final r in registros)
        if (r.crudaCaudalEntrada != null &&
            r.crudaCaudalEntrada! > 0 &&
            !DateTime(r.fecha.year, r.fecha.month, r.fecha.day).isAfter(dia))
          r,
    ]..sort((a, b) => momentoRegistro(a.fecha, a.hora).compareTo(momentoRegistro(b.fecha, b.hora)));
    return candidatos.isEmpty ? null : candidatos.last;
  }

  /// Remoción de turbidez % = (cruda − filtrada) ÷ cruda × 100. Null si la cruda es 0, falta un dato
  /// o la filtrada supera a la cruda (dato mal digitado, como cruda 0,01 NTU: daría −12.000 %).
  static double? remocionTurbidez({required double? cruda, required double? filtrada}) {
    if (cruda == null || filtrada == null || cruda <= 0 || filtrada < 0 || filtrada > cruda) return null;
    return (cruda - filtrada) / cruda * 100;
  }

  /// Dosis de coagulante en mg/L si el texto guardado es un número ("0,05"); null si no.
  static double? dosisCoagulante(String? texto) {
    final v = ValidadorCampos.parsear(texto);
    return v == null || v < 0 ? null : v;
  }

  static EficienciaPlanta _eficienciaDe(RegistroFisicoquimico r) => EficienciaPlanta(
        registro: r,
        turbidezCruda: r.crudaTurbidez,
        turbidezFiltrada: r.filtradaTurbidez,
        remocionTurbidezPct: remocionTurbidez(cruda: r.crudaTurbidez, filtrada: r.filtradaTurbidez),
        dosisCoagulanteMgL: dosisCoagulante(r.crudaDosisCoagulante),
      );

  /// Eficiencia de los últimos [cantidad] DO-F-070 que traen turbidez cruda, filtrada o dosis,
  /// del más reciente al más antiguo.
  static List<EficienciaPlanta> historialEficiencia(List<RegistroFisicoquimico> registros, {int cantidad = 30}) {
    final con = [
      for (final r in registros)
        if (r.crudaTurbidez != null ||
            r.filtradaTurbidez != null ||
            (r.crudaDosisCoagulante != null && r.crudaDosisCoagulante!.trim().isNotEmpty))
          r,
    ]..sort((a, b) => momentoRegistro(b.fecha, b.hora).compareTo(momentoRegistro(a.fecha, a.hora)));
    return [for (final r in con.take(cantidad)) _eficienciaDe(r)];
  }

  /// Eficiencia con el último DO-F-070 que trae turbidez cruda, filtrada o dosis.
  static EficienciaPlanta? eficienciaPlanta(List<RegistroFisicoquimico> registros) {
    final h = historialEficiencia(registros, cantidad: 1);
    return h.isEmpty ? null : h.first;
  }

  /// Promedio de la remoción de turbidez de un historial; null si ningún registro la tiene.
  static double? remocionPromedio(List<EficienciaPlanta> historial) {
    final v = [for (final e in historial) ?e.remocionTurbidezPct];
    return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
  }

  /// Últimos [cantidad] DO-F-070 con caudal de entrada, del más reciente al más antiguo.
  static List<RegistroFisicoquimico> historialCaudalEntrada(List<RegistroFisicoquimico> registros, {int cantidad = 30}) {
    final con = [
      for (final r in registros)
        if (r.crudaCaudalEntrada != null && r.crudaCaudalEntrada! > 0) r,
    ]..sort((a, b) => momentoRegistro(b.fecha, b.hora).compareTo(momentoRegistro(a.fecha, a.hora)));
    return con.take(cantidad).toList();
  }

  /// Caudal de entrada de los últimos [cantidad] DO-F-070, en orden cronológico.
  static List<PuntoTendencia> tendenciaCaudalEntrada(List<RegistroFisicoquimico> registros, {int cantidad = 15}) =>
      _ultimos(registros, (r) {
        final v = r.crudaCaudalEntrada;
        return v != null && v > 0 ? v : null;
      }, cantidad);

  static List<PuntoTendencia> _ultimos(
    List<RegistroFisicoquimico> registros,
    double? Function(RegistroFisicoquimico r) valor,
    int cantidad,
  ) {
    final con = [
      for (final r in registros)
        if (valor(r) != null) r,
    ]..sort((a, b) => momentoRegistro(a.fecha, a.hora).compareTo(momentoRegistro(b.fecha, b.hora)));
    final desde = con.length > cantidad ? con.length - cantidad : 0;
    return [for (final r in con.sublist(desde)) (momento: momentoRegistro(r.fecha, r.hora), valor: valor(r)!)];
  }

  /// Turbidez del agua filtrada de los últimos [cantidad] DO-F-070 (descarta negativos).
  static List<PuntoTendencia> tendenciaTurbidezFiltrada(List<RegistroFisicoquimico> registros, {int cantidad = 10}) =>
      _ultimos(registros, (r) {
        final v = r.filtradaTurbidez;
        return v != null && v >= 0 ? v : null;
      }, cantidad);

  /// pH del agua tratada de los últimos [cantidad] DO-F-070. Descarta valores fuera de 0–14
  /// (como el 77 del Excel histórico), que son errores de digitación.
  static List<PuntoTendencia> tendenciaPh(List<RegistroFisicoquimico> registros, {int cantidad = 10}) =>
      _ultimos(registros, (r) {
        final v = r.cloradaPh;
        return v != null && v >= 0 && v <= 14 ? v : null;
      }, cantidad);

  /// Historial de aforos de la quebrada (aforos e históricos), del más antiguo al más reciente.
  static List<PuntoTendencia> tendenciaCaudalQuebrada(List<PuntoCaudal> serie) {
    final ordenada = [...serie]..sort((a, b) => a.fecha.compareTo(b.fecha));
    return [for (final p in ordenada) (momento: p.fecha, valor: p.caudalLS)];
  }
}
