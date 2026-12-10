# Guía: conectar la app a Supabase

Sin Supabase la app funciona en modo local (cada celular guarda lo suyo). Con Supabase los
registros quedan en la nube, se ven en todos los celulares y las cuentas no se pierden.

## 1. Crear el proyecto

1. Entre a <https://supabase.com> → **Start your project** y cree una cuenta.
2. **New project**: nombre `ptap-la-salada`, una contraseña para la base de datos (guárdela, no
   la comparta) y la región **South America (São Paulo)**.
3. Espere a que termine de crearse (unos 2 minutos).

## 2. Crear las tablas

En **SQL Editor → New query**, pegue y ejecute (**Run**) cada archivo de `database/`, en este orden:

1. `schema.sql`
2. `migracion_2026_11_perfiles_y_camara.sql`
3. `migracion_2026_11_sin_salida_ni_presion.sql`
4. `migracion_2026_11_puntos_red_completos.sql`
5. `migracion_2026_11_registro_solo_operario.sql`
6. `migracion_2026_12_seguridad_rls.sql` (solo el administrador cambia roles y cada registro
   queda a nombre de quien lo guarda)
7. `migracion_2026_12_rango_caudal_entrada.sql` (caudal de entrada real: 0,015–1,4 L/s)
8. `migracion_2026_12_horas_operacion.sql` (horas de operación del caudal de entrada; correrla
   **antes** de instalar la versión de la app con los indicadores nuevos)
9. `migracion_2026_12_permisos_api.sql` (permisos de las tablas para los usuarios con sesión; en
   los proyectos nuevos de Supabase, sin ella la app recibe "permission denied" y se queda en modo local)

Cada uno debe terminar en **Success**.

> **Atajo:** `database/instalar_supabase_1_esquema.sql` une `schema.sql` y las 9 migraciones en ese
> orden. Se pega completo en una sola consulta y se puede correr de nuevo sin error.

## 3. Conectar la app

1. En Supabase: **Project Settings → API**. Copie la **Project URL** y la **anon public key**.
2. En `frontend/.env` (copia de `frontend/.env.example`):

   ```env
   SUPABASE_URL=https://xxxxxxxx.supabase.co
   SUPABASE_ANON_KEY=eyJ...
   ```

3. Vuelva a compilar e instalar la app. El archivo `.env` no se sube a GitHub.

## 4. Cargar los registros reales del Excel

1. En la app, cree la cuenta del operario que tomó los registros (**juanprada@gmail.com**) con
   **Crear cuenta**: los registros importados quedan a su nombre.
2. En **SQL Editor**, ejecute en orden:
   1. `database/importacion_excel_1_caudal.sql`
   2. `database/importacion_excel_2_calidad_agua.sql`
   3. `database/importacion_excel_3_medidores.sql`
3. Abra la app y deslice hacia abajo para recargar.

Se pueden ejecutar de nuevo sin duplicar nada. Lo que se corrigió u omitió del Excel está en
[REPORTE_IMPORTACION.md](REPORTE_IMPORTACION.md). Si se cambia el Excel, regenere los SQL con:

```powershell
python database/importar_formatos_excel.py
```
