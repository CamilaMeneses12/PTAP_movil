/// Evaluación de compatibilidad del dispositivo contra requisitos definidos POR LA PLANTA.
///
/// La app no trae requisitos oficiales: [RequisitosDispositivo.oficiales] está vacío hasta que
/// la planta los defina. Sin requisito (o sin medición) el resultado es NO SE PUEDE DETERMINAR;
/// nunca se declara CUMPLE sin evidencia.
enum ResultadoCompatibilidad {
  cumple('CUMPLE'),
  noCumple('NO CUMPLE'),
  noDeterminable('NO SE PUEDE DETERMINAR');

  final String texto;
  const ResultadoCompatibilidad(this.texto);
}

class RequisitoDispositivo {
  /// Recurso: 'ram_mb', 'almacenamiento_libre_mb', 'api_android', 'nucleos_cpu', 'frecuencia_cpu_mhz'…
  final String recurso;
  final String unidad;
  final double? minimo;
  final double? maximo;

  /// Documento o acta donde la planta fijó el requisito (obligatorio).
  final String fuente;

  const RequisitoDispositivo({required this.recurso, required this.unidad, this.minimo, this.maximo, required this.fuente});
}

class EvaluacionRecurso {
  final String recurso;
  final double? medido;
  final RequisitoDispositivo? requisito;
  final ResultadoCompatibilidad resultado;
  final String motivo;

  const EvaluacionRecurso({required this.recurso, required this.medido, required this.requisito, required this.resultado, required this.motivo});
}

class RequisitosDispositivo {
  /// Requisitos oficiales aprobados por la planta. VACÍO: aún no se han definido.
  static const List<RequisitoDispositivo> oficiales = [];

  /// Recursos que el prompt maestro pide evaluar (para listar los que faltan por definir).
  static const List<String> recursosEsperados = [
    'nucleos_cpu',
    'frecuencia_cpu_mhz',
    'ram_mb',
    'almacenamiento_libre_mb',
    'api_android',
    'conectividad_requerida',
    'tamano_max_modelos_mb',
    'latencia_max_ia_ms',
  ];

  static List<String> faltantesPorDefinir([List<RequisitoDispositivo> requisitos = oficiales]) =>
      recursosEsperados.where((r) => !requisitos.any((q) => q.recurso == r)).toList();

  /// Evalúa cada recurso medido contra su requisito.
  static List<EvaluacionRecurso> evaluar(Map<String, double?> medidos, {List<RequisitoDispositivo> requisitos = oficiales}) {
    final recursos = {...recursosEsperados, ...medidos.keys};
    return [
      for (final r in recursos) _evaluarUno(r, medidos[r], requisitos.where((q) => q.recurso == r).toList()),
    ];
  }

  static EvaluacionRecurso _evaluarUno(String recurso, double? medido, List<RequisitoDispositivo> reqs) {
    if (reqs.isEmpty) {
      return EvaluacionRecurso(recurso: recurso, medido: medido, requisito: null, resultado: ResultadoCompatibilidad.noDeterminable, motivo: 'No hay requisito oficial definido.');
    }
    if (reqs.length > 1) {
      return EvaluacionRecurso(recurso: recurso, medido: medido, requisito: null, resultado: ResultadoCompatibilidad.noDeterminable, motivo: 'Hay requisitos contradictorios para el mismo recurso.');
    }
    final q = reqs.single;
    if (q.fuente.trim().isEmpty || (q.minimo == null && q.maximo == null)) {
      return EvaluacionRecurso(recurso: recurso, medido: medido, requisito: q, resultado: ResultadoCompatibilidad.noDeterminable, motivo: 'El requisito no tiene fuente o límites.');
    }
    if (medido == null || !medido.isFinite) {
      return EvaluacionRecurso(recurso: recurso, medido: null, requisito: q, resultado: ResultadoCompatibilidad.noDeterminable, motivo: 'El recurso no fue medido.');
    }
    final ok = (q.minimo == null || medido >= q.minimo!) && (q.maximo == null || medido <= q.maximo!);
    return EvaluacionRecurso(
      recurso: recurso,
      medido: medido,
      requisito: q,
      resultado: ok ? ResultadoCompatibilidad.cumple : ResultadoCompatibilidad.noCumple,
      motivo: ok ? 'Dentro del requisito.' : 'Fuera del requisito (${q.minimo ?? '-∞'} a ${q.maximo ?? '∞'} ${q.unidad}).',
    );
  }
}
