import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:planta_agua/data/models/medidores_modelos.dart';
import 'package:planta_agua/presentation/home/screens/balance_agua_screen.dart';
import 'package:planta_agua/presentation/physicochemical/providers/fisicoquimico_provider.dart';

LecturaMedidor _lectura(int id, String nombre, double anterior, double actual, {String tipo = 'micromedidor'}) =>
    LecturaMedidor(
      medidorId: id,
      medidorNombre: nombre,
      tipoMedidor: tipo,
      lecturaActual: actual,
      lecturaAnterior: anterior,
      consumo: (actual - anterior).abs(),
    );

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  testWidgets('Balance de agua: tres etapas, pérdidas en positivo y ranking por área', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final jornada = JornadaMedidores(
      id: 'j1',
      fecha: DateTime(2026, 11, 5),
      hora: '08:00',
      responsableLectura: 'Operario',
      consumoTotalMicros: 18,
      consumoMacromedidor: 16,
      aguaNoRegistrada: -2,
      lecturas: [
        _lectura(9, 'MACRO MEDIDOR', 100, 116, tipo: 'macromedidor'),
        _lectura(1, 'ENCC', 10, 20),
        _lectura(2, 'CAFETERIA', 5, 13),
        _lectura(3, 'PECUARIA', 50, 40),
      ],
      createdBy: 'operario',
      createdAt: DateTime(2026, 11, 5),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => FisicoquimicoProvider(),
        child: MaterialApp(home: BalanceAguaScreen(jornada: jornada)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Captado'), findsOneWidget);
    expect(find.text('Macromedidor'), findsOneWidget);
    expect(find.text('Suma de micromedidores'), findsOneWidget);
    // Micros válidos = 10 + 8 = 18 m³ > macro 16 m³: la pérdida de red sale en positivo.
    expect(find.text('Pérdida de red: 2,00 m³ · 12,5 %'), findsOneWidget);
    expect(find.textContaining(': -'), findsNothing);
    expect(find.text('Consumo por área'), findsOneWidget);
    expect(find.text('10,00 m³ · 55,56 %'), findsOneWidget);
    expect(find.textContaining('PECUARIA: lectura menor que la anterior'), findsOneWidget);
  });
}
