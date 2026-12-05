import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/routes/app_routes.dart';
import '../../../domain/calculations/datos_planta.dart';
import '../../../domain/validators/validador_rangos.dart';
import '../../meters/providers/medidores_provider.dart';
import '../../physicochemical/providers/fisicoquimico_provider.dart';

/// Estadísticas con los datos reales de la planta: consumo registrado por el macromedidor
/// (jornadas de medidores), caudal de entrada y calidad del agua tratada (DO-F-070).
class EstadisticasScreen extends StatefulWidget {
  const EstadisticasScreen({super.key});

  @override
  State<EstadisticasScreen> createState() => _EstadisticasScreenState();
}

/// Barra de la gráfica principal: un día (vistas Semana y Mes) o un mes (vista Año).
class _Barra {
  final String etiqueta;
  final String etiquetaLarga;
  final double? valor; // null = sin lecturas de medidores
  const _Barra(this.etiqueta, this.etiquetaLarga, this.valor);
}

class _PuntoEvolucion {
  final String etiqueta;
  final double valor;
  const _PuntoEvolucion(this.etiqueta, this.valor);
}

class _EstadisticasScreenState extends State<EstadisticasScreen> {
  int _filtroTemporal = 1; // 0: Semana, 1: Mes, 2: Año

  /// Fecha de referencia del periodo; null = el periodo del último registro.
  DateTime? _referencia;

  static final _f0 = NumberFormat('#,##0', 'es_CO');
  static final _f2 = NumberFormat('#,##0.00', 'es_CO');

  // ---------------------------------------------------------------------------
  // Periodos
  // ---------------------------------------------------------------------------
  DateTime _inicioPeriodo(DateTime ref) => switch (_filtroTemporal) {
    0 => DatosPlanta.inicioSemana(ref),
    1 => DatosPlanta.inicioMes(ref),
    _ => DatosPlanta.inicioAnio(ref),
  };

  DateTime _finPeriodo(DateTime inicio) => switch (_filtroTemporal) {
    0 => DateTime(inicio.year, inicio.month, inicio.day + 7),
    1 => DateTime(inicio.year, inicio.month + 1),
    _ => DateTime(inicio.year + 1),
  };

  DateTime _desplazar(DateTime ref, int pasos) => switch (_filtroTemporal) {
    0 => DateTime(ref.year, ref.month, ref.day + 7 * pasos),
    1 => DateTime(ref.year, ref.month + pasos, 1),
    _ => DateTime(ref.year + pasos),
  };

  String _etiquetaPeriodo(DateTime inicio) {
    switch (_filtroTemporal) {
      case 0:
        final fin = DateTime(inicio.year, inicio.month, inicio.day + 6);
        final mismoMes = fin.month == inicio.month;
        return '${DateFormat(mismoMes ? 'd' : 'd MMM', 'es_ES').format(inicio)} – '
            '${DateFormat('d MMM yyyy', 'es_ES').format(fin)}';
      case 1:
        return _capitalizar(DateFormat('MMMM yyyy', 'es_ES').format(inicio));
      default:
        return 'Año ${inicio.year}';
    }
  }

  static String _capitalizar(String t) => t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);

  List<_Barra> _barras(List<DiaPlanta> dias, DateTime inicio) {
    if (_filtroTemporal == 2) {
      return [
        for (var m = 1; m <= 12; m++)
          () {
            final ini = DateTime(inicio.year, m);
            final valor = DatosPlanta.suma(
              DatosPlanta.entre(dias, ini, DateTime(inicio.year, m + 1)).map((d) => d.consumoMacromedidor),
            );
            final nombre = _capitalizar(DateFormat('MMM', 'es_ES').format(ini)).replaceAll('.', '');
            return _Barra(nombre.substring(0, 1), _capitalizar(DateFormat('MMMM yyyy', 'es_ES').format(ini)), valor);
          }(),
      ];
    }
    final porFecha = {for (final d in dias) d.dia: d};
    final cantidad = _finPeriodo(inicio).difference(inicio).inHours ~/ 24;
    const nombres = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    return [
      for (var i = 0; i < cantidad; i++)
        () {
          final dia = DateTime(inicio.year, inicio.month, inicio.day + i);
          final etiqueta = _filtroTemporal == 0
              ? nombres[dia.weekday - 1]
              : (dia.day == 1 || dia.day % 5 == 0 ? '${dia.day}' : '');
          return _Barra(
            etiqueta,
            _capitalizar(DateFormat("EEEE d 'de' MMM", 'es_ES').format(dia)),
            porFecha[dia]?.consumoMacromedidor,
          );
        }(),
    ];
  }

  /// Gráfica inferior: caudal de entrada de cada análisis (Semana y Mes) o promedio por mes (Año).
  List<_PuntoEvolucion> _evolucion(List<DiaPlanta> dias, DateTime inicio) {
    if (_filtroTemporal == 2) {
      return [
        for (var m = 1; m <= 12; m++)
          if (DatosPlanta.promedio(
                DatosPlanta.entre(
                  dias,
                  DateTime(inicio.year, m),
                  DateTime(inicio.year, m + 1),
                ).map((d) => d.caudalEntrada),
              )
              case final v?)
            _PuntoEvolucion(_capitalizar(DateFormat('MMM', 'es_ES').format(DateTime(inicio.year, m))), v),
      ];
    }
    return [
      for (final d in DatosPlanta.entre(dias, inicio, _finPeriodo(inicio)))
        if (d.caudalEntrada case final v?) _PuntoEvolucion(DateFormat('d MMM', 'es_ES').format(d.dia), v),
    ];
  }

  /// Variación porcentual frente al periodo anterior.
  double? _variacion(double? actual, double? anterior) =>
      actual == null || anterior == null || anterior == 0 ? null : (actual - anterior) / anterior * 100;

  @override
  Widget build(BuildContext context) {
    final fisico = context.watch<FisicoquimicoProvider>();
    final medidores = context.watch<MedidoresProvider>();
    final dias = DatosPlanta.porDia(fisico.registros, medidores.jornadas);
    final ahora = DateTime.now();
    final inicio = _inicioPeriodo(_referencia ?? (dias.isEmpty ? ahora : dias.last.dia));
    final fin = _finPeriodo(inicio);
    final enPeriodo = DatosPlanta.entre(dias, inicio, fin);
    final inicioAnterior = _inicioPeriodo(_desplazar(inicio, -1));
    final enAnterior = DatosPlanta.entre(dias, inicioAnterior, inicio);

    final barras = _barras(dias, inicio);
    final conDatos = barras.where((b) => b.valor != null).toList();
    final consumo = DatosPlanta.suma(enPeriodo.map((d) => d.consumoMacromedidor));
    final consumoAnterior = DatosPlanta.suma(enAnterior.map((d) => d.consumoMacromedidor));
    final caudal = DatosPlanta.promedio(enPeriodo.expand((d) => d.calidad).map((r) => r.crudaCaudalEntrada));
    final caudalAnterior = DatosPlanta.promedio(enAnterior.expand((d) => d.calidad).map((r) => r.crudaCaudalEntrada));
    final analisis = enPeriodo.fold<int>(0, (s, d) => s + d.analisisConDatos.length);
    final conformes = enPeriodo.fold<int>(0, (s, d) => s + d.analisisConformes);

    final puedeAvanzar = !fin.isAfter(ahora);
    final nombreTotal = switch (_filtroTemporal) {
      0 => 'Consumo semana',
      1 => 'Consumo mes',
      _ => 'Consumo año',
    };
    final cargando = (fisico.cargando || medidores.cargando) && dias.isEmpty;

    return Scaffold(
      backgroundColor: AppColors.fondoGeneral,
      appBar: AppBar(
        backgroundColor: AppColors.fondoGeneral,
        elevation: 0,
        centerTitle: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Estadísticas',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textoPrincipal,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'Consumo, caudal y calidad · datos reales',
              style: TextStyle(fontSize: 11, color: AppColors.textoSecundario, fontWeight: FontWeight.w400),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.file_download_outlined, color: AppColors.azulMarino, size: 22),
            onPressed: () => context.push(AppRoutes.exportar),
            tooltip: 'Exportar Reportes',
          ),
        ],
      ),
      body: SafeArea(
        child: cargando
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                children: [
                  // Tabs temporales: Semana | Mes | Año
                  Container(
                    height: 38,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AppColors.bordes.withAlpha(140),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        for (final (i, texto) in const [(0, 'Semana'), (1, 'Mes'), (2, 'Año')])
                          _BotonPestanaTemporal(
                            texto: texto,
                            activo: _filtroTemporal == i,
                            alPulsar: () => setState(() {
                              _filtroTemporal = i;
                              _referencia = null;
                            }),
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Selector de periodo con flechas
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Periodo anterior',
                        icon: Icon(Icons.chevron_left_rounded, size: 22, color: AppColors.azulMarino),
                        onPressed: () => setState(() => _referencia = _desplazar(inicio, -1)),
                      ),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.blanco,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.bordes),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.calendar_today_outlined, size: 13, color: AppColors.azulPrimario),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  _etiquetaPeriodo(inicio),
                                  key: const Key('etiqueta_periodo'),
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textoPrincipal,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Periodo siguiente',
                        icon: Icon(
                          Icons.chevron_right_rounded,
                          size: 22,
                          color: puedeAvanzar ? AppColors.azulMarino : AppColors.bordes,
                        ),
                        onPressed: puedeAvanzar ? () => setState(() => _referencia = _desplazar(inicio, 1)) : null,
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: _MiniCardKpi(
                          clave: const Key('kpi_consumo'),
                          titulo: nombreTotal,
                          valor: consumo == null ? '—' : _f0.format(consumo),
                          unidad: 'm³',
                          variacion: _variacion(consumo, consumoAnterior),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MiniCardKpi(
                          clave: const Key('kpi_caudal'),
                          titulo: 'Caudal de entrada prom.',
                          valor: caudal == null ? '—' : _f2.format(caudal),
                          unidad: 'L/s',
                          variacion: _variacion(caudal, caudalAnterior),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),
                  _TarjetaCalidad(analisis: analisis, conformes: conformes),

                  const SizedBox(height: 16),

                  _construirGraficaBarrasTratamiento(barras, conDatos),

                  const SizedBox(height: 16),

                  _construirGraficaAreaEvolucion(_evolucion(dias, inicio)),

                  const SizedBox(height: 24),
                ],
              ),
      ),
    );
  }

  Widget _construirGraficaBarrasTratamiento(List<_Barra> barras, List<_Barra> conDatos) {
    final indiceMax = conDatos.isEmpty ? -1 : barras.indexOf(conDatos.reduce((a, b) => a.valor! >= b.valor! ? a : b));
    final promedio = conDatos.isEmpty ? 0.0 : conDatos.fold(0.0, (s, b) => s + b.valor!) / conDatos.length;
    final maxY = conDatos.isEmpty ? 1.0 : conDatos.map((b) => b.valor!).reduce(math.max) * 1.15;
    final anchoBarra = barras.length > 20 ? 6.0 : (barras.length > 10 ? 9.0 : 16.0);
    final porMes = _filtroTemporal == 2;

    final String nota;
    if (conDatos.isEmpty) {
      nota = 'No hay lecturas de medidores en este periodo. Use las flechas para ver otros periodos.';
    } else {
      final mayor = barras[indiceMax];
      final cuando = porMes
          ? 'El mes de mayor consumo fue ${mayor.etiquetaLarga.toLowerCase()}'
          : 'El mayor consumo se registró el ${mayor.etiquetaLarga.toLowerCase()}';
      nota =
          '$cuando (${_f0.format(mayor.valor)} m³). ${conDatos.length} ${porMes ? 'meses' : 'días'} con lecturas; '
          'cada lectura suma el consumo desde la anterior.';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.blanco,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.bordes, width: 1),
        boxShadow: AppColors.sombraSuave,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  porMes ? 'Consumo por mes' : 'Consumo por día',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textoPrincipal),
                ),
              ),
              if (conDatos.isNotEmpty)
                Row(
                  children: [
                    Container(width: 12, height: 2, color: AppColors.turquesa),
                    const SizedBox(width: 4),
                    Text(
                      'Prom. ${_f0.format(promedio)}',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.turquesa),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Macromedidor (lectura de medidores) · m³',
            style: TextStyle(fontSize: 11, color: AppColors.textoSecundario),
          ),
          const SizedBox(height: 16),

          SizedBox(
            height: 170,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxY,
                minY: 0,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => AppColors.azulMarino,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                      '${barras[group.x].etiquetaLarga}\n${barras[group.x].valor == null ? 'Sin lectura' : '${_f2.format(rod.toY)} m³'}',
                      const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    if (conDatos.isNotEmpty)
                      HorizontalLine(y: promedio, color: AppColors.turquesa, strokeWidth: 1.5, dashArray: [4, 4]),
                  ],
                ),
                titlesData: FlTitlesData(
                  show: true,
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      getTitlesWidget: (value, meta) {
                        if (value == meta.max) return const SizedBox.shrink();
                        final texto = value >= 1000 ? '${_f0.format(value / 1000)}k' : _f0.format(value);
                        return Text(texto, style: TextStyle(fontSize: 9, color: AppColors.textoSecundario));
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      getTitlesWidget: (value, meta) {
                        final i = value.toInt();
                        final destacado = i == indiceMax;
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            barras[i].etiqueta,
                            style: TextStyle(
                              fontSize: barras.length > 10 ? 9 : 11,
                              fontWeight: destacado ? FontWeight.w700 : FontWeight.w500,
                              color: destacado ? AppColors.azulMarino : AppColors.textoSecundario,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (val) => FlLine(color: AppColors.bordes, strokeWidth: 0.8),
                ),
                borderData: FlBorderData(show: false),
                barGroups: [
                  for (var i = 0; i < barras.length; i++)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: barras[i].valor ?? 0,
                          color: i == indiceMax ? AppColors.azulMarino : AppColors.azulPrimario,
                          width: anchoBarra,
                          borderRadius: BorderRadius.vertical(top: Radius.circular(anchoBarra > 8 ? 5 : 2)),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: AppColors.informacionFondo, borderRadius: BorderRadius.circular(10)),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 15, color: AppColors.informacion),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    nota,
                    key: const Key('nota_consumo'),
                    style: TextStyle(fontSize: 11, color: AppColors.informacion, height: 1.3),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirGraficaAreaEvolucion(List<_PuntoEvolucion> puntos) {
    const titulo = 'Caudal de entrada (DO-F-070)';
    final subtitulo = _filtroTemporal == 2 ? 'Promedio por mes · L/s' : 'Cada análisis del periodo · L/s';
    const unidad = 'L/s';
    String fmt(double v) => _f2.format(v);
    String fmtRef(double v) => NumberFormat('0.###', 'es_CO').format(v);
    final referencia = 'Rango de entrada ${fmtRef(ValidadorRangos.caudalEntradaMin)}–'
        '${fmtRef(ValidadorRangos.caudalEntradaMax)} L/s · promedio tratado '
        '${fmtRef(ValidadorRangos.caudalTratadoPromedio)} L/s';

    if (puntos.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.blanco,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.bordes, width: 1),
        ),
        child: Text(
          'No hay análisis DO-F-070 con caudal de entrada en este periodo.',
          style: TextStyle(fontSize: 12, color: AppColors.textoSecundario),
        ),
      );
    }
    final valores = puntos.map((p) => p.valor).toList();
    final minimo = valores.reduce(math.min);
    final maximo = valores.reduce(math.max);
    final promedio = valores.reduce((a, b) => a + b) / valores.length;
    final margen = math.max((maximo - minimo) * 0.25, maximo * 0.02);
    final paso = puntos.length > 8 ? (puntos.length / 4).ceil() : 1;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.blanco,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.bordes, width: 1),
        boxShadow: AppColors.sombraSuave,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textoPrincipal),
          ),
          const SizedBox(height: 2),
          Text(subtitulo, style: TextStyle(fontSize: 11, color: AppColors.textoSecundario)),
          Text(referencia, style: TextStyle(fontSize: 11, color: AppColors.textoSecundario)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _ItemEvolucion(label: 'Mínimo', valor: '${fmt(minimo)} $unidad'),
              _ItemEvolucion(label: 'Promedio', valor: '${fmt(promedio)} $unidad'),
              _ItemEvolucion(label: 'Máximo', valor: '${fmt(maximo)} $unidad'),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 130,
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: false),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => AppColors.azulMarino,
                    getTooltipItems: (spots) => [
                      for (final s in spots)
                        LineTooltipItem(
                          '${puntos[s.x.toInt()].etiqueta}\n${fmt(s.y)} $unidad',
                          const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                ),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 20,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final i = value.toInt();
                        if (i % paso != 0 && i != puntos.length - 1) {
                          return const SizedBox.shrink();
                        }
                        if (i != puntos.length - 1 && puntos.length - 1 - i < paso / 2) {
                          return const SizedBox.shrink();
                        }
                        return Text(
                          puntos[i].etiqueta,
                          style: TextStyle(fontSize: 9, color: AppColors.textoSecundario),
                        );
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                minX: 0,
                maxX: math.max(1, puntos.length - 1).toDouble(),
                minY: minimo - margen,
                maxY: maximo + margen,
                lineBarsData: [
                  LineChartBarData(
                    spots: [for (var i = 0; i < puntos.length; i++) FlSpot(i.toDouble(), puntos[i].valor)],
                    isCurved: true,
                    curveSmoothness: 0.3,
                    preventCurveOverShooting: true,
                    color: AppColors.azulPrimario,
                    barWidth: 2,
                    dotData: FlDotData(show: puntos.length <= 8),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [AppColors.azulPrimario.withAlpha(50), AppColors.azulPrimario.withAlpha(0)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BotonPestanaTemporal extends StatelessWidget {
  final String texto;
  final bool activo;
  final VoidCallback alPulsar;

  const _BotonPestanaTemporal({required this.texto, required this.activo, required this.alPulsar});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: alPulsar,
        child: Container(
          decoration: BoxDecoration(
            color: activo ? AppColors.azulMarino : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            texto,
            style: TextStyle(
              fontSize: 12,
              fontWeight: activo ? FontWeight.w700 : FontWeight.w500,
              color: activo ? AppColors.blanco : AppColors.textoSecundario,
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniCardKpi extends StatelessWidget {
  final String titulo;
  final String valor;
  final String unidad;

  /// Variación porcentual frente al periodo anterior; null si no hay con qué comparar.
  final double? variacion;

  final Key? clave;

  const _MiniCardKpi({
    this.clave,
    required this.titulo,
    required this.valor,
    required this.unidad,
    required this.variacion,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.blanco,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bordes),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: TextStyle(fontSize: 11, color: AppColors.textoSecundario),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  valor,
                  key: clave,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textoPrincipal),
                ),
                const SizedBox(width: 2),
                Text(unidad, style: TextStyle(fontSize: 10, color: AppColors.textoSecundario)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            variacion == null
                ? 'Sin comparación'
                : '${variacion! >= 0 ? '+' : ''}${NumberFormat('#,##0.0', 'es_CO').format(variacion)} %',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: variacion == null
                  ? AppColors.textoSecundario
                  : (variacion! >= 0 ? AppColors.exito : AppColors.critico),
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemEvolucion extends StatelessWidget {
  final String label;
  final String valor;

  const _ItemEvolucion({required this.label, required this.valor});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 10, color: AppColors.textoSecundario)),
        Text(
          valor,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textoPrincipal),
        ),
      ],
    );
  }
}

/// Cumplimiento de la calidad del agua tratada en el periodo (análisis DO-F-070).
class _TarjetaCalidad extends StatelessWidget {
  final int analisis;
  final int conformes;

  const _TarjetaCalidad({required this.analisis, required this.conformes});

  @override
  Widget build(BuildContext context) {
    final porcentaje = analisis == 0 ? null : conformes / analisis * 100;
    final color = porcentaje == null
        ? AppColors.textoSecundario
        : (porcentaje >= 95 ? AppColors.exito : (porcentaje >= 80 ? AppColors.advertencia : AppColors.critico));
    return Container(
      key: const Key('tarjeta_calidad'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.blanco,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bordes),
      ),
      child: Row(
        children: [
          Icon(Icons.verified_outlined, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              analisis == 0
                  ? 'Calidad del agua tratada: sin análisis DO-F-070 en este periodo'
                  : 'Calidad del agua tratada: $conformes de $analisis análisis cumplen todos los parámetros',
              style: TextStyle(fontSize: 11, color: AppColors.textoPrincipal, height: 1.3),
            ),
          ),
          if (porcentaje != null)
            Text(
              '${porcentaje.round()} %',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color),
            ),
        ],
      ),
    );
  }
}
