import 'package:material_ui/material_ui.dart';

/// Colores de una paleta (modo claro u oscuro).
class _Paleta {
  final Color azulMarino;
  final Color azulPrimario;
  final Color azulClaro;
  final Color turquesa;
  final Color turquesaFondo;
  final Color turquesaTexto;
  final Color fondoGeneral;
  final Color blanco;
  final Color textoPrincipal;
  final Color textoSecundario;
  final Color bordes;
  final Color critico;
  final Color criticoFondo;
  final Color advertencia;
  final Color advertenciaFondo;
  final Color advertenciaBorde;
  final Color informacion;
  final Color informacionFondo;
  final Color exito;
  final Color exitoFondo;
  final Color bannerInicio;
  final Color bannerFin;
  final Color tarjetaFin;
  final Color sombra;

  const _Paleta({
    required this.azulMarino,
    required this.azulPrimario,
    required this.azulClaro,
    required this.turquesa,
    required this.turquesaFondo,
    required this.turquesaTexto,
    required this.fondoGeneral,
    required this.blanco,
    required this.textoPrincipal,
    required this.textoSecundario,
    required this.bordes,
    required this.critico,
    required this.criticoFondo,
    required this.advertencia,
    required this.advertenciaFondo,
    required this.advertenciaBorde,
    required this.informacion,
    required this.informacionFondo,
    required this.exito,
    required this.exitoFondo,
    required this.bannerInicio,
    required this.bannerFin,
    required this.tarjetaFin,
    required this.sombra,
  });
}

/// Paleta Oficial PTAP Monitor – Fiel al diseño de Figma (App Móvil SENA)
/// ESTRICTAMENTE SIN AMARILLO. Las advertencias usan naranja (#EA7A12).
///
/// Hay una paleta clara y una oscura. [usarOscuro] cambia la activa; la app la elige según
/// la preferencia de tema del usuario (ver TemaProvider) y vuelve a dibujar todas las pantallas.
class AppColors {
  static const _Paleta _claro = _Paleta(
    azulMarino: Color(0xFF0B3B7A), // Encabezados, títulos, ícono y texto activo de navbar
    azulPrimario: Color(0xFF1565C0), // Botones, barras principales, línea "Entrada"
    azulClaro: Color(0xFFE3EEFB), // Píldora activa de barra inferior y selecciones suaves
    turquesa: Color(0xFF14B8A6), // Chip "Operativa", gauges
    turquesaFondo: Color(0xFFE6F7F5), // Fondo suave chip "Operativa"
    turquesaTexto: Color(0xFF0D9488), // Texto sobre fondo turquesa (chips, rol Consultor)
    fondoGeneral: Color(0xFFF2F2F2), // Fondo de las pantallas: el mismo gris del video de bienvenida
    blanco: Color(0xFFFFFFFF), // Tarjetas, modales y formularios
    textoPrincipal: Color(0xFF0F1E3D), // Títulos y valores grandes de alta legibilidad
    textoSecundario: Color(0xFF6B7A90), // Etiquetas, subtítulos y gris azulado
    bordes: Color(0xFFE3E9F1), // Bordes sutiles y separadores
    critico: Color(0xFFE53935), // Crítico / Error / Fuera de rango
    criticoFondo: Color(0xFFFDECEC),
    advertencia: Color(0xFFEA7A12), // Advertencia / Mantenimiento (naranja estricto)
    advertenciaFondo: Color(0xFFFDF0E4),
    advertenciaBorde: Color(0xFFFAD1AB),
    informacion: Color(0xFF1E6FD9), // Información normativa y técnica
    informacionFondo: Color(0xFFE8F1FC),
    exito: Color(0xFF16A34A), // Conforme / variación positiva / éxito
    exitoFondo: Color(0xFFE6F7F5),
    bannerInicio: Color(0xFF0B3B7A),
    bannerFin: Color(0xFF082D60),
    tarjetaFin: Color(0xFFF8FAFD),
    sombra: Color(0xFF0B3B7A),
  );

  /// Modo oscuro: fondos azul noche, tarjetas un poco más claras y colores de estado
  /// más luminosos para que se lean bien sobre fondo oscuro.
  static const _Paleta _oscuro = _Paleta(
    azulMarino: Color(0xFF5B8FD6),
    azulPrimario: Color(0xFF4C8FE8),
    azulClaro: Color(0xFF1C2F4A),
    turquesa: Color(0xFF2DD4BF),
    turquesaFondo: Color(0xFF0F2F2C),
    turquesaTexto: Color(0xFF5EEAD4),
    fondoGeneral: Color(0xFF10161F),
    blanco: Color(0xFF1A2230),
    textoPrincipal: Color(0xFFE6ECF5),
    textoSecundario: Color(0xFF9AA6B8),
    bordes: Color(0xFF2B3646),
    critico: Color(0xFFF2615E),
    criticoFondo: Color(0xFF3A1D1F),
    advertencia: Color(0xFFF59A3E),
    advertenciaFondo: Color(0xFF3A2A17),
    advertenciaBorde: Color(0xFF6B4A25),
    informacion: Color(0xFF5B9BEA),
    informacionFondo: Color(0xFF15263D),
    exito: Color(0xFF3FCF6E),
    exitoFondo: Color(0xFF12301F),
    bannerInicio: Color(0xFF1B3A66),
    bannerFin: Color(0xFF122849),
    tarjetaFin: Color(0xFF1E2736),
    sombra: Color(0xFF000000),
  );

  static _Paleta _p = _claro;

  /// true si la paleta activa es la oscura.
  static bool get esOscuro => identical(_p, _oscuro);

  /// Cambia la paleta activa. Quien lo llame debe volver a dibujar la app (TemaProvider).
  static void usarOscuro(bool oscuro) => _p = oscuro ? _oscuro : _claro;

  // Paleta principal
  static Color get azulMarino => _p.azulMarino;
  static Color get azulPrimario => _p.azulPrimario;
  static Color get azulInstitucional => _p.azulPrimario; // Alias coherente para acciones principales
  static Color get azulClaro => _p.azulClaro;
  static Color get turquesa => _p.turquesa;
  static Color get turquesaFondo => _p.turquesaFondo;
  static Color get turquesaTexto => _p.turquesaTexto;
  static Color get fondoGeneral => _p.fondoGeneral;

  /// Fondo del video de bienvenida (animacion.mp4). Fijo: el video siempre tiene ese gris.
  static const Color fondoIntro = Color(0xFFF2F2F2);

  static Color get blanco => _p.blanco;
  static Color get superficie => _p.blanco; // Superficie de tarjetas
  static Color get textoPrincipal => _p.textoPrincipal;
  static Color get textoSecundario => _p.textoSecundario;
  static Color get bordes => _p.bordes;

  // Estados y alertas normativas (Res. 2115 de 2007) - CERO AMARILLO
  static Color get critico => _p.critico;
  static Color get criticoFondo => _p.criticoFondo;
  static Color get error => _p.critico; // Alias error
  static Color get errorFondo => _p.criticoFondo;

  static Color get advertencia => _p.advertencia;
  static Color get advertenciaFondo => _p.advertenciaFondo;
  static Color get advertenciaBorde => _p.advertenciaBorde;
  static Color get alerta => _p.advertencia; // Alias alerta -> Naranja (NO amarillo)
  static Color get alertaFondo => _p.advertenciaFondo;
  static Color get alertaBorde => _p.advertenciaBorde;

  static Color get informacion => _p.informacion;
  static Color get informacionFondo => _p.informacionFondo;
  static Color get azulTecnologico => _p.informacion; // Elementos tecnológicos e interactivos

  static Color get exito => _p.exito;
  static Color get exitoFondo => _p.exitoFondo;
  static Color get verdeAmbiental => _p.exito; // Verde normativo Res. 2115

  // Gradientes institucionales
  static LinearGradient get gradienteAzul => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [azulMarino, azulPrimario],
      );

  static LinearGradient get gradienteBanner => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_p.bannerInicio, _p.bannerFin],
      );

  static LinearGradient get gradienteAgua => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [azulPrimario, turquesa],
      );

  static LinearGradient get gradienteTarjeta => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [blanco, _p.tarjetaFin],
      );

  // Sombras ultra suaves fieles a Figma (en oscuro, negras y algo más marcadas)
  static List<BoxShadow> get sombraSuave => [
        BoxShadow(color: _p.sombra.withAlpha(esOscuro ? 60 : 10), blurRadius: 16, offset: const Offset(0, 4)),
      ];

  static List<BoxShadow> get sombraTarjeta => [
        BoxShadow(color: _p.sombra.withAlpha(esOscuro ? 70 : 12), blurRadius: 20, offset: const Offset(0, 6)),
      ];

  static List<BoxShadow> get sombraElevada => [
        BoxShadow(color: _p.sombra.withAlpha(esOscuro ? 90 : 20), blurRadius: 24, offset: const Offset(0, 8)),
      ];

  // Aliases de compatibilidad
  static Color get senaVerde => azulPrimario;
  static Color get senaVerdeOscuro => azulMarino;
  static Color get senaAzul => azulMarino;
  static Color get aguaPrimario => azulPrimario;
  static Color get aguaSecundario => turquesa;
  static Color get aguaFondo => fondoGeneral;
  static Color get borde => bordes;
  static Color get neutroGris => textoSecundario;
}
