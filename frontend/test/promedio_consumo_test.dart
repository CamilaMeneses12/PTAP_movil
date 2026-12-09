import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:planta_agua/data/local/datos_historicos_excel.dart';
import 'package:planta_agua/data/models/medidores_modelos.dart';
import 'package:planta_agua/data/models/usuario_perfil.dart';
import 'package:planta_agua/domain/calculations/calculos_medidores.dart';
import 'package:planta_agua/presentation/alerts/providers/alertas_provider.dart';
import 'package:planta_agua/presentation/auth/providers/auth_provider.dart';
import 'package:planta_agua/presentation/meters/providers/medidores_provider.dart';
import 'package:planta_agua/presentation/meters/screens/formulario_jornada_medidores_screen.dart';
import 'package:planta_agua/presentation/settings/providers/preferencias_provider.dart';

JornadaMedidores _jornada(DateTime fecha, Map<int, (double, double)> lecturas) => JornadaMedidores(
      id: 'j-${fecha.toIso8601String()}',
      fecha: fecha,
      hora: '08:00',
      responsableLectura: 'Operario',
      consumoTotalMicros: 0,
      consumoMacromedidor: 0,
      aguaNoRegistrada: 0,
      createdBy: 'operario',
      createdAt: fecha,
      lecturas: [
        for (final e in lecturas.entries)
          LecturaMedidor(
            medidorId: e.key,
            medidorNombre: 'M${e.key}',
            tipoMedidor: 'micromedidor',
            lecturaActual: e.value.$1,
            lecturaAnterior: e.value.$2,
            consumo: e.value.$1 - e.value.$2,
          ),
      ],
    );

void main() {
  group('Promedio de consumo por área', () {
    test('Es por día: una lectura que cubre 3 días cuenta 3 días', () {
      final h = CalculosMedidores.consumoHistorico([
        _jornada(DateTime(2026, 11, 27), {1: (100, 100)}), // viernes: punto de partida
        _jornada(DateTime(2026, 11, 30), {1: (106, 100)}), // lunes: 6 m³ en 3 días
        _jornada(DateTime(2026, 12, 1), {1: (108, 106)}), // martes: 2 m³ en 1 día
      ]);
      expect(h[1]!.promedioDiario, closeTo(8 / 4, 1e-9)); // 8 m³ en 4 días = 2 m³/día
      expect(h[1]!.lecturas, 2);
      expect(h[1]!.ultimaFecha, DateTime(2026, 12, 1));
    });

    test('Supera el promedio solo si hay historial y el consumo diario es mayor', () {
      final h = ConsumoHistoricoMedidor(promedioDiario: 2, lecturas: 10, ultimaFecha: DateTime(2026, 12, 1));
      expect(CalculosMedidores.superaPromedio(2.5, h), isTrue);
      expect(CalculosMedidores.superaPromedio(2.0, h), isFalse);
      expect(CalculosMedidores.superaPromedio(9, null), isFalse);
      expect(CalculosMedidores.superaPromedio(
          9, ConsumoHistoricoMedidor(promedioDiario: 0, lecturas: 0, ultimaFecha: DateTime(2026))), isFalse);
    });
  });

  testWidgets('El formulario muestra el promedio del área y avisa y alerta si se supera', (tester) async {
    SharedPreferences.setMockInitialValues({});
    // Historial de ENCC (medidor 1): 4 m³ en 2 días = 2 m³/día. Última lectura: 104.
    final ayer = DateTime.now().subtract(const Duration(days: 1));
    final hace3 = DateTime.now().subtract(const Duration(days: 3));
    DatosHistoricosExcel.reiniciar('''
{"jornadas_medidores": [
  {"id": "a", "fecha": "${hace3.toIso8601String().substring(0, 10)}", "hora": "08:00", "created_by": "x",
   "lecturas": [{"medidor_id": 1, "medidor_nombre": "ENCC", "tipo_medidor": "micromedidor", "lectura_actual": 100, "lectura_anterior": 100, "consumo": 0}]},
  {"id": "b", "fecha": "${ayer.toIso8601String().substring(0, 10)}", "hora": "08:00", "created_by": "x",
   "lecturas": [{"medidor_id": 1, "medidor_nombre": "ENCC", "tipo_medidor": "micromedidor", "lectura_actual": 104, "lectura_anterior": 100, "consumo": 4}]}
]}''');

    tester.view.physicalSize = const Size(2400, 9000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final sesion = SesionUsuarioProvider()
      ..establecerPerfilPrueba(UsuarioPerfil(
        id: 'karol', nombreCompleto: 'Karol Operaria', correo: 'karol@ptap.test', rol: 'operario',
        activo: true, createdAt: DateTime(2026, 1, 1),
      ));
    final medidores = MedidoresProvider();
    final alertas = AlertasProvider();
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('inicio'))),
      GoRoute(path: '/nuevo', builder: (_, _) => const FormularioJornadaMedidoresScreen()),
    ]);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: sesion),
        ChangeNotifierProvider.value(value: medidores),
        ChangeNotifierProvider.value(value: alertas),
        ChangeNotifierProvider(create: (_) => PreferenciasProvider()),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    router.push('/nuevo');
    await tester.pumpAndSettle();

    // El promedio del área aparece aunque todavía no se haya escrito la lectura.
    expect(find.textContaining('Promedio del área', findRichText: true), findsWidgets);
    expect(find.textContaining('2,000 m³/día', findRichText: true), findsOneWidget);
    expect(find.byKey(const Key('alerta_desperdicio_1')), findsNothing);

    // Todas las lecturas: ENCC sube 30 m³ en 1 día (muy por encima de 2 m³/día); el resto sin consumo.
    final campos = find.widgetWithText(TextFormField, 'Lectura actual');
    for (var i = 0; i < tester.widgetList(campos).length; i++) {
      await tester.enterText(campos.at(i), i == 0 ? '134' : '0');
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('alerta_desperdicio_1')), findsOneWidget);

    await tester.tap(find.text('Guardar Lecturas de Medidores'));
    await tester.pumpAndSettle();
    final alerta = alertas.activas.firstWhere((a) => a.parametroClave == 'consumo_medidor');
    expect(alerta.titulo, 'Posible desperdicio de agua · ENCC');
    expect(alerta.maximo, closeTo(2.0, 1e-9));
    expect(alerta.valorRegistrado, closeTo(30.0, 1e-9));
  });
}
