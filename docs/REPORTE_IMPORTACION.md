# Reporte de importación de los Excel de `formatos/`

Generado el 07/12/2026 por `database/importar_formatos_excel.py`.

## Resumen

| Qué | Cantidad | Archivo SQL |
|---|---|---|
| Caudales mensuales históricos | 25 | `database/importacion_excel_1_caudal.sql` |
| Aforo completo (23/10/2026, 8.87 L/s) | 1 | `database/importacion_excel_1_caudal.sql` |
| Registros DO-F-070 (calidad del agua) | 267 | `database/importacion_excel_2_calidad_agua.sql` |
| Mediciones en puntos de la red | 927 | `database/importacion_excel_2_calidad_agua.sql` |
| Jornadas de medidores | 285 | `database/importacion_excel_3_medidores.sql` |
| Lecturas de medidores | 2354 | `database/importacion_excel_3_medidores.sql` |

Registros DO-F-070 con algún valor fuera de rango: 179.

Regional, centro y sede no están en el Excel: se guardan como "Antioquia", "Centro de los Recursos Naturales Renovables La Salada" y "Sede Principal".

Todos los registros quedan a nombre del operario que los tomó, la cuenta **juanprada@gmail.com**: se guardan como creados por esa cuenta y con su nombre completo como responsable (el Excel no trae el responsable). La cuenta debe existir en la app antes de ejecutar los SQL.

## Correcciones y datos omitidos (revisar en el Excel)

Las filas son las del Excel. Lo omitido no se inventa: si se corrige en el Excel, basta con volver a generar y ejecutar los SQL.

### Caudal Quebrada La Seca (3)

- Aforo completo del 23/10/2026 (8.87 L/s) → se importa como aforo real.
- Fila 60: 01/11/2026 sin caudal registrado → omitida.
- Fila 61: 01/12/2026 sin caudal registrado → omitida.

### Calidad del agua (DO-F-070) (143)

- Fila 10: '29.0' en la columna Fecha (fila de ejemplo) → omitida.
- Fila 15: pH en ENCC = 77.0 es imposible → no se importa ese valor.
- Fila 26: fecha escrita como texto '26-ferb' → se tomó 26/02/2025.
- Fila 41: 04/03/2025 sin hora → se guarda 00:00.
- Fila 46: 05/03/2025 sin hora → se guarda 00:00.
- Fila 51: 06/03/2025 sin hora → se guarda 00:00.
- Fila 53: 07/03/2025 sin hora → se guarda 00:00.
- Fila 58: 10/03/2025 sin hora → se guarda 00:00.
- Fila 63: 11/03/2025 sin hora → se guarda 00:00.
- Fila 69: 12/03/2025 sin hora → se guarda 00:00.
- Fila 74: 13/03/2025 sin hora → se guarda 00:00.
- Fila 79: 14/03/2025 sin hora → se guarda 00:00.
- Fila 84: 17/03/2025 sin hora → se guarda 00:00.
- Fila 90: 18/03/2025 sin hora → se guarda 00:00.
- Fila 92: 19/03/2025 sin hora → se guarda 00:00.
- Fila 92: pH agua cruda = 78.0 es imposible → no se importa ese valor.
- Fila 97: 20/03/2025 sin hora → se guarda 00:00.
- Fila 102: 21/03/2025 sin hora → se guarda 00:00.
- Fila 108: 25/03/2025 sin hora → se guarda 00:00.
- Fila 113: fecha escrita como texto '26-mr' → se tomó 26/03/2025.
- Fila 113: 26/03/2025 sin hora → se guarda 00:00.
- Fila 119: 27/03/2025 sin hora → se guarda 00:00.
- Fila 124: 28/03/2025 sin hora → se guarda 00:00.
- Fila 129: 31/03/2025 sin hora → se guarda 00:00.
- Fila 134: fecha escrita como texto '01-abril' → se tomó 01/04/2025.
- Fila 134: 01/04/2025 sin hora → se guarda 00:00.
- Fila 137: turbidez en Gastronomia 'En mantenimiento ' no es un número → no se importa ese valor.
- Fila 139: fecha escrita como texto '02-abril' → se tomó 02/04/2025.
- Fila 139: 02/04/2025 sin hora → se guarda 00:00.
- Fila 142: turbidez en Gastronomia 'En mantenimiento ' no es un número → no se importa ese valor.
- Fila 144: fecha escrita como texto '3-abril' → se tomó 03/04/2025.
- Fila 144: 03/04/2025 sin hora → se guarda 00:00.
- Fila 147: turbidez en Gastronomia 'En mantenimiento ' no es un número → no se importa ese valor.
- Fila 149: fecha escrita como texto '4- abril' → se tomó 04/04/2025.
- Fila 149: 04/04/2025 sin hora → se guarda 00:00.
- Fila 154: fecha escrita como texto '7-abril' → se tomó 07/04/2025.
- Fila 154: 07/04/2025 sin hora → se guarda 00:00.
- Fila 159: 08/04/2025 sin hora → se guarda 00:00.
- Fila 164: 09/04/2025 sin hora → se guarda 00:00.
- Fila 169: 10/04/2025 sin hora → se guarda 00:00.
- Fila 174: fecha escrita como texto '11-abr' → se tomó 11/04/2025.
- Fila 174: 11/04/2025 sin hora → se guarda 00:00.
- Fila 179: fecha escrita como texto '21-abr' → se tomó 21/04/2025.
- Fila 179: 21/04/2025 sin hora → se guarda 00:00.
- Fila 184: fecha escrita como texto '22-abr' → se tomó 22/04/2025.
- Fila 184: 22/04/2025 sin hora → se guarda 00:00.
- Fila 189: fecha escrita como texto '23-abr' → se tomó 23/04/2025.
- Fila 189: 23/04/2025 sin hora → se guarda 00:00.
- Fila 194: fecha escrita como texto '24-abr' → se tomó 24/04/2025.
- Fila 194: 24/04/2025 sin hora → se guarda 00:00.
- Fila 197: turbidez en Gastronomia '0 .04' no es un número → no se importa ese valor.
- Fila 199: fecha escrita como texto '25-abr' → se tomó 25/04/2025.
- Fila 199: 25/04/2025 sin hora → se guarda 00:00.
- Fila 199: dureza agua cruda '>200' no es un número → no se importa ese valor.
- Fila 201: pH en Agroindustria = 79.0 es imposible → no se importa ese valor.
- Fila 204: fecha escrita como texto '28-abr' → se tomó 28/04/2025.
- Fila 204: 28/04/2025 sin hora → se guarda 00:00.
- Fila 209: fecha escrita como texto '29-abr' → se tomó 29/04/2025.
- Fila 209: 29/04/2025 sin hora → se guarda 00:00.
- Fila 214: fecha escrita como texto '30-abr' → se tomó 30/04/2025.
- Fila 214: 30/04/2025 sin hora → se guarda 00:00.
- Fila 219: 02/05/2025 sin hora → se guarda 00:00.
- Fila 224: 05/05/2025 sin hora → se guarda 00:00.
- Fila 229: 06/05/2025 sin hora → se guarda 00:00.
- Fila 234: 07/05/2025 sin hora → se guarda 00:00.
- Fila 239: 08/05/2025 sin hora → se guarda 00:00.
- Fila 239: caudal de entrada = 0 (casilla sin llenar) → no se importa ese valor.
- Fila 244: 09/05/2025 sin hora → se guarda 00:00.
- Fila 249: 12/05/2025 sin hora → se guarda 00:00.
- Fila 254: 13/05/2025 sin hora → se guarda 00:00.
- Fila 254: caudal de entrada = 0 (casilla sin llenar) → no se importa ese valor.
- Fila 259: 14/05/2025 sin hora → se guarda 00:00.
- Fila 264: 15/05/2025 sin hora → se guarda 00:00.
- Fila 269: 16/05/2025 sin hora → se guarda 00:00.
- Fila 274: 19/05/2025 sin hora → se guarda 00:00.
- Fila 279: 20/05/2025 sin hora → se guarda 00:00.
- Fila 284: 21/05/2025 sin hora → se guarda 00:00.
- Fila 289: 22/05/2025 sin hora → se guarda 00:00.
- Fila 294: 23/05/2025 sin hora → se guarda 00:00.
- Fila 304: 27/05/2025 sin hora → se guarda 00:00.
- Fila 309: 28/05/2025 sin hora → se guarda 00:00.
- Fila 314: 29/05/2025 sin hora → se guarda 00:00.
- Fila 319: 30/05/2025 sin hora → se guarda 00:00.
- Fila 324: 03/06/2025 sin hora → se guarda 00:00.
- Fila 329: 04/06/2025 sin hora → se guarda 00:00.
- Fila 334: 05/06/2025 sin hora → se guarda 00:00.
- Fila 339: 06/06/2025 sin hora → se guarda 00:00.
- Fila 344: 09/06/2025 sin hora → se guarda 00:00.
- Fila 349: 10/06/2025 sin hora → se guarda 00:00.
- Fila 354: 11/06/2025 sin hora → se guarda 00:00.
- Fila 359: 12/06/2025 sin hora → se guarda 00:00.
- Fila 364: 13/06/2025 sin hora → se guarda 00:00.
- Fila 369: 16/06/2025 sin hora → se guarda 00:00.
- Fila 374: 17/06/2025 sin hora → se guarda 00:00.
- Fila 379: 18/06/2025 sin hora → se guarda 00:00.
- Fila 384: 19/06/2025 sin hora → se guarda 00:00.
- Fila 389: 20/06/2025 sin hora → se guarda 00:00.
- Fila 394: 21/06/2025 sin hora → se guarda 00:00.
- Fila 399: 23/06/2025 sin hora → se guarda 00:00.
- Fila 404: 24/06/2025 sin hora → se guarda 00:00.
- Fila 409: 25/06/2025 sin hora → se guarda 00:00.
- Fila 414: 26/06/2025 sin hora → se guarda 00:00.
- Fila 419: 27/06/2025 sin hora → se guarda 00:00.
- Fila 424: 28/06/2025 sin hora → se guarda 00:00.
- Fila 429: 30/06/2025 sin hora → se guarda 00:00.
- Fila 434: 01/07/2025 sin hora → se guarda 00:00.
- Fila 439: 02/07/2025 sin hora → se guarda 00:00.
- Fila 444: 03/07/2025 sin hora → se guarda 00:00.
- Fila 449: 04/07/2025 sin hora → se guarda 00:00.
- Fila 454: 07/07/2025 sin hora → se guarda 00:00.
- Fila 459: 08/07/2025 sin hora → se guarda 00:00.
- Fila 464: 09/07/2025 sin hora → se guarda 00:00.
- Fila 469: fecha escrita como texto '10.jul' → se tomó 10/07/2025.
- Fila 469: 10/07/2025 sin hora → se guarda 00:00.
- Fila 474: 11/07/2025 sin hora → se guarda 00:00.
- Fila 479: 14/07/2025 sin hora → se guarda 00:00.
- Fila 514: 25/07/2025 sin hora → se guarda 00:00.
- Fila 519: 28/07/2025 sin hora → se guarda 00:00.
- Fila 524: 19/07/2025 sin hora → se guarda 00:00.
- Fila 559: 07/08/2025 sin hora → se guarda 00:00.
- Fila 564: 08/08/2025 sin hora → se guarda 00:00.
- Fila 679: color agua cruda = 1215.0 es imposible → no se importa ese valor.
- Fila 704: 18/09/2025 sin hora → se guarda 00:00.
- Fila 774: pH agua cruda = 80.0 es imposible → no se importa ese valor.
- Fila 854: pH agua tratada = 75.0 es imposible → no se importa ese valor.
- Fila 934: caudal de entrada = 0 (casilla sin llenar) → no se importa ese valor.
- Fila 994: fecha 18/12/2026 fuera de 2025–hoy (posible año mal digitado) → registro omitido.
- Fila 999: fecha 19/12/2026 fuera de 2025–hoy (posible año mal digitado) → registro omitido.
- Fila 1004: fecha 22/12/2026 fuera de 2025–hoy (posible año mal digitado) → registro omitido.
- Fila 1009: fecha 23/12/2026 fuera de 2025–hoy (posible año mal digitado) → registro omitido.
- Fila 1014: fecha 24/12/2026 fuera de 2025–hoy (posible año mal digitado) → registro omitido.
- Fila 1019: fecha 25/12/2026 fuera de 2025–hoy (posible año mal digitado) → registro omitido.
- Fila 1024: fecha 26/12/2026 fuera de 2025–hoy (posible año mal digitado) → registro omitido.
- Fila 1089: pH agua tratada = 75.0 es imposible → no se importa ese valor.
- Fila 1415: 19/06/2026 sin hora → se guarda 00:00.
- Fila 409: 25/06/2025 sin ningún valor → omitido.
- Fila 419: 27/06/2025 sin ningún valor → omitido.
- Fila 514: 25/07/2025 sin ningún valor → omitido.
- Fila 519: 28/07/2025 sin ningún valor → omitido.
- Fila 524: 19/07/2025 sin ningún valor → omitido.
- Fila 559: 07/08/2025 sin ningún valor → omitido.
- Fila 564: 08/08/2025 sin ningún valor → omitido.
- Fila 1415: 19/06/2026 sin ningún valor → omitido.

### Medidores (111)

- Fila 73: fecha escrita como texto '25-FERB-25' → se tomó 25/02/2025.
- Fila 109: jornada del 03/03/2025 sin hora → se guarda 00:00.
- Fila 334: jornada del 08/04/2025 sin hora → se guarda 00:00.
- Fila 343: jornada del 09/04/2025 sin hora → se guarda 00:00.
- Fila 352: jornada del 10/04/2025 sin hora → se guarda 00:00.
- Fila 361: jornada del 11/04/2025 sin hora → se guarda 00:00.
- Fila 370: jornada del 14/04/2025 sin hora → se guarda 00:00.
- Fila 379: jornada del 15/04/2025 sin hora → se guarda 00:00.
- Fila 388: jornada del 16/04/2025 sin hora → se guarda 00:00.
- Fila 397: jornada del 19/04/2025 sin hora → se guarda 00:00.
- Fila 406: jornada del 21/04/2025 sin hora → se guarda 00:00.
- Fila 415: jornada del 22/04/2025 sin hora → se guarda 00:00.
- Fila 424: jornada del 23/04/2025 sin hora → se guarda 00:00.
- Fila 433: jornada del 24/04/2025 sin hora → se guarda 00:00.
- Fila 442: jornada del 25/04/2025 sin hora → se guarda 00:00.
- Fila 451: jornada del 28/04/2025 sin hora → se guarda 00:00.
- Fila 460: jornada del 29/04/2025 sin hora → se guarda 00:00.
- Fila 469: jornada del 30/04/2025 sin hora → se guarda 00:00.
- Fila 478: jornada del 02/05/2025 sin hora → se guarda 00:00.
- Fila 487: jornada del 05/05/2025 sin hora → se guarda 00:00.
- Fila 496: jornada del 06/05/2025 sin hora → se guarda 00:00.
- Fila 505: jornada del 07/05/2025 sin hora → se guarda 00:00.
- Fila 514: jornada del 08/05/2025 sin hora → se guarda 00:00.
- Fila 523: jornada del 09/05/2025 sin hora → se guarda 00:00.
- Fila 532: jornada del 12/05/2025 sin hora → se guarda 00:00.
- Fila 541: jornada del 13/05/2025 sin hora → se guarda 00:00.
- Fila 550: jornada del 14/05/2025 sin hora → se guarda 00:00.
- Fila 559: jornada del 15/05/2025 sin hora → se guarda 00:00.
- Fila 568: jornada del 16/05/2025 sin hora → se guarda 00:00.
- Fila 577: jornada del 19/05/2025 sin hora → se guarda 00:00.
- Fila 586: jornada del 20/05/2025 sin hora → se guarda 00:00.
- Fila 811: jornada del 18/07/2025 sin hora → se guarda 00:00.
- Fila 820: fecha escrita como texto '28/072025' → se tomó 28/07/2025.
- Fila 1054: jornada del 11/09/2025 sin hora → se guarda 00:00.
- Fila 2449: jornada del 07/07/2026 sin hora → se guarda 00:00.
- Fila 2458: jornada del 08/07/2026 sin hora → se guarda 00:00.
- Fila 2467: jornada del 09/07/2026 sin hora → se guarda 00:00.
- Fila 2476: jornada del 10/07/2026 sin hora → se guarda 00:00.
- Fila 2611: jornada del 03/08/2026 sin hora → se guarda 00:00.
- Fila 2782: jornada del 01/09/2026 sin hora → se guarda 00:00.
- Fila 2980: jornada del 01/10/2026 sin hora → se guarda 00:00.
- Fila 3124: fecha 26/10/2023 fuera de 2025–hoy (posible año mal digitado) → registro omitido.
- Fila 46 (20/02/2025, MIC-01): lectura 825.1621 no cuadra con la anterior 829.1496 (error de digitación) → no se importa.
- Fila 946 (21/08/2025, MIC-01): lectura 12269.5742 no cuadra con la anterior 1267.5493 (error de digitación) → no se importa.
- Fila 1522 (03/12/2025, MIC-01): lectura 1242.5413 no cuadra con la anterior 1439.9913 (error de digitación) → no se importa.
- Fila 1873 (18/03/2026, MIC-01): lectura 11628.9722 no cuadra con la anterior 1624.8059 (error de digitación) → no se importa.
- Fila 1523 (03/12/2025, MIC-02): lectura 3907.0827 no cuadra con la anterior 3907.9827 (error de digitación) → no se importa.
- Fila 1595 (03/02/2026, MIC-02): la lectura pasó de 3907.9827 a 3907.9817 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 1649 (11/02/2026, MIC-02): lectura 3207.9817 no cuadra con la anterior 3907.9817 (error de digitación) → no se importa.
- Fila 1811 (09/03/2026, MIC-02): la lectura pasó de 3907.9827 a 3907.9817 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 1892 (20/03/2026, MIC-02): la lectura pasó de 3907.9817 a 0.5477 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 2135 (12/05/2026, MIC-02): lectura 161.2738 no cuadra con la anterior 161.2761 (error de digitación) → no se importa.
- Fila 2144 (13/05/2026, MIC-02): lectura 116.2738 no cuadra con la anterior 161.2761 (error de digitación) → no se importa.
- Fila 2396 (25/06/2026, MIC-02): lectura 321.3572 no cuadra con la anterior 324.1862 (error de digitación) → no se importa.
- Fila 318 (04/04/2025, MIC-03): la lectura pasó de 355.3399 a 354.58 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 831 (29/07/2025, MIC-03): lectura 342.2312 no cuadra con la anterior 373.7887 (error de digitación) → no se importa.
- Fila 1479 (26/11/2025, MIC-03): lectura 403.1693 no cuadra con la anterior 403.4445 (error de digitación) → no se importa.
- Fila 1551 (11/12/2025, MIC-03): lectura 407.8601 no cuadra con la anterior 407.9827 (error de digitación) → no se importa.
- Fila 1569 (15/12/2025, MIC-03): lectura 408.2658 no cuadra con la anterior 408.9827 (error de digitación) → no se importa.
- Fila 1587 (17/12/2025, MIC-03): lectura 408.5508 no cuadra con la anterior 408.9827 (error de digitación) → no se importa.
- Fila 1668 (13/02/2026, MIC-03): lectura 4271.2695 no cuadra con la anterior 421.1419 (error de digitación) → no se importa.
- Fila 1767 (02/03/2026, MIC-03): lectura 413.52 no cuadra con la anterior 423.1799 (error de digitación) → no se importa.
- Fila 2010 (21/04/2026, MIC-03): la lectura pasó de 438.7399 a 430.9668 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 220 (19/03/2025, MIC-04): lectura 168.8658 no cuadra con la anterior 768.5267 (error de digitación) → no se importa.
- Fila 265 (27/03/2025, MIC-04): la lectura pasó de 772.986 a 771.7441 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 328 (07/04/2025, MIC-04): lectura 774.4978 no cuadra con la anterior 775.3032 (error de digitación) → no se importa.
- Fila 1534 (04/12/2025, MIC-04): la lectura pasó de 880.4446 a 1.3062 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 1867 (17/03/2026, MIC-04): lectura 41.6421 no cuadra con la anterior 43.7311 (error de digitación) → no se importa.
- Fila 1436 (19/11/2025, MIC-05): lectura 58.0654 no cuadra con la anterior 58.1065 (error de digitación) → no se importa.
- Fila 1769 (02/03/2026, MIC-05): la lectura pasó de 68.562 a 60.561 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 1814 (09/03/2026, MIC-05): la lectura pasó de 60.562 a 60.561 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 1859 (16/03/2026, MIC-05): la lectura pasó de 60.5699 a 60.561 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 2192 (21/05/2026, MIC-05): la lectura pasó de 60.562 a 6056.2 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 2228 (27/05/2026, MIC-05): la lectura pasó de 6059.2 a 60.562 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 2246 (29/05/2026, MIC-05): la lectura pasó de 60.562 a 6056.2 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 2282 (04/06/2026, MIC-05): la lectura pasó de 6056.2 a 60.562 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 285 (31/03/2025, MIC-06): la lectura pasó de 710.101 a 707.49 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 1626 (06/02/2026, MIC-06): lectura 60.561 no cuadra con la anterior 1163.092 (error de digitación) → no se importa.
- Fila 1941 (27/03/2026, MIC-06): lectura 1265.945 no cuadra con la anterior 1269.599 (error de digitación) → no se importa.
- Fila 2130 (11/05/2026, MIC-06): lectura 1326.339 no cuadra con la anterior 1326.399 (error de digitación) → no se importa.
- Fila 2148 (13/05/2026, MIC-06): la lectura pasó de 1337.978 a 1331.978 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 2445 (06/07/2026, MIC-06): la lectura pasó de 1424.909 a 1423.949 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 853 (31/07/2025, MIC-07): lectura 21.4225 no cuadra con la anterior 215.4225 (error de digitación) → no se importa.
- Fila 1051 (10/09/2025, MIC-07): la lectura pasó de 215.4228 a 215.4225 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 1231 (10/10/2025, MIC-07): la lectura pasó de 215.4225 a 0.1827 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 2005 (20/04/2026, MIC-07): lectura 3332.9073 no cuadra con la anterior 59.0778 (error de digitación) → no se importa.
- Fila 2050 (27/04/2026, MIC-07): lectura 60.8406 no cuadra con la anterior 60.9977 (error de digitación) → no se importa.
- Fila 179 (12/03/2025, MIC-08): lectura 2115.2124 no cuadra con la anterior 2514.3943 (error de digitación) → no se importa.
- Fila 215 (18/03/2025, MIC-08): lectura 2118.8642 no cuadra con la anterior 2518.7425 (error de digitación) → no se importa.
- Fila 251 (25/03/2025, MIC-08): la lectura pasó de 2519.4067 a 2419.2439 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 269 (27/03/2025, MIC-08): la lectura pasó de 2421.1715 a 2522.6993 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 323 (04/04/2025, MIC-08): lectura 2527.7447 no cuadra con la anterior 2528.2909 (error de digitación) → no se importa.
- Fila 656 (29/05/2025, MIC-08): lectura 2559.0162 no cuadra con la anterior 2654.7338 (error de digitación) → no se importa.
- Fila 926 (15/08/2025, MIC-08): lectura 836.2848 no cuadra con la anterior 2828.5056 (error de digitación) → no se importa.
- Fila 1394 (10/11/2025, MIC-08): lectura 3010.9346 no cuadra con la anterior 3085.6074 (error de digitación) → no se importa.
- Fila 1439 (19/11/2025, MIC-08): lectura 3111.2748 no cuadra con la anterior 3115.4822 (error de digitación) → no se importa.
- Fila 2006 (20/04/2026, MIC-08): lectura 59.2213 no cuadra con la anterior 3329.6 (error de digitación) → no se importa.
- Fila 2051 (27/04/2026, MIC-08): la lectura pasó de 3368.217 a 3357.2552 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 2456 (07/07/2026, MIC-08): lectura 35.903 no cuadra con la anterior 3588.4215 (error de digitación) → no se importa.
- Fila 3050 (13/10/2026, MIC-08): la lectura pasó de 3598.066 a 174.0533 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 675 (03/06/2025, MAC-01): la lectura pasó de 5955.15 a 60.0082 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 702 (11/06/2025, MAC-01): la lectura pasó de 60.9722 a 6107.16 y las siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.
- Fila 1908 (24/03/2026, MAC-01): lectura 85.5863 no cuadra con la anterior 8570.23 (error de digitación) → no se importa.
- Fila 1054: jornada del 11/09/2025 sin lecturas válidas → omitida.
- Fila 1189: jornada del 06/10/2025 sin lecturas válidas → omitida.
- Fila 1198: jornada del 07/10/2025 sin lecturas válidas → omitida.
- Fila 1207: jornada del 08/10/2025 sin lecturas válidas → omitida.
- Fila 1747: jornada del 26/02/2026 sin lecturas válidas → omitida.
- Fila 2611: jornada del 03/08/2026 sin lecturas válidas → omitida.
- Fila 2782: jornada del 01/09/2026 sin lecturas válidas → omitida.
- Fila 2980: jornada del 01/10/2026 sin lecturas válidas → omitida.
