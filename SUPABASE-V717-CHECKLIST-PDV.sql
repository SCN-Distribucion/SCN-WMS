-- SCN-WMS V7.17. MIGRACION ADITIVA. No cambia stock, movimientos ni client_master.
-- Requisito validado: public.current_profile_role() existe en este proyecto.
begin;
create table if not exists public.wms_repair_checks_v717 (
 id uuid primary key default gen_random_uuid(),
 freezer_plate text not null check (length(btrim(freezer_plate))>0),
 technician_id uuid not null default auth.uid(), technician_name text not null,
 notes text not null check (length(btrim(notes))>0),
 tasks jsonb not null, photo_path text,
 created_at timestamptz not null default now(),
 constraint repair_tasks_717 check (jsonb_typeof(tasks)='array' and jsonb_array_length(tasks)=16)
);
create table if not exists public.wms_pdv_requests_v717 (
 id uuid primary key default gen_random_uuid(),
 pdv text not null check (length(btrim(pdv))>0),
 kind text not null check(kind in ('CAMBIO DE TITULARIDAD','CAMBIO DE RAZÓN SOCIAL','ALTA DE CUENTA','CIERRE','REAPERTURA')),
 new_pdv text, establishment_ref text,
 notes text not null check(length(btrim(notes))>0),photo_path text,
 created_by uuid not null default auth.uid(), created_at timestamptz not null default now(),
 status text not null default 'PENDIENTE' check(status in ('PENDIENTE','APROBADO','RECHAZADO')),
 reviewed_by uuid, reviewed_at timestamptz, review_note text
);
alter table public.wms_repair_checks_v717 enable row level security;
alter table public.wms_pdv_requests_v717 enable row level security;
revoke all on public.wms_repair_checks_v717,public.wms_pdv_requests_v717 from anon;
grant select,insert on public.wms_repair_checks_v717,public.wms_pdv_requests_v717 to authenticated;
-- No direct UPDATE or DELETE for either table. Audit records remain immutable.
drop policy if exists repair_read_717 on public.wms_repair_checks_v717;
create policy repair_read_717 on public.wms_repair_checks_v717 for select to authenticated using (public.current_profile_role() in ('ADMIN','SUPERVISOR','SERVICIO_TECNICO'));
drop policy if exists repair_insert_717 on public.wms_repair_checks_v717;
create policy repair_insert_717 on public.wms_repair_checks_v717 for insert to authenticated
 with check(technician_id=auth.uid() and public.current_profile_role() in ('ADMIN','SUPERVISOR','SERVICIO_TECNICO'));
drop policy if exists pdv_read_717 on public.wms_pdv_requests_v717;
create policy pdv_read_717 on public.wms_pdv_requests_v717 for select to authenticated
 using (created_by=auth.uid() or public.current_profile_role() in ('ADMIN','SUPERVISOR'));
drop policy if exists pdv_insert_717 on public.wms_pdv_requests_v717;
create policy pdv_insert_717 on public.wms_pdv_requests_v717 for insert to authenticated
 with check (created_by=auth.uid() and status='PENDIENTE' and reviewed_by is null and reviewed_at is null and review_note is null);
create or replace function public.review_pdv_request_v717(p_id uuid,p_status text,p_note text)
returns void language plpgsql security definer set search_path=public as $$
begin
 if auth.uid() is null or public.current_profile_role() not in ('ADMIN','SUPERVISOR') then raise exception 'No autorizado'; end if;
 if p_status not in ('APROBADO','RECHAZADO') or nullif(btrim(p_note),'') is null then raise exception 'Revisión inválida'; end if;
 update public.wms_pdv_requests_v717 set status=p_status,reviewed_by=auth.uid(),reviewed_at=now(),review_note=btrim(p_note)
 where id=p_id and status='PENDIENTE';
 if not found then raise exception 'Solicitud inexistente o ya revisada'; end if;
end $$;
revoke all on function public.review_pdv_request_v717(uuid,text,text) from public,anon;
grant execute on function public.review_pdv_request_v717(uuid,text,text) to authenticated;
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('wms-v717-evidencias','wms-v717-evidencias',false,5242880,array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=false,file_size_limit=5242880,allowed_mime_types=excluded.allowed_mime_types;
-- A user can only upload to their own UUID prefix. No public reads or updates.
drop policy if exists wms_v717_photo_upload on storage.objects;
create policy wms_v717_photo_upload on storage.objects for insert to authenticated
with check(bucket_id='wms-v717-evidencias' and (storage.foldername(name))[1]=auth.uid()::text and
 (storage.foldername(name))[2] in ('reparaciones','pdv'));
drop policy if exists wms_v717_photo_read on storage.objects;
create policy wms_v717_photo_read on storage.objects for select to authenticated
using (bucket_id='wms-v717-evidencias' and
 ((storage.foldername(name))[1]=auth.uid()::text or public.current_profile_role() in ('ADMIN','SUPERVISOR') or
 (public.current_profile_role()='SERVICIO_TECNICO' and (storage.foldername(name))[2]='reparaciones')));
commit;
