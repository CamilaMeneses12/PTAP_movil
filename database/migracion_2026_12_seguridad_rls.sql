-- ==============================================================================
-- MIGRACIÓN 2026-12: cierra dos huecos de seguridad encontrados en las pruebas
--
-- 1. Un operario podía volverse administrador editando su propio perfil, porque la
--    regla de "actualizar su propio perfil" no limitaba las columnas. Ahora solo un
--    administrador puede cambiar el rol, el estado (activo) o el correo de un perfil.
--    Cada usuario sigue pudiendo cambiar su propio nombre.
-- 2. Un operario podía guardar registros a nombre de otra persona (created_by).
--    Ahora al crear o editar, created_by debe ser el usuario de la sesión; solo el
--    administrador puede dejar otro dueño.
--
-- Ejecutar UNA VEZ en Supabase › SQL Editor, después de las migraciones anteriores.
-- Es seguro ejecutarla de nuevo. No cambia ningún dato que ya exista.
-- El SQL Editor y la importación del Excel no tienen sesión de usuario (auth.uid()
-- vacío), así que siguen pudiendo cargar datos y asignar roles.
-- ==============================================================================

-- 1. PERFILES: rol, activo y correo solo los cambia un administrador -------------
create or replace function public.proteger_campos_perfil()
returns trigger as $$
begin
    if auth.uid() is not null
       and coalesce(public.obtener_rol_actual(), '') <> 'administrador'
       and (new.rol is distinct from old.rol
            or new.activo is distinct from old.activo
            or new.correo is distinct from old.correo
            or new.id is distinct from old.id) then
        raise exception 'Solo un administrador puede cambiar el rol, el estado o el correo de un perfil'
            using errcode = '42501';
    end if;
    new.updated_at := now();
    return new;
end;
$$ language plpgsql security definer set search_path = public;

drop trigger if exists proteger_campos_perfil on public.perfiles;
create trigger proteger_campos_perfil
    before update on public.perfiles
    for each row execute procedure public.proteger_campos_perfil();

-- 2. REGISTROS: created_by tiene que ser el usuario de la sesión -----------------
-- REGISTROS FISICOQUÍMICOS (DO-F-070)
drop policy if exists "Operario y Admin insertan registros fisicoquimicos" on public.registros_fisicoquimicos;
create policy "Operario y Admin insertan registros fisicoquimicos"
    on public.registros_fisicoquimicos for insert
    to authenticated
    with check (public.obtener_rol_actual() = 'administrador'
                or (public.obtener_rol_actual() = 'operario' and created_by = auth.uid()));

drop policy if exists "Operario edita sus propios registros o Admin edita cualquiera" on public.registros_fisicoquimicos;
create policy "Operario edita sus propios registros o Admin edita cualquiera"
    on public.registros_fisicoquimicos for update
    to authenticated
    using (created_by = auth.uid() or public.obtener_rol_actual() = 'administrador')
    with check (created_by = auth.uid() or public.obtener_rol_actual() = 'administrador');

-- MEDICIONES DE PUNTOS DE CONTROL
drop policy if exists "Operario y Admin insertan mediciones puntos de control" on public.puntos_control_mediciones;
create policy "Operario y Admin insertan mediciones puntos de control"
    on public.puntos_control_mediciones for insert
    to authenticated
    with check (public.obtener_rol_actual() = 'administrador'
                or (public.obtener_rol_actual() = 'operario' and created_by = auth.uid()));

drop policy if exists "Operario edita sus mediciones o Admin cualquiera" on public.puntos_control_mediciones;
create policy "Operario edita sus mediciones o Admin cualquiera"
    on public.puntos_control_mediciones for update
    to authenticated
    using (created_by = auth.uid() or public.obtener_rol_actual() = 'administrador')
    with check (created_by = auth.uid() or public.obtener_rol_actual() = 'administrador');

-- JORNADAS DE MEDIDORES
drop policy if exists "Operario y Admin insertan jornadas de medidores" on public.jornadas_medidores;
create policy "Operario y Admin insertan jornadas de medidores"
    on public.jornadas_medidores for insert
    to authenticated
    with check (public.obtener_rol_actual() = 'administrador'
                or (public.obtener_rol_actual() = 'operario' and created_by = auth.uid()));

drop policy if exists "Operario edita sus jornadas o Admin cualquiera" on public.jornadas_medidores;
create policy "Operario edita sus jornadas o Admin cualquiera"
    on public.jornadas_medidores for update
    to authenticated
    using (created_by = auth.uid() or public.obtener_rol_actual() = 'administrador')
    with check (created_by = auth.uid() or public.obtener_rol_actual() = 'administrador');

-- LECTURAS DE MEDIDORES
drop policy if exists "Operario y Admin insertan lecturas" on public.lecturas_medidores;
create policy "Operario y Admin insertan lecturas"
    on public.lecturas_medidores for insert
    to authenticated
    with check (public.obtener_rol_actual() = 'administrador'
                or (public.obtener_rol_actual() = 'operario' and created_by = auth.uid()));

drop policy if exists "Operario edita sus lecturas o Admin cualquiera" on public.lecturas_medidores;
create policy "Operario edita sus lecturas o Admin cualquiera"
    on public.lecturas_medidores for update
    to authenticated
    using (created_by = auth.uid() or public.obtener_rol_actual() = 'administrador')
    with check (created_by = auth.uid() or public.obtener_rol_actual() = 'administrador');

-- AFOROS DE CAUDAL
drop policy if exists "Operario y Admin insertan aforos" on public.aforos_caudal;
create policy "Operario y Admin insertan aforos"
    on public.aforos_caudal for insert
    to authenticated
    with check (public.obtener_rol_actual() = 'administrador'
                or (public.obtener_rol_actual() = 'operario' and created_by = auth.uid()));

drop policy if exists "Operario edita sus aforos o Admin cualquiera" on public.aforos_caudal;
create policy "Operario edita sus aforos o Admin cualquiera"
    on public.aforos_caudal for update
    to authenticated
    using (created_by = auth.uid() or public.obtener_rol_actual() = 'administrador')
    with check (created_by = auth.uid() or public.obtener_rol_actual() = 'administrador');
