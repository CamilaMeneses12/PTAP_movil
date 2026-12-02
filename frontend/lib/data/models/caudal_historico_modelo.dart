/// Caudal histórico de la Quebrada La Seca: solo la fecha y el caudal en L/s, sin las
/// mediciones de un aforo (tabla caudales_historicos, importada del Excel de caudales).
class CaudalHistorico {
  final DateTime fecha;
  final double caudalLS;

  const CaudalHistorico({required this.fecha, required this.caudalLS});

  factory CaudalHistorico.fromMap(Map<String, dynamic> map) => CaudalHistorico(
        fecha: DateTime.parse(map['fecha'].toString()),
        caudalLS: (map['caudal_l_s'] as num?)?.toDouble() ?? double.parse(map['caudal_l_s'].toString()),
      );

  Map<String, dynamic> toMap() => {
        'fecha': '${fecha.year.toString().padLeft(4, '0')}-${fecha.month.toString().padLeft(2, '0')}-'
            '${fecha.day.toString().padLeft(2, '0')}',
        'caudal_l_s': caudalLS,
      };
}

/// Un punto de la gráfica de caudal: un aforo completo o un caudal histórico.
class PuntoCaudal {
  final DateTime fecha;
  final double caudalLS;

  /// true si viene de un aforo registrado (con ancho, profundidades y tiempos).
  final bool esAforo;

  const PuntoCaudal({required this.fecha, required this.caudalLS, required this.esAforo});
}
