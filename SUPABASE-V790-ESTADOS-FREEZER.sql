-- SCN-WMS V7.9 - MODELO DE ESTADOS OPERATIVOS
-- Ejecutar una vez. No borra datos existentes.
create table if not exists public.freezer_operational_state(
 freezer_plate text primary key,
 status text not null check(status in ('RECIBIDO NUEVO','EN REVISIÓN','EN REPARACIÓN','DISPONIBLE','BACKUP','RESERVADO PARA VIAJE','EN TRANSPORTE','ENTREGADO','NO REPARABLE')),
 previous_status text, notes text, updated_by uuid references public.profiles(id), updated_by_name text, updated_at timestamptz not null default now()
);
alter table public.freezer_operational_state enable row level security;
drop policy if exists freezer_state_read on public.freezer_operational_state;
create policy freezer_state_read on public.freezer_operational_state for select to authenticated using(true);
drop policy if exists freezer_state_write_staff on public.freezer_operational_state;
create policy freezer_state_write_staff on public.freezer_operational_state for all to authenticated
using(public.current_profile_role() in ('ADMIN','LOGISTICA','DEPOSITO','SERVICIO_TECNICO','TRANSPORTE'))
with check(public.current_profile_role() in ('ADMIN','LOGISTICA','DEPOSITO','SERVICIO_TECNICO','TRANSPORTE'));
