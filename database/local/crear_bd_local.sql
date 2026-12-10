-- ==============================================================================
-- BASE DE DATOS LOCAL "ptap" PARA VER EN pgADMIN
-- Crea en un PostgreSQL normal (el instalado en el PC) el mismo esquema que usa la app en
-- Supabase y carga los datos de los Excel de formatos/. No toca Supabase.
-- Ejecutar con crear_bd_local.ps1 (pide la clave del usuario postgres).
-- ==============================================================================
\set ON_ERROR_STOP on
\encoding UTF8

select exists (select from pg_database where datname = 'ptap') as ya_existe \gset
\if :ya_existe
\echo 'La base ptap ya existe: no se cambió nada. Para cargarla de nuevo desde cero use: .\\crear_bd_local.ps1 -Recrear'
\quit
\endif
create database ptap;
\connect ptap
\set ON_ERROR_STOP on
set client_min_messages = warning;

\echo '1/4 Imitación mínima de Supabase (roles, auth.users, auth.uid(), storage)'
\ir ../pruebas/00_simular_supabase.sql

\echo '2/4 Esquema y migraciones (mismo orden que docs/GUIA_SUPABASE.md)'
\ir ../schema.sql
\ir ../migracion_2026_11_perfiles_y_camara.sql
\ir ../migracion_2026_11_sin_salida_ni_presion.sql
\ir ../migracion_2026_11_puntos_red_completos.sql
\ir ../migracion_2026_11_registro_solo_operario.sql
\ir ../migracion_2026_12_seguridad_rls.sql
\ir ../migracion_2026_12_rango_caudal_entrada.sql
\ir ../migracion_2026_12_horas_operacion.sql
\ir ../migracion_2026_12_permisos_api.sql

\echo '3/4 Cuenta del operario a cuyo nombre quedan los datos importados'
-- En Supabase la crea la app (Crear cuenta); aquí se inserta en auth.users y el
-- disparador on_auth_user_created le crea su perfil de operario.
insert into auth.users (id, email, raw_user_meta_data)
values ('00000000-0000-4000-8000-000000000001', 'juanprada@gmail.com', '{}')
on conflict (id) do nothing;

\echo '4/4 Datos de los Excel'
\ir ../importacion_excel_1_caudal.sql
\ir ../importacion_excel_2_calidad_agua.sql
\ir ../importacion_excel_3_medidores.sql

\echo 'Listo. Filas por tabla:'
select t.table_name as tabla,
       (xpath('/row/n/text()', query_to_xml(format('select count(*) as n from public.%I', t.table_name), false, true, '')))[1]::text::int as filas
from information_schema.tables t
where t.table_schema = 'public' and t.table_type = 'BASE TABLE'
order by t.table_name;
