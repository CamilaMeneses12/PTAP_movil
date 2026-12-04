import '../../data/models/medidores_modelos.dart';

/// Resultado del balance diario de medidores
class BalanceMedidores {
  final double consumoTotalMicros;
  final double consumoMacromedidor;
  final double aguaNoRegistrada;

  const BalanceMedidores({
    required this.consumoTotalMicros,
    required this.consumoMacromedidor,
    required this.aguaNoRegistrada,
  });

  double get porcentajePerdida =>
      consumoMacromedidor > 0 ? (aguaNoRegistrada / consumoMacromedidor) * 100 : 0.0;
}

/// Consumo histórico de un medidor (área), calculado con las jornadas registradas
/// (las del Excel "Formato Calidad de Agua 2026" más las que se registren en la app).
class ConsumoHistoricoMedidor {
  /// Consumo promedio por día (m³/día): total consumido ÷ días transcurridos entre lecturas.
  final double promedioDiario;

  /// Cuántas lecturas entraron al promedio.
  final int lecturas;

  /// Fecha de la última lectura de este medidor (para saber cuántos días cubre la nueva).
  final DateTime ultimaFecha;

  const ConsumoHistoricoMedidor({required this.promedioDiario, required this.lecturas, required this.ultimaFecha});
}

/// Fórmulas de cálculo del formato "Registro de medidores de Agua":
/// - Consumo por medidor: diferencia entre lecturas (m³)
/// - Consumo Total Micros: suma de consumos de todos los micromedidores
/// - Agua no registrada o en pérdida: consumo macro - suma de micros
class CalculosMedidores {
  /// Calcula el consumo individual de un medidor dado la lectura actual y la anterior.
  /// Si la lectura actual es menor (por ejemplo por reinicio de dial), maneja el valor.
  static double calcularConsumo({
    required double lecturaActual,
    required double lecturaAnterior,
  }) {
    final diferencia = lecturaActual - lecturaAnterior;
    return diferencia >= 0 ? diferencia : diferencia.abs();
  }

  static DateTime _dia(DateTime f) => DateTime(f.year, f.month, f.day);

  /// Días que cubre una lectura: desde la anterior hasta esta (mínimo 1, aunque sea el mismo día).
  static int diasEntre(DateTime desde, DateTime hasta) {
    final d = _dia(hasta).difference(_dia(desde)).inDays;
    return d < 1 ? 1 : d;
  }

  /// Consumo promedio por día de cada medidor (clave: id del medidor).
  ///
  /// Se usa el promedio por DÍA y no por jornada porque las lecturas no son diarias (fines de
  /// semana, festivos): una lectura del lunes trae el consumo de 3 días. La primera lectura de cada
  /// medidor solo marca el punto de partida.
  static Map<int, ConsumoHistoricoMedidor> consumoHistorico(List<JornadaMedidores> jornadas) {
    final ordenadas = [...jornadas]..sort((a, b) {
        final f = a.fecha.compareTo(b.fecha);
        return f != 0 ? f : a.hora.compareTo(b.hora);
      });
    final ultima = <int, DateTime>{};
    final total = <int, double>{};
    final dias = <int, int>{};
    final lecturas = <int, int>{};
    for (final j in ordenadas) {
      for (final l in j.lecturas) {
        if (l.lecturaActual <= 0) continue; // sin lectura
        final anterior = ultima[l.medidorId];
        if (anterior != null) {
          total[l.medidorId] = (total[l.medidorId] ?? 0) + l.consumo;
          dias[l.medidorId] = (dias[l.medidorId] ?? 0) + diasEntre(anterior, j.fecha);
          lecturas[l.medidorId] = (lecturas[l.medidorId] ?? 0) + 1;
        }
        ultima[l.medidorId] = j.fecha;
      }
    }
    return {
      for (final id in ultima.keys)
        id: ConsumoHistoricoMedidor(
          promedioDiario: (dias[id] ?? 0) > 0 ? total[id]! / dias[id]! : 0.0,
          lecturas: lecturas[id] ?? 0,
          ultimaFecha: ultima[id]!,
        ),
    };
  }

  /// true si el consumo diario supera el promedio del área: posible desperdicio de agua.
  static bool superaPromedio(double consumoDiario, ConsumoHistoricoMedidor? historico) =>
      historico != null && historico.lecturas > 0 && historico.promedioDiario > 0 &&
      consumoDiario > historico.promedioDiario;

  /// Calcula el balance general entre el macromedidor de la planta y los micromedidores de las áreas.
  static BalanceMedidores calcularBalance({
    required List<double> consumosMicros,
    required double consumoMacro,
  }) {
    final totalMicros = consumosMicros.fold<double>(
      0.0,
      (acumulado, consumo) => acumulado + (consumo > 0 ? consumo : 0.0),
    );

    // Agua no registrada = Consumo Macromedidor - Total de Micromedidores
    final aguaEnPerdida = consumoMacro - totalMicros;

    return BalanceMedidores(
      consumoTotalMicros: totalMicros,
      consumoMacromedidor: consumoMacro,
      aguaNoRegistrada: aguaEnPerdida,
    );
  }
}
