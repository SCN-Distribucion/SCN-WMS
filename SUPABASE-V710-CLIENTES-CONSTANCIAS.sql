-- SCN-WMS V7.10 - BASE DE CLIENTES Y SNAPSHOTS COMERCIALES
-- Ejecutar una vez en Supabase SQL Editor. No elimina datos existentes.
create table if not exists public.client_master(
 pdv text primary key, cuit text, business_group text, distribution_channel text, business_name text not null, address text, seller text, city text, email text, commercial_agreement numeric(8,5) not null default 0, active boolean not null default true, updated_at timestamptz not null default now()
);
alter table public.client_master enable row level security;
drop policy if exists client_master_read on public.client_master;
create policy client_master_read on public.client_master for select to authenticated using(true);
drop policy if exists client_master_write_admin on public.client_master;
create policy client_master_write_admin on public.client_master for all to authenticated using(public.current_profile_role() in ('ADMIN','LOGISTICA')) with check(public.current_profile_role() in ('ADMIN','LOGISTICA'));

alter table public.technical_claims add column if not exists client_snapshot jsonb;
-- La constancia usa transport_trips.confirmation, que ya conserva receptor, DNI, fotos, firma, GPS y ahora clientSnapshot.

-- V7.10.1 - desglose fiscal del reclamo (sin borrar datos)
alter table public.technical_claims add column if not exists gross_total numeric(14,2);
alter table public.technical_claims add column if not exists net_subtotal numeric(14,2);
alter table public.technical_claims add column if not exists commercial_agreement numeric(8,5);
alter table public.technical_claims add column if not exists commercial_discount numeric(14,2);
alter table public.technical_claims add column if not exists net_after_discount numeric(14,2);
alter table public.technical_claims add column if not exists vat_amount numeric(14,2);
