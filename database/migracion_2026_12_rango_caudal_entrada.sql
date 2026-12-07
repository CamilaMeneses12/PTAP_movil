-- ==============================================================================
-- MIGRACIÓN 2026-12: rango real del caudal de entrada de la PTAP La Salada
--
-- A la planta le llega entre 0,015 y 1,4 L/s (1,4 L/s es el máximo que recibe) y el caudal
-- promedio tratado es 0,77 L/s. El rango anterior (110–140 L/s) no correspondía a esta planta.
--
-- 1. Guarda el caudal y los límites con 3 decimales: con 2 decimales 0,015 quedaba en 0,02.
-- 2. Cambia el umbral del caudal de entrada a 0,015–1,4 L/s, solo si sigue con el valor
--    anterior (110–140), para no pisar un rango que un administrador ya haya ajustado.
--
-- Ejecutar UNA VEZ en Supabase › SQL Editor, después de las migraciones anteriores.
-- Es seguro ejecutarla de nuevo. No cambia ningún registro guardado.
-- ==============================================================================

alter table public.registros_fisicoquimicos alter column cruda_caudal_entrada type numeric(10,3);
alter table public.rangos_parametros alter column valor_minimo type numeric(10,3);
alter table public.rangos_parametros alter column valor_maximo type numeric(10,3);

insert into public.rangos_parametros (seccion, parametro, nombre_visible, unidad, valor_minimo, valor_maximo, norma_referencia)
values ('operacion', 'caudal_entrada', 'Caudal de entrada', 'L/s', 0.015, 1.4,
        'Operación PTAP La Salada (caudal promedio tratado 0,77 L/s)')
on conflict (seccion, parametro) do update
    set valor_minimo = excluded.valor_minimo,
        valor_maximo = excluded.valor_maximo,
        norma_referencia = excluded.norma_referencia
    where public.rangos_parametros.valor_minimo = 110 and public.rangos_parametros.valor_maximo = 140;
