import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/routes/app_routes.dart';
import '../../../domain/calculations/datos_planta.dart';
import '../../auth/providers/auth_provider.dart';
import '../../common/widgets/fila_registro.dart';
import '../../meters/providers/medidores_provider.dart';
import '../../physicochemical/providers/fisicoquimico_provider.dart';
import '../../reports/screens/exportar_reportes_screen.dart';
import '../providers/historial_provider.dart';
import '../widgets/filtro_historial_sheet.dart';
import '../widgets/tarjeta_item_historial.dart';

class HistorialScreen extends StatefulWidget {
  const HistorialScreen({super.key});

  @override
  State<HistorialScreen> createState() => _HistorialScreenState();
}

class _HistorialScreenState extends State<HistorialScreen> {
  final TextEditingController _busquedaController = TextEditingController();
  int _filtroRapido = 0; // 0: Todo, 1: 30 días, 2: 90 días, 3: Fuera de rango
  bool _vistaTablaCaudal = true; // Por defecto vista de tabla como el Figma

  /// Cuántos bloques de filas se muestran (cada "Cargar registros anteriores" suma uno).
  int _bloques = 1;
  static const int _filasPorBloque = 30;

  static final _f2 = NumberFormat('#,##0.00', 'es_CO');
  static final _fecha = DateFormat('dd/MM/yyyy');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _aplicarFiltroAlProveedor());
  }

  void _cambiarFiltro(int filtro) {
    setState(() {
      _filtroRapido = filtro;
      _bloques = 1;
    });
    _aplicarFiltroAlProveedor();
  }

  int? get _diasPeriodo => switch (_filtroRapido) {
    1 => 30,
    2 => 90,
    _ => null,
  };

  /// La vista de tarjetas usa el mismo periodo que la tabla.
  void _aplicarFiltroAlProveedor() {
    if (!mounted) return;
    final provider = context.read<HistorialProvider>();
    final hoy = DatosPlanta.inicioDia(DateTime.now());
    final dias = _diasPeriodo;
    if (dias == null) {
      provider.setRangoFechas(null, null);
    } else {
      provider.setRangoFechas(hoy.subtract(Duration(days: dias - 1)), hoy);
    }
    provider.setSoloAlertas(_filtroRapido == 3);
  }

  String get _textoPeriodo => switch (_filtroRapido) {
    0 => 'Todos los registros · Un día por fila',
    1 => 'Últimos 30 días · Un día por fila',
    2 => 'Últimos 90 días · Un día por fila',
    _ => 'Días con parámetros fuera de rango',
  };

  /// Días con registros reales (DO-F-070 y medidores) según el filtro, del más reciente al más antiguo.
  List<DiaPlanta> _diasFiltrados() {
    final dias = DatosPlanta.porDia(
      context.watch<FisicoquimicoProvider>().registros,
      context.watch<MedidoresProvider>().jornadas,
    ).reversed;
    final hoy = DatosPlanta.inicioDia(DateTime.now());
    final periodo = _diasPeriodo;
    final desde = periodo == null ? null : hoy.subtract(Duration(days: periodo - 1));
    final busq = _busquedaController.text.trim().toLowerCase();
    return dias
        .where((d) => desde == null || !d.dia.isBefore(desde))
        .where((d) => _filtroRapido != 3 || d.fueraDeRango)
        .where((d) => busq.isEmpty || _fecha.format(d.dia).contains(busq) || d.horas.contains(busq))
        .toList();
  }

  _FilaCaudal _fila(DiaPlanta d) {
    final caudal = d.caudalEntrada;
    final consumo = d.consumoMacromedidor;
    return _FilaCaudal(
      fecha: _fecha.format(d.dia),
      hora: d.horas.isEmpty ? '—' : d.horas,
      entrada: caudal == null ? '—' : _f2.format(caudal),
      volumen: consumo == null ? '—' : _f2.format(consumo),
      consumo: consumo ?? 0,
      fueraDeRango: d.fueraDeRango,
      motivo: d.motivo,
    );
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HistorialProvider>();
    final sesion = context.watch<SesionUsuarioProvider>();
    final puedeEditar = sesion.perfil?.puedeEditar ?? false;
    final dias = _diasFiltrados();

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
              'Registros',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textoPrincipal,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'Caudal de entrada y consumo · datos reales',
              style: TextStyle(fontSize: 11, color: AppColors.textoSecundario, fontWeight: FontWeight.w400),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Cambiar modo de visualización',
            icon: Icon(
              _vistaTablaCaudal ? Icons.view_agenda_outlined : Icons.table_chart_outlined,
              color: AppColors.azulMarino,
              size: 22,
            ),
            onPressed: () => setState(() => _vistaTablaCaudal = !_vistaTablaCaudal),
          ),
          IconButton(
            tooltip: 'Descargar / Exportar',
            icon: Icon(Icons.file_download_outlined, color: AppColors.azulMarino, size: 22),
            onPressed: () => context.push(AppRoutes.exportar, extra: TipoFormatoExportar.historial),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // 1. Buscador con campo estilizado y botón de filtro
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.blanco,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.bordes),
                      ),
                      child: TextField(
                        controller: _busquedaController,
                        decoration: InputDecoration(
                          hintText: 'Buscar por fecha u hora...',
                          hintStyle: TextStyle(fontSize: 13, color: AppColors.textoSecundario),
                          prefixIcon: Icon(Icons.search_rounded, size: 20, color: AppColors.textoSecundario),
                          suffixIcon: _busquedaController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 16),
                                  onPressed: () {
                                    _busquedaController.clear();
                                    provider.setBusqueda('');
                                    setState(() {});
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(vertical: 10),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          fillColor: Colors.transparent,
                        ),
                        onChanged: (val) {
                          provider.setBusqueda(val);
                          setState(() {});
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    height: 44,
                    width: 44,
                    decoration: BoxDecoration(color: AppColors.azulMarino, borderRadius: BorderRadius.circular(12)),
                    child: IconButton(
                      icon: Icon(Icons.tune_rounded, size: 20, color: AppColors.blanco),
                      onPressed: () => FiltroHistorialSheet.mostrar(context),
                      tooltip: 'Filtros avanzados',
                    ),
                  ),
                ],
              ),
            ),

            // 2. Chips de filtro rápido estilo Figma: Hoy | 7 días | 30 días | • Fuera de rango
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _ChipFiltroFigma(
                      etiqueta: 'Todo',
                      seleccionado: _filtroRapido == 0,
                      alPulsar: () => _cambiarFiltro(0),
                    ),
                    const SizedBox(width: 8),
                    _ChipFiltroFigma(
                      etiqueta: '30 días',
                      seleccionado: _filtroRapido == 1,
                      alPulsar: () => _cambiarFiltro(1),
                    ),
                    const SizedBox(width: 8),
                    _ChipFiltroFigma(
                      etiqueta: '90 días',
                      seleccionado: _filtroRapido == 2,
                      alPulsar: () => _cambiarFiltro(2),
                    ),
                    const SizedBox(width: 8),
                    _ChipFiltroFigma(
                      etiqueta: 'Fuera de rango',
                      seleccionado: _filtroRapido == 3,
                      conPuntoRojo: true,
                      alPulsar: () => _cambiarFiltro(3),
                    ),
                  ],
                ),
              ),
            ),

            // 3. Accesos rápidos a los 3 módulos del sistema
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: _BotonAccesoModulo(
                      titulo: 'Fisicoquímicos',
                      icono: Icons.science_outlined,
                      alPulsar: () => context.push(AppRoutes.fisicoquimicos),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _BotonAccesoModulo(
                      titulo: 'Medidores',
                      icono: Icons.speed_outlined,
                      alPulsar: () => context.push(AppRoutes.medidores),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _BotonAccesoModulo(
                      titulo: 'Caudal La Seca',
                      icono: Icons.water_outlined,
                      alPulsar: () => context.push(AppRoutes.caudal),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 6),

            // 4. Subencabezado de tabla y conteo
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      _vistaTablaCaudal
                          ? _textoPeriodo
                          : 'Registros de la planta · ${_textoPeriodo.split(' · ').first}',
                      key: const Key('texto_periodo'),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: AppColors.textoSecundario, fontWeight: FontWeight.w500),
                    ),
                  ),
                  Text(
                    _vistaTablaCaudal
                        ? '${dias.length} ${dias.length == 1 ? 'día' : 'días'}'
                        : '${provider.itemsFiltrados.length} registros',
                    style: TextStyle(fontSize: 11, color: AppColors.textoSecundario, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 4),

            // 5. Contenido principal (Tabla o Tarjetas)
            Expanded(child: _vistaTablaCaudal ? _construirTablaCaudalFigma(dias) : _construirListaHistorial(provider)),

            // 6. Botón flotante opcional si puede crear
            if (puedeEditar)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                color: AppColors.blanco,
                child: SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton.icon(
                    onPressed: () => _mostrarMenuNuevoRegistro(context),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text('Nuevo registro en planta'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _construirTablaCaudalFigma(List<DiaPlanta> dias) {
    final todas = dias.map(_fila).toList();
    final registros = todas.take(_filasPorBloque * _bloques).toList();
    final hayMas = todas.length > registros.length;
    final cargando = context.watch<FisicoquimicoProvider>().cargando || context.watch<MedidoresProvider>().cargando;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.blanco,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.bordes, width: 1),
        boxShadow: AppColors.sombraSuave,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            // Encabezado de la tabla
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              color: AppColors.fondoGeneral,
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      'Fecha',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textoSecundario),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Caudal entrada\n(L/s)',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textoSecundario),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Consumo red\n(m³)',
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textoSecundario),
                    ),
                  ),
                ],
              ),
            ),

            // Filas
            Expanded(
              child: registros.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          cargando
                              ? 'Cargando registros...'
                              : _filtroRapido == 3
                              ? 'No hay días con parámetros fuera de rango.'
                              : _busquedaController.text.trim().isNotEmpty
                              ? 'No hay registros que coincidan con la búsqueda.'
                              : 'No hay registros en este periodo. Pruebe con "Todo".',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: AppColors.textoSecundario),
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: registros.length,
                      itemBuilder: (context, index) {
                        final reg = registros[index];
                        return FilaRegistro(
                          fecha: reg.fecha,
                          hora: reg.hora,
                          entrada: reg.entrada,
                          volumen: reg.volumen,
                          fueraDeRango: reg.fueraDeRango,
                          mensajeExplicativo: reg.motivo,
                        );
                      },
                    ),
            ),

            // Pie de tabla con leyenda y total
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.blanco,
                border: Border(top: BorderSide(color: AppColors.bordes, width: 0.8)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(color: AppColors.critico, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Día fuera de rango',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11, color: AppColors.textoSecundario),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        'Consumo: ${NumberFormat('#,##0', 'es_CO').format(todas.fold(0.0, (t, r) => t + r.consumo))} m³',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textoPrincipal),
                      ),
                    ],
                  ),
                  if (hayMas) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 36,
                      child: OutlinedButton(
                        onPressed: () => setState(() => _bloques++),
                        child: const Text('Cargar registros anteriores', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirListaHistorial(HistorialProvider provider) {
    if (provider.cargando) {
      return const Center(child: CircularProgressIndicator());
    }
    final items = provider.itemsFiltrados;
    if (items.isEmpty) {
      return Center(
        child: Text(
          'No se encontraron registros con los filtros seleccionados',
          style: TextStyle(fontSize: 13, color: AppColors.textoSecundario),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return TarjetaItemHistorial(item: item);
      },
    );
  }

  void _mostrarMenuNuevoRegistro(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      backgroundColor: AppColors.blanco,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Seleccionar Tipo de Registro',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textoPrincipal),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: Icon(Icons.science_outlined, color: AppColors.azulPrimario),
              title: const Text('Análisis Fisicoquímico (DO-F-070)'),
              subtitle: const Text('pH, cloro, turbidez, color en red'),
              onTap: () {
                Navigator.pop(ctx);
                context.push(AppRoutes.fisicoquimicoNuevo);
              },
            ),
            ListTile(
              leading: Icon(Icons.speed_outlined, color: AppColors.turquesa),
              title: const Text('Lectura de Medidores'),
              subtitle: const Text('Balance hídrico y cálculo de pérdidas'),
              onTap: () {
                Navigator.pop(ctx);
                context.push(AppRoutes.medidoresNuevo);
              },
            ),
            ListTile(
              leading: Icon(Icons.water_outlined, color: AppColors.azulMarino),
              title: const Text('Aforo Caudal Quebrada La Seca'),
              subtitle: const Text('Método flotador y sección transversal'),
              onTap: () {
                Navigator.pop(ctx);
                context.push(AppRoutes.caudalNuevo);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ChipFiltroFigma extends StatelessWidget {
  final String etiqueta;
  final bool seleccionado;
  final bool conPuntoRojo;
  final VoidCallback alPulsar;

  const _ChipFiltroFigma({
    required this.etiqueta,
    required this.seleccionado,
    this.conPuntoRojo = false,
    required this.alPulsar,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: alPulsar,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: seleccionado ? AppColors.azulMarino : AppColors.blanco,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: seleccionado ? AppColors.azulMarino : AppColors.bordes),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (conPuntoRojo) ...[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: AppColors.critico, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
            ],
            Text(
              etiqueta,
              style: TextStyle(
                fontSize: 12,
                fontWeight: seleccionado ? FontWeight.w700 : FontWeight.w500,
                color: seleccionado ? AppColors.blanco : AppColors.textoPrincipal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BotonAccesoModulo extends StatelessWidget {
  final String titulo;
  final IconData icono;
  final VoidCallback alPulsar;

  const _BotonAccesoModulo({required this.titulo, required this.icono, required this.alPulsar});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: alPulsar,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(color: AppColors.azulClaro.withAlpha(120), borderRadius: BorderRadius.circular(10)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icono, size: 14, color: AppColors.azulPrimario),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                titulo,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.azulMarino),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fila de la tabla: un día con su caudal de entrada (DO-F-070) y el consumo del macromedidor.
class _FilaCaudal {
  final String fecha;
  final String hora;
  final String entrada;
  final String volumen;
  final double consumo;
  final bool fueraDeRango;
  final String? motivo;

  const _FilaCaudal({
    required this.fecha,
    required this.hora,
    required this.entrada,
    required this.volumen,
    required this.consumo,
    required this.fueraDeRango,
    required this.motivo,
  });
}
