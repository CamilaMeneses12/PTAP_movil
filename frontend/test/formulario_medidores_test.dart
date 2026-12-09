import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:planta_agua/data/models/usuario_perfil.dart';
import 'package:planta_agua/presentation/alerts/providers/alertas_provider.dart';
import 'package:planta_agua/presentation/auth/providers/auth_provider.dart';
import 'package:planta_agua/presentation/meters/providers/medidores_provider.dart';
import 'package:planta_agua/presentation/meters/screens/formulario_jornada_medidores_screen.dart';
import 'package:planta_agua/presentation/settings/providers/preferencias_provider.dart';

void main() {
  testWidgets('Sin lectura actual el consumo no se calcula (antes salía igual a la lectura anterior)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    // Ancho de sobra: en las pruebas cada letra es un bloque ancho y la fila del balance no cabría.
    tester.view.physicalSize = const Size(2400, 5000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final sesion = SesionUsuarioProvider()
      ..establecerPerfilPrueba(UsuarioPerfil(
        id: 'karol', nombreCompleto: 'Karol Operaria', correo: 'karol@ptap.test', rol: 'operario',
        activo: true, createdAt: DateTime(2026, 1, 1),
      ));
    final medidores = MedidoresProvider();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: sesion),
        ChangeNotifierProvider.value(value: medidores),
        ChangeNotifierProvider(create: (_) => AlertasProvider()),
        ChangeNotifierProvider(create: (_) => PreferenciasProvider()),
      ],
      child: const MaterialApp(home: FormularioJornadaMedidoresScreen()),
    ));
    await tester.pumpAndSettle();

    // La lectura anterior se precarga (ENCC: 829,1496 en los datos de prueba) pero no hay lectura actual.
    expect(find.text('Consumo: —'), findsWidgets);
    expect(find.textContaining('829.1496 m³'), findsNothing, reason: 'el consumo no debe ser la lectura anterior');
    expect(find.text('0.00 m³'), findsWidgets, reason: 'el balance arranca en cero');
  });
}
