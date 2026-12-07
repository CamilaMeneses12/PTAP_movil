# RAC embebido — repositorio oficial de parámetros de la PTAP

Código: `frontend/lib/domain/rac/`. Pruebas: `frontend/test/rac_test.dart`.

> **Estado: BORRADOR `0.1.0-borrador`.** Ningún parámetro está aprobado. Los valores salen de lo que la app ya usaba y están en `PENDIENTE_APROBACION`. Toda evaluación que los use sale como `PRELIMINAR`; ninguna es un resultado oficial hasta que la planta apruebe cada parámetro.

## 1. Arquitectura de control

La seguridad no depende solo del prompt.

```
Pregunta del usuario ──► Prompt restringido A–K (RAC de solo lectura + contexto autorizado)
                                    │
                                    ▼
                         Groq (gpt-oss-20b, temperature 0)
                                    │  texto completo; no se muestra mientras llega
                                    ▼
                    ValidadorSalidaIa (software) ── rechaza ──► mensaje "rechazada" + auditoría
                       1. solo un objeto JSON, claves exactas, tipos
                       2. version_rac = RAC embebido
                       3. ids de parámetros y fórmulas solo del RAC
                       4. MotorEvaluacionRac recalcula con los mismos datos: deben coincidir
                       5. ningún dato o número fuera del contexto, la pregunta o el RAC
                                    │ acepta
                                    ▼
                       Se muestra "respuesta" (+ PRELIMINAR / faltantes / advertencias)
                       y se guarda en auditoria_rac (versión y huella del RAC)
```

| Requisito (sección 9 del prompt maestro) | Cómo se cumple |
|---|---|
| 1. Parámetros en un RAC controlado | `rac_embebido.dart`: datos `const` compilados en la app; listas no modificables. |
| 2. Validación de entradas | `MotorEvaluacionRac`: faltantes, NaN/infinito, límites físicos y parámetros desconocidos. |
| 3. La IA recibe solo el contexto autorizado | `PromptRestringido` envía el RAC en JSON y los datos visibles por rol (`AsistenteLogica.registrosVisibles`). |
| 4. Fórmulas críticas con código determinista | `MotorEvaluacionRac.calcular`: la IA nunca calcula. |
| 5. Resultado de la IA validado por software | `ValidadorSalidaIa`. |
| 6. Rechazo de respuestas fuera del esquema | Sí; se muestran como error y no van al historial que se reenvía. |
| 7. RAC no modificable sin autorización | No hay API de escritura. La huella FNV-1a del JSON canónico se compara en `rac_test.dart`, así que todo cambio debe actualizar a mano la huella aprobada. |
| 8. Trazabilidad | `AuditoriaRac`: colección local `auditoria_rac` con las últimas 500 entradas. |
| 9. Control de versiones | Versión del RAC y de cada parámetro y fórmula, más la huella. |
| 10. Auditoría de cada resultado | Cada entrada guarda id, fecha, origen, versión, huella, estado, resultado, parámetros, fórmulas y motivos de rechazo. |

La IA no tiene acceso de escritura: solo recibe un texto. Los umbrales que el administrador cambia en Perfil o en Supabase **no** modifican el RAC; si difieren de él, la evaluación sale como `CONFLICTO`.

## 2. Parámetros (RAC 0.1.0-borrador)

Origen: `VALOR_DOCUMENTADO` (el código cita un documento), `VALOR_CONFIGURADO` (la app lo tiene configurado, sin fuente), `VALOR_PROPUESTO`, `VALOR_MEDIDO`, `VALOR_NO_VERIFICADO`.

| id | Nombre | Mín. | Máx. | Unidad | Límites físicos | Fórmula | Fuente | Origen | Vigencia |
|---|---|---|---|---|---|---|---|---|---|
| agua_clorada.ph | pH agua tratada | 6,5 | 9,0 | pH | 0–14 | — | Res. 2115/2007, según el código (falta el artículo) | DOCUMENTADO | PENDIENTE |
| agua_clorada.turbidez | Turbiedad agua tratada | 0 | 2,0 | UNT | ≥ 0 | — | Res. 2115/2007, según el código | DOCUMENTADO | PENDIENTE |
| agua_clorada.color_aparente | Color aparente | 0 | 15 | UPC | ≥ 0 | — | Res. 2115/2007, según el código | DOCUMENTADO | PENDIENTE |
| agua_clorada.cloro_residual | Cloro residual libre | 0,3 | 2,0 | mg/L | ≥ 0 | — | Res. 2115/2007, según el código | DOCUMENTADO | PENDIENTE |
| agua_cruda.ph | pH agua cruda | 5,0 | 9,0 | pH | 0–14 | — | Configuración de la app | CONFIGURADO | PENDIENTE |
| agua_cruda.turbidez | Turbiedad agua cruda | 0 | 10 | UJT (por confirmar) | ≥ 0 | — | Configuración de la app | CONFIGURADO | PENDIENTE |
| agua_cruda.color | Color agua cruda | 0 | 20 | UPC | ≥ 0 | — | Configuración de la app | CONFIGURADO | PENDIENTE |
| operacion.caudal_entrada | Caudal de entrada | 0,015 | 1,4 | L/s | ≥ 0 | — | Dato de operación (comentario en el código) | CONFIGURADO | PENDIENTE |
| operacion.nivel_tanque | Nivel mínimo de tanque | 40 | — | % | 0–100 | — | Configuración de la app | CONFIGURADO | PENDIENTE |
| operacion.caudal_fuente | Caudal de la fuente | 10 | 140 | L/s | ≥ 0 | F-CAUDAL-FLOTADOR | Formulario de aforo | CONFIGURADO | PENDIENTE |
| operacion.factor_k | Factor K del flotador | 0,60 | 0,95 | — | 0–1 | — | Excel "Tabla de Calculo Caudal… V4" | DOCUMENTADO | PENDIENTE |
| operacion.agua_no_registrada | Pérdida por jornada | — | 5 | m³ | — | F-AGUA-NO-REGISTRADA | Umbral de la app | CONFIGURADO | PENDIENTE |

Ningún parámetro tiene una tolerancia aprobada (se usa 0) ni fecha de aprobación.

## 3. Fórmulas autorizadas (cálculo determinista en `MotorEvaluacionRac.calcular`)

| id | Expresión | Variables | Resultado | Fuente |
|---|---|---|---|---|
| F-CAUDAL-FLOTADOR | Q = ancho × prom(prof1..4) × (distancia / prom(t1..4)) × K × 1000 | ancho_cauce_m, profundidad_1..4_m, distancia_flotador_m, tiempo_1..4_s, factor_k | L/s | Excel "Tabla de Calculo Caudal Quebrada la seca - V4", según `calculos_caudal.dart` |
| F-CONSUMO-MEDIDOR | lectura_actual − lectura_anterior (≥ 0) | lectura_actual_m3, lectura_anterior_m3 | m³ | Formato "Registro de medidores de Agua" |
| F-AGUA-NO-REGISTRADA | consumo_macro − suma_micros | consumo_macromedidor_m3, suma_micromedidores_m3 | m³ | Idem |
| F-PORCENTAJE-PERDIDA | (macro − micros) / macro × 100, con macro > 0 | idem | % | `calculos_medidores.dart` |

Reglas: una fórmula que no está en el RAC devuelve `FÓRMULA NO DEFINIDA EN EL RAC. NO ES POSIBLE REALIZAR EL CÁLCULO.`; si falta una variable, el resultado es `INDETERMINADO`; si sobra una variable o hay un valor imposible, `ERROR`.

**Diferencia con la app:** `CalculosMedidores.calcularConsumo` convierte una diferencia negativa en positiva. El RAC la rechaza hasta que la planta defina una regla oficial para el reinicio del contador. No se cambió el comportamiento de la app.

## 4. Criterios de decisión (motor)

1. Si el RAC tiene un conflicto interno (id repetido, mínimo mayor que máximo, fórmula inexistente o VIGENTE sin fecha) → `CONFLICTO`.
2. Si un parámetro no está en el RAC → `PARAMETRO_NO_DEFINIDO`, con el texto exacto `PARÁMETRO NO DEFINIDO EN EL RAC. NO ES POSIBLE REALIZAR LA EVALUACIÓN.`
3. Si un umbral configurado en la app difiere del RAC (en valor o unidad; UNT y NTU se tratan como la misma unidad) → `CONFLICTO`, y se detiene.
4. Si el valor falta, es NaN o es infinito → va a `parametros_faltantes`. No se asume nada.
5. Si el valor está fuera de los límites físicos → `ERROR`.
6. `CUMPLE` si mín. ≤ valor ≤ máx. (límites incluidos); si no, `NO_CUMPLE`.
7. Resultado global:
   - `NO_CUMPLE` si algún parámetro no cumple: un incumplimiento comprobado no se oculta aunque falten otros datos;
   - `CUMPLE` solo si todos cumplen y no falta ninguno;
   - en cualquier otro caso, `INDETERMINADO`.
8. `COMPLETADA` solo si todos los parámetros y fórmulas usados están VIGENTES y aprobados; si no, `PRELIMINAR`.
9. `nivel_confianza` siempre es `null`: no hay ninguno definido ni validado.

## 5. Esquema de salida de la IA

Debe ser un único objeto JSON con exactamente estas claves:

```json
{
  "id_evaluacion": "texto no vacío",
  "estado_evaluacion": "COMPLETADA | PRELIMINAR | INDETERMINADO | CONFLICTO | ERROR | PARAMETRO_NO_DEFINIDO",
  "resultado": "CUMPLE | NO_CUMPLE | INDETERMINADO | null",
  "parametros_utilizados": ["ids del RAC"],
  "formulas_utilizadas": ["ids de fórmulas del RAC"],
  "version_rac": "0.1.0-borrador",
  "datos_entrada": {"id del RAC": "número o null"},
  "justificacion": ["texto"],
  "advertencias": ["texto"],
  "parametros_faltantes": ["ids del RAC"],
  "nivel_confianza": null,
  "estado_validacion": "PENDIENTE_VALIDACION",
  "respuesta": "texto para el usuario (máx. 2000 caracteres)"
}
```

La salida del motor usa las mismas claves, salvo `respuesta`, y agrega `huella_rac`, `detalle` y `fecha`; su `estado_validacion` es `VALIDADO_POR_MOTOR`.

## 6. Validación de la respuesta de la IA (`ValidadorSalidaIa`)

Se rechaza la respuesta si:
- no es solo JSON (por ejemplo, viene en un bloque ```` ``` ```` o con texto antes o después), o si faltan o sobran claves;
- algún tipo o valor no está permitido;
- `nivel_confianza` no es null, o `estado_validacion` ≠ `PENDIENTE_VALIDACION`;
- `version_rac` es distinta de la del RAC embebido;
- usa ids de parámetros o fórmulas que no están en el RAC;
- el estado es `PARAMETRO_NO_DEFINIDO` sin el texto exacto;
- con datos de entrada, el estado o el resultado difieren de lo que calcula el motor con los mismos datos;
- sin datos de entrada, declara `CUMPLE`, `NO_CUMPLE`, `COMPLETADA` o `PRELIMINAR`;
- declara un `CONFLICTO` que el software no encuentra;
- trae un dato de entrada que no aparece en el contexto autorizado ni en la pregunta;
- menciona en la respuesta, la justificación o las advertencias un número que no está en el contexto, la pregunta, el RAC o la evaluación del motor.

**Limitación conocida:** la regla de los números compara valores, no su significado. Si un número inventado coincide por casualidad con otro del contexto (una fecha, por ejemplo), pasa. El estado, el resultado y los parámetros sí se comprueban con exactitud contra el motor.

## 7. Taxonomía del prompt (A–K)

Está en `prompt_restringido.dart`:
- **A. Rol:** explicar aplicando solo el RAC.
- **B. Tarea.**
- **C. Contexto autorizado:** el RAC, los datos de la planta según el rol y la pregunta.
- **D. Parámetros oficiales:** el RAC completo en JSON.
- **E. Restricciones.**
- **F. Procedimiento.**
- **G. Criterios de decisión.**
- **H. Formato de salida:** la plantilla JSON.
- **I. Validación.**
- **J. Manejo de errores.**
- **K. Trazabilidad:** versión y huella del RAC.

## 8. Falsos positivos y métricas

- La clasificación positiva (`NO_CUMPLE`) solo sale de una regla explícita del RAC aplicada por el motor, nunca de que algo "se parezca" a un patrón. La IA no puede cambiarla, porque el validador la compara con el motor.
- `metricas_validacion.dart` distingue VP, FP, VN, FN e INDETERMINADO (positivo = NO_CUMPLE) y calcula precision, recall, especificidad, F1, la matriz de confusión y la tasa de indeterminados.
- Solo calcula con un `DatasetValidacion` que tenga casos y una fuente de etiquetado. Una métrica con denominador cero queda `null`, no 0.
- **Hoy no existe un dataset real etiquetado de cumple / no cumple, así que no se reporta ninguna métrica del sistema.** El ejemplo de `rac_test.dart` es sintético y solo prueba que la fórmula de cálculo es correcta.

## 9. Compatibilidad del dispositivo

`compatibilidad_dispositivo.dart` evalúa CUMPLE / NO CUMPLE / NO SE PUEDE DETERMINAR. `RequisitosDispositivo.oficiales` está **vacío** porque la planta no ha definido requisitos; por eso hoy todo da NO SE PUEDE DETERMINAR. Faltan por definir: núcleos de CPU, frecuencia de CPU, RAM, almacenamiento libre, API de Android, conectividad requerida, tamaño máximo de los modelos y latencia máxima de la IA.

## 10. Cómo aprobar un parámetro

1. En `rac_embebido.dart`, completar la fuente con su artículo, poner `fechaAprobacion` y cambiar `vigencia: EstadoVigencia.vigente`.
2. Subir `RacEmbebido.version`.
3. Ejecutar `flutter test test/rac_test.dart`: la prueba de la huella falla y muestra la nueva. Si el cambio está autorizado, copiar esa huella en `huellaAprobada`.
4. Si se cambia el valor de un parámetro, cambiar también el umbral en la app o en Supabase; de lo contrario, el motor reportará `CONFLICTO`.
