import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:planta_agua/core/theme/app_theme.dart';
import 'package:planta_agua/data/local/almacen_clave.dart';
import 'package:planta_agua/data/models/item_historial_modelo.dart';
import 'package:planta_agua/data/models/usuario_perfil.dart';
import 'package:planta_agua/data/repositories/umbrales_repository.dart';
import 'package:planta_agua/data/services/groq_service.dart';
import 'package:planta_agua/domain/asistente/asistente_logica.dart';
import 'package:planta_agua/domain/rac/rac_embebido.dart';
import 'package:planta_agua/presentation/asistente/providers/asistente_provider.dart';
import 'package:planta_agua/presentation/asistente/screens/asistente_screen.dart';
import 'package:planta_agua/presentation/auth/providers/auth_provider.dart';
import 'package:planta_agua/presentation/history/providers/historial_provider.dart';
import 'package:planta_agua/presentation/settings/providers/umbrales_provider.dart';

/// Groq de mentira: no usa la red y responde un JSON fijo con el formato obligatorio del RAC.
class GroqFalso extends GroqService {
  static const claveBuena = 'gsk_clave_de_prueba_1234';
  List<MensajeChat>? ultimaConversacion;
  int errorAlConversar = 0;

  @override
  Future<void> verificarClave(String clave) async {
    if (clave != claveBuena) throw GroqException(GroqService.mensajeDeError(401, ''), estado: 401);
  }

  @override
  Stream<String> conversar(String clave, List<MensajeChat> mensajes) async* {
    ultimaConversacion = mensajes;
    if (errorAlConversar != 0) throw GroqException(GroqService.mensajeDeError(errorAlConversar, ''), estado: errorAlConversar);
    yield '{"id_evaluacion":"EV-prueba","estado_evaluacion":"INDETERMINADO","resultado":null,'
        '"parametros_utilizados":[],"formulas_utilizadas":[],"version_rac":"${RacEmbebido.version}",';
    yield '"datos_entrada":{},"justificacion":[],"advertencias":[],"parametros_faltantes":[],'
        '"nivel_confianza":null,"estado_validacion":"PENDIENTE_VALIDACION","respuesta":"El cloro está bajo."}';
  }
}

UsuarioPerfil _perfil(String rol, {String id = 'yo', String nombre = 'Ana Pérez'}) => UsuarioPerfil(
      id: id,
      nombreCompleto: nombre,
      correo: 'ana@ptap.test',
      rol: rol,
      activo: true,
      createdAt: DateTime(2026, 1, 1),
    );

ItemHistorial _item(String responsable, {String? creadoPorId, bool alerta = false, String titulo = 'Calidad del Agua'}) => ItemHistorial(
      id: '$responsable-$titulo',
      tipo: TipoRegistroHistorial.fisicoquimico,
      fecha: DateTime(2026, 11, 20),
      hora: '08:00',
      titulo: titulo,
      subtitulo: 'pH: 7.1 | Cloro: 0.2 mg/L',
      responsable: responsable,
      creadoPorId: creadoPorId,
      tieneAlerta: alerta,
      mensajeAlerta: alerta ? 'Cloro residual bajo' : null,
      objetoOriginal: null,
    );

void main() {
  group('El prompt solo lleva lo que el rol puede ver', () {
    final items = [
      _item('Otro Operario', creadoPorId: 'otro', titulo: 'Registro ajeno'),
      _item('Ana Pérez', creadoPorId: 'yo', alerta: true, titulo: 'Registro propio'),
    ];

    test('El operario solo ve sus registros', () {
      final visibles = AsistenteLogica.registrosVisibles(items, _perfil('operario'));
      expect(visibles.map((i) => i.titulo), ['Registro propio']);
      final prompt = AsistenteLogica.promptSistema(perfil: _perfil('operario'), items: items, umbrales: UmbralesRepository.predeterminados());
      expect(prompt, contains('Registro propio'));
      expect(prompt, isNot(contains('Registro ajeno')));
      expect(prompt, contains('FUERA DE RANGO: Cloro residual bajo'));
      expect(prompt, contains('Cloro residual libre: 0,3–2 mg/L'));
    });

    test('El consultor SIGA y el administrador ven todos', () {
      expect(AsistenteLogica.registrosVisibles(items, _perfil('consultor_siga')).length, 2);
      expect(AsistenteLogica.registrosVisibles(items, _perfil('administrador')).length, 2);
    });

    test('Sin registros visibles lo dice en vez de dejar el modelo adivinar', () {
      final prompt = AsistenteLogica.promptSistema(perfil: _perfil('operario', id: 'nadie', nombre: 'Nadie'), items: items, umbrales: const []);
      expect(prompt, contains('- Ninguno.'));
    });
  });

  group('Lectura del flujo de Groq', () {
    test('Junta el texto de los eventos aunque lleguen partidos y para en [DONE]', () async {
      final trozos = Stream.fromIterable([
        'data: {"choices":[{"delta":{"role":"assistant","content":""}}]}\n',
        'data: {"choices":[{"delta":{"content":"Hola"}}]}\ndata: {"choi',
        'ces":[{"delta":{"content":", operario"}}]}\n\n',
        ': keep-alive\n',
        'data: [DONE]\n',
        'data: {"choices":[{"delta":{"content":"no debe salir"}}]}\n',
      ]);
      expect((await GroqService.leerFlujo(trozos).toList()).join(), 'Hola, operario');
    });

    test('Los errores de la API se explican en español', () {
      expect(GroqService.mensajeDeError(401, ''), contains('no es válida'));
      expect(GroqService.mensajeDeError(429, '', reintentarEn: '12'), contains('12 s'));
      expect(GroqService.mensajeDeError(422, '{"error":{"message":"bad param"}}'), contains('bad param'));
    });
  });

  group('Proveedor del asistente', () {
    test('Una clave inválida no se guarda; una válida se guarda cifrada y se ve recortada', () async {
      final almacen = AlmacenClaveMemoria();
      final prov = AsistenteProvider(api: GroqFalso(), almacen: almacen);
      await prov.cargar();
      expect(prov.tieneClave, isFalse);

      expect(await prov.guardarClave('   '), contains('Pegue'));
      expect(await prov.guardarClave('gsk_mala_0000000000'), contains('no es válida'));
      expect(almacen.valor, isNull);

      expect(await prov.guardarClave('  ${GroqFalso.claveBuena} '), isNull);
      expect(almacen.valor, GroqFalso.claveBuena);
      expect(prov.claveOculta, isNot(contains('prueba')));

      await prov.borrarClave();
      expect(prov.tieneClave, isFalse);
      expect(almacen.valor, isNull);
    });

    test('Envía el contexto de la planta y recuerda la conversación', () async {
      final api = GroqFalso();
      final prov = AsistenteProvider(api: api, almacen: AlmacenClaveMemoria(GroqFalso.claveBuena));
      await prov.cargar();
      final registros = [_item('Ana Pérez', creadoPorId: 'yo')];

      await prov.enviar('¿Cómo va el cloro?', perfil: _perfil('operario'), registros: registros, umbrales: const []);
      expect(prov.mensajes.last.texto, 'El cloro está bajo.');
      expect(prov.mensajes.last.error, isFalse);
      expect(api.ultimaConversacion!.first.rol, 'system');
      expect(api.ultimaConversacion!.first.contenido, contains('Ana Pérez'));

      await prov.enviar('¿Y qué hago?', perfil: _perfil('operario'), registros: registros, umbrales: const []);
      expect(api.ultimaConversacion!.map((m) => m.rol), ['system', 'user', 'assistant', 'user']);
      // El historial reenvía el JSON validado, no el texto mostrado.
      expect(api.ultimaConversacion![2].contenido, contains('"respuesta":"El cloro está bajo."'));
    });

    test('Sin clave o con el límite gratuito agotado explica qué hacer', () async {
      final sinClave = AsistenteProvider(api: GroqFalso(), almacen: AlmacenClaveMemoria());
      await sinClave.cargar();
      await sinClave.enviar('Hola', perfil: _perfil('operario'), registros: const [], umbrales: const []);
      expect(sinClave.mensajes.last.error, isTrue);
      expect(sinClave.mensajes.last.texto, contains('clave'));

      final api = GroqFalso()..errorAlConversar = 429;
      final limitado = AsistenteProvider(api: api, almacen: AlmacenClaveMemoria(GroqFalso.claveBuena));
      await limitado.cargar();
      await limitado.enviar('Hola', perfil: _perfil('operario'), registros: const [], umbrales: const []);
      expect(limitado.mensajes.last.texto, contains('límite gratuito'));
    });
  });

  testWidgets('La pantalla pide la clave, la guarda y luego responde', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final sesion = SesionUsuarioProvider()..establecerPerfilPrueba(_perfil('operario'));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: sesion),
          ChangeNotifierProvider(create: (_) => HistorialProvider()),
          ChangeNotifierProvider(create: (_) => UmbralesProvider()),
          ChangeNotifierProvider(create: (_) => AsistenteProvider(api: GroqFalso(), almacen: AlmacenClaveMemoria())),
        ],
        // Con el tema real de la app: así se detectan botones que el tema no deja dibujar.
        child: MaterialApp(theme: AppTheme.tema, home: const AsistenteScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Falta la clave de la API de Groq'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('campo_clave')), GroqFalso.claveBuena);
    await tester.tap(find.byKey(const Key('guardar_clave')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Groq conectado'), findsOneWidget);
    expect(find.byKey(const Key('campo_clave')), findsNothing);
    // Espera a que se oculte el aviso "Clave verificada", que tapa la barra de envío.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('campo_pregunta')), '¿Cómo va el cloro?');
    await tester.tap(find.byKey(const Key('enviar_pregunta')));
    await tester.pumpAndSettle();
    expect(find.text('El cloro está bajo.'), findsOneWidget);
  });
}
