import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:planta_agua/data/models/usuario_perfil.dart';
import 'package:planta_agua/presentation/alerts/providers/alertas_provider.dart';
import 'package:planta_agua/presentation/auth/providers/auth_provider.dart';
import 'package:planta_agua/presentation/physicochemical/providers/fisicoquimico_provider.dart';
import 'package:planta_agua/presentation/physicochemical/screens/formulario_fisicoquimico_screen.dart';

/// El formulario tiene un aviso previo de Flutter (ListTile dentro de un DecoratedBox con color)
/// que no tiene que ver con la validación; se ignora solo ese aviso.
Future<void> sinAvisoListTile(Future<void> Function() cuerpo) async {
  final original = FlutterError.onError;
  FlutterError.onError = (d) {
    if (d.exceptionAsString().contains('ListTile background color')) return;
    original?.call(d);
  };
  try {
    await cuerpo();
  } finally {
    FlutterError.onError = original;
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  Future<FisicoquimicoProvider> abrirFormulario(WidgetTester tester) async {
    // Pantalla ancha: con la fuente de pruebas los encabezados del formulario se desbordan en 432 dp.
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final fisico = FisicoquimicoProvider();
    final sesion = SesionUsuarioProvider()
      ..establecerPerfilPrueba(UsuarioPerfil(
        id: 'karol',
        nombreCompleto: 'Karol Operaria',
        correo: 'karol@ptap.test',
        rol: 'operario',
        activo: true,
        createdAt: DateTime(2026, 1, 1),
      ));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: sesion),
          ChangeNotifierProvider(create: (_) => AlertasProvider()),
          ChangeNotifierProvider.value(value: fisico),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: '/nuevo',
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => const Scaffold(body: Text('Lista')),
                routes: [GoRoute(path: 'nuevo', builder: (_, _) => const FormularioFisicoquimicoScreen())],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return fisico;
  }

  Future<void> escribir(WidgetTester tester, String etiqueta, String texto) async {
    final campo = find.widgetWithText(TextFormField, etiqueta).first;
    await tester.scrollUntilVisible(campo, 200, scrollable: find.byType(Scrollable).first);
    await tester.enterText(campo, texto);
    await tester.pump();
  }

  Future<void> guardar(WidgetTester tester) async {
    final boton = find.text('Guardar Formato DO-F-070');
    await tester.scrollUntilVisible(boton, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(boton);
    await tester.pumpAndSettle();
  }

  testWidgets('pH 77 no deja guardar y explica el rango 0–14', (tester) async {
    await sinAvisoListTile(() async {
      final fisico = await abrirFormulario(tester);
      final antes = fisico.registros.length;
      await escribir(tester, 'pH', '77');
      await guardar(tester);
      expect(find.text('El pH debe estar entre 0 y 14'), findsOneWidget);
      expect(fisico.registros.length, antes);
    });
  });

  testWidgets('texto en un campo numérico no deja guardar', (tester) async {
    await sinAvisoListTile(() async {
      final fisico = await abrirFormulario(tester);
      final antes = fisico.registros.length;
      await escribir(tester, 'Dosis coagulante', 'minima');
      await guardar(tester);
      expect(find.text('Escriba solo números (use coma o punto decimal)'), findsOneWidget);
      expect(fisico.registros.length, antes);
    });
  });

  testWidgets('caudal de entrada 0,015 L/s pide confirmar como dato atípico', (tester) async {
    await sinAvisoListTile(() async {
      final fisico = await abrirFormulario(tester);
      final antes = fisico.registros.length;
      await escribir(tester, 'Caudal entrada', '0,015');
      await guardar(tester);
      expect(find.text('Dato atípico, ¿confirmar?'), findsOneWidget);

      await tester.tap(find.text('Corregir'));
      await tester.pumpAndSettle();
      expect(fisico.registros.length, antes);

      await guardar(tester);
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();
      expect(fisico.registros.length, antes + 1);
      expect(fisico.registros.any((r) => r.crudaCaudalEntrada == 0.015 && r.horasOperacion == 24), isTrue);
    });
  });
}
