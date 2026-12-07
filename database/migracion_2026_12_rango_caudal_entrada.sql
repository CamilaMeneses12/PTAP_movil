-- ==============================================================================
-- MIGRACIÓN 2026-12: rango real del caudal de entrada a la planta
-- El caudal que llega a la PTAP va de 0,015 L/s hasta 1,4 L/s (el máximo que le llega);
-- el caudal promedio tratado es 0,77 L/s (referencia en la app, no es un límite).
-- Las columnas pasan a 3 decimales para poder guardar 0,015 sin redondearlo a 0,02
-- (el rango y también el caudal de entrada que se registra en cada DO-F-070).
-- Ejecutar UNA VEZ en Supabase › SQL Editor. Es seguro ejecutarla de nuevo.
-- ==============================================================================

alter table public.rangos_parametros alter column valor_minimo type numeric(10,3);
alter table public.rangos_parametros alter column valor_maximo type numeric(10,3);
alter table public.registros_fisicoquimicos alter column cruda_caudal_entrada type numeric(10,3);

insert into public.rangos_parametros (seccion, parametro, nombre_visible, unidad, valor_minimo, valor_maximo, norma_referencia)
values ('operacion', 'caudal_entrada', 'Caudal de entrada', 'L/s', 0.015, 1.4, 'Control operativo PTAP')
on conflict (seccion, parametro) do update
    set valor_minimo = excluded.valor_minimo,
        valor_maximo = excluded.valor_maximo,
        updated_at = now();
