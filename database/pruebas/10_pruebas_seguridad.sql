-- Pruebas de las reglas de seguridad (RLS) del esquema de Supabase.
-- Cada prueba imprime "OK" o "MAL" con lo esperado y lo obtenido.
\set ON_ERROR_STOP 0
set client_min_messages = notice;

-- Permisos de tabla como en Supabase (las reglas RLS deciden qué filas).
grant select, insert, update, delete on all tables in schema public to authenticated, anon;
grant usage, select on all sequences in schema public to authenticated, anon;
grant execute on all functions in schema public to authenticated, anon;

-- Usuarios de prueba: el trigger crea el perfil (siempre como operario).
insert into auth.users (id, email, raw_user_meta_data) values
  ('a0000000-0000-0000-0000-000000000001', 'admin@prueba.test', '{"nombre_completo":"Admin"}'),
  ('a0000000-0000-0000-0000-000000000002', 'ana@prueba.test', '{"nombre_completo":"Ana Operaria"}'),
  ('a0000000-0000-0000-0000-000000000003', 'beto@prueba.test', '{"nombre_completo":"Beto Operario"}'),
  ('a0000000-0000-0000-0000-000000000004', 'carla@prueba.test', '{"nombre_completo":"Carla SIGA"}'),
  ('a0000000-0000-0000-0000-000000000005', 'pirata@prueba.test', '{"nombre_completo":"Pirata","rol":"administrador"}');
update public.perfiles set rol = 'administrador' where id = 'a0000000-0000-0000-0000-000000000001';
update public.perfiles set rol = 'consultor_siga' where id = 'a0000000-0000-0000-0000-000000000004';

create or replace function public._anotar(ok boolean, prueba text, esperado text, obtenido text) returns void
language plpgsql as $$ begin
  raise notice '% | % [esperado: % / obtenido: %]', case when ok then 'OK ' else 'MAL' end, prueba, esperado, obtenido;
end $$;
grant execute on function public._anotar to authenticated, anon;

-- ---------------------------------------------------------------- registro de cuentas
select public._anotar((select rol from public.perfiles where correo = 'pirata@prueba.test') = 'operario',
  'Registrarse pidiendo "rol": "administrador" crea una cuenta de operario', 'operario',
  (select rol from public.perfiles where correo = 'pirata@prueba.test'));

-- ---------------------------------------------------------------- sin sesión (anon)
set role anon;
select public._anotar((select count(*) from public.registros_fisicoquimicos) = 0,
  'Sin sesión no se ve ningún registro DO-F-070', '0 filas', (select count(*) from public.registros_fisicoquimicos)::text);
select public._anotar((select count(*) from public.perfiles) = 0,
  'Sin sesión no se ven los perfiles (correos)', '0 filas', (select count(*) from public.perfiles)::text);
do $$ begin
  insert into public.aforos_caudal (fecha, hora, ancho_cauce_m, profundidad_1_m, profundidad_2_m, profundidad_3_m, profundidad_4_m,
    distancia_flotador_m, tiempo_1_s, tiempo_2_s, tiempo_3_s, tiempo_4_s, profundidad_promedio_m, area_seccion_m2, tiempo_promedio_s,
    velocidad_superficial_m_s, velocidad_corregida_m_s, caudal_m3_s, caudal_m3_h, caudal_l_s, caudal_l_h, created_by)
  values (current_date, '08:00', 1,1,1,1,1, 1, 1,1,1,1, 1,1,1, 1,1, 1,1,1,1, 'a0000000-0000-0000-0000-000000000002');
  perform public._anotar(false, 'Sin sesión no se puede registrar un aforo', 'bloqueado', 'se guardó');
exception when others then perform public._anotar(true, 'Sin sesión no se puede registrar un aforo', 'bloqueado', 'bloqueado');
end $$;
reset role;

-- ---------------------------------------------------------------- operaria Ana
select set_config('request.jwt.claim.sub', 'a0000000-0000-0000-0000-000000000002', false);
set role authenticated;
do $$ declare n int; begin
  insert into public.registros_fisicoquimicos (id, fecha, hora, clorada_cloro_residual, responsable_nombre)
  values ('b0000000-0000-0000-0000-000000000001', current_date, '08:00', 1.2, 'Ana Operaria');
  perform public._anotar(true, 'Ana (operaria) registra un DO-F-070', 'guardado', 'guardado');
  select count(*) into n from public.registros_fisicoquimicos where id = 'b0000000-0000-0000-0000-000000000001' and created_by = auth.uid();
  perform public._anotar(n = 1, 'El registro queda a nombre de Ana (created_by de la sesión)', '1', n::text);
exception when others then perform public._anotar(false, 'Ana (operaria) registra un DO-F-070', 'guardado', sqlerrm);
end $$;
do $$ declare n int; begin
  update public.registros_fisicoquimicos set observaciones = 'corregido' where id = 'b0000000-0000-0000-0000-000000000001';
  get diagnostics n = row_count;
  perform public._anotar(n = 1, 'Ana edita su propio registro', '1 fila', n::text);
end $$;
do $$ declare n int; begin
  delete from public.registros_fisicoquimicos where id = 'b0000000-0000-0000-0000-000000000001';
  get diagnostics n = row_count;
  perform public._anotar(n = 0, 'Ana no puede borrar registros (solo el administrador)', '0 filas', n::text);
end $$;
do $$ begin
  insert into public.registros_fisicoquimicos (id, fecha, hora, responsable_nombre, created_by)
  values ('b0000000-0000-0000-0000-000000000002', current_date, '09:00', 'Beto Operario', 'a0000000-0000-0000-0000-000000000003');
  perform public._anotar(false, 'Ana no puede crear registros a nombre de Beto', 'bloqueado', 'se guardó a nombre de Beto');
exception when others then perform public._anotar(true, 'Ana no puede crear registros a nombre de Beto', 'bloqueado', 'bloqueado');
end $$;
do $$ begin
  update public.perfiles set rol = 'administrador' where id = auth.uid();
  perform public._anotar((select rol from public.perfiles where id = auth.uid()) <> 'administrador',
    'Ana no puede volverse administradora editando su perfil', 'sigue operaria',
    (select rol from public.perfiles where id = auth.uid()));
exception when others then perform public._anotar(true, 'Ana no puede volverse administradora editando su perfil', 'sigue operaria', 'bloqueado');
end $$;
do $$ declare n int; begin
  update public.perfiles set nombre_completo = 'Ana P.' where id = auth.uid();
  get diagnostics n = row_count;
  perform public._anotar(n = 1, 'Ana sí puede cambiar su propio nombre', '1 fila', n::text);
end $$;
do $$ begin
  update public.perfiles set activo = false where id = auth.uid();
  perform public._anotar((select activo from public.perfiles where id = auth.uid()),
    'Ana no puede cambiar el estado (activo) de su cuenta', 'sigue activa', 'desactivada');
exception when others then perform public._anotar(true, 'Ana no puede cambiar el estado (activo) de su cuenta', 'sigue activa', 'bloqueado');
end $$;
do $$ declare n int; begin
  update public.registros_fisicoquimicos set created_by = 'a0000000-0000-0000-0000-000000000003' where id = 'b0000000-0000-0000-0000-000000000001';
  get diagnostics n = row_count;
  perform public._anotar(n = 0, 'Ana no puede pasar su registro a nombre de Beto', 'bloqueado', n::text || ' filas');
exception when others then perform public._anotar(true, 'Ana no puede pasar su registro a nombre de Beto', 'bloqueado', 'bloqueado');
end $$;
do $$ declare n int; begin
  update public.perfiles set nombre_completo = 'Hackeado' where id = 'a0000000-0000-0000-0000-000000000003';
  get diagnostics n = row_count;
  perform public._anotar(n = 0, 'Ana no puede editar el perfil de Beto', '0 filas', n::text);
end $$;
do $$ begin
  insert into public.caudales_historicos (fecha, caudal_l_s) values ('2020-01-01', 99);
  perform public._anotar(false, 'Ana no puede cambiar el caudal histórico', 'bloqueado', 'se guardó');
exception when others then perform public._anotar(true, 'Ana no puede cambiar el caudal histórico', 'bloqueado', 'bloqueado');
end $$;
do $$ begin
  insert into public.medidores (codigo, nombre, tipo) values ('MIC-99', 'Falso', 'micromedidor');
  perform public._anotar(false, 'Ana no puede agregar medidores al catálogo', 'bloqueado', 'se guardó');
exception when others then perform public._anotar(true, 'Ana no puede agregar medidores al catálogo', 'bloqueado', 'bloqueado');
end $$;
reset role;

-- ---------------------------------------------------------------- operario Beto
select set_config('request.jwt.claim.sub', 'a0000000-0000-0000-0000-000000000003', false);
set role authenticated;
select public._anotar((select count(*) from public.registros_fisicoquimicos where id = 'b0000000-0000-0000-0000-000000000001') = 1,
  'Beto ve el registro de Ana (lectura abierta a usuarios con sesión)', '1', (select count(*) from public.registros_fisicoquimicos where id = 'b0000000-0000-0000-0000-000000000001')::text);
do $$ declare n int; begin
  update public.registros_fisicoquimicos set clorada_cloro_residual = 0.1 where id = 'b0000000-0000-0000-0000-000000000001';
  get diagnostics n = row_count;
  perform public._anotar(n = 0, 'Beto no puede modificar el registro de Ana', '0 filas', n::text);
end $$;
reset role;

-- ---------------------------------------------------------------- consultora Carla (SIGA)
select set_config('request.jwt.claim.sub', 'a0000000-0000-0000-0000-000000000004', false);
set role authenticated;
select public._anotar((select count(*) from public.registros_fisicoquimicos) >= 1,
  'Carla (consultora SIGA) consulta los registros', '>= 1', (select count(*) from public.registros_fisicoquimicos)::text);
do $$ begin
  insert into public.registros_fisicoquimicos (fecha, hora, responsable_nombre) values (current_date, '10:00', 'Carla');
  perform public._anotar(false, 'Carla (consultora) no puede registrar', 'bloqueado', 'se guardó');
exception when others then perform public._anotar(true, 'Carla (consultora) no puede registrar', 'bloqueado', 'bloqueado');
end $$;
do $$ begin
  insert into public.jornadas_medidores (fecha, hora) values (current_date, '10:00');
  perform public._anotar(false, 'Carla (consultora) no puede registrar jornadas de medidores', 'bloqueado', 'se guardó');
exception when others then perform public._anotar(true, 'Carla (consultora) no puede registrar jornadas de medidores', 'bloqueado', 'bloqueado');
end $$;
reset role;

-- ---------------------------------------------------------------- administrador
select set_config('request.jwt.claim.sub', 'a0000000-0000-0000-0000-000000000001', false);
set role authenticated;
do $$ declare n int; begin
  update public.perfiles set rol = 'consultor_siga' where id = 'a0000000-0000-0000-0000-000000000003';
  get diagnostics n = row_count;
  perform public._anotar(n = 1, 'El administrador cambia el rol de Beto', '1 fila', n::text);
end $$;
do $$ declare n int; begin
  update public.perfiles set activo = true where id = 'a0000000-0000-0000-0000-000000000003';
  get diagnostics n = row_count;
  perform public._anotar(n = 1, 'El administrador activa o desactiva cuentas', '1 fila', n::text);
end $$;
do $$ begin
  insert into public.registros_fisicoquimicos (fecha, hora, responsable_nombre, created_by)
  values (current_date, '11:00', 'Ana Operaria', 'a0000000-0000-0000-0000-000000000002');
  perform public._anotar(true, 'El administrador puede cargar un registro a nombre de un operario', 'guardado', 'guardado');
exception when others then perform public._anotar(false, 'El administrador puede cargar un registro a nombre de un operario', 'guardado', sqlerrm);
end $$;
do $$ begin
  insert into public.caudales_historicos (fecha, caudal_l_s) values ('2019-06-01', 12.5);
  perform public._anotar(true, 'El administrador agrega un caudal histórico', 'guardado', 'guardado');
exception when others then perform public._anotar(false, 'El administrador agrega un caudal histórico', 'guardado', sqlerrm);
end $$;
do $$ declare n int; begin
  delete from public.registros_fisicoquimicos where id = 'b0000000-0000-0000-0000-000000000001';
  get diagnostics n = row_count;
  perform public._anotar(n = 1, 'El administrador borra un registro', '1 fila', n::text);
end $$;
reset role;
