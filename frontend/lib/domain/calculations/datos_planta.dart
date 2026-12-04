import '../../data/models/medidores_modelos.dart';
import '../../data/models/registro_fisicoquimico.dart';
import '../validators/validador_rangos.dart';

/// Lo que se registró en la planta en un día: análisis DO-F-070 y jornadas de medidores.
/// Son datos reales (los del Excel de formatos/ y los que se guardan desde la app).
class DiaPlanta {
  final DateTime dia;
  final List<RegistroFisicoquimico> calidad;
  final List<JornadaMedidores> jornadas;

  const DiaPlanta({required this.dia, this.calidad = const [], this.jornadas = const []});

  /// Caudal de entrada (agua cruda) medido en el DO-F-070; promedio si hubo varios análisis.
  double? get caudalEntrada {
    final valores = [for (final r in calidad) ?r.crudaCaudalEntrada];
    return valores.isEmpty ? null : valores.reduce((a, b) => a + b) / valores.length;
  }

  /// Consumo registrado por el macromedidor en las jornadas del día (m³).
  double? get consumoMacromedidor =>
      jornadas.isEmpty ? null : jornadas.fold<double>(0, (s, j) => s + j.consumoMacromedidor);

  /// Horas de los registros del día, sin repetir ("08:00 · 14:00").
  String get horas {
    final lista = {for (final r in calidad) r.hora, for (final j in jornadas) j.hora}.toList()..sort();
    return lista.join(' · ');
  }

  /// Parámetros del agua tratada fuera de rango, con su explicación.
  List<String> get problemas => [
    for (final r in calidad)
      for (final (nombre, e) in [
        ('pH', ValidadorRangos.validarPhTratada(r.cloradaPh)),
        ('Turbidez', ValidadorRangos.validarTurbidezTratada(r.cloradaTurbidez)),
        ('Color aparente', ValidadorRangos.validarColorAparente(r.cloradaColorAparente)),
        ('Cloro residual', ValidadorRangos.validarCloroResidual(r.cloradaCloroResidual)),
      ])
        if (!e.cumple) '$nombre (agua tratada): ${e.mensajeCompleto}',
  ];

  bool get fueraDeRango => calidad.any((r) => r.fueraDeRango) || problemas.isNotEmpty;

  String? get motivo {
    if (!fueraDeRango) return null;
    final p = problemas;
    return p.isNotEmpty ? p.join('\n') : 'El análisis DO-F-070 de este día tiene mediciones fuera de rango en la red.';
  }

  /// Análisis del día con al menos un valor del agua tratada (un formulario vacío no cuenta).
  List<RegistroFisicoquimico> get analisisConDatos => [
    for (final r in calidad)
      if ([r.cloradaPh, r.cloradaTurbidez, r.cloradaColorAparente, r.cloradaCloroResidual].any((v) => v != null)) r,
  ];

  /// Análisis con datos que cumplen todos los parámetros.
  int get analisisConformes => analisisConDatos.where((r) => !DiaPlanta(dia: dia, calidad: [r]).fueraDeRango).length;
}

class DatosPlanta {
  static DateTime inicioDia(DateTime t) => DateTime(t.year, t.month, t.day);

  /// Lunes de la semana de [t].
  static DateTime inicioSemana(DateTime t) => DateTime(t.year, t.month, t.day - (t.weekday - 1));
  static DateTime inicioMes(DateTime t) => DateTime(t.year, t.month);
  static DateTime inicioAnio(DateTime t) => DateTime(t.year);

  /// Un [DiaPlanta] por cada fecha con registros, del más antiguo al más reciente.
  static List<DiaPlanta> porDia(List<RegistroFisicoquimico> calidad, List<JornadaMedidores> jornadas) {
    final c = <DateTime, List<RegistroFisicoquimico>>{};
    final j = <DateTime, List<JornadaMedidores>>{};
    for (final r in calidad) {
      (c[inicioDia(r.fecha)] ??= []).add(r);
    }
    for (final x in jornadas) {
      (j[inicioDia(x.fecha)] ??= []).add(x);
    }
    final fechas = {...c.keys, ...j.keys}.toList()..sort();
    return [for (final f in fechas) DiaPlanta(dia: f, calidad: c[f] ?? const [], jornadas: j[f] ?? const [])];
  }

  /// Días entre [desde] (incluido) y [hasta] (excluido).
  static List<DiaPlanta> entre(List<DiaPlanta> dias, DateTime desde, DateTime hasta) =>
      dias.where((d) => !d.dia.isBefore(desde) && d.dia.isBefore(hasta)).toList();

  static double? promedio(Iterable<double?> valores) {
    final v = valores.whereType<double>().toList();
    return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
  }

  static double? suma(Iterable<double?> valores) {
    final v = valores.whereType<double>().toList();
    return v.isEmpty ? null : v.reduce((a, b) => a + b);
  }
}
