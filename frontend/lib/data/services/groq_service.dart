import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Un mensaje de la conversación en el formato de la API (role: system | user | assistant).
class MensajeChat {
  final String rol;
  final String contenido;
  const MensajeChat(this.rol, this.contenido);

  Map<String, String> toJson() => {'role': rol, 'content': contenido};
}

class GroqException implements Exception {
  final String mensaje;
  final int? estado;
  const GroqException(this.mensaje, {this.estado});

  @override
  String toString() => mensaje;
}

/// Cliente de la API de Groq (https://console.groq.com/docs), compatible con el formato de OpenAI.
/// Tiene un plan gratuito con límites por minuto y por día. La clave la pone el usuario en la app.
class GroqService {
  static const String urlBase = 'https://api.groq.com/openai/v1';

  /// Modelo de producción rápido y disponible en el plan gratuito.
  static const String modelo = 'openai/gpt-oss-20b';

  HttpClient _cliente() => HttpClient()..connectionTimeout = const Duration(seconds: 10);

  /// Comprueba que la clave sirve (lista los modelos de la cuenta). Lanza [GroqException] si no.
  Future<void> verificarClave(String clave) async {
    final cliente = _cliente();
    try {
      final peticion = await cliente.getUrl(Uri.parse('$urlBase/models'));
      peticion.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${clave.trim()}');
      final respuesta = await peticion.close().timeout(const Duration(seconds: 15));
      final texto = await respuesta.transform(utf8.decoder).join();
      if (respuesta.statusCode != 200) {
        throw GroqException(mensajeDeError(respuesta.statusCode, texto, reintentarEn: respuesta.headers.value('retry-after')),
            estado: respuesta.statusCode);
      }
    } on SocketException {
      throw const GroqException('Sin conexión a internet. Conéctese y vuelva a intentar.');
    } on TimeoutException {
      throw const GroqException('Groq no respondió a tiempo. Revise la conexión.');
    } finally {
      cliente.close(force: true);
    }
  }

  /// Envía la conversación y devuelve la respuesta por partes, a medida que el modelo escribe.
  Stream<String> conversar(String clave, List<MensajeChat> mensajes) async* {
    final cliente = _cliente();
    try {
      final peticion = await cliente.postUrl(Uri.parse('$urlBase/chat/completions'));
      peticion.headers
        ..contentType = ContentType.json
        ..set(HttpHeaders.authorizationHeader, 'Bearer ${clave.trim()}');
      peticion.add(utf8.encode(jsonEncode({
        'model': modelo,
        'messages': [for (final m in mensajes) m.toJson()],
        'stream': true,
        // 0: la respuesta debe ser lo más estable posible (salida JSON validada contra el RAC).
        'temperature': 0,
        // El modelo razona antes de contestar: poco razonamiento (más rápido y gasta menos del
        // límite gratuito) y oculto, para que solo llegue la respuesta.
        'reasoning_effort': 'low',
        'reasoning_format': 'hidden',
        'max_completion_tokens': 1500,
      })));
      final respuesta = await peticion.close().timeout(const Duration(seconds: 60));
      if (respuesta.statusCode != 200) {
        final texto = await respuesta.transform(utf8.decoder).join();
        throw GroqException(mensajeDeError(respuesta.statusCode, texto, reintentarEn: respuesta.headers.value('retry-after')),
            estado: respuesta.statusCode);
      }
      yield* leerFlujo(respuesta.transform(utf8.decoder));
    } on SocketException {
      throw const GroqException('Sin conexión a internet. El asistente necesita internet para responder.');
    } on TimeoutException {
      throw const GroqException('Groq tardó demasiado en responder. Intente de nuevo.');
    } finally {
      cliente.close(force: true);
    }
  }

  /// Lee el flujo de eventos ("data: {...}" y al final "data: [DONE]") y entrega el texto.
  static Stream<String> leerFlujo(Stream<String> trozos) async* {
    var pendiente = '';
    await for (final trozo in trozos) {
      pendiente += trozo;
      final lineas = pendiente.split('\n');
      pendiente = lineas.removeLast();
      for (final linea in lineas) {
        final datos = linea.trim();
        if (!datos.startsWith('data:')) continue;
        final json = datos.substring(5).trim();
        if (json == '[DONE]') return;
        try {
          final texto = (jsonDecode(json) as Map)['choices']?[0]?['delta']?['content'];
          if (texto is String && texto.isNotEmpty) yield texto;
        } catch (_) {
          // Línea incompleta o de control: se ignora.
        }
      }
    }
  }

  /// Traduce los errores de la API (https://console.groq.com/docs/errors).
  static String mensajeDeError(int estado, String cuerpo, {String? reintentarEn}) {
    switch (estado) {
      case 401:
        return 'La clave de Groq no es válida. Revísela con el botón de la llave, arriba.';
      case 403:
        return 'Esta clave de Groq no tiene permiso para usar el modelo. Cree otra clave en console.groq.com.';
      case 413:
        return 'La conversación es muy larga. Bórrela (icono de la papelera) y pregunte de nuevo.';
      case 429:
        final segundos = int.tryParse(reintentarEn ?? '');
        return 'Se alcanzó el límite gratuito de Groq. '
            '${segundos != null ? 'Espere unos $segundos s' : 'Espere un momento'} y vuelva a preguntar.';
      case 498:
      case 500:
      case 502:
      case 503:
        return 'Groq está con problemas o muy ocupado. Intente de nuevo en un momento.';
    }
    try {
      final datos = jsonDecode(cuerpo);
      final mensaje = datos is Map ? (datos['error'] is Map ? datos['error']['message'] : datos['message']) : null;
      if (mensaje != null) return 'Groq respondió un error ($estado): $mensaje';
    } catch (_) {}
    return 'Groq respondió un error (HTTP $estado).';
  }
}
