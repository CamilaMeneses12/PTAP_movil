import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/routes/app_routes.dart';
import '../../../data/models/registro_fisicoquimico.dart';
import '../../../domain/calculations/indicadores_planta.dart';
import '../../../domain/calculations/resumen_inicio.dart';
import '../../../domain/validators/validador_rangos.dart';
import '../../flow/providers/caudal_provider.dart';
import '../../physicochemical/providers/fisicoquimico_provider.dart';
import '../widgets/tarjetas_inicio.dart';

final _num = NumberFormat('#,##0.0#', 'es_CO');
final _num3 = NumberFormat('#,##0.0##', 'es_CO');
final _fecha = DateFormat('dd/MM/yyyy');

/// Marco común de las dos pantallas de detalle.
class _PantallaDetalle extends StatelessWidget {
  final String titulo;
  final List<Widget> children;

  const _PantallaDetalle({required this.titulo, required this.children});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondoGeneral,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppColors.textoPrincipal),
          onPressed: () => context.pop(),
        ),
        title: Text(titulo),
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: children),
    );
  }
}

/// Fila de un registro DO-F-070: fecha, detalle y valor; al tocarla abre el DO-F-070.
class _FilaRegistro extends StatelessWidget {
  final RegistroFisicoquimico registro;
  final String detalle;
  final String valor;
  final String? etiqueta;

  const _FilaRegistro({required this.registro, required this.detalle, required this.valor, this.etiqueta});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => context.push(AppRoutes.fisicoquimicoDetalle, extra: registro),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_fecha.format(registro.fecha)} · ${registro.hora}',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textoPrincipal),
                  ),
                  const SizedBox(height: 2),
                  Text(detalle, style: TextStyle(fontSize: 11, color: AppColors.textoSecundario)),
                ],
              ),
            ),
            if (etiqueta != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.advertenciaFondo,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  etiqueta!,
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.advertencia),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Text(
              valor,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textoPrincipal),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textoSecundario),
          ],
        ),
      ),
    );
  }
}

/// Detalle de la tarjeta "Caudal de entrada a la PTAP": resumen, tendencia y registros.
class DetalleCaudalEntradaScreen extends StatelessWidget {
  const DetalleCaudalEntradaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final registros = context.watch<FisicoquimicoProvider>().registros;
    final quebrada = ResumenInicio.caudalQuebrada(context.watch<CaudalProvider>().aforos);
    final historial = IndicadoresPlanta.historialCaudalEntrada(registros);
    final tendencia = IndicadoresPlanta.tendenciaCaudalEntrada(registros);
    final min = ValidadorRangos.caudalEntradaMin;
    final max = ValidadorRangos.caudalEntradaMax;

    return _PantallaDetalle(
      titulo: 'Caudal de entrada',
      children: [
        TarjetaCaudalEntrada(
          resumen: IndicadoresPlanta.resumenCaudalEntrada(registros),
          caudalQuebradaLS: quebrada?.ultimo.caudalLS,
        ),
        TarjetaInicio(
          key: const Key('tendencia_caudal_entrada'),
          titulo: 'Tendencia del caudal de entrada',
          icono: Icons.show_chart_rounded,
          child: tendencia.isEmpty
              ? const EstadoVacioInicio(texto: 'Aún no hay caudal de entrada en el DO-F-070')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Últimos ${tendencia.length} registros DO-F-070 · rango de operación '
                      '${_num3.format(min)}–${_num3.format(max)} L/s',
                      style: TextStyle(fontSize: 11, color: AppColors.textoSecundario),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 130,
                      child: GraficaTendenciaBanda(puntos: tendencia, minBanda: min, maxBanda: max, unidad: 'L/s'),
                    ),
                  ],
                ),
        ),
        TarjetaInicio(
          key: const Key('registros_caudal_entrada'),
          titulo: 'Registros del caudal de entrada',
          icono: Icons.list_alt_rounded,
          child: historial.isEmpty
              ? const EstadoVacioInicio()
              : Column(
                  children: [
                    for (final r in historial)
                      _FilaRegistro(
                        registro: r,
                        detalle: '${_num.format(r.horasOperacion)} h de operación · ≈ '
                            '${_num.format(IndicadoresPlanta.volumenCaptadoM3(caudalLS: r.crudaCaudalEntrada!, horas: r.horasOperacion))} m³ captados',
                        valor: '${_num3.format(r.crudaCaudalEntrada!)} L/s',
                        etiqueta: IndicadoresPlanta.caudalEntradaAtipico(r.crudaCaudalEntrada) ? 'Atípico' : null,
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// Detalle de la tarjeta "Eficiencia de la planta": remoción de turbidez y dosis por registro.
class DetalleEficienciaScreen extends StatelessWidget {
  const DetalleEficienciaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final registros = context.watch<FisicoquimicoProvider>().registros;
    final historial = IndicadoresPlanta.historialEficiencia(registros);
    final promedio = IndicadoresPlanta.remocionPromedio(historial);

    String turbidez(double? v) => v == null ? '—' : '${_num.format(v)} NTU';

    return _PantallaDetalle(
      titulo: 'Eficiencia de la planta',
      children: [
        TarjetaEficienciaPlanta(eficiencia: historial.isEmpty ? null : historial.first),
        TarjetaInicio(
          key: const Key('registros_eficiencia'),
          titulo: 'Remoción de turbidez por registro',
          icono: Icons.filter_alt_outlined,
          colorIcono: AppColors.turquesa,
          accion: promedio == null
              ? null
              : Text(
                  'Prom. ${_num.format(promedio)} %',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textoSecundario),
                ),
          child: historial.isEmpty
              ? const EstadoVacioInicio()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Últimos ${historial.length} DO-F-070 · remoción = (cruda − filtrada) ÷ cruda × 100',
                      style: TextStyle(fontSize: 11, color: AppColors.textoSecundario),
                    ),
                    const SizedBox(height: 4),
                    for (final e in historial)
                      _FilaRegistro(
                        registro: e.registro,
                        detalle: 'Cruda ${turbidez(e.turbidezCruda)} → filtrada ${turbidez(e.turbidezFiltrada)} · '
                            'dosis ${e.dosisCoagulanteMgL == null ? '—' : '${_num3.format(e.dosisCoagulanteMgL!)} mg/L'}',
                        valor: e.remocionTurbidezPct == null ? 'N/D' : '${_num.format(e.remocionTurbidezPct!)} %',
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
