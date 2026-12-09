import 'package:flutter/foundation.dart';
import '../../../data/local/almacen_clave.dart';
import '../../../data/models/item_historial_modelo.dart';
import '../../../data/models/umbral_alerta_modelo.dart';
import '../../../data/models/usuario_perfil.dart';
import '../../../data/services/groq_service.dart';
import '../../../domain/asistente/asistente_logica.dart';
import '../../../domain/rac/auditoria_rac.dart';
import '../../../domain/rac/validador_salida_ia.dart';

class MensajeAsistente {
  final bool esUsuario;
  String texto;
  bool escribiendo;
  bool error;

  /// Respuesta original del modelo (JSON validado). Es lo que se reenvía como historial,
  /// para que el modelo siga viendo el formato obligatorio.
  String? contenidoModelo;

  /// Resultado del validador del RAC para las respuestas del asistente.
  ValidacionSalidaIa? validacion;

  MensajeAsistente({required this.esUsuario, this.texto = '', this.escribiendo = false, this.error = false});
}

/// Estado del chat del Asistente PTAP, que responde con la API de Groq (plan gratuito) usando la clave del usuario.
class AsistenteProvider extends ChangeNotifier {
  /// Cuántos mensajes anteriores se reenvían para que el modelo recuerde la conversación.
  static const int memoria = 10;

  final GroqService _api;
  final AlmacenClave _almacen;
  final ValidadorSalidaIa _validador = ValidadorSalidaIa();

  AsistenteProvider({GroqService? api, AlmacenClave? almacen})
      : _api = api ?? GroqService(),
        _almacen = almacen ?? AlmacenClaveSeguro();

  String? _clave;
  bool _cargado = false;
  bool enviando = false;
  bool verificando = false;
  final List<MensajeAsistente> mensajes = [];

  bool get tieneClave => (_clave ?? '').isNotEmpty;

  /// La clave recortada para mostrarla: "gsk_a…9f3e". Nunca se muestra completa.
  String get claveOculta {
    final c = _clave ?? '';
    return c.length > 12 ? '${c.substring(0, 5)}…${c.substring(c.length - 4)}' : '••••';
  }

  Future<void> cargar() async {
    if (_cargado) return;
    _cargado = true;
    try {
      _clave = await _almacen.leer();
    } catch (e) {
      debugPrint('No se pudo leer la clave del asistente: $e');
    }
    notifyListeners();
  }

  /// Comprueba la clave con Groq y, si sirve, la guarda cifrada en el celular.
  /// Devuelve null si quedó guardada, o el mensaje de error.
  Future<String?> guardarClave(String clave) async {
    final limpia = clave.trim();
    if (limpia.isEmpty) return 'Pegue la clave de la API de Groq.';
    verificando = true;
    notifyListeners();
    try {
      await _api.verificarClave(limpia);
      await _almacen.guardar(limpia);
      _clave = limpia;
      return null;
    } on GroqException catch (e) {
      return e.mensaje;
    } catch (e) {
      return 'No se pudo verificar la clave: $e';
    } finally {
      verificando = false;
      notifyListeners();
    }
  }

  Future<void> borrarClave() async {
    await _almacen.borrar();
    _clave = null;
    notifyListeners();
  }

  void limpiarConversacion() {
    mensajes.clear();
    notifyListeners();
  }

  Future<void> enviar(
    String texto, {
    required UsuarioPerfil? perfil,
    required List<ItemHistorial> registros,
    required List<UmbralAlerta> umbrales,
  }) async {
    final pregunta = texto.trim();
    if (pregunta.isEmpty || enviando) return;
    final anteriores = mensajes.where((m) => !m.error && m.texto.isNotEmpty).toList();
    enviando = true;
    mensajes.add(MensajeAsistente(esUsuario: true, texto: pregunta));
    final respuesta = MensajeAsistente(esUsuario: false, escribiendo: true);
    mensajes.add(respuesta);
    notifyListeners();

    try {
      final clave = _clave;
      if (clave == null || clave.isEmpty) {
        throw const GroqException('Primero ponga su clave de la API de Groq (botón de la llave, arriba).');
      }
      if (perfil == null) throw const GroqException('Inicie sesión en la app para usar el asistente.');

      final sistema = AsistenteLogica.promptSistema(perfil: perfil, items: registros, umbrales: umbrales);
      final conversacion = [
        MensajeChat('system', sistema),
        for (final m in anteriores.skip(anteriores.length > memoria ? anteriores.length - memoria : 0))
          MensajeChat(m.esUsuario ? 'user' : 'assistant', m.contenidoModelo ?? m.texto),
        MensajeChat('user', pregunta),
      ];
      // La respuesta se junta completa y NO se muestra mientras llega: primero la valida el
      // software contra el esquema y el RAC (la seguridad no depende solo del prompt).
      final cruda = await _api.conversar(clave, conversacion).join();
      if (cruda.trim().isEmpty) {
        respuesta
          ..texto = 'Groq no devolvió respuesta. Intente de nuevo.'
          ..error = true;
      } else {
        final v = _validador.validar(cruda, contextoAutorizado: sistema, pregunta: pregunta, configurados: umbrales);
        respuesta
          ..validacion = v
          ..texto = v.textoParaMostrar
          ..error = !v.valida
          ..contenidoModelo = v.valida ? cruda.trim() : null;
        final j = v.json;
        await AuditoriaRac.registrar(
          idEvaluacion: j?['id_evaluacion'] is String ? j!['id_evaluacion'] as String : 'sin-id',
          origen: 'ia',
          estadoEvaluacion: j?['estado_evaluacion'] is String ? j!['estado_evaluacion'] as String : 'NO_JSON',
          resultado: j?['resultado'] is String ? j!['resultado'] as String : null,
          estadoValidacion: v.estadoValidacion,
          parametros: j?['parametros_utilizados'] is List ? (j!['parametros_utilizados'] as List).whereType<String>().toList() : const [],
          formulas: j?['formulas_utilizadas'] is List ? (j!['formulas_utilizadas'] as List).whereType<String>().toList() : const [],
          motivosRechazo: v.motivos,
        );
      }
    } on GroqException catch (e) {
      respuesta
        ..texto = e.mensaje
        ..error = true;
    } catch (e) {
      respuesta
        ..texto = 'No se pudo responder: $e'
        ..error = true;
    } finally {
      respuesta.escribiendo = false;
      enviando = false;
      notifyListeners();
    }
  }
}
