import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/routes/app_routes.dart';
import '../../../data/models/usuario_perfil.dart';
import '../providers/auth_provider.dart';

// Colores del diseño del login que no están en la paleta de la app.
const _fondoLogin = Color(0xFFF3F6FA);
const _textoSuave = Color(0xFF4A5A70);
const _subtituloEncabezado = Color(0xFFCFE0F7);
const _fondoCampo = Color(0xFFF7FAFD);
const _bordeCampo = Color(0xFFC9D6E5);
const _verdeOperario = Color(0xFF15803D);
const _naranjaSiga = Color(0xFFB45309);

/// Cuánto se monta la tarjeta de bienvenida sobre el borde inferior del encabezado.
const double _solapeTarjeta = 28;

/// Pantalla de inicio de sesión: encabezado institucional con degradado, tarjeta de acceso
/// y botones de demostración por rol.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _correoController = TextEditingController();
  final _claveController = TextEditingController();
  bool _ocultarClave = true;

  @override
  void dispose() {
    _correoController.dispose();
    _claveController.dispose();
    super.dispose();
  }

  Future<void> _manejarIngreso() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = context.read<SesionUsuarioProvider>();
    final exito = await authProvider.iniciarSesion(
      _correoController.text.trim(),
      _claveController.text,
    );

    if (!exito && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(authProvider.mensajeError ?? 'Error de autenticación'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  void _iniciarModoDemo(String rol) {
    final authProvider = context.read<SesionUsuarioProvider>();
    String nombre = 'Carlos Gómez (Operario)';
    if (rol == 'administrador') nombre = 'Diego Calderón (Administrador)';
    if (rol == 'consultor_siga') nombre = 'Auditor SIGA (La Salada)';

    authProvider.establecerPerfilPrueba(
      UsuarioPerfil(
        id: 'demo-$rol',
        nombreCompleto: nombre,
        correo: 'demo.$rol@sena.edu.co',
        rol: rol,
        activo: true,
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<SesionUsuarioProvider>();
    final cargando = authProvider.estado == EstadoAuth.cargando;

    // Íconos claros en la barra de estado, que queda sobre el encabezado azul.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _fondoLogin,
        body: LayoutBuilder(
          builder: (context, constraints) {
            // Ocupa al menos toda la pantalla (la tarjeta queda centrada en el espacio libre);
            // con el teclado abierto o en pantallas pequeñas, todo se desplaza.
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      const _LoginHeader(),
                      // La tarjeta empieza justo bajo el encabezado y se monta un poco sobre su
                      // borde inferior (diseño compacto, sin espacio vacío entre los dos).
                      Transform.translate(
                        offset: const Offset(0, -_solapeTarjeta),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 440),
                            child: _tarjetaLogin(cargando),
                          ),
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 16),
                      _AccesoDemo(
                        alOperario: () => _iniciarModoDemo('operario'),
                        alAdmin: () => _iniciarModoDemo('administrador'),
                        alSiga: () => _iniciarModoDemo('consultor_siga'),
                      ),
                      SizedBox(height: 28 + MediaQuery.of(context).padding.bottom),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _tarjetaLogin(bool cargando) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.bordes),
        boxShadow: [
          BoxShadow(color: AppColors.azulMarino.withValues(alpha: 0.08), blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Bienvenido',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.textoPrincipal),
            ),
            const SizedBox(height: 4),
            const Text(
              'Ingresa para registrar los datos de hoy',
              style: TextStyle(fontSize: 14, color: _textoSuave),
            ),
            const SizedBox(height: 14),
            const _Etiqueta('Correo institucional'),
            const SizedBox(height: 6),
            TextFormField(
              controller: _correoController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              style: TextStyle(fontSize: 15, color: AppColors.textoPrincipal),
              decoration: _decoracionCampo(hint: 'nombre@sena.edu.co'),
              validator: (valor) {
                if (valor == null || valor.trim().isEmpty) {
                  return 'Ingresa tu correo institucional';
                }
                if (!valor.contains('@')) {
                  return 'Ingresa un correo válido';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            const _Etiqueta('Contraseña'),
            const SizedBox(height: 6),
            TextFormField(
              controller: _claveController,
              obscureText: _ocultarClave,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => cargando ? null : _manejarIngreso(),
              style: TextStyle(fontSize: 15, color: AppColors.textoPrincipal),
              decoration: _decoracionCampo(
                hint: 'Ingresa tu contraseña',
                suffixIcon: IconButton(
                  tooltip: _ocultarClave ? 'Mostrar contraseña' : 'Ocultar contraseña',
                  icon: Icon(
                    _ocultarClave ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    color: _textoSuave,
                    size: 20,
                  ),
                  onPressed: () => setState(() => _ocultarClave = !_ocultarClave),
                ),
              ),
              validator: (valor) {
                if (valor == null || valor.isEmpty) {
                  return 'Ingresa tu contraseña';
                }
                return null;
              },
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: cargando ? null : _manejarIngreso,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.azulPrimario,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: AppColors.azulPrimario.withValues(alpha: 0.7),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: cargando
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                      )
                    : const Text('Iniciar sesión', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: () => context.push(AppRoutes.registro),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.azulPrimario,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
                child: Text(
                  'Crear nueva cuenta',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.azulPrimario,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _decoracionCampo({String? hint, Widget? suffixIcon}) {
    OutlineInputBorder borde(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: 1.5),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 15, color: Color(0xFF94A3B8)),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: _fondoCampo,
      isDense: true,
      // Con texto de 15 sp, el campo queda de ~52 px de alto.
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      enabledBorder: borde(_bordeCampo),
      focusedBorder: borde(AppColors.azulPrimario),
      errorBorder: borde(AppColors.error),
      focusedErrorBorder: borde(AppColors.error),
    );
  }
}

/// Etiqueta encima de cada campo del formulario.
class _Etiqueta extends StatelessWidget {
  final String texto;
  const _Etiqueta(this.texto);

  @override
  Widget build(BuildContext context) {
    return Text(
      texto,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textoPrincipal),
    );
  }
}

/// Franja superior con degradado, ondas, logo, nombre de la planta y subtítulo.
class _LoginHeader extends StatelessWidget {
  const _LoginHeader();

  // Más alta que la barra de estado + contenido, para que el logo y el título no queden pegados arriba.
  static const double alto = 320;

  @override
  Widget build(BuildContext context) {
    const radio = BorderRadius.vertical(bottom: Radius.circular(24));
    return Container(
      width: double.infinity,
      height: alto,
      decoration: BoxDecoration(
        borderRadius: radio,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.azulMarino, AppColors.azulPrimario],
        ),
        boxShadow: [
          BoxShadow(color: AppColors.azulMarino.withValues(alpha: 0.18), blurRadius: 20, offset: const Offset(0, 8)),
        ],
      ),
      child: ClipRRect(
        borderRadius: radio,
        child: Stack(
          children: [
            // Ondas sutiles pegadas al borde inferior de la franja.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 80,
              child: CustomPaint(painter: _WavesPainter(turquesa: AppColors.turquesa)),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                // Abajo deja libre lo que la tarjeta se monta sobre el encabezado: el subtítulo
                // queda completo a la vista.
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 26 + _solapeTarjeta),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          'imagenes/login.jpeg',
                          width: 42,
                          height: 42,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Icon(Icons.water_drop_rounded, size: 30, color: AppColors.azulPrimario),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'PTAP La Salada',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Planta de Tratamiento de Agua Potable · SENA',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: _subtituloEncabezado),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dos ondas suaves al fondo del encabezado: blanca al 7 % y turquesa al 18 %.
class _WavesPainter extends CustomPainter {
  final Color turquesa;
  const _WavesPainter({required this.turquesa});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final blanca = Path()
      ..moveTo(0, h * 0.35)
      ..cubicTo(w * 0.25, h * 0.05, w * 0.5, h * 0.65, w * 0.75, h * 0.3)
      ..cubicTo(w * 0.87, h * 0.12, w * 0.95, h * 0.2, w, h * 0.28)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(blanca, Paint()..color = Colors.white.withValues(alpha: 0.07));

    final turquesaOnda = Path()
      ..moveTo(0, h * 0.7)
      ..cubicTo(w * 0.3, h * 0.45, w * 0.55, h * 0.95, w * 0.8, h * 0.6)
      ..cubicTo(w * 0.9, h * 0.48, w * 0.96, h * 0.52, w, h * 0.58)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(turquesaOnda, Paint()..color = turquesa.withValues(alpha: 0.18));
  }

  @override
  bool shouldRepaint(covariant _WavesPainter oldDelegate) => oldDelegate.turquesa != turquesa;
}

/// Fila fija abajo con los accesos de demostración por rol.
class _AccesoDemo extends StatelessWidget {
  final VoidCallback alOperario;
  final VoidCallback alAdmin;
  final VoidCallback alSiga;

  const _AccesoDemo({required this.alOperario, required this.alAdmin, required this.alSiga});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          const Text('Demo:', style: TextStyle(fontSize: 12, color: _textoSuave)),
          _BotonRolDemo(titulo: 'Operario', color: _verdeOperario, onTap: alOperario),
          _BotonRolDemo(titulo: 'Admin', color: AppColors.azulMarino, onTap: alAdmin),
          _BotonRolDemo(titulo: 'SIGA', color: _naranjaSiga, onTap: alSiga),
        ],
      ),
    );
  }
}

/// Botón tipo píldora para entrar en modo demostración con un rol.
class _BotonRolDemo extends StatelessWidget {
  final String titulo;
  final Color color;
  final VoidCallback onTap;

  const _BotonRolDemo({required this.titulo, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(18);
    return Material(
      color: Colors.white,
      borderRadius: radio,
      child: InkWell(
        onTap: onTap,
        borderRadius: radio,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: radio,
            border: Border.all(color: _bordeCampo),
          ),
          // widthFactor 1: la píldora mide lo que su texto (sin esto ocupa todo el ancho).
          child: Center(
            widthFactor: 1,
            child: Text(
              titulo,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
            ),
          ),
        ),
      ),
    );
  }
}
