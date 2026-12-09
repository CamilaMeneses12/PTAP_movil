import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:planta_agua/core/constants/app_colors.dart';
import 'package:planta_agua/core/theme/app_theme.dart';
import 'package:planta_agua/presentation/auth/screens/perfil/perfil_comunes.dart';
import 'package:planta_agua/presentation/settings/providers/tema_provider.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Cada usuario guarda su tema y sin sesión la app es clara', () async {
    final tema = TemaProvider();
    await tema.usarUsuario('ana');
    expect(tema.modo, ModoTema.claro);
    await tema.cambiar(ModoTema.oscuro);

    expect(tema.esOscuro, isTrue);

    await tema.usarUsuario('luis');
    expect(tema.modo, ModoTema.claro, reason: 'Luis no eligió nada: claro');

    await tema.usarUsuario(null);
    expect(tema.modo, ModoTema.claro, reason: 'En el login la app se ve clara');

    await tema.usarUsuario('ana');
    expect(tema.modo, ModoTema.oscuro);
  });

  test('Un valor guardado que ya no existe (la opción "Celular" de antes) vuelve a claro', () async {
    SharedPreferences.setMockInitialValues({'tema_modo_ana': 'sistema'});
    final tema = TemaProvider();
    await tema.usarUsuario('ana');
    expect(tema.modo, ModoTema.claro);
  });

  test('La paleta oscura cambia fondos, tarjetas y texto, y el tema queda oscuro', () {
    final fondoClaro = AppColors.fondoGeneral;
    final textoClaro = AppColors.textoPrincipal;
    expect(AppTheme.tema.brightness, Brightness.light);

    AppColors.usarOscuro(true);
    addTearDown(() => AppColors.usarOscuro(false));
    expect(AppColors.esOscuro, isTrue);
    expect(AppColors.fondoGeneral, isNot(fondoClaro));
    expect(AppColors.textoPrincipal, isNot(textoClaro));
    expect(AppColors.fondoGeneral.computeLuminance(), lessThan(0.05));
    expect(AppColors.textoPrincipal.computeLuminance(), greaterThan(0.6));
    expect(AppTheme.tema.brightness, Brightness.dark);
    expect(AppTheme.tema.scaffoldBackgroundColor, AppColors.fondoGeneral);
    // El video de bienvenida siempre tiene el mismo gris.
    expect(AppColors.fondoIntro, const Color(0xFFF2F2F2));
  });

  testWidgets('El selector del perfil cambia el tema', (tester) async {
    final tema = TemaProvider();
    await tema.usarUsuario('ana');
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: tema,
        child: const MaterialApp(home: Scaffold(body: SelectorTemaPerfil())),
      ),
    );
    expect(find.text('Claro'), findsOneWidget);
    expect(find.text('Oscuro'), findsOneWidget);

    await tester.tap(find.text('Oscuro'));
    await tester.pumpAndSettle();
    expect(tema.modo, ModoTema.oscuro);
    expect((await SharedPreferences.getInstance()).getString('tema_modo_ana'), 'oscuro');
    expect(find.text('Celular'), findsNothing);

    await tester.tap(find.text('Claro'));
    await tester.pumpAndSettle();
    expect(tema.modo, ModoTema.claro);
  });
}
