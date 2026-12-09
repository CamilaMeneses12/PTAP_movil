import 'package:flutter_test/flutter_test.dart';
import 'package:planta_agua/data/local/datos_historicos_excel.dart';
import 'package:planta_agua/domain/calculations/estadisticas_perfil.dart';
import 'package:planta_agua/data/models/item_historial_modelo.dart';
import 'package:planta_agua/data/models/usuario_perfil.dart';

void main() {
  // Para leer los assets de la app (rootBundle) en una prueba sin widgets.
  TestWidgetsFlutterBinding.ensureInitialized();

  test('El archivo de la app trae todos los registros reales del Excel', () async {
    DatosHistoricosExcel.reiniciar(); // el archivo real, no los datos de prueba
    final fisico = await DatosHistoricosExcel.fisicoquimicos();
    final jornadas = await DatosHistoricosExcel.jornadas();

    expect(fisico, hasLength(267));
    expect(fisico.expand((r) => r.puntosControl), hasLength(927));
    expect(jornadas, hasLength(285));
    expect(jornadas.expand((j) => j.lecturas), hasLength(2354));

    // 21/02/2025, primera fila real del DO-F-070.
    final primero = fisico.firstWhere((r) => r.fecha == DateTime(2025, 2, 21));
    expect(primero.hora, '01:20');
    expect(primero.cloradaCloroResidual, 2.5);
    expect(primero.puntosControl.map((p) => p.areaNombre), ['Biocabaña', 'Agroindustria', 'Gastronomia', 'ENCC']);
    expect(primero.createdBy, 'juanprada@gmail.com');

    // 17/02/2025: mismo balance que las celdas "Total" y "Agua en pérdida" del Excel.
    final jornada = jornadas.firstWhere((j) => j.fecha == DateTime(2025, 2, 17));
    expect(jornada.consumoTotalMicros, closeTo(10.5369, 1e-4));
    expect(jornada.consumoMacromedidor, closeTo(16.39, 1e-4));
    expect(jornada.aguaNoRegistrada, closeTo(5.8531, 1e-4));
  });

  test('Los registros marcados con el correo del operario son suyos', () {
    final operario = UsuarioPerfil(
      id: 'usr-123', nombreCompleto: 'Juan Prada', correo: 'JuanPrada@gmail.com', rol: 'operario',
      activo: true, createdAt: DateTime(2026, 1, 1),
    );
    final item = ItemHistorial(
      id: 'x', tipo: TipoRegistroHistorial.fisicoquimico, fecha: DateTime(2025, 2, 21), hora: '01:20',
      titulo: 'Calidad del Agua', subtitulo: '', responsable: 'juanprada@gmail.com',
      creadoPorId: 'juanprada@gmail.com', tieneAlerta: false, objetoOriginal: null,
    );
    expect(EstadisticasPerfil.esDelUsuario(item, operario), isTrue);
  });
}
