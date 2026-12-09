import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../data/models/medidores_modelos.dart';
import '../../../domain/alertas/catalogo_parametros_alerta.dart';
import '../../../domain/calculations/indicadores_planta.dart';
import '../../../domain/calculations/resumen_inicio.dart';
import '../../../domain/validators/validador_rangos.dart';

final _num = NumberFormat('#,##0.0#', 'es_CO');
final _num2 = NumberFormat('#,##0.00', 'es_CO');
final _num3 = NumberFormat('#,##0.0##', 'es_CO');
final _fecha = DateFormat('dd/MM/yyyy');

String _cuando(DateTime fecha, String hora) => '${_fecha.format(fecha)} · $hora';

/// Marco común de las tarjetas del Inicio.
class TarjetaInicio extends StatelessWidget {
  final String titulo;
  final IconData icono;
  final Color? colorIcono;
  final Widget child;
  final VoidCallback? alPulsar;
  final Widget? accion;

  const TarjetaInicio({
    super.key,
    required this.titulo,
    required this.icono,
    required this.child,
    this.colorIcono,
    this.alPulsar,
    this.accion,
  });

  @override
  Widget build(BuildContext context) {
    final colorIcono = this.colorIcono ?? AppColors.azulPrimario;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.blanco,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.bordes),
        boxShadow: AppColors.sombraSuave,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: alPulsar,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icono, size: 18, color: colorIcono),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        titulo,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textoPrincipal,
                        ),
                      ),
                    ),
                    ?accion,
                    if (alPulsar != null && accion == null)
                      Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textoSecundario),
                  ],
                ),
                const SizedBox(height: 12),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Estado vacío: "Aún no hay registros · Registrar ahora".
class EstadoVacioInicio extends StatelessWidget {
  final VoidCallback? alRegistrar;
  final String texto;

  const EstadoVacioInicio({super.key, this.alRegistrar, this.texto = 'Aún no hay registros'});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.inbox_outlined, size: 18, color: AppColors.textoSecundario),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            texto,
            style: TextStyle(fontSize: 12, color: AppColors.textoSecundario),
          ),
        ),
        if (alRegistrar != null) ...[
          Text(' · ', style: TextStyle(fontSize: 12, color: AppColors.textoSecundario)),
          InkWell(
            onTap: alRegistrar,
            child: Text(
              'Registrar ahora',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.azulPrimario),
            ),
          ),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String texto;
  final Color color;
  final Color fondo;

  const _Chip(this.texto, this.color, this.fondo);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(12)),
      child: Text(texto, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

// -----------------------------------------------------------------------------
// 1. Pendientes de hoy
// -----------------------------------------------------------------------------
class TarjetaPendientesHoy extends StatelessWidget {
  final Map<FormatoDiario, bool> estado;
  final void Function(FormatoDiario formato)? alAbrirFormulario;

  const TarjetaPendientesHoy({super.key, required this.estado, this.alAbrirFormulario});

  static const _nombres = {
    FormatoDiario.fisicoquimico: ('DO-F-070 · Análisis fisicoquímico', Icons.science_outlined),
    FormatoDiario.medidores: ('Medidores · Balance de agua', Icons.speed_outlined),
    FormatoDiario.aforo: ('Aforo · Quebrada La Seca', Icons.water_outlined),
  };

  @override
  Widget build(BuildContext context) {
    final hechos = estado.values.where((v) => v).length;
    return TarjetaInicio(
      titulo: 'Pendientes de hoy',
      icono: Icons.checklist_rounded,
      accion: Text(
        '$hechos de ${estado.length}',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textoSecundario),
      ),
      child: Column(
        children: [
          for (final f in FormatoDiario.values)
            _FilaPendiente(
              key: Key('pendiente_${f.name}'),
              nombre: _nombres[f]!.$1,
              icono: _nombres[f]!.$2,
              hecho: estado[f] ?? false,
              alPulsar: (estado[f] ?? false) || alAbrirFormulario == null ? null : () => alAbrirFormulario!(f),
            ),
        ],
      ),
    );
  }
}

class _FilaPendiente extends StatelessWidget {
  final String nombre;
  final IconData icono;
  final bool hecho;
  final VoidCallback? alPulsar;

  const _FilaPendiente({super.key, required this.nombre, required this.icono, required this.hecho, this.alPulsar});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: alPulsar,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Icon(icono, size: 18, color: AppColors.textoSecundario),
            const SizedBox(width: 10),
            Expanded(
              child: Text(nombre, style: TextStyle(fontSize: 13, color: AppColors.textoPrincipal)),
            ),
            if (hecho)
              Icon(Icons.check_circle_rounded, size: 20, color: AppColors.exito)
            else ...[
              _Chip('Pendiente', AppColors.advertencia, AppColors.advertenciaFondo),
              if (alPulsar != null)
                Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textoSecundario),
            ],
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 2. Calidad del agua tratada
// -----------------------------------------------------------------------------
class TarjetaCalidadAgua extends StatelessWidget {
  final CalidadAguaTratada? calidad;
  final VoidCallback? alRegistrar;
  final VoidCallback? alVerDetalle;

  const TarjetaCalidadAgua({super.key, required this.calidad, this.alRegistrar, this.alVerDetalle});

  @override
  Widget build(BuildContext context) {
    final c = calidad;
    return TarjetaInicio(
      titulo: 'Calidad del agua tratada',
      icono: Icons.water_drop_outlined,
      alPulsar: c == null ? null : alVerDetalle,
      accion: c == null
          ? null
          : (c.conforme
              ? _Chip('Conforme', AppColors.exito, AppColors.exitoFondo)
              : _Chip('Fuera de rango', AppColors.critico, AppColors.criticoFondo)),
      child: c == null
          ? EstadoVacioInicio(alRegistrar: alRegistrar)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: _ValorParametro('Cloro residual', c.cloro, 'mg/L')),
                    Expanded(child: _ValorParametro('pH', c.ph, '')),
                    Expanded(child: _ValorParametro('Turbidez', c.turbidez, 'NTU')),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'DO-F-070 · ${_cuando(c.registro.fecha, c.registro.hora)} · ${c.registro.responsableNombre}',
                  style: TextStyle(fontSize: 11, color: AppColors.textoSecundario),
                ),
              ],
            ),
    );
  }
}

class _ValorParametro extends StatelessWidget {
  final String nombre;
  final EvaluacionRango evaluacion;
  final String unidad;

  const _ValorParametro(this.nombre, this.evaluacion, this.unidad);

  @override
  Widget build(BuildContext context) {
    final v = evaluacion.valor;
    final color = v == null
        ? AppColors.textoSecundario
        : (evaluacion.cumple ? AppColors.textoPrincipal : AppColors.critico);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(nombre, style: TextStyle(fontSize: 11, color: AppColors.textoSecundario)),
        const SizedBox(height: 2),
        Text.rich(
          TextSpan(
            text: v == null ? '—' : _num.format(v),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: color),
            children: [
              if (v != null && unidad.isNotEmpty)
                TextSpan(
                  text: ' $unidad',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: AppColors.textoSecundario),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// 3. Tendencia de cloro residual
// -----------------------------------------------------------------------------
class TarjetaTendenciaCloro extends StatelessWidget {
  final List<({DateTime momento, double valor})> puntos;
  final VoidCallback? alRegistrar;

  const TarjetaTendenciaCloro({super.key, required this.puntos, this.alRegistrar});

  @override
  Widget build(BuildContext context) {
    final min = ValidadorRangos.cloroMin;
    final max = ValidadorRangos.cloroMax;
    return TarjetaInicio(
      titulo: 'Tendencia de cloro residual',
      icono: Icons.show_chart_rounded,
      child: puntos.isEmpty
          ? EstadoVacioInicio(alRegistrar: alRegistrar)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Últimos ${puntos.length} registros DO-F-070 · banda permitida ${_num.format(min)}–${_num.format(max)} mg/L',
                  style: TextStyle(fontSize: 11, color: AppColors.textoSecundario),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 110,
                  child: GraficaTendenciaBanda(puntos: puntos, minBanda: min, maxBanda: max, unidad: 'mg/L'),
                ),
              ],
            ),
    );
  }
}

/// Gráfica de línea con la banda permitida sombreada. La usan la tendencia de cloro y las
/// tendencias de caudal de la quebrada, turbidez filtrada y pH.
class GraficaTendenciaBanda extends StatelessWidget {
  final List<({DateTime momento, double valor})> puntos;
  final double minBanda;
  final double maxBanda;
  final String unidad;
  final String formatoFecha;

  /// Ajusta el eje Y a los datos cuando la banda es mucho más alta que ellos
  /// (caudal de la quebrada: 8–24 L/s frente a un rango de 10–140 L/s).
  final bool ajustarAlDato;

  const GraficaTendenciaBanda({
    super.key,
    required this.puntos,
    required this.minBanda,
    required this.maxBanda,
    required this.unidad,
    this.formatoFecha = 'dd/MM',
    this.ajustarAlDato = false,
  });

  @override
  Widget build(BuildContext context) {
    if (puntos.isEmpty) return const SizedBox.shrink();
    final min = minBanda;
    final max = maxBanda;
    final valores = puntos.map((p) => p.valor);
    final bajo = math.min(0.0, valores.reduce(math.min));
    final alto = ajustarAlDato
        ? math.max(valores.reduce(math.max), min) * 1.25
        : math.max(max, valores.reduce(math.max)) * 1.15;
    final paso = math.max(1, (puntos.length / 6).ceil());
    final sufijo = unidad.isEmpty ? '' : ' $unidad';
    bool fuera(double v) => v < min || v > max;
    return LineChart(
      LineChartData(
        minX: 0,
        maxX: math.max(1, puntos.length - 1).toDouble(),
        minY: bajo,
        maxY: alto,
        clipData: ajustarAlDato ? const FlClipData.all() : const FlClipData.none(),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        rangeAnnotations: RangeAnnotations(
          horizontalRangeAnnotations: [
            HorizontalRangeAnnotation(y1: min, y2: math.min(max, alto), color: AppColors.exito.withAlpha(30)),
          ],
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (v, meta) => (v == meta.min || v == meta.max)
                  ? const SizedBox.shrink()
                  : Text(_num.format(v), style: TextStyle(fontSize: 9, color: AppColors.textoSecundario)),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              reservedSize: 18,
              getTitlesWidget: (v, meta) {
                final i = v.toInt();
                if (i < 0 || i >= puntos.length || v != i.toDouble() || i % paso != 0) return const SizedBox.shrink();
                return Text(
                  DateFormat(formatoFecha).format(puntos[i].momento),
                  style: TextStyle(fontSize: 9, color: AppColors.textoSecundario),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => AppColors.azulMarino,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${DateFormat('dd/MM/yy HH:mm').format(puntos[s.x.toInt()].momento)}\n${_num.format(s.y)}$sufijo',
                  const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [for (var i = 0; i < puntos.length; i++) FlSpot(i.toDouble(), puntos[i].valor)],
            color: AppColors.azulPrimario,
            barWidth: 2.2,
            isCurved: false,
            dotData: FlDotData(
              getDotPainter: (spot, _, _, _) => FlDotCirclePainter(
                radius: 3.5,
                color: fuera(spot.y) ? AppColors.critico : AppColors.azulPrimario,
                strokeWidth: 1.5,
                strokeColor: AppColors.blanco,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 3b. Tendencias: caudal de la quebrada, turbidez filtrada y pH
// -----------------------------------------------------------------------------
enum SerieTendencia { caudalQuebrada, turbidezFiltrada, ph }

class TarjetaTendencias extends StatefulWidget {
  final List<({DateTime momento, double valor})> caudalQuebrada;
  final List<({DateTime momento, double valor})> turbidezFiltrada;
  final List<({DateTime momento, double valor})> ph;

  const TarjetaTendencias({
    super.key,
    required this.caudalQuebrada,
    required this.turbidezFiltrada,
    required this.ph,
  });

  @override
  State<TarjetaTendencias> createState() => _TarjetaTendenciasState();
}

class _TarjetaTendenciasState extends State<TarjetaTendencias> {
  SerieTendencia _serie = SerieTendencia.caudalQuebrada;

  static const _nombres = {
    SerieTendencia.caudalQuebrada: 'Caudal quebrada',
    SerieTendencia.turbidezFiltrada: 'Turbidez filtrada',
    SerieTendencia.ph: 'pH',
  };

  @override
  Widget build(BuildContext context) {
    final (puntos, min, max, unidad, descripcion, formato, ajustar) = switch (_serie) {
      SerieTendencia.caudalQuebrada => (
          widget.caudalQuebrada,
          CatalogoParametrosAlerta.caudalFuenteMinLS,
          CatalogoParametrosAlerta.caudalFuenteMaxLS,
          'L/s',
          'Historial de ${widget.caudalQuebrada.length} aforos',
          'MM/yy',
          true,
        ),
      SerieTendencia.turbidezFiltrada => (
          widget.turbidezFiltrada,
          0.0,
          ValidadorRangos.turbidezTratadaMax,
          'NTU',
          'Últimos ${widget.turbidezFiltrada.length} registros DO-F-070 · agua filtrada',
          'dd/MM',
          false,
        ),
      SerieTendencia.ph => (
          widget.ph,
          ValidadorRangos.phTratadaMin,
          ValidadorRangos.phTratadaMax,
          '',
          'Últimos ${widget.ph.length} registros DO-F-070 · agua tratada',
          'dd/MM',
          false,
        ),
    };
    final sufijo = unidad.isEmpty ? '' : ' $unidad';
    return TarjetaInicio(
      key: const Key('tarjeta_tendencias'),
      titulo: 'Tendencias',
      icono: Icons.insights_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in SerieTendencia.values)
                ChoiceChip(
                  key: Key('serie_${s.name}'),
                  label: Text(_nombres[s]!, style: const TextStyle(fontSize: 11)),
                  selected: _serie == s,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _serie = s),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (puntos.isEmpty)
            const EstadoVacioInicio(texto: 'Aún no hay datos para esta tendencia')
          else ...[
            Text(
              '$descripcion · banda permitida ${_num.format(min)}–${_num.format(max)}$sufijo',
              style: TextStyle(fontSize: 11, color: AppColors.textoSecundario),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 120,
              child: GraficaTendenciaBanda(
                key: ValueKey(_serie),
                puntos: puntos,
                minBanda: min,
                maxBanda: max,
                unidad: unidad,
                formatoFecha: formato,
                ajustarAlDato: ajustar,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 4. Caudal de la Quebrada La Seca
// -----------------------------------------------------------------------------
class TarjetaCaudalQuebrada extends StatelessWidget {
  final CaudalQuebrada? caudal;
  final VoidCallback? alRegistrar;
  final VoidCallback? alVerDetalle;

  const TarjetaCaudalQuebrada({super.key, required this.caudal, this.alRegistrar, this.alVerDetalle});

  @override
  Widget build(BuildContext context) {
    final c = caudal;
    final estado = c == null ? null : IndicadoresPlanta.estadoCaudalQuebrada(c.ultimo.caudalLS);
    return TarjetaInicio(
      titulo: 'Caudal de la Quebrada La Seca',
      icono: Icons.waves_rounded,
      colorIcono: estado == EstadoRangoCaudal.bajoRango ? AppColors.advertencia : AppColors.turquesa,
      alPulsar: c == null ? null : alVerDetalle,
      accion: switch (estado) {
        EstadoRangoCaudal.bajoRango => _Chip('Bajo rango', AppColors.advertencia, AppColors.advertenciaFondo),
        EstadoRangoCaudal.sobreRango => _Chip('Sobre rango', AppColors.advertencia, AppColors.advertenciaFondo),
        _ => null,
      },
      child: c == null
          ? EstadoVacioInicio(alRegistrar: alRegistrar)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      _num2.format(c.ultimo.caudalLS),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: estado == EstadoRangoCaudal.enRango ? AppColors.textoPrincipal : AppColors.advertencia,
                      ),
                    ),
                    Text(' L/s', style: TextStyle(fontSize: 12, color: AppColors.textoSecundario)),
                    const SizedBox(width: 12),
                    if (c.diferenciaLS != null) _Variacion(c.diferenciaLS!),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Último aforo · ${_cuando(c.ultimo.fecha, c.ultimo.hora)}'
                  '${c.anterior == null ? ' · primer aforo registrado' : ' · frente al aforo anterior'}',
                  style: TextStyle(fontSize: 11, color: AppColors.textoSecundario),
                ),
              ],
            ),
    );
  }
}

class _Variacion extends StatelessWidget {
  final double diferencia;
  const _Variacion(this.diferencia);

  @override
  Widget build(BuildContext context) {
    final sube = diferencia > 0;
    final igual = diferencia.abs() < 0.005;
    final icono = igual ? Icons.remove_rounded : (sube ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded);
    final texto = igual ? 'Sin cambio' : '${sube ? '+' : '−'}${_num2.format(diferencia.abs())} L/s';
    return Row(
      key: const Key('variacion_caudal'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 14, color: AppColors.azulMarino),
        const SizedBox(width: 2),
        Text(texto, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.azulMarino)),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// 4b. Caudal de entrada a la PTAP
// -----------------------------------------------------------------------------
class TarjetaCaudalEntrada extends StatelessWidget {
  final ResumenCaudalEntrada? resumen;

  /// Caudal de la quebrada (último aforo) para el % captado; null si no hay aforos.
  final double? caudalQuebradaLS;
  final VoidCallback? alRegistrar;
  final VoidCallback? alVerDetalle;

  const TarjetaCaudalEntrada({
    super.key,
    required this.resumen,
    required this.caudalQuebradaLS,
    this.alRegistrar,
    this.alVerDetalle,
  });

  @override
  Widget build(BuildContext context) {
    final r = resumen;
    return TarjetaInicio(
      key: const Key('tarjeta_caudal_entrada'),
      titulo: 'Caudal de entrada a la PTAP',
      icono: Icons.input_rounded,
      alPulsar: r == null ? null : alVerDetalle,
      child: r == null
          ? EstadoVacioInicio(alRegistrar: alRegistrar, texto: 'Aún no hay caudal de entrada en el DO-F-070')
          : _contenido(r),
    );
  }

  Widget _contenido(ResumenCaudalEntrada r) {
    final pct = IndicadoresPlanta.porcentajeCaptado(caudalEntradaLS: r.ultimoLS, caudalQuebradaLS: caudalQuebradaLS);
    final captado = IndicadoresPlanta.volumenCaptadoM3(caudalLS: r.ultimoLS, horas: r.horasOperacion);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              _num3.format(r.ultimoLS),
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.textoPrincipal),
            ),
            Text(' L/s', style: TextStyle(fontSize: 12, color: AppColors.textoSecundario)),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                '≈ ${_num.format(captado)} m³ en ${_num.format(r.horasOperacion)} h',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.azulMarino),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _Dato('Promedio', '${_num3.format(r.promedioLS)} L/s')),
            Expanded(child: _Dato('Mínimo', '${_num3.format(r.minimoLS)} L/s')),
            Expanded(child: _Dato('Máximo', '${_num3.format(r.maximoLS)} L/s')),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                '% de la quebrada que se capta',
                style: TextStyle(fontSize: 11, color: AppColors.textoSecundario),
              ),
            ),
            Text(
              pct == null ? 'N/D' : '${_num.format(pct)} %',
              key: const Key('porcentaje_captado'),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textoPrincipal),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: pct == null ? 0 : (pct / 100).clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: AppColors.azulClaro,
            valueColor: AlwaysStoppedAnimation(AppColors.azulPrimario),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'DO-F-070 · ${_cuando(r.ultimoRegistro.fecha, r.ultimoRegistro.hora)} · ${r.cantidad} registros'
          '${caudalQuebradaLS == null ? ' · sin aforo de la quebrada' : ' · quebrada ${_num2.format(caudalQuebradaLS)} L/s'}',
          style: TextStyle(fontSize: 11, color: AppColors.textoSecundario),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// 4c. Eficiencia de la planta
// -----------------------------------------------------------------------------
class TarjetaEficienciaPlanta extends StatelessWidget {
  final EficienciaPlanta? eficiencia;
  final VoidCallback? alRegistrar;
  final VoidCallback? alVerDetalle;

  const TarjetaEficienciaPlanta({super.key, required this.eficiencia, this.alRegistrar, this.alVerDetalle});

  @override
  Widget build(BuildContext context) {
    final e = eficiencia;
    return TarjetaInicio(
      key: const Key('tarjeta_eficiencia'),
      titulo: 'Eficiencia de la planta',
      icono: Icons.filter_alt_outlined,
      colorIcono: AppColors.turquesa,
      alPulsar: e == null ? null : alVerDetalle,
      child: e == null
          ? EstadoVacioInicio(alRegistrar: alRegistrar)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _Dato(
                        'Remoción de turbidez',
                        e.remocionTurbidezPct == null ? 'N/D' : '${_num.format(e.remocionTurbidezPct!)} %',
                      ),
                    ),
                    Expanded(
                      child: _Dato(
                        'Dosis de coagulante',
                        e.dosisCoagulanteMgL == null ? '—' : '${_num3.format(e.dosisCoagulanteMgL!)} mg/L',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Turbidez cruda ${e.turbidezCruda == null ? '—' : '${_num.format(e.turbidezCruda!)} NTU'}'
                  ' → filtrada ${e.turbidezFiltrada == null ? '—' : '${_num.format(e.turbidezFiltrada!)} NTU'}',
                  style: TextStyle(fontSize: 12, color: AppColors.textoPrincipal),
                ),
                const SizedBox(height: 6),
                Text(
                  'DO-F-070 · ${_cuando(e.registro.fecha, e.registro.hora)}'
                  '${e.dosisCoagulanteMgL == null && (e.registro.crudaDosisCoagulante ?? '').trim().isNotEmpty ? ' · dosis anotada como "${e.registro.crudaDosisCoagulante!.trim()}"' : ''}',
                  style: TextStyle(fontSize: 11, color: AppColors.textoSecundario),
                ),
              ],
            ),
    );
  }
}

// -----------------------------------------------------------------------------
// 5. Pérdidas de agua
// -----------------------------------------------------------------------------
class TarjetaPerdidasAgua extends StatelessWidget {
  final JornadaMedidores? jornada;
  final VoidCallback? alRegistrar;
  final VoidCallback? alVerDetalle;

  const TarjetaPerdidasAgua({super.key, required this.jornada, this.alRegistrar, this.alVerDetalle});

  @override
  Widget build(BuildContext context) {
    final j = jornada;
    final elevada = j != null && ResumenInicio.perdidaElevada(j);
    final colorPerdida = elevada ? AppColors.advertencia : AppColors.textoPrincipal;
    return TarjetaInicio(
      titulo: 'Pérdidas de agua',
      icono: Icons.water_damage_outlined,
      colorIcono: elevada ? AppColors.advertencia : AppColors.azulPrimario,
      alPulsar: j == null ? null : alVerDetalle,
      accion: elevada ? _Chip('Pérdida elevada', AppColors.advertencia, AppColors.advertenciaFondo) : null,
      child: j == null
          ? EstadoVacioInicio(alRegistrar: alRegistrar)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: _Dato('Macromedidor', '${_num2.format(j.consumoMacromedidor)} m³')),
                    Expanded(
                      child: _Dato(
                        'No registrada',
                        '${_num2.format(IndicadoresPlanta.positivo(j.aguaNoRegistrada))} m³',
                        color: colorPerdida,
                      ),
                    ),
                    Expanded(
                      child: _Dato(
                        'Pérdida',
                        '${_num.format(IndicadoresPlanta.positivo(j.porcentajePerdida))} %',
                        color: colorPerdida,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Última jornada · ${_cuando(j.fecha, j.hora)}'
                  '${elevada ? ' · supera ${_num.format(ResumenInicio.perdidaElevadaM3)} m³' : ''}',
                  style: TextStyle(fontSize: 11, color: AppColors.textoSecundario),
                ),
              ],
            ),
    );
  }
}

class _Dato extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final Color? color;

  const _Dato(this.etiqueta, this.valor, {this.color});

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? AppColors.textoPrincipal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(etiqueta, style: TextStyle(fontSize: 11, color: AppColors.textoSecundario)),
        const SizedBox(height: 2),
        Text(valor, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color)),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// 6. Alertas activas
// -----------------------------------------------------------------------------
class TarjetaAlertasActivas extends StatelessWidget {
  final ResumenAlertas resumen;
  final VoidCallback? alPulsar;

  const TarjetaAlertasActivas({super.key, required this.resumen, this.alPulsar});

  @override
  Widget build(BuildContext context) {
    final reciente = resumen.masReciente;
    return TarjetaInicio(
      key: const Key('tarjeta_alertas_activas'),
      titulo: 'Alertas activas',
      icono: Icons.notifications_active_outlined,
      colorIcono: resumen.criticas > 0 ? AppColors.critico : AppColors.azulPrimario,
      alPulsar: alPulsar,
      child: resumen.total == 0
          ? const EstadoVacioInicio(texto: 'No hay alertas activas')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _Contador(resumen.criticas, 'Críticas', AppColors.critico),
                    _Contador(resumen.advertencias, 'Advertencias', AppColors.advertencia),
                    _Contador(resumen.informativas, 'Informativas', AppColors.informacion),
                  ],
                ),
                if (reciente != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Más reciente: ${reciente.titulo}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textoPrincipal),
                  ),
                ],
              ],
            ),
    );
  }
}

class _Contador extends StatelessWidget {
  final int cantidad;
  final String etiqueta;
  final Color color;

  const _Contador(this.cantidad, this.etiqueta, this.color);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$cantidad',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: cantidad > 0 ? color : AppColors.textoSecundario,
            ),
          ),
          Text(etiqueta, style: TextStyle(fontSize: 11, color: AppColors.textoSecundario)),
        ],
      ),
    );
  }
}
