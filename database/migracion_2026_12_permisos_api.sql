-- ==============================================================================
-- MIGRACIÓN 2026-12: permisos de la API para los usuarios con sesión iniciada
--
-- Los proyectos nuevos de Supabase ya no dan permisos automáticos sobre las tablas a los roles
-- de la API: sin esto, la app recibe "permission denied" (42501) y se queda en modo local.
-- Se da acceso solo al rol "authenticated" (usuarios con sesión); las políticas RLS de cada
-- tabla siguen decidiendo qué filas ve y cambia cada rol (operario, administrador, SIGA).
-- El rol "anon" (sin sesión) no recibe acceso a las tablas.
--
-- Ejecutar UNA VEZ en Supabase › SQL Editor, después de las migraciones anteriores.
-- Es seguro ejecutarla de nuevo.
-- ==============================================================================

grant usage on schema public to authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;
grant execute on all functions in schema public to authenticated;

-- Tablas y secuencias que se creen después también quedan con estos permisos.
alter default privileges in schema public grant select, insert, update, delete on tables to authenticated;
alter default privileges in schema public grant usage, select on sequences to authenticated;
alter default privileges in schema public grant execute on functions to authenticated;
