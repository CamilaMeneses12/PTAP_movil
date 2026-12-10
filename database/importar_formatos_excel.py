"""Importa a Supabase los registros reales de los Excel de la carpeta formatos/.

Lee:
  - formatos/Formato Calidad de Agua 2026 - V1.xlsx
      * hoja "Registro de parametro fisicoquí..." (DO-F-070 con puntos de control en red)
      * hoja "Registro de medidores de Agua" (jornadas de micromedidores y macromedidor)
  - formatos/Tabla de Calculo Caudal Quebrada la seca - V4 (1).xlsx
      * aforo completo del 23/10/2026 y caudales mensuales históricos (L/s)

Escribe:
  - database/importacion_excel_1_caudal.sql
  - database/importacion_excel_2_calidad_agua.sql
  - database/importacion_excel_3_medidores.sql
  - docs/REPORTE_IMPORTACION.md       (qué se importó y qué se omitió, fila por fila)
  - frontend/assets/datos/historico_excel.json (los mismos datos para la app sin Supabase)

Los SQL se ejecutan en Supabase › SQL Editor, en orden. Usan ids fijos calculados a partir de la
fecha y la hora de cada registro, así que se pueden ejecutar de nuevo sin duplicar nada.

Uso (desde la raíz del repositorio):  python database/importar_formatos_excel.py
Requiere: pip install openpyxl
"""
from __future__ import annotations

import datetime as dt
import re
import unicodedata
import uuid
from pathlib import Path

import openpyxl

RAIZ = Path(__file__).resolve().parent.parent
EXCEL_CALIDAD = RAIZ / "formatos" / "Formato Calidad de Agua 2026 - V1.xlsx"
EXCEL_CAUDAL = RAIZ / "formatos" / "Tabla de Calculo Caudal Quebrada la seca - V4 (1).xlsx"
SALIDA_SQL = RAIZ / "database"
REPORTE = RAIZ / "docs" / "REPORTE_IMPORTACION.md"

FECHA_MIN = dt.date(2025, 1, 1)
FECHA_MAX = dt.date.today()
ESPACIO_IDS = uuid.UUID("6f1c2b8e-3a4d-4c5e-9f60-7a8b9c0d1e2f")

REGIONAL = "Antioquia"
CENTRO = "Centro de los Recursos Naturales Renovables La Salada"
SEDE = "Sede Principal"
# Operario que tomó las muestras y las lecturas: los registros quedan a su nombre (created_by y
# responsable). Debe tener cuenta en la app con este correo antes de ejecutar los SQL.
CORREO_OPERARIO = "juanprada@gmail.com"


class SqlCrudo(str):
    """Texto que va tal cual en el SQL (por ejemplo una variable), sin comillas."""


RESPONSABLE = SqlCrudo("v_nombre")

# Rangos que valida la app (Resolución 2115 de 2007 y encabezados del DO-F-070).
RANGOS = {
    "cruda_ph": (5.0, 9.0), "cruda_turbidez": (None, 10.0), "cruda_color": (None, 20.0),
    "filtrada_ph": (6.5, 9.0), "filtrada_turbidez": (None, 2.0),
    "clorada_ph": (6.5, 9.0), "clorada_turbidez": (None, 2.0), "clorada_color_aparente": (None, 15.0),
    "clorada_cloro_residual": (0.3, 2.0),
    "ph": (6.5, 9.0), "turbidez": (None, 2.0), "cloro_residual": (0.3, 2.0),
}
# Valores físicamente imposibles: no se importan.
POSIBLE = {
    "ph": (0.0, 14.0), "turbidez": (0.0, 1000.0), "color": (0.0, 1000.0), "cloro": (0.0, 10.0),
    "dureza": (0.0, 2000.0), "caudal": (0.0, 500.0),
}

MESES = {"ene": 1, "feb": 2, "fer": 2, "mar": 3, "mr": 3, "abr": 4, "may": 5, "jun": 6, "jul": 7,
         "ago": 8, "sep": 9, "set": 9, "oct": 10, "nov": 11, "dic": 12}

AREAS = {"biocabana": "Biocabaña", "agroindustria": "Agroindustria", "gastronomia": "Gastronomia",
         "encc": "ENCC", "dispensador bienestar": "Dispensador Bienestar", "sennova": "SENNOVA",
         "laboratorios": "Laboratorios", "cafeteria": "Cafetería", "pecuaria": "Pecuaria"}

MEDIDORES = {"ENCC": "MIC-01", "SENNOVA": "MIC-02", "LABORATORIOS": "MIC-03", "BIOCABANA": "MIC-04",
             "CAFETERIA": "MIC-05", "PECUARIA": "MIC-06", "AGROINDUSTRIA": "MIC-07", "GASTRONOMIA": "MIC-08",
             "MACRO MEDIDOR": "MAC-01", "MACROMEDIDOR": "MAC-01"}
# Consumo máximo creíble por día entre dos lecturas (m³/día).
CONSUMO_MAX_DIA = {"micro": 30.0, "macro": 150.0}

reporte: dict[str, list[str]] = {}


def nota(seccion: str, texto: str) -> None:
    reporte.setdefault(seccion, []).append(texto)


def sin_tildes(texto: str) -> str:
    return "".join(c for c in unicodedata.normalize("NFD", texto) if unicodedata.category(c) != "Mn")


def id_fijo(*partes) -> str:
    return str(uuid.uuid5(ESPACIO_IDS, "|".join(str(p) for p in partes)))


def numero(valor) -> float | None:
    if valor is None or valor == "":
        return None
    if isinstance(valor, (int, float)):
        return float(valor)
    texto = str(valor).strip().replace(",", ".")
    try:
        return float(texto)
    except ValueError:
        return None


def fecha_texto(texto: str, anio_previo: int | None) -> dt.date | None:
    """'26-ferb', '4- abril', '10.jul', '25-FERB-25', '28/072025' → fecha (año del registro anterior si falta)."""
    t = sin_tildes(texto.strip().lower())
    m = re.match(r"^(\d{1,2})\s*[-./\s]\s*([a-z]+)\.?\s*(?:[-./\s]\s*(\d{2,4}))?$", t)
    if m:
        dia, mes_txt, anio_txt = int(m.group(1)), m.group(2), m.group(3)
        mes = next((n for pref, n in MESES.items() if mes_txt.startswith(pref)), None)
        if mes is None:
            return None
        anio = int(anio_txt) + (2000 if anio_txt and len(anio_txt) == 2 else 0) if anio_txt else anio_previo
        if anio is None:
            return None
        try:
            return dt.date(anio, mes, dia)
        except ValueError:
            return None
    m = re.match(r"^(\d{1,2})/(\d{2})(\d{4})$", t)  # '28/072025'
    if m:
        try:
            return dt.date(int(m.group(3)), int(m.group(2)), int(m.group(1)))
        except ValueError:
            return None
    return None


def hora_texto(valor) -> str | None:
    if isinstance(valor, dt.time):
        return valor.strftime("%H:%M")
    if isinstance(valor, dt.datetime):
        return valor.strftime("%H:%M")
    if isinstance(valor, str):
        m = re.match(r"^\s*(\d{1,2})[:.](\d{2})", valor)
        if m and int(m.group(1)) < 24 and int(m.group(2)) < 60:
            return f"{int(m.group(1)):02d}:{int(m.group(2)):02d}"
    if isinstance(valor, float) and 0 <= valor < 1:  # fracción de día de Excel
        minutos = round(valor * 24 * 60)
        return f"{minutos // 60:02d}:{minutos % 60:02d}"
    return None


def sql(valor) -> str:
    if valor is None:
        return "null"
    if isinstance(valor, SqlCrudo):
        return str(valor)
    if isinstance(valor, bool):
        return "true" if valor else "false"
    if isinstance(valor, (int, float)):
        return repr(round(valor, 4))
    return "'" + str(valor).replace("'", "''") + "'"


def fuera(campo: str, valor: float | None) -> bool:
    if valor is None or campo not in RANGOS:
        return False
    minimo, maximo = RANGOS[campo]
    return (minimo is not None and valor < minimo) or (maximo is not None and valor > maximo)


def leer_fecha(celda, anio_previo, seccion, fila) -> dt.date | None:
    if isinstance(celda, dt.datetime):
        fecha = celda.date()
    elif isinstance(celda, dt.date):
        fecha = celda
    elif isinstance(celda, str) and celda.strip():
        fecha = fecha_texto(celda, anio_previo)
        if fecha is None:
            nota(seccion, f"Fila {fila}: fecha '{celda}' no se pudo leer → registro omitido.")
            return None
        nota(seccion, f"Fila {fila}: fecha escrita como texto '{celda}' → se tomó {fecha:%d/%m/%Y}.")
    else:
        return None
    if not (FECHA_MIN <= fecha <= FECHA_MAX):
        nota(seccion, f"Fila {fila}: fecha {fecha:%d/%m/%Y} fuera de 2025–hoy (posible año mal digitado) → registro omitido.")
        return None
    return fecha


def valor_medido(texto_celda, tipo, campo_desc, seccion, fila):
    v = numero(texto_celda)
    if v is None:
        if texto_celda not in (None, "") and not isinstance(texto_celda, (int, float)):
            nota(seccion, f"Fila {fila}: {campo_desc} '{texto_celda}' no es un número → no se importa ese valor.")
        return None
    if tipo == "caudal" and v == 0:
        # En la planta siempre entra agua: un 0 en el caudal es una casilla que no se llenó.
        nota(seccion, f"Fila {fila}: {campo_desc} = 0 (casilla sin llenar) → no se importa ese valor.")
        return None
    minimo, maximo = POSIBLE[tipo]
    if not (minimo <= v <= maximo):
        nota(seccion, f"Fila {fila}: {campo_desc} = {texto_celda} es imposible → no se importa ese valor.")
        return None
    return v


# ---------------------------------------------------------------------------------------------
# 1. Calidad del agua (DO-F-070)
# ---------------------------------------------------------------------------------------------
def importar_calidad(wb) -> tuple[list[dict], list[dict]]:
    sec = "Calidad del agua (DO-F-070)"
    hoja = next(h for h in wb.worksheets if sin_tildes(h.title).lower().startswith("registro de parametro"))
    registros, puntos = [], []
    actual = None
    anio = None
    vistos: dict[tuple, int] = {}
    for fila in range(9, hoja.max_row + 1):
        c = lambda col: hoja.cell(fila, col).value  # noqa: E731
        celda_fecha = c(2)
        if isinstance(celda_fecha, (int, float)) and not isinstance(celda_fecha, bool):
            nota(sec, f"Fila {fila}: '{celda_fecha}' en la columna Fecha (fila de ejemplo) → omitida.")
            actual = None
            continue
        if celda_fecha not in (None, ""):
            fecha = leer_fecha(celda_fecha, anio, sec, fila)
            actual = None
            if fecha is None:
                continue
            anio = fecha.year
            hora = hora_texto(c(3))
            if hora is None:
                hora = "00:00"
                nota(sec, f"Fila {fila}: {fecha:%d/%m/%Y} sin hora → se guarda 00:00.")
            clave = (fecha, hora)
            vistos[clave] = vistos.get(clave, 0) + 1
            r = {
                "id": id_fijo("calidad", fecha, hora, vistos[clave]),
                "fecha": fecha, "hora": hora, "fila": fila,
                "cruda_caudal_entrada": valor_medido(c(4), "caudal", "caudal de entrada", sec, fila),
                "cruda_ph": valor_medido(c(5), "ph", "pH agua cruda", sec, fila),
                "cruda_turbidez": valor_medido(c(6), "turbidez", "turbidez agua cruda", sec, fila),
                "cruda_color": valor_medido(c(7), "color", "color agua cruda", sec, fila),
                "cruda_dureza": valor_medido(c(8), "dureza", "dureza agua cruda", sec, fila),
                "cruda_dosis_coagulante": (str(c(9)).strip().replace(".", ",") if isinstance(c(9), float) else (str(c(9)).strip() if c(9) not in (None, "") else None)),
                "filtrada_turbidez": valor_medido(c(10), "turbidez", "turbidez agua filtrada", sec, fila),
                "filtrada_ph": valor_medido(c(11), "ph", "pH agua filtrada", sec, fila),
                "clorada_turbidez": valor_medido(c(12), "turbidez", "turbidez agua tratada", sec, fila),
                "clorada_ph": valor_medido(c(13), "ph", "pH agua tratada", sec, fila),
                "clorada_color_aparente": valor_medido(c(14), "color", "color aparente agua tratada", sec, fila),
                "clorada_cloro_residual": valor_medido(c(15), "cloro", "cloro residual agua tratada", sec, fila),
                "observaciones": str(c(21)).strip() if c(21) not in (None, "") else None,
                "responsable_nombre": str(c(22)).strip() if c(22) not in (None, "") else RESPONSABLE,
                "puntos": [],
            }
            registros.append(r)
            actual = r
        if actual is None:
            continue
        area = c(16)
        if area in (None, "") or "rango" in str(area).lower() or sin_tildes(str(area)).strip().lower() == "area":
            continue
        nombre = AREAS.get(sin_tildes(str(area)).strip().lower(), str(area).strip())
        p = {
            "turbidez": valor_medido(c(17), "turbidez", f"turbidez en {nombre}", sec, fila),
            "ph": valor_medido(c(18), "ph", f"pH en {nombre}", sec, fila),
            "color_aparente": valor_medido(c(19), "color", f"color en {nombre}", sec, fila),
            "cloro_residual": valor_medido(c(20), "cloro", f"cloro residual en {nombre}", sec, fila),
        }
        if all(v is None for v in p.values()):
            continue
        p.update({"id": id_fijo("punto", actual["id"], len(actual["puntos"]), nombre), "registro": actual["id"],
                  "area_nombre": nombre})
        p["fuera_de_rango"] = any(fuera(k, p[k]) for k in ("ph", "turbidez", "cloro_residual"))
        actual["puntos"].append(p)

    campos = [k for k in RANGOS if k.startswith(("cruda", "filtrada", "clorada"))]
    utiles = []
    for r in registros:
        tiene_datos = any(r[k] is not None for k in campos + ["cruda_caudal_entrada", "cruda_dureza"]) or r["puntos"]
        if not tiene_datos:
            nota(sec, f"Fila {r['fila']}: {r['fecha']:%d/%m/%Y} sin ningún valor → omitido.")
            continue
        r["fuera_de_rango"] = any(fuera(k, r[k]) for k in campos) or any(p["fuera_de_rango"] for p in r["puntos"])
        utiles.append(r)
        puntos.extend(r["puntos"])
    return utiles, puntos


def sql_calidad(registros, puntos) -> str:
    columnas = ["id", "fecha", "hora", "regional", "centro_formacion", "sede", "cruda_caudal_entrada", "cruda_ph",
                "cruda_turbidez", "cruda_color", "cruda_dureza", "cruda_dosis_coagulante", "filtrada_turbidez",
                "filtrada_ph", "clorada_turbidez", "clorada_ph", "clorada_color_aparente", "clorada_cloro_residual",
                "observaciones", "responsable_nombre", "fuera_de_rango", "created_by"]
    filas_r = []
    for r in registros:
        valores = [r["id"], r["fecha"].isoformat(), r["hora"], REGIONAL, CENTRO, SEDE] + \
                  [r[k] for k in columnas[6:-1]]
        filas_r.append("    (" + ", ".join(sql(v) for v in valores) + ", v_operario)")
    filas_p = []
    for p in puntos:
        valores = [p["id"], p["registro"], p["area_nombre"], p["turbidez"], p["ph"], p["color_aparente"],
                   p["cloro_residual"], p["fuera_de_rango"]]
        filas_p.append("    (" + ", ".join(sql(v) for v in valores) + ", v_operario)")
    return (
        encabezado("2 de 3: calidad del agua (DO-F-070)",
                   f"{len(registros)} registros diarios y {len(puntos)} mediciones en puntos de control de la red.")
        + inicio_bloque()
        + f"  insert into public.registros_fisicoquimicos ({', '.join(columnas)}) values\n"
        + ",\n".join(filas_r) + "\n  on conflict (id) do nothing;\n\n"
        + "  insert into public.puntos_control_mediciones (id, registro_fisicoquimico_id, area_nombre, turbidez, ph,"
          " color_aparente, cloro_residual, fuera_de_rango, created_by) values\n"
        + ",\n".join(filas_p) + "\n  on conflict (id) do nothing;\n"
        + fin_bloque()
    )


# ---------------------------------------------------------------------------------------------
# 2. Medidores
# ---------------------------------------------------------------------------------------------
def importar_medidores(wb) -> list[dict]:
    sec = "Medidores"
    hoja = wb["Registro de medidores de Agua"]
    jornadas = []
    actual = None
    anio = None
    for fila in range(2, hoja.max_row + 1):
        f = hoja.cell(fila, 2).value
        if f not in (None, "") and str(f).strip().upper() != "FECHA":
            fecha = leer_fecha(f, anio, sec, fila)
            actual = None
            if fecha is not None:
                anio = fecha.year
                hora = hora_texto(hoja.cell(fila, 3).value)
                if hora is None:
                    hora = "00:00"
                    nota(sec, f"Fila {fila}: jornada del {fecha:%d/%m/%Y} sin hora → se guarda 00:00.")
                actual = {"fecha": fecha, "hora": hora, "fila": fila, "lecturas": {}}
                jornadas.append(actual)
        if actual is None:
            continue
        ubic = hoja.cell(fila, 4).value
        if not ubic:
            continue
        codigo = MEDIDORES.get(sin_tildes(str(ubic)).strip().upper())
        if codigo is None:
            continue
        valor = numero(hoja.cell(fila, 6).value)
        if valor is None or valor <= 0:
            continue  # sin lectura (en el Excel se dejó en 0 o vacío)
        actual["lecturas"][codigo] = (valor, fila)

    jornadas.sort(key=lambda j: (j["fecha"], j["hora"]))
    # Lecturas de cada medidor en orden, para decidir si una lectura rara es error o reinicio.
    serie: dict[str, list[tuple[int, float, int]]] = {}
    for i, j in enumerate(jornadas):
        for codigo, (valor, fila) in j["lecturas"].items():
            serie.setdefault(codigo, []).append((i, valor, fila))

    aceptadas: dict[tuple[int, str], tuple[float, float]] = {}  # (jornada, medidor) → (actual, anterior)
    for codigo, lista in serie.items():
        tipo = "macro" if codigo.startswith("MAC") else "micro"
        base = None  # (indice_jornada, valor)
        for k, (i, valor, fila) in enumerate(lista):
            if base is None:
                aceptadas[(i, codigo)] = (valor, valor)
                base = (i, valor)
                continue
            dias = max(1, (jornadas[i]["fecha"] - jornadas[base[0]]["fecha"]).days)
            limite = CONSUMO_MAX_DIA[tipo] * dias
            diferencia = valor - base[1]
            if 0 <= diferencia <= limite:
                aceptadas[(i, codigo)] = (valor, base[1])
                base = (i, valor)
                continue
            siguiente = lista[k + 1][1] if k + 1 < len(lista) else None
            sigue_nuevo = siguiente is not None and 0 <= siguiente - valor <= limite * 3
            sigue_viejo = siguiente is not None and 0 <= siguiente - base[1] <= limite * 3
            fecha = jornadas[i]["fecha"]
            if sigue_nuevo and not sigue_viejo:
                aceptadas[(i, codigo)] = (valor, valor)
                nota(sec, f"Fila {fila} ({fecha:%d/%m/%Y}, {codigo}): la lectura pasó de {base[1]} a {valor} y las "
                          "siguientes continúan desde ahí (reinicio o cambio de medidor) → se importa con consumo 0.")
                base = (i, valor)
            else:
                nota(sec, f"Fila {fila} ({fecha:%d/%m/%Y}, {codigo}): lectura {valor} no cuadra con la anterior "
                          f"{base[1]} (error de digitación) → no se importa.")

    resultado = []
    for i, j in enumerate(jornadas):
        lecturas = []
        for codigo in sorted(j["lecturas"]):
            if (i, codigo) not in aceptadas:
                continue
            actual_v, anterior = aceptadas[(i, codigo)]
            lecturas.append({"codigo": codigo, "actual": actual_v, "anterior": anterior,
                             "consumo": round(actual_v - anterior, 4)})
        if not lecturas:
            nota(sec, f"Fila {j['fila']}: jornada del {j['fecha']:%d/%m/%Y} sin lecturas válidas → omitida.")
            continue
        micros = sum(l["consumo"] for l in lecturas if l["codigo"].startswith("MIC"))
        macro_l = next((l for l in lecturas if l["codigo"].startswith("MAC")), None)
        macro = macro_l["consumo"] if macro_l else 0.0
        jid = id_fijo("jornada", j["fecha"], j["hora"])
        for l in lecturas:
            l["id"] = id_fijo("lectura", jid, l["codigo"])
        resultado.append({
            "id": jid, "fecha": j["fecha"], "hora": j["hora"], "lecturas": lecturas,
            "micros": round(micros, 4), "macro": round(macro, 4),
            "anr": round(macro - micros, 4) if macro_l else 0.0,
            "obs": None if macro_l else "Sin lectura válida del macromedidor en el Excel: no se calcula el agua no registrada.",
        })
    return resultado


def sql_medidores(jornadas) -> str:
    filas_j, filas_l = [], []
    for j in jornadas:
        valores = [j["id"], j["fecha"].isoformat(), j["hora"], RESPONSABLE, j["obs"], j["micros"], j["macro"], j["anr"]]
        filas_j.append("    (" + ", ".join(sql(v) for v in valores) + ", v_operario)")
        for l in j["lecturas"]:
            filas_l.append(f"    ({sql(l['id'])}, {sql(j['id'])}, (select id from public.medidores where codigo = "
                           f"{sql(l['codigo'])}), {sql(l['actual'])}, {sql(l['anterior'])}, {sql(l['consumo'])}, v_operario)")
    total_l = sum(len(j["lecturas"]) for j in jornadas)
    return (
        encabezado("3 de 3: medidores", f"{len(jornadas)} jornadas con {total_l} lecturas de micromedidores y macromedidor.")
        + inicio_bloque()
        + "  insert into public.jornadas_medidores (id, fecha, hora, responsable_lectura, observaciones,"
          " consumo_total_micros, consumo_macromedidor, agua_no_registrada, created_by) values\n"
        + ",\n".join(filas_j) + "\n  on conflict (id) do nothing;\n\n"
        + "  insert into public.lecturas_medidores (id, jornada_id, medidor_id, lectura_actual, lectura_anterior,"
          " consumo, created_by) values\n"
        + ",\n".join(filas_l) + "\n  on conflict (id) do nothing;\n"
        + fin_bloque()
    )


# ---------------------------------------------------------------------------------------------
# 3. Caudal de la Quebrada La Seca
# ---------------------------------------------------------------------------------------------
def importar_caudal() -> tuple[dict, list[dict]]:
    sec = "Caudal Quebrada La Seca"
    wb = openpyxl.load_workbook(EXCEL_CAUDAL, data_only=True)
    hoja = wb.active
    valores = {}
    for fila in range(1, 25):
        nombre = hoja.cell(fila, 1).value
        if nombre:
            valores[sin_tildes(str(nombre)).lower().strip()] = hoja.cell(fila, 2).value

    def v(prefijo):
        return next(float(x) for k, x in valores.items() if k.startswith(prefijo))

    ancho, dist = v("ancho del cauce"), v("distancia recorrida")
    prof = [v(f"profundidad {i}") for i in range(1, 5)]
    tiempos = [v(f"tiempo {i}") for i in range(1, 5)]
    vel_sup, vel_cor = v("velocidad superficial"), v("velocidad corregida")
    factor = round(vel_cor / vel_sup, 2)
    prom_p, prom_t = sum(prof) / 4, sum(tiempos) / 4
    area = ancho * prom_p
    vs = dist / prom_t
    vc = vs * factor
    q = area * vc
    aforo = {
        "id": id_fijo("aforo", "2026-10-23"), "fecha": dt.date(2026, 10, 23), "hora": "00:00",
        "ancho": ancho, "p": prof, "dist": dist, "t": tiempos, "factor": factor, "prom_p": prom_p, "area": area,
        "prom_t": prom_t, "vs": vs, "vc": vc, "q_m3s": q, "q_m3h": q * 3600, "q_ls": q * 1000, "q_lh": q * 1000 * 3600,
        "obs": "Aforo de la Tabla de Cálculo Caudal Quebrada La Seca V4 (Excel). La hora no quedó registrada.",
    }
    nota(sec, f"Aforo completo del 23/10/2026 ({aforo['q_ls']:.2f} L/s) → se importa como aforo real.")

    historico = []
    for fila in range(25, hoja.max_row + 1):
        f, q_ls = hoja.cell(fila, 2).value, hoja.cell(fila, 3).value
        if not isinstance(f, (dt.datetime, dt.date)):
            continue
        fecha = f.date() if isinstance(f, dt.datetime) else f
        if numero(q_ls) is None:
            nota(sec, f"Fila {fila}: {fecha:%d/%m/%Y} sin caudal registrado → omitida.")
            continue
        if fecha == aforo["fecha"]:
            continue  # ya está como aforo completo
        historico.append({"id": id_fijo("historico", fecha), "fecha": fecha, "q": numero(q_ls)})
    return aforo, historico


def sql_caudal(aforo, historico) -> str:
    a = aforo
    filas_h = ",\n".join(f"    ({sql(h['id'])}, {sql(h['fecha'].isoformat())}, {sql(h['q'])}, "
                         "'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4')" for h in historico)
    valores_aforo = [a["id"], a["fecha"].isoformat(), a["hora"], a["ancho"], *a["p"], a["dist"], *a["t"], a["factor"],
                     a["prom_p"], a["area"], a["prom_t"], a["vs"], a["vc"], round(a["q_m3s"], 6), a["q_m3h"], a["q_ls"],
                     round(a["q_lh"], 2), a["obs"]]
    return (
        encabezado("1 de 3: caudal de la Quebrada La Seca",
                   f"Crea la tabla caudales_historicos con {len(historico)} caudales mensuales y agrega el aforo "
                   "completo del 23/10/2026.")
        + """create table if not exists public.caudales_historicos (
    id uuid primary key default gen_random_uuid(),
    fecha date not null unique,
    caudal_l_s numeric(10,3) not null check (caudal_l_s >= 0),
    fuente text,
    created_at timestamptz not null default now()
);
comment on table public.caudales_historicos is 'Caudales históricos de la Quebrada La Seca (solo L/s, sin las mediciones del aforo)';

alter table public.caudales_historicos enable row level security;
drop policy if exists "Usuarios autenticados ven el caudal histórico" on public.caudales_historicos;
create policy "Usuarios autenticados ven el caudal histórico"
    on public.caudales_historicos for select to authenticated using (true);
drop policy if exists "El administrador gestiona el caudal histórico" on public.caudales_historicos;
create policy "El administrador gestiona el caudal histórico"
    on public.caudales_historicos for all to authenticated
    using (public.obtener_rol_actual() = 'administrador')
    with check (public.obtener_rol_actual() = 'administrador');

insert into public.caudales_historicos (id, fecha, caudal_l_s, fuente) values
""" + filas_h + "\non conflict (fecha) do nothing;\n\n"
        + inicio_bloque()
        + "  insert into public.aforos_caudal (id, fecha, hora, ancho_cauce_m, profundidad_1_m, profundidad_2_m,"
          " profundidad_3_m, profundidad_4_m, distancia_flotador_m, tiempo_1_s, tiempo_2_s, tiempo_3_s, tiempo_4_s,"
          " factor_correccion, profundidad_promedio_m, area_seccion_m2, tiempo_promedio_s, velocidad_superficial_m_s,"
          " velocidad_corregida_m_s, caudal_m3_s, caudal_m3_h, caudal_l_s, caudal_l_h, observaciones, created_by)"
          " values\n    (" + ", ".join(sql(x) for x in valores_aforo) + ", v_operario)\n  on conflict (id) do nothing;\n"
        + fin_bloque()
    )


# ---------------------------------------------------------------------------------------------
def encabezado(titulo: str, detalle: str) -> str:
    return f"""-- ==============================================================================
-- IMPORTACIÓN DE LOS EXCEL DE LA CARPETA formatos/ — {titulo}
-- {detalle}
-- Generado por database/importar_formatos_excel.py el {dt.date.today():%d/%m/%Y}. No editar a mano.
-- Ejecutar en Supabase › SQL Editor, en orden (1, 2, 3). Es seguro ejecutarlo de nuevo:
-- cada registro tiene un id fijo y lo que ya está no se duplica.
-- Quedan a nombre del operario {CORREO_OPERARIO} (created_by y responsable). Revise docs/REPORTE_IMPORTACION.md.
-- ==============================================================================

"""


def inicio_bloque() -> str:
    return f"""do $$
declare
  v_operario uuid;
  v_nombre text;
begin
  select id, nombre_completo into v_operario, v_nombre
  from public.perfiles where lower(correo) = lower('{CORREO_OPERARIO}');
  if v_operario is null then
    raise exception 'No existe la cuenta {CORREO_OPERARIO}. Créela primero en la app (Crear cuenta): los registros quedan a su nombre.';
  end if;

"""


def fin_bloque() -> str:
    return "end $$;\n"


def escribir_reporte(registros, puntos, jornadas, aforo, historico) -> None:
    lineas = [
        "# Reporte de importación de los Excel de `formatos/`",
        "",
        f"Generado el {dt.date.today():%d/%m/%Y} por `database/importar_formatos_excel.py`.",
        "",
        "## Resumen",
        "",
        "| Qué | Cantidad | Archivo SQL |",
        "|---|---|---|",
        f"| Caudales mensuales históricos | {len(historico)} | `database/importacion_excel_1_caudal.sql` |",
        f"| Aforo completo (23/10/2026, {aforo['q_ls']:.2f} L/s) | 1 | `database/importacion_excel_1_caudal.sql` |",
        f"| Registros DO-F-070 (calidad del agua) | {len(registros)} | `database/importacion_excel_2_calidad_agua.sql` |",
        f"| Mediciones en puntos de la red | {len(puntos)} | `database/importacion_excel_2_calidad_agua.sql` |",
        f"| Jornadas de medidores | {len(jornadas)} | `database/importacion_excel_3_medidores.sql` |",
        f"| Lecturas de medidores | {sum(len(j['lecturas']) for j in jornadas)} | `database/importacion_excel_3_medidores.sql` |",
        "",
        f"Registros DO-F-070 con algún valor fuera de rango: {sum(1 for r in registros if r['fuera_de_rango'])}.",
        "",
        "Regional, centro y sede no están en el Excel: se guardan como "
        f"\"{REGIONAL}\", \"{CENTRO}\" y \"{SEDE}\".",
        "",
        f"Todos los registros quedan a nombre del operario que los tomó, la cuenta **{CORREO_OPERARIO}**: "
        "se guardan como creados por esa cuenta y con su nombre completo como responsable (el Excel no trae "
        "el responsable). La cuenta debe existir en la app antes de ejecutar los SQL.",
        "",
        "## Correcciones y datos omitidos (revisar en el Excel)",
        "",
        "Las filas son las del Excel. Lo omitido no se inventa: si se corrige en el Excel, basta con volver a "
        "generar y ejecutar los SQL.",
    ]
    for seccion, notas in reporte.items():
        lineas += ["", f"### {seccion} ({len(notas)})", ""] + [f"- {n}" for n in notas]
    REPORTE.write_text("\n".join(lineas) + "\n", encoding="utf-8")


ID_MEDIDOR_APP = {"MIC-01": 1, "MIC-02": 2, "MIC-03": 3, "MIC-04": 4, "MIC-05": 5, "MIC-06": 6, "MIC-07": 7,
                  "MIC-08": 8, "MAC-01": 9}
NOMBRE_MEDIDOR = {"MIC-01": "ENCC", "MIC-02": "SENNOVA", "MIC-03": "LABORATORIOS", "MIC-04": "BIOCABAÑA",
                  "MIC-05": "CAFETERIA", "MIC-06": "PECUARIA", "MIC-07": "AGROINDUSTRIA", "MIC-08": "GASTRONOMIA",
                  "MAC-01": "MACRO MEDIDOR"}
SALIDA_APP = RAIZ / "frontend" / "assets" / "datos" / "historico_excel.json"


def escribir_json_app(registros, jornadas) -> None:
    """Mismos datos, empaquetados en la app para cuando funciona sin Supabase (modo local).
    Tienen el formato de las filas de Supabase para leerlos con los fromMap de los modelos."""
    import json

    def limpio(d):
        return {k: v for k, v in d.items() if v is not None}

    calidad = []
    for r in registros:
        fila = {k: r[k] for k in ("id", "cruda_caudal_entrada", "cruda_ph", "cruda_turbidez", "cruda_color",
                                  "cruda_dureza", "cruda_dosis_coagulante", "filtrada_turbidez", "filtrada_ph",
                                  "clorada_turbidez", "clorada_ph", "clorada_color_aparente",
                                  "clorada_cloro_residual", "observaciones", "fuera_de_rango")}
        fila.update({"fecha": r["fecha"].isoformat(), "hora": r["hora"], "regional": REGIONAL,
                     "centro_formacion": CENTRO, "sede": SEDE, "responsable_nombre": CORREO_OPERARIO,
                     "created_by": CORREO_OPERARIO, "created_at": f"{r['fecha'].isoformat()}T{r['hora']}:00"})
        fila["puntos"] = [limpio({"id": p["id"], "registro_fisicoquimico_id": r["id"], "area_nombre": p["area_nombre"],
                                  "turbidez": p["turbidez"], "ph": p["ph"], "color_aparente": p["color_aparente"],
                                  "cloro_residual": p["cloro_residual"], "fuera_de_rango": p["fuera_de_rango"]})
                          for p in r["puntos"]]
        calidad.append(limpio(fila))
    medidores = []
    for j in jornadas:
        medidores.append(limpio({
            "id": j["id"], "fecha": j["fecha"].isoformat(), "hora": j["hora"], "responsable_lectura": CORREO_OPERARIO,
            "observaciones": j["obs"], "consumo_total_micros": j["micros"], "consumo_macromedidor": j["macro"],
            "agua_no_registrada": j["anr"], "created_by": CORREO_OPERARIO,
            "created_at": f"{j['fecha'].isoformat()}T{j['hora']}:00",
            "lecturas": [{"id": l["id"], "jornada_id": j["id"], "medidor_id": ID_MEDIDOR_APP[l["codigo"]],
                          "medidor_nombre": NOMBRE_MEDIDOR[l["codigo"]],
                          "tipo_medidor": "macromedidor" if l["codigo"].startswith("MAC") else "micromedidor",
                          "lectura_actual": l["actual"], "lectura_anterior": l["anterior"], "consumo": l["consumo"]}
                         for l in j["lecturas"]],
        }))
    SALIDA_APP.parent.mkdir(parents=True, exist_ok=True)
    SALIDA_APP.write_text(json.dumps({"origen": "formatos/ (Excel DO-F-070 y caudal)", "operario": CORREO_OPERARIO,
                                      "fisicoquimicos": calidad, "jornadas_medidores": medidores},
                                     ensure_ascii=False, separators=(",", ":")), encoding="utf-8")


def main() -> None:
    wb = openpyxl.load_workbook(EXCEL_CALIDAD, data_only=True)
    aforo, historico = importar_caudal()
    registros, puntos = importar_calidad(wb)
    jornadas = importar_medidores(wb)
    escribir_json_app(registros, jornadas)
    (SALIDA_SQL / "importacion_excel_1_caudal.sql").write_text(sql_caudal(aforo, historico), encoding="utf-8")
    (SALIDA_SQL / "importacion_excel_2_calidad_agua.sql").write_text(sql_calidad(registros, puntos), encoding="utf-8")
    (SALIDA_SQL / "importacion_excel_3_medidores.sql").write_text(sql_medidores(jornadas), encoding="utf-8")
    escribir_reporte(registros, puntos, jornadas, aforo, historico)
    print(f"Caudal: 1 aforo + {len(historico)} históricos")
    print(f"Calidad: {len(registros)} registros, {len(puntos)} puntos de red")
    print(f"Medidores: {len(jornadas)} jornadas, {sum(len(j['lecturas']) for j in jornadas)} lecturas")
    print("Notas del reporte:", {k: len(v) for k, v in reporte.items()})


if __name__ == "__main__":
    main()
