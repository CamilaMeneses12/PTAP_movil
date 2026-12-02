import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cómo se ve la app: clara u oscura.
enum ModoTema { claro, oscuro }

/// Tema elegido por cada usuario. Se guarda por usuario en el celular, así en un equipo
/// compartido cada persona ve la app como la dejó. Sin sesión (login) la app se ve clara.
class TemaProvider extends ChangeNotifier {
  static const _prefijo = 'tema_modo_';

  String? _usuarioId;
  ModoTema _modo = ModoTema.claro;

  ModoTema get modo => _modo;

  bool get esOscuro => _modo == ModoTema.oscuro;

  /// Carga el tema del usuario que acaba de entrar (o vuelve a claro al cerrar sesión).
  Future<void> usarUsuario(String? usuarioId) async {
    if (usuarioId == _usuarioId) return;
    _usuarioId = usuarioId;
    var modo = ModoTema.claro;
    if (usuarioId != null) {
      try {
        final guardado = (await SharedPreferences.getInstance()).getString('$_prefijo$usuarioId');
        modo = ModoTema.values.firstWhere((m) => m.name == guardado, orElse: () => ModoTema.claro);
      } catch (e) {
        debugPrint('No se pudo leer el tema guardado: $e');
      }
    }
    // Si mientras se leía entró otro usuario, no se pisa su tema.
    if (usuarioId != _usuarioId) return;
    _modo = modo;
    notifyListeners();
  }

  Future<void> cambiar(ModoTema modo) async {
    _modo = modo;
    notifyListeners();
    final id = _usuarioId;
    if (id == null) return;
    try {
      await (await SharedPreferences.getInstance()).setString('$_prefijo$id', modo.name);
    } catch (e) {
      debugPrint('No se pudo guardar el tema: $e');
    }
  }
}
