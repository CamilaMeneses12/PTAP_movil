import '../../data/models/item_historial_modelo.dart';
import '../../data/models/umbral_alerta_modelo.dart';
import '../../data/models/usuario_perfil.dart';
import '../calculations/estadisticas_perfil.dart';
import '../rac/prompt_restringido.dart';

/// Reglas del asistente que no dependen de la interfaz (se prueban en test/asistente_test.dart).
class AsistenteLogica {
  /// Cuántos registros recientes se le pasan al modelo como contexto.
  static const int registrosEnContexto = 10;

  /// Registros que esta persona puede ver: el operario solo los suyos; el administrador
  /// y el consultor SIGA, todos. Lo que no está en el prompt, el modelo no lo puede revelar.
  static List<ItemHistorial> registrosVisibles(List<ItemHistorial> items, UsuarioPerfil perfil,
      {int limite = registrosEnContexto}) {
    final visibles = perfil.esOperario ? items.where((i) => EstadisticasPerfil.esDelUsuario(i, perfil)) : items;
    return visibles.take(limite).toList();
  }

  /// Prompt restringido (taxonomía A–K) con el RAC y los datos de la planta que se envía a Groq.
  static String promptSistema({
    required UsuarioPerfil perfil,
    required List<ItemHistorial> items,
    required List<UmbralAlerta> umbrales,
  }) {
    final rangos = umbrales.map((u) => '${u.nombre}: ${u.rangoTexto}').join('; ');
    final registros = registrosVisibles(items, perfil).map((i) {
      final d = i.fecha;
      final fecha = '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} ${i.hora}';
      final estado = i.tieneAlerta ? 'FUERA DE RANGO: ${i.mensajeAlerta ?? 'revisar'}' : 'dentro de rango';
      return '- $fecha, ${i.titulo}: ${i.subtitulo} ($estado). Responsable: ${i.responsable}.';
    }).join('\n');

    // Contexto autorizado de la planta (sección C del prompt restringido). Los rangos que
    // valen para evaluar son los del RAC (sección D); estos son los configurados en la app y
    // se envían para que una diferencia con el RAC se reporte como CONFLICTO.
    final datosPlanta = 'Planta: ${perfil.plantaNombre}, planta de tratamiento de agua potable en Colombia.\n'
        'Persona: ${perfil.nombreCompleto} (rol: ${perfil.rol}).\n'
        'Rangos configurados en la app: ${rangos.isEmpty ? 'no disponibles' : rangos}.\n'
        'Registros recientes que esta persona puede consultar:\n${registros.isEmpty ? '- Ninguno.' : registros}';
    return PromptRestringido.construir(datosPlanta: datosPlanta);
  }
}
