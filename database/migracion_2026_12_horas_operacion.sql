-- ==============================================================================
-- MIGRACIÓN 2026-12: horas de operación del caudal de entrada (DO-F-070)
--
-- El dashboard calcula el agua captada (m³) = caudal de entrada (L/s) × horas de operación × 3,6.
-- La app guarda ahora las horas de operación junto al caudal de entrada; por defecto 24 h.
--
-- Ejecutar UNA VEZ en Supabase › SQL Editor, después de las migraciones anteriores y ANTES de
-- usar la versión de la app que trae este campo (si no, el guardado en Supabase falla).
-- Es seguro ejecutarla de nuevo.
-- ==============================================================================

alter table public.registros_fisicoquimicos
    add column if not exists horas_operacion numeric(4,2) not null default 24
    check (horas_operacion > 0 and horas_operacion <= 24);
