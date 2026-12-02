import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../data/services/asistente_api_service.dart';

/// Conexión con el servidor de la planta (servidor_ia) para generar el token MCP con el que
/// un asistente de IA externo (por ejemplo Claude Code) consulta los datos de la planta.
/// Es independiente del chat del Asistente PTAP, que usa DeepSeek.
class McpProvider extends ChangeNotifier {
  static const _claveUrl = 'asistente_url_servidor';

  final AsistenteApiService Function(String url) _crearApi;

  McpProvider({AsistenteApiService Function(String url)? crearApi}) : _crearApi = crearApi ?? AsistenteApiService.new;

  String urlServidor = '';
  SesionAsistente? sesion;

  /// Token del servidor MCP generado en esta sesión (solo en memoria).
  TokenMcp? tokenMcp;
  bool _cargado = false;

  AsistenteApiService get _api => _crearApi(urlServidor);

  /// Dirección del servidor MCP: la misma API con la ruta /mcp.
  String get urlMcp => urlServidor.isEmpty ? '' : '${urlServidor.replaceAll(RegExp(r'/+$'), '')}/mcp';

  Future<void> cargar() async {
    if (_cargado) return;
    _cargado = true;
    try {
      urlServidor = (await SharedPreferences.getInstance()).getString(_claveUrl) ?? '';
    } catch (_) {}
    notifyListeners();
  }

  Future<void> cambiarUrl(String url) async {
    urlServidor = url.trim();
    sesion = null;
    tokenMcp = null;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setString(_claveUrl, urlServidor);
    } catch (_) {}
  }

  /// Devuelve null si entró, o el mensaje de error.
  Future<String?> entrar(String correo, String clave) async {
    try {
      sesion = await _api.entrar(correo, clave);
      notifyListeners();
      return null;
    } on AsistenteApiException catch (e) {
      return e.mensaje;
    } catch (e) {
      return 'No se pudo iniciar sesión: $e';
    }
  }

  /// Genera un token MCP con la sesión iniciada. Devuelve null si salió bien, o el mensaje de error.
  Future<String?> generarTokenMcp() async {
    final s = sesion;
    if (s == null) return 'Primero inicie sesión en el servidor.';
    try {
      tokenMcp = await _api.tokenMcp(s.token);
      notifyListeners();
      return null;
    } on AsistenteApiException catch (e) {
      if (e.estado == 401) {
        sesion = null;
        notifyListeners();
      }
      return e.mensaje;
    } catch (e) {
      return 'No se pudo generar el token: $e';
    }
  }

  void salir() {
    sesion = null;
    tokenMcp = null;
    notifyListeners();
  }
}
