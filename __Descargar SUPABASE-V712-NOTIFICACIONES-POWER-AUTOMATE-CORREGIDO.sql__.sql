-- SCN-WMS V7.12 - NOTIFICACIONES + EVENTOS POWER AUTOMATE
-- Ejecutar una vez en Supabase SQL Editor. No elimina viajes, clientes ni reclamos.

-- Compatibilidad: algunos entornos ya tenían notification_queue creada por una versión anterior con menos columnas.
-- Se normalizan primero TODAS las columnas base usadas por V7.12.
alter table public.notification_queue add column if not exists recipient text;
alter table public.notification_queue add column if not exists subject text;
alter table public.notification_queue add column if not exists payload jsonb not null default '{}'::jsonb;
alter table public.notification_queue add column if not exists status text not null default 'PENDIENTE';
alter table public.notification_queue add column if not exists attempts int not null default 0;
alter table public.notification_queue add column if not exists created_at timestamptz not null default now();
alter table public.notification_queue add column if not exists sent_at timestamptz;
alter table public.notification_queue add column if not exists error text;
alter table public.notification_queue add column if not exists recipient_user_id uuid references public.profiles(id);
alter table public.notification_queue add column if not exists recipient_role text;
alter table public.notification_queue add column if not exists channel text not null default 'EMAIL';
alter table public.notification_queue add column if not exists read_at timestamptz;
alter table public.notification_queue add column if not exists related_trip_id uuid references public.transport_trips(id);
alter table public.notification_queue add column if not exists attachment_path text;
alter table public.notification_queue add column if not exists attachment_name text;

create index if not exists idx_notification_queue_pending on public.notification_queue(status, created_at);
create index if not exists idx_notification_queue_user on public.notification_queue(recipient_user_id, read_at, created_at desc);
create index if not exists idx_notification_queue_trip on public.notification_queue(related_trip_id);

alter table public.notification_queue enable row level security;
drop policy if exists queue_select_own on public.notification_queue;
create policy queue_select_own on public.notification_queue for select to authenticated using (
 recipient_user_id=auth.uid() or public.current_profile_role() in ('ADMIN','LOGISTICA','SUPERVISOR')
);
drop policy if exists queue_update_own_read on public.notification_queue;
create policy queue_update_own_read on public.notification_queue for update to authenticated
using (recipient_user_id=auth.uid()) with check (recipient_user_id=auth.uid());

-- Power Automate puede consumir esta vista mediante una conexión segura a Supabase/Postgres.
create or replace view public.power_automate_notifications as
select id,event_type,recipient,recipient_user_id,recipient_role,subject,payload,status,attempts,created_at,sent_at,error,related_trip_id,attachment_path,attachment_name
from public.notification_queue
where status='PENDIENTE';

-- Evento de viaje asignado: email + notificación interna para el fletero.
create or replace function public.queue_trip_assigned_v712(p_trip_id uuid)
returns void language plpgsql security definer set search_path=public as $$
declare t public.transport_trips;
begin
 select * into t from public.transport_trips where id=p_trip_id;
 if t.id is null then raise exception 'Viaje inexistente'; end if;
 if public.current_profile_role() not in ('ADMIN','LOGISTICA') then raise exception 'Rol sin permiso'; end if;
 if not exists(select 1 from public.notification_queue q where q.related_trip_id=t.id and q.event_type='TRIP_ASSIGNED' and q.recipient_user_id=t.assigned_driver_id) then
  insert into public.notification_queue(event_type,recipient,recipient_user_id,recipient_role,channel,subject,payload,status,related_trip_id)
  values('TRIP_ASSIGNED',t.driver_email,t.assigned_driver_id,'TRANSPORTE','EMAIL+APP',
   'SCN-WMS · Te asignaron un viaje nuevo!',
   jsonb_build_object('trip_id',t.id,'type',t.trip_type,'pdv',t.pdv,'business_name',t.business_name,'address',t.address,'pickup_plate',t.pickup_plate,'delivery_plate',t.delivery_plate,'driver',t.driver_name,'vehicle',t.vehicle,'vehicle_plate',t.vehicle_plate,'app_url','https://scn-distribucion.github.io/SCN-WMS/'),
   'PENDIENTE',t.id);
 end if;
end;$$;
grant execute on function public.queue_trip_assigned_v712(uuid) to authenticated;

-- Evento de finalización: una fila por LOGISTICA/SUPERVISOR activo para app; Power Automate agrupa el email.
create or replace function public.queue_trip_completed_v712(p_trip_id uuid)
returns void language plpgsql security definer set search_path=public as $$
declare t public.transport_trips; p record; c jsonb;
begin
 select * into t from public.transport_trips where id=p_trip_id;
 if t.id is null or t.status<>'COMPLETADO' then raise exception 'Viaje no completado'; end if;
 if not (t.assigned_driver_id=auth.uid() or public.current_profile_role() in ('ADMIN','LOGISTICA')) then raise exception 'Rol sin permiso'; end if;
 c:=coalesce(t.confirmation,'{}'::jsonb);
 for p in select id,email,role from public.profiles where active=true and role in ('LOGISTICA','SUPERVISOR') loop
  if not exists(select 1 from public.notification_queue q where q.related_trip_id=t.id and q.event_type='TRIP_COMPLETED' and q.recipient_user_id=p.id) then
   insert into public.notification_queue(event_type,recipient,recipient_user_id,recipient_role,channel,subject,payload,status,related_trip_id,attachment_name)
   values('TRIP_COMPLETED',p.email,p.id,p.role,'EMAIL+APP',
    'SCN-WMS · '||t.trip_type||' en PDV '||coalesce(t.pdv,'-')||' REALIZADO',
    jsonb_build_object('trip_id',t.id,'type',t.trip_type,'pdv',t.pdv,'business_name',t.business_name,'address',t.address,'pickup_plate',t.pickup_plate,'delivery_plate',t.delivery_plate,'driver',t.driver_name,'vehicle',t.vehicle,'vehicle_plate',t.vehicle_plate,'completed_at',t.completed_at,'confirmation',c,'app_url','https://scn-distribucion.github.io/SCN-WMS/'),
    'PENDIENTE',t.id,'CONSTANCIA-ENTREGA-'||coalesce(t.delivery_plate,t.pickup_plate,t.freezer_plate,'FREEZER')||'.pdf');
  end if;
 end loop;
end;$$;
grant execute on function public.queue_trip_completed_v712(uuid) to authenticated;
