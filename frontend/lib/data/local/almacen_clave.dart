import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Dónde se guarda la clave de la API del asistente.
abstract class AlmacenClave {
  Future<String?> leer();
  Future<void> guardar(String clave);
  Future<void> borrar();
}

/// En el celular: cifrada con el almacén seguro de Android (Keystore), nunca en texto plano.
class AlmacenClaveSeguro implements AlmacenClave {
  static const _nombre = 'groq_api_key';

  /// Clave de la versión anterior del asistente (DeepSeek): ya no se usa y se borra.
  static const _anterior = 'deepseek_api_key';

  final FlutterSecureStorage _almacen;

  AlmacenClaveSeguro([FlutterSecureStorage? almacen]) : _almacen = almacen ?? const FlutterSecureStorage();

  @override
  Future<String?> leer() async {
    try {
      await _almacen.delete(key: _anterior);
    } catch (_) {}
    return _almacen.read(key: _nombre);
  }

  @override
  Future<void> guardar(String clave) => _almacen.write(key: _nombre, value: clave);

  @override
  Future<void> borrar() => _almacen.delete(key: _nombre);
}

/// Para pruebas: en memoria.
class AlmacenClaveMemoria implements AlmacenClave {
  String? valor;
  AlmacenClaveMemoria([this.valor]);

  @override
  Future<String?> leer() async => valor;

  @override
  Future<void> guardar(String clave) async => valor = clave;

  @override
  Future<void> borrar() async => valor = null;
}
