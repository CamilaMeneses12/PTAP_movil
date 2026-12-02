import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:planta_agua/core/constants/app_colors.dart';
import 'package:planta_agua/data/local/almacen_local.dart';
import 'package:planta_agua/data/local/cache_sincronizable.dart';
import 'package:planta_agua/data/local/datos_historicos_excel.dart';
import 'package:planta_agua/presentation/alerts/providers/alertas_provider.dart';

import 'datos_prueba_excel.dart';

/// Configuración común de todas las pruebas: cada prueba empieza con el almacén del celular
/// vacío y en memoria (sin archivos), para que los datos de una no se filtren a otra.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // La alerta de prueba de Notificaciones alteraría los conteos que verifican las pruebas.
  AlertasProvider.incluirAlertaPrueba = false;
  setUp(() {
    // Cada prueba empieza con la paleta clara (alguna prueba activa la oscura).
    AppColors.usarOscuro(false);
    AlmacenLocal.instancia = AlmacenMemoria();
    // Solo dos registros del Excel en vez del archivo completo: pruebas rápidas y predecibles.
    DatosHistoricosExcel.reiniciar(datosPruebaExcel);
    CacheSincronizable.reiniciar();
  });
  await testMain();
}
