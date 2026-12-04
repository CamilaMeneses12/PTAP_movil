/// Datos de prueba con el mismo formato de assets/datos/historico_excel.json, pero solo con dos
/// registros reales del Excel (para que las pruebas sean rápidas y no dependan del archivo completo).
const String datosPruebaExcel = '''
{
  "fisicoquimicos": [
    {
      "id": "semilla-01", "fecha": "2025-02-21", "hora": "01:20",
      "regional": "Antioquia", "centro_formacion": "Centro de los Recursos Naturales Renovables La Salada", "sede": "Sede Principal",
      "cruda_caudal_entrada": 0.7, "cruda_ph": 8.0, "cruda_turbidez": 4.68, "cruda_color": 15.0,
      "cruda_dosis_coagulante": "0.2", "filtrada_turbidez": 0.92, "filtrada_ph": 7.6,
      "clorada_turbidez": 1.61, "clorada_ph": 7.9, "clorada_color_aparente": 15.0, "clorada_cloro_residual": 2.5,
      "fuera_de_rango": true, "observaciones": "Cloro residual ligeramente alto en salida de cloración.",
      "responsable_nombre": "Diego Calderón", "created_by": "operario-1", "created_at": "2025-02-21T01:20:00",
      "puntos": [
        {"area_nombre": "Biocabaña", "turbidez": 0.0, "ph": 7.7, "color_aparente": 10.0, "cloro_residual": 1.98},
        {"area_nombre": "Agroindustria", "turbidez": 0.92, "ph": 8.0, "color_aparente": 10.0, "cloro_residual": 1.95},
        {"area_nombre": "Gastronomia", "turbidez": 0.24, "ph": 7.9, "color_aparente": 10.0, "cloro_residual": 1.5},
        {"area_nombre": "ENCC", "turbidez": 0.0, "ph": 8.0, "color_aparente": 0.0, "cloro_residual": 1.29}
      ]
    }
  ],
  "jornadas_medidores": [
    {
      "id": "jornada-excel-17feb", "fecha": "2025-02-17", "hora": "09:40",
      "responsable_lectura": "Operario PTAP", "observaciones": "Lectura inicial del ciclo de operación.",
      "consumo_total_micros": 10.5369, "consumo_macromedidor": 16.39, "agua_no_registrada": 5.8531,
      "created_by": "operario-1", "created_at": "2025-02-17T09:40:00",
      "lecturas": [
        {"medidor_id": 1, "medidor_nombre": "ENCC", "tipo_medidor": "micromedidor", "lectura_actual": 829.1496, "lectura_anterior": 828.7891, "consumo": 0.3605},
        {"medidor_id": 2, "medidor_nombre": "SENNOVA", "tipo_medidor": "micromedidor", "lectura_actual": 2810.2901, "lectura_anterior": 2807.6805, "consumo": 2.6096},
        {"medidor_id": 3, "medidor_nombre": "LABORATORIOS", "tipo_medidor": "micromedidor", "lectura_actual": 346.2334, "lectura_anterior": 346.0151, "consumo": 0.2183},
        {"medidor_id": 4, "medidor_nombre": "BIOCABAÑA", "tipo_medidor": "micromedidor", "lectura_actual": 757.0477, "lectura_anterior": 756.2597, "consumo": 0.788},
        {"medidor_id": 5, "medidor_nombre": "CAFETERIA", "tipo_medidor": "micromedidor", "lectura_actual": 39.5338, "lectura_anterior": 39.5338, "consumo": 0.0},
        {"medidor_id": 6, "medidor_nombre": "PECUARIA", "tipo_medidor": "micromedidor", "lectura_actual": 605.228, "lectura_anterior": 602.004, "consumo": 3.224},
        {"medidor_id": 7, "medidor_nombre": "AGROINDUSTRIA", "tipo_medidor": "micromedidor", "lectura_actual": 92.4428, "lectura_anterior": 91.812, "consumo": 0.6308},
        {"medidor_id": 8, "medidor_nombre": "GASTRONOMIA", "tipo_medidor": "micromedidor", "lectura_actual": 2479.5432, "lectura_anterior": 2476.8375, "consumo": 2.7057},
        {"medidor_id": 9, "medidor_nombre": "MACRO MEDIDOR", "tipo_medidor": "macromedidor", "lectura_actual": 4571.17, "lectura_anterior": 4554.78, "consumo": 16.39}
      ]
    }
  ]
}
''';
