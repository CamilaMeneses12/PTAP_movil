import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:planta_agua/data/models/registro_fisicoquimico.dart';
import 'package:planta_agua/presentation/flow/providers/caudal_provider.dart';
import 'package:planta_agua/presentation/home/screens/detalle_indicadores_screen.dart';
import 'package:planta_agua/presentation/physicochemical/providers/fisicoquimico_provider.dart';

RegistroFisicoquimico _registro(DateTime fecha, {double? caudal, double? cruda, double? filtrada}) => RegistroFisicoquimico(
      id: 'r-${fecha.toIso8601String()}',
      fecha: fecha,
      hora: '08:00',
      crudaCaudalEntrada: caudal,
      crudaTurbidez: cruda,
      filtradaTurbidez: filtrada,
      responsableNombre: 'Operario',
      createdBy: 'operario',
      createdAt: fecha,
    );

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  Future<void> abrir(WidgetTester tester, Widget pantalla) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final fisico = FisicoquimicoProvider();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: fisico),
          ChangeNotifierProvider(create: (_) => CaudalProvider()),
        ],
        child: MaterialApp(home: pantalla),
      ),
    );
    await tester.pumpAndSettle();
    // Un registro de hoy con valores propios para comprobar que cada pantalla lo muestra a su manera.
    final hoy = DateTime.now();
    await fisico.guardarRegistro(_registro(DateTime(hoy.year, hoy.month, hoy.day), caudal: 0.015, cruda: 45.41, filtrada: 19.35));
    await tester.pumpAndSettle();
  }

  testWidgets('Caudal de entrada: pantalla propia con tendencia y registros', (tester) async {
    await abrir(tester, const DetalleCaudalEntradaScreen());
    expect(find.text('Caudal de entrada'), findsOneWidget);
    expect(find.text('Tendencia del caudal de entrada'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Registros del caudal de entrada'), 200);
    expect(find.text('0,015 L/s'), findsWidgets);
    expect(find.text('Atípico'), findsWidgets);
    expect(find.text('Remoción de turbidez por registro'), findsNothing);
  });

  testWidgets('Eficiencia: pantalla propia con la remoción por registro', (tester) async {
    await abrir(tester, const DetalleEficienciaScreen());
    expect(find.text('Eficiencia de la planta'), findsWidgets);
    expect(find.text('Remoción de turbidez por registro'), findsOneWidget);
    expect(find.text('57,39 %'), findsWidgets);
    expect(find.text('Tendencia del caudal de entrada'), findsNothing);
  });
}
