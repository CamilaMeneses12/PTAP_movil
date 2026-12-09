import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../data/services/groq_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../../history/providers/historial_provider.dart';
import '../../settings/providers/umbrales_provider.dart';
import '../providers/asistente_provider.dart';

/// Chat del Asistente PTAP con la API de Groq (plan gratuito). El usuario pone su clave una sola vez.
class AsistenteScreen extends StatefulWidget {
  const AsistenteScreen({super.key});

  @override
  State<AsistenteScreen> createState() => _AsistenteScreenState();
}

class _AsistenteScreenState extends State<AsistenteScreen> {
  final _texto = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AsistenteProvider>().cargar();
      final historial = context.read<HistorialProvider>();
      if (historial.todosLosItems.isEmpty && !historial.cargando) historial.cargarHistorial();
    });
  }

  @override
  void dispose() {
    _texto.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final texto = _texto.text;
    if (texto.trim().isEmpty) return;
    _texto.clear();
    final asistente = context.read<AsistenteProvider>();
    final envio = asistente.enviar(
      texto,
      perfil: context.read<SesionUsuarioProvider>().perfil,
      registros: context.read<HistorialProvider>().todosLosItems,
      umbrales: context.read<UmbralesProvider>().umbrales,
    );
    _bajar();
    await envio;
    _bajar();
  }

  void _bajar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final a = context.watch<AsistenteProvider>();

    return Scaffold(
      backgroundColor: AppColors.fondoGeneral,
      appBar: AppBar(
        backgroundColor: AppColors.azulMarino,
        foregroundColor: Colors.white,
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => context.pop()),
        title: const Text('Asistente PTAP', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Borrar conversación',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: a.mensajes.isEmpty ? null : a.limpiarConversacion,
          ),
          IconButton(
            key: const Key('ajustes_asistente'),
            tooltip: 'Clave de Groq',
            icon: const Icon(Icons.key_rounded),
            onPressed: () => _mostrarAjustes(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.blanco,
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            child: Row(
              children: [
                Icon(a.tieneClave ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    size: 14, color: a.tieneClave ? AppColors.exito : AppColors.textoSecundario),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    a.tieneClave
                        ? 'Groq conectado · ${GroqService.modelo} · necesita internet'
                        : 'Falta la clave de la API de Groq',
                    key: const Key('estado_groq'),
                    style: TextStyle(fontSize: 11, color: AppColors.textoSecundario),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.only(bottom: 12),
              children: [
                if (!a.tieneClave) const _TarjetaClave(),
                if (a.mensajes.isEmpty)
                  const _Bienvenida()
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: Column(children: [for (final m in a.mensajes) _Burbuja(mensaje: m)]),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              color: AppColors.blanco,
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('campo_pregunta'),
                      controller: _texto,
                      enabled: a.tieneClave,
                      maxLength: 1000,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _enviar(),
                      decoration: InputDecoration(
                        hintText: a.tieneClave ? 'Pregunte sobre la planta o sus registros' : 'Ponga primero la clave de Groq',
                        counterText: '',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    key: const Key('enviar_pregunta'),
                    onPressed: (a.enviando || !a.tieneClave) ? null : _enviar,
                    icon: a.enviando
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarAjustes(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.blanco,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (hoja) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(hoja).viewInsets.bottom),
        child: const SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(4, 16, 4, 24),
          child: _TarjetaClave(enAjustes: true),
        ),
      ),
    );
  }
}

/// Dónde se pone la clave de la API de Groq (o se ve, se cambia o se quita).
class _TarjetaClave extends StatefulWidget {
  final bool enAjustes;
  const _TarjetaClave({this.enAjustes = false});

  @override
  State<_TarjetaClave> createState() => _TarjetaClaveState();
}

class _TarjetaClaveState extends State<_TarjetaClave> {
  final _clave = TextEditingController();
  bool _ocultar = true;
  bool _cambiando = false;
  String? _error;

  @override
  void dispose() {
    _clave.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    setState(() => _error = null);
    final error = await context.read<AsistenteProvider>().guardarClave(_clave.text);
    if (!mounted) return;
    setState(() => _error = error);
    if (error == null) {
      _clave.clear();
      _cambiando = false;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Clave verificada y guardada en el celular.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = context.watch<AsistenteProvider>();
    final pedirClave = !a.tieneClave || _cambiando;

    return _Caja(
      icono: Icons.key_rounded,
      titulo: 'Clave de la API de Groq (gratis)',
      hijos: [
        if (!pedirClave) ...[
          Text('Clave guardada: ${a.claveOculta}', key: const Key('clave_guardada'), style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                key: const Key('quitar_clave'),
                onPressed: a.borrarClave,
                child: Text('Quitar clave', style: TextStyle(color: AppColors.critico)),
              ),
              const SizedBox(width: 4),
              OutlinedButton(onPressed: () => setState(() => _cambiando = true), child: const Text('Cambiar clave')),
            ],
          ),
        ] else ...[
          Text(
            '1. Entre a console.groq.com y cree una cuenta gratuita (con Google o su correo).\n'
            '2. En "API Keys" toque "Create API Key" y copie la clave (empieza por "gsk_").\n'
            '3. Péguela aquí. Se guarda cifrada solo en este celular.\n'
            'El plan gratuito permite unas 30 preguntas por minuto y 1.000 al día.',
            style: TextStyle(fontSize: 12, color: AppColors.textoSecundario, height: 1.4),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('campo_clave'),
            controller: _clave,
            obscureText: _ocultar,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'Clave de la API',
              hintText: 'gsk_…',
              isDense: true,
              suffixIcon: IconButton(
                icon: Icon(_ocultar ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                onPressed: () => setState(() => _ocultar = !_ocultar),
              ),
            ),
            onSubmitted: (_) => _guardar(),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_error!, key: const Key('error_clave'), style: TextStyle(fontSize: 12, color: AppColors.critico)),
            ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (_cambiando)
                TextButton(onPressed: () => setState(() => _cambiando = false), child: const Text('Cancelar')),
              const SizedBox(width: 4),
              ElevatedButton(
                key: const Key('guardar_clave'),
                // El tema global pide ancho mínimo infinito (Size.fromHeight); dentro de un Row
                // eso impide dibujar el botón. Aquí se le da un ancho mínimo finito.
                style: ElevatedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: a.verificando ? null : _guardar,
                child: Text(a.verificando ? 'Verificando…' : 'Guardar clave'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Bienvenida extends StatelessWidget {
  const _Bienvenida();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.smart_toy_outlined, size: 48, color: AppColors.azulPrimario),
            SizedBox(height: 12),
            Text('Pregúnteme por los rangos normativos o por sus registros', textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textoPrincipal)),
            SizedBox(height: 6),
            Text(
              'Ej.: "¿Mi último registro tiene algo fuera de rango?" o "¿Cuál es el rango del cloro residual?"\n'
              'Solo verá los registros que su rol le permite consultar.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.textoSecundario),
            ),
          ],
        ),
      ),
    );
  }
}

class _Burbuja extends StatelessWidget {
  final MensajeAsistente mensaje;
  const _Burbuja({required this.mensaje});

  @override
  Widget build(BuildContext context) {
    final propio = mensaje.esUsuario;
    final color = propio ? AppColors.azulPrimario : (mensaje.error ? AppColors.criticoFondo : AppColors.blanco);
    final tinta = propio ? Colors.white : (mensaje.error ? AppColors.critico : AppColors.textoPrincipal);
    return Align(
      alignment: propio ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          border: propio ? null : Border.all(color: AppColors.bordes),
        ),
        child: mensaje.escribiendo && mensaje.texto.isEmpty
            ? Text('Pensando…', style: TextStyle(fontSize: 13, color: AppColors.textoSecundario, fontStyle: FontStyle.italic))
            : SelectableText(mensaje.texto, style: TextStyle(fontSize: 14, color: tinta, height: 1.35)),
      ),
    );
  }
}

class _Caja extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final List<Widget> hijos;
  const _Caja({required this.icono, required this.titulo, required this.hijos});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.blanco,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bordes),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(icono, size: 18, color: AppColors.azulPrimario),
            const SizedBox(width: 6),
            Expanded(child: Text(titulo, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 8),
          ...hijos,
        ],
      ),
    );
  }
}
