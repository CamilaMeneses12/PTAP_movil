import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/routes/app_routes.dart';
import '../../../data/models/medidores_modelos.dart';
import '../../../domain/calculations/indicadores_planta.dart';
import '../../physicochemical/providers/fisicoquimico_provider.dart';
import '../widgets/tarjetas_inicio.dart';

final _num = NumberFormat('#,##0.0#', 'es_CO');
final _num2 = NumberFormat('#,##0.00', 'es_CO');
final _num3 = NumberFormat('#,##0.0##', 'es_CO');
final _fecha = DateFormat('dd/MM/yyyy');

/// Detalle de la tarjeta "Pérdidas de agua": balance captado → macromedidor → micromedidores
/// y consumo por área de la jornada.
class BalanceAguaScreen extends StatelessWidget {
  final JornadaMedidores jornada;

  const BalanceAguaScreen({super.key, required this.jornada});

  @override
  Widget build(BuildContext context) {
    final registros = context.watch<FisicoquimicoProvider>().registros;
    final registro = IndicadoresPlanta.registroCaudalParaFecha(registros, jornada.fecha);
    final consumo = IndicadoresPlanta.consumoPorArea(jornada.lecturas);
    // Sin lecturas detalladas se usa el total de micros guardado en la jornada.
    final microsM3 = jornada.lecturas.isEmpty ? jornada.consumoTotalMicros : consumo.totalM3;
    final balance = IndicadoresPlanta.balanceAgua(
      caudalEntradaLS: registro?.crudaCaudalEntrada,
      horasOperacion: registro?.horasOperacion ?? IndicadoresPlanta.horasOperacionPorDefecto,
      macroM3: jornada.consumoMacromedidor,
      microsM3: microsM3,
    );

    return Scaffold(
      backgroundColor: AppColors.fondoGeneral,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppColors.textoPrincipal),
          onPressed: () => context.pop(),
        ),
        title: const Text('Balance de agua'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Jornada ${_fecha.format(jornada.fecha)} · ${jornada.hora}',
            style: TextStyle(fontSize: 12, color: AppColors.textoSecundario),
          ),
          const SizedBox(height: 10),
          _TarjetaBalance(balance: balance, registroFecha: registro?.fecha),
          _TarjetaConsumoArea(consumo: consumo),
          TextButton.icon(
            onPressed: () => context.push(AppRoutes.medidoresDetalle, extra: jornada),
            icon: const Icon(Icons.speed_outlined, size: 18),
            label: const Text('Ver lecturas de la jornada'),
          ),
        ],
      ),
    );
  }
}

class _TarjetaBalance extends StatelessWidget {
  final BalanceAgua balance;
  final DateTime? registroFecha;

  const _TarjetaBalance({required this.balance, required this.registroFecha});

  @override
  Widget build(BuildContext context) {
    final b = balance;
    final maximo = [b.captadoM3 ?? 0, b.macroM3, b.microsM3].reduce((a, c) => a > c ? a : c);
    return TarjetaInicio(
      key: const Key('tarjeta_balance_agua'),
      titulo: 'Balance de agua',
      icono: Icons.account_tree_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Etapa(
            numero: 1,
            nombre: 'Captado',
            detalle: b.captadoM3 == null
                ? 'Sin caudal de entrada en el DO-F-070'
                : '${_num3.format(b.caudalEntradaLS!)} L/s × ${_num.format(b.horasOperacion)} h × 3,6',
            valorM3: b.captadoM3,
            maximo: maximo,
            color: AppColors.turquesa,
          ),
          _Perdida(
            key: const Key('perdida_planta'),
            nombre: 'Pérdida de planta',
            m3: b.perdidaPlantaM3,
            pct: b.perdidaPlantaPct,
          ),
          _Etapa(
            numero: 2,
            nombre: 'Macromedidor',
            detalle: 'Salida de la planta',
            valorM3: b.macroM3,
            maximo: maximo,
            color: AppColors.azulPrimario,
          ),
          _Perdida(
            key: const Key('perdida_red'),
            nombre: 'Pérdida de red',
            m3: b.perdidaRedM3,
            pct: b.perdidaRedPct,
          ),
          _Etapa(
            numero: 3,
            nombre: 'Suma de micromedidores',
            detalle: 'Consumo registrado en las áreas',
            valorM3: b.microsM3,
            maximo: maximo,
            color: AppColors.azulMarino,
          ),
          const SizedBox(height: 8),
          Text(
            registroFecha == null
                ? 'Registre el caudal de entrada en el DO-F-070 para calcular lo captado.'
                : 'Captado con el DO-F-070 del ${_fecha.format(registroFecha!)}. Pérdidas siempre en positivo.',
            style: TextStyle(fontSize: 11, color: AppColors.textoSecundario),
          ),
        ],
      ),
    );
  }
}

class _Etapa extends StatelessWidget {
  final int numero;
  final String nombre;
  final String detalle;
  final double? valorM3;
  final double maximo;
  final Color color;

  const _Etapa({
    required this.numero,
    required this.nombre,
    required this.detalle,
    required this.valorM3,
    required this.maximo,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final v = valorM3;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: color.withAlpha(30),
            child: Text('$numero', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        nombre,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textoPrincipal),
                      ),
                    ),
                    Text(
                      v == null ? '—' : '${_num2.format(v)} m³',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textoPrincipal),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: v == null || maximo <= 0 ? 0 : (v / maximo).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: AppColors.fondoGeneral,
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                ),
                const SizedBox(height: 2),
                Text(detalle, style: TextStyle(fontSize: 10, color: AppColors.textoSecundario)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Perdida extends StatelessWidget {
  final String nombre;
  final double? m3;
  final double? pct;

  const _Perdida({super.key, required this.nombre, required this.m3, required this.pct});

  @override
  Widget build(BuildContext context) {
    final texto = m3 == null
        ? '$nombre: N/D'
        : '$nombre: ${_num2.format(m3!)} m³ · ${pct == null ? 'N/D' : '${_num.format(pct!)} %'}';
    return Padding(
      padding: const EdgeInsets.only(left: 11, top: 2, bottom: 2),
      child: Row(
        children: [
          Icon(Icons.south_rounded, size: 16, color: AppColors.advertencia),
          const SizedBox(width: 10),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.advertenciaFondo,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                texto,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.advertencia),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaConsumoArea extends StatelessWidget {
  final ConsumoPorArea consumo;

  const _TarjetaConsumoArea({required this.consumo});

  @override
  Widget build(BuildContext context) {
    final c = consumo;
    return TarjetaInicio(
      key: const Key('tarjeta_consumo_area'),
      titulo: 'Consumo por área',
      icono: Icons.leaderboard_outlined,
      accion: c.ranking.isEmpty
          ? null
          : Text(
              '${_num2.format(c.totalM3)} m³',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textoSecundario),
            ),
      child: c.ranking.isEmpty && c.descartadas.isEmpty
          ? const EstadoVacioInicio(texto: 'Esta jornada no tiene lecturas de micromedidores')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < c.ranking.length; i++) _FilaArea(posicion: i + 1, area: c.ranking[i]),
                if (c.descartadas.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (final d in c.descartadas)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.advertencia),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${d.nombre}: ${d.motivo}. No se incluye en el cálculo.',
                              style: TextStyle(fontSize: 11, color: AppColors.advertencia),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}

class _FilaArea extends StatelessWidget {
  final int posicion;
  final ConsumoArea area;

  const _FilaArea({required this.posicion, required this.area});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Text(
              '$posicion.',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textoSecundario),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(area.nombre, style: TextStyle(fontSize: 12, color: AppColors.textoPrincipal)),
                    ),
                    Text(
                      '${_num2.format(area.consumoM3)} m³ · ${_num.format(area.participacionPct)} %',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textoPrincipal),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (area.participacionPct / 100).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: AppColors.fondoGeneral,
                    valueColor: AlwaysStoppedAnimation(AppColors.azulPrimario),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
