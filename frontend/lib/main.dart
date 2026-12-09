import 'package:material_ui/material_ui.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'core/constants/app_colors.dart';
import 'core/constants/app_strings.dart';
import 'core/routes/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/supabase_config.dart';
import 'presentation/admin/providers/admin_provider.dart';
import 'presentation/alerts/providers/alertas_provider.dart';
import 'presentation/asistente/providers/asistente_provider.dart';
import 'presentation/asistente/providers/mcp_provider.dart';
import 'presentation/auth/providers/auth_provider.dart';
import 'presentation/common/providers/sincronizacion_provider.dart';
import 'presentation/flow/providers/caudal_provider.dart';
import 'presentation/history/providers/historial_provider.dart';
import 'presentation/meters/providers/medidores_provider.dart';
import 'presentation/physicochemical/providers/fisicoquimico_provider.dart';
import 'presentation/settings/providers/preferencias_provider.dart';
import 'presentation/settings/providers/tema_provider.dart';
import 'presentation/settings/providers/umbrales_provider.dart';

/// El video de bienvenida lo reproduce Android (InicioActivity.kt) apenas se toca el ícono.
/// Mientras tanto este main() ya corre por detrás (AppPtap.kt lo arranca), así que al terminar
/// el video el login aparece de inmediato.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializar localización en español
  await initializeDateFormatting('es_ES', null);

  // Inicializar Supabase si las credenciales están presentes
  await SupabaseConfig.inicializar();

  runApp(const PlantaAguaApp());
}

class PlantaAguaApp extends StatefulWidget {
  const PlantaAguaApp({super.key});

  @override
  State<PlantaAguaApp> createState() => _PlantaAguaAppState();
}

class _PlantaAguaAppState extends State<PlantaAguaApp> {
  late final SesionUsuarioProvider _authProvider;
  late final TemaProvider _temaProvider;
  late final GoRouter _router;
  late final FisicoquimicoProvider _fisicoquimicoProvider;
  late final MedidoresProvider _medidoresProvider;
  late final CaudalProvider _caudalProvider;
  late final HistorialProvider _historialProvider;
  late final AdminProvider _adminProvider;
  late final AlertasProvider _alertasProvider;
  late final UmbralesProvider _umbralesProvider;
  late final PreferenciasProvider _preferenciasProvider;
  late final AsistenteProvider _asistenteProvider;
  late final McpProvider _mcpProvider;
  late final SincronizacionProvider _sincronizacionProvider;

  @override
  void initState() {
    super.initState();
    _authProvider = SesionUsuarioProvider();
    _fisicoquimicoProvider = FisicoquimicoProvider();
    _medidoresProvider = MedidoresProvider();
    _caudalProvider = CaudalProvider();
    _historialProvider = HistorialProvider();
    _adminProvider = AdminProvider();
    _alertasProvider = AlertasProvider();
    // Carga los umbrales vigentes (Supabase o valores normativos) y los aplica al validador
    _umbralesProvider = UmbralesProvider()..cargar();
    _preferenciasProvider = PreferenciasProvider();
    _asistenteProvider = AsistenteProvider();
    _mcpProvider = McpProvider();
    // Sube a Supabase lo que se guardó en el celular sin conexión.
    _sincronizacionProvider = SincronizacionProvider(
      fisico: _fisicoquimicoProvider,
      medidores: _medidoresProvider,
      caudal: _caudalProvider,
    );

    // Un solo router: los cambios de sesión los atiende con refreshListenable, y cambiar
    // el tema no reinicia la navegación.
    _router = AppRoutes.crearRouter(_authProvider);

    // Tema claro/oscuro de cada usuario: se carga al entrar y vuelve a claro al salir.
    _temaProvider = TemaProvider()..addListener(_aplicarTema);
    _authProvider.addListener(_alCambiarSesion);
    _alCambiarSesion();
  }

  void _alCambiarSesion() => _temaProvider.usarUsuario(_authProvider.perfil?.id);

  /// Cambia la paleta si hace falta y vuelve a dibujar toda la app sin perder la navegación.
  void _aplicarTema() {
    final oscuro = _temaProvider.esOscuro;
    if (oscuro == AppColors.esOscuro) return;
    AppColors.usarOscuro(oscuro);
    setState(() {});
    // Las pantallas usan AppColors directamente: se marcan todas para redibujarse con la nueva paleta.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void marcar(Element elemento) {
        elemento.markNeedsBuild();
        elemento.visitChildren(marcar);
      }

      WidgetsBinding.instance.rootElement?.visitChildren(marcar);
    });
  }

  @override
  void dispose() {
    _authProvider.removeListener(_alCambiarSesion);
    _temaProvider.removeListener(_aplicarTema);
    _sincronizacionProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _authProvider),
        ChangeNotifierProvider.value(value: _fisicoquimicoProvider),
        ChangeNotifierProvider.value(value: _medidoresProvider),
        ChangeNotifierProvider.value(value: _caudalProvider),
        ChangeNotifierProvider.value(value: _historialProvider),
        ChangeNotifierProvider.value(value: _adminProvider),
        ChangeNotifierProvider.value(value: _alertasProvider),
        ChangeNotifierProvider.value(value: _umbralesProvider),
        ChangeNotifierProvider.value(value: _preferenciasProvider),
        ChangeNotifierProvider.value(value: _asistenteProvider),
        ChangeNotifierProvider.value(value: _mcpProvider),
        ChangeNotifierProvider.value(value: _sincronizacionProvider),
        ChangeNotifierProvider.value(value: _temaProvider),
      ],
      child: MaterialApp.router(
        title: AppStrings.appNombre,
        debugShowCheckedModeBanner: false,
        // El tema sale de la paleta activa (clara u oscura) de AppColors.
        theme: AppTheme.tema,
        routerConfig: _router,
      ),
    );
  }
}
