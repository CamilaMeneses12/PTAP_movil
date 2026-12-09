import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:planta_agua/data/local/datos_historicos_excel.dart';
import 'package:planta_agua/data/models/medidores_modelos.dart';
import 'package:planta_agua/data/models/registro_fisicoquimico.dart';
import 'package:planta_agua/data/models/usuario_perfil.dart';
import 'package:planta_agua/domain/calculations/datos_planta.dart';
import 'package:planta_agua/presentation/auth/providers/auth_provider.dart';
import 'package:planta_agua/presentation/history/providers/historial_provider.dart';
import 'package:planta_agua/presentation/history/screens/historial_screen.dart';
import 'package:planta_agua/presentation/meters/providers/medidores_provider.dart';
import 'package:planta_agua/presentation/physicochemical/providers/fisicoquimico_provider.dart';
import 'package:planta_agua/presentation/reports/screens/estadisticas_screen.dart';

String _f(DateTime d) => d.toIso8601String().substring(0, 10);

/// Datos con el formato del Excel empaquetado: análisis DO-F-070 y jornadas de medidores.
String _json({required List<(DateTime, double, double, bool)> calidad, required List<(DateTime, double)> jornadas}) => '''
{"fisicoquimicos": [${[
      for (final (i, (fecha, caudal, cloro, fuera)) in calidad.indexed)
        '{"id": "f$i", "fecha": "${_f(fecha)}", "hora": "08:00", "cruda_caudal_entrada": $caudal, '
            '"clorada_ph": 7.5, "clorada_turbidez": 0.5, "clorada_cloro_residual": $cloro, "fuera_de_rango": $fuera, '
            '"responsable_nombre": "Operario", "created_by": "x", "created_at": "${_f(fecha)}T08:00:00", "puntos": []}',
    ].join(',')}],
 "jornadas_medidores": [${[
      for (final (i, (fecha, macro)) in jornadas.indexed)
        '{"id": "j$i", "fecha": "${_f(fecha)}", "hora": "09:00", "consumo_total_micros": 0, '
            '"consumo_macromedidor": $macro, "agua_no_registrada": 0, "created_by": "x", "lecturas": []}',
    ].join(',')}]}''';

Future<void> _montar(WidgetTester tester, Widget pantalla) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  final sesion = SesionUsuarioProvider()
    ..establecerPerfilPrueba(UsuarioPerfil(
      id: 'u-1', nombreCompleto: 'Ana Pérez', correo: 'op@ptap.test', rol: 'operario',
      activo: true, createdAt: DateTime(2026, 1, 1),
    ));
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: sesion),
      ChangeNotifierProvider(create: (_) => FisicoquimicoProvider()),
      ChangeNotifierProvider(create: (_) => MedidoresProvider()),
      ChangeNotifierProvider(create: (_) => HistorialProvider()),
    ],
    child: MaterialApp(home: pantalla),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  test('Agrupa por día el DO-F-070 y las jornadas, y explica lo que está fuera de rango', () {
    final dia = DateTime(2026, 6, 18);
    RegistroFisicoquimico r(double caudal, double cloro) => RegistroFisicoquimico(
          id: '$caudal', fecha: dia, hora: '08:00', crudaCaudalEntrada: caudal, cloradaCloroResidual: cloro,
          responsableNombre: 'O', createdBy: 'x', createdAt: dia,
        );
    JornadaMedidores j(double macro) => JornadaMedidores(
          id: '$macro', fecha: dia, hora: '09:00', responsableLectura: 'O', consumoTotalMicros: 0,
          consumoMacromedidor: macro, aguaNoRegistrada: 0, createdBy: 'x', createdAt: dia, lecturas: const [],
        );
    final vacio = RegistroFisicoquimico(
      id: 'vacio', fecha: dia, hora: '10:00', responsableNombre: 'O', createdBy: 'x', createdAt: dia,
    );
    final dias = DatosPlanta.porDia([r(0.6, 1.0), r(1.0, 2.5), vacio], [j(10), j(6)]);
    expect(dias, hasLength(1));
    expect(dias.single.caudalEntrada, closeTo(0.8, 1e-9));
    expect(dias.single.consumoMacromedidor, closeTo(16, 1e-9));
    expect(dias.single.fueraDeRango, isTrue);
    expect(dias.single.motivo, contains('Cloro'));
    expect(dias.single.analisisConDatos, hasLength(2)); // el formulario vacío no cuenta
    expect(dias.single.analisisConformes, 1);
  });

  testWidgets('Registros muestra un día por fila con datos reales y filtra por periodo', (tester) async {
    final hoy = DatosPlanta.inicioDia(DateTime.now());
    DateTime hace(int d) => hoy.subtract(Duration(days: d));
    DatosHistoricosExcel.reiniciar(_json(
      calidad: [(hace(2), 0.8, 1.0, false), (hace(40), 1.2, 2.5, true), (hace(200), 0.5, 1.0, false)],
      jornadas: [(hace(2), 16), (hace(10), 20)],
    ));
    await _montar(tester, const HistorialScreen());

    String periodo() => tester.widget<Text>(find.byKey(const Key('texto_periodo'))).data!;
    expect(periodo(), startsWith('Todos los registros'));
    expect(find.text('4 días'), findsOneWidget);
    expect(find.text('0,80'), findsOneWidget); // caudal de entrada del DO-F-070
    expect(find.text('16,00'), findsOneWidget); // consumo del macromedidor
    expect(find.text('Consumo: 36 m³'), findsOneWidget);

    await tester.tap(find.text('30 días'));
    await tester.pumpAndSettle();
    expect(find.text('2 días'), findsOneWidget);

    await tester.tap(find.text('90 días'));
    await tester.pumpAndSettle();
    expect(find.text('3 días'), findsOneWidget);

    await tester.ensureVisible(find.text('Fuera de rango'));
    await tester.tap(find.text('Fuera de rango'));
    await tester.pumpAndSettle();
    expect(find.text('1 día'), findsOneWidget);
    expect(find.text('1,20'), findsOneWidget);
  });

  testWidgets('Estadísticas abre en el último mes con datos y calcula consumo, caudal y calidad', (tester) async {
    DatosHistoricosExcel.reiniciar(_json(
      calidad: [
        (DateTime(2026, 5, 20), 0.6, 1.0, false),
        (DateTime(2026, 6, 10), 0.8, 1.0, false),
        (DateTime(2026, 6, 18), 1.2, 2.5, true),
      ],
      jornadas: [(DateTime(2026, 5, 20), 10), (DateTime(2026, 6, 15), 16), (DateTime(2026, 6, 18), 20)],
    ));
    await _montar(tester, const EstadisticasScreen());

    String periodo() => tester.widget<Text>(find.byKey(const Key('etiqueta_periodo'))).data!;
    expect(periodo(), 'Junio 2026');
    expect(find.text('Consumo mes'), findsOneWidget);
    String kpi(String clave) => tester.widget<Text>(find.byKey(Key(clave))).data!;
    expect(kpi('kpi_consumo'), '36'); // 16 + 20 m³
    expect(find.text('+260,0 %'), findsOneWidget); // frente a mayo (10 m³)
    expect(kpi('kpi_caudal'), '1,00'); // caudal promedio de junio (0,8 y 1,2 L/s)
    expect(find.textContaining('1 de 2 análisis'), findsOneWidget);
    expect(find.text('Caudal de entrada (DO-F-070)'), findsOneWidget);

    await tester.tap(find.byTooltip('Periodo anterior'));
    await tester.pumpAndSettle();
    expect(periodo(), 'Mayo 2026');
    expect(kpi('kpi_consumo'), '10');

    await tester.tap(find.text('Año'));
    await tester.pumpAndSettle();
    expect(periodo(), 'Año 2026');
    expect(find.text('Consumo año'), findsOneWidget);
    expect(kpi('kpi_consumo'), '46');
    expect(find.text('Consumo por mes'), findsOneWidget);

    await tester.tap(find.text('Semana'));
    await tester.pumpAndSettle();
    expect(periodo(), '15 – 21 jun 2026');
    expect(find.text('Consumo por día'), findsOneWidget);
  });
}
