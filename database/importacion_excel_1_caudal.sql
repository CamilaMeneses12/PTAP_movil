-- ==============================================================================
-- IMPORTACIÓN DE LOS EXCEL DE LA CARPETA formatos/ — 1 de 3: caudal de la Quebrada La Seca
-- Crea la tabla caudales_historicos con 25 caudales mensuales y agrega el aforo completo del 23/10/2026.
-- Generado por database/importar_formatos_excel.py el 07/12/2026. No editar a mano.
-- Ejecutar en Supabase › SQL Editor, en orden (1, 2, 3). Es seguro ejecutarlo de nuevo:
-- cada registro tiene un id fijo y lo que ya está no se duplica.
-- Quedan a nombre del operario juanprada@gmail.com (created_by y responsable). Revise docs/REPORTE_IMPORTACION.md.
-- ==============================================================================

create table if not exists public.caudales_historicos (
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
    ('fecb4aab-7c79-5d4f-82e2-7f87ba737549', '2025-02-01', 24.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('00230786-9856-5d5e-a452-bd1d80a0f072', '2025-03-01', 29.2, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('5a2bd808-a446-5a72-a876-eabe723e799a', '2025-04-01', 30.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('7d97dba2-2020-5066-96b1-174a01965041', '2025-05-01', 23.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('20b45781-3138-5dc8-bf8e-209c05cfffd9', '2025-06-01', 28.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('adfd15c8-0d40-58e1-ac13-23486ca7f2fb', '2025-07-01', 32.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('ad85081a-fb15-59d2-accf-b9e0ce962548', '2025-08-01', 21.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('f4132cc9-40b6-5b43-997f-66442cd1c347', '2025-09-01', 22.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('df874720-5f69-51c0-8503-8ed3b02341c9', '2025-10-01', 21.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('99b3d7af-d186-5c46-96f6-8e326b30ba9f', '2025-11-01', 21.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('542da4f7-449f-5b33-a209-a0ecbfbe200b', '2025-12-01', 22.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('5336cc58-344a-508f-a2ab-d415ddc62777', '2026-02-01', 26.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('5aa777d2-c050-5e2e-9c3e-aa7329eb2b04', '2026-03-01', 21.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('f312232b-89ec-5b70-b578-202d3a147aa9', '2026-04-01', 27.2, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('4d074638-b7a9-523e-97b0-65eafc97c55d', '2026-05-06', 19.2, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('0b9ee3b2-40a1-5982-8422-589fe456a5dd', '2026-05-29', 16.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('0ed2294b-79d9-5045-8f63-0adecb303196', '2026-06-01', 14.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('9da3772e-5efd-5eb2-bb22-8de4251a7068', '2026-06-30', 11.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('0cc136cd-71be-5c12-9442-9664ec2f58d8', '2026-07-01', 17.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('cffa0a39-5340-53af-9c64-2f21eb77a687', '2026-07-31', 11.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('72039c90-e579-5864-9f8d-648502fbd1fb', '2026-08-01', 14.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('6ad262b8-e2bc-56da-a7e6-0b1cb1be005a', '2026-08-28', 18.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('f84a1d8e-b48a-53c8-b7ad-f5767514321b', '2026-09-01', 8.6, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('b242091a-d942-51cd-93cc-4d11e7df1662', '2026-09-25', 10.0, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4'),
    ('d7f6222c-d3dd-578b-ab0b-98123fd2b825', '2026-10-01', 8.4, 'Excel: Tabla de Cálculo Caudal Quebrada La Seca V4')
on conflict (fecha) do nothing;

do $$
declare
  v_operario uuid;
  v_nombre text;
begin
  select id, nombre_completo into v_operario, v_nombre
  from public.perfiles where lower(correo) = lower('juanprada@gmail.com');
  if v_operario is null then
    raise exception 'No existe la cuenta juanprada@gmail.com. Créela primero en la app (Crear cuenta): los registros quedan a su nombre.';
  end if;

  insert into public.aforos_caudal (id, fecha, hora, ancho_cauce_m, profundidad_1_m, profundidad_2_m, profundidad_3_m, profundidad_4_m, distancia_flotador_m, tiempo_1_s, tiempo_2_s, tiempo_3_s, tiempo_4_s, factor_correccion, profundidad_promedio_m, area_seccion_m2, tiempo_promedio_s, velocidad_superficial_m_s, velocidad_corregida_m_s, caudal_m3_s, caudal_m3_h, caudal_l_s, caudal_l_h, observaciones, created_by) values
    ('18b0499e-68aa-54bf-b054-8f27971fe210', '2026-10-23', '00:00', 0.41, 0.09, 0.06, 0.05, 0.06, 3.0, 7.55, 5.66, 8.59, 7.03, 0.8, 0.065, 0.0267, 7.2075, 0.4162, 0.333, 0.0089, 31.9467, 8.8741, 31946.72, 'Aforo de la Tabla de Cálculo Caudal Quebrada La Seca V4 (Excel). La hora no quedó registrada.', v_operario)
  on conflict (id) do nothing;
end $$;
