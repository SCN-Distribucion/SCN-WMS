-- SCN-WMS V7.18.5 | Migracion incremental, no modifica freezers ni viajes.
-- Respaldar antes. Ejecutar en SQL Editor (sin envolver en BEGIN/COMMIT por el ENUM).
ALTER TYPE public.app_role ADD VALUE IF NOT EXISTS 'VENDEDOR';
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS seller_code text;
ALTER TABLE public.client_master ADD COLUMN IF NOT EXISTS seller_code text;
UPDATE public.client_master
 SET seller_code=(regexp_match(seller, '\[([0-9]+)\]'))[1]
 WHERE seller_code IS NULL AND seller ~ '\[[0-9]+\]';
CREATE INDEX IF NOT EXISTS idx_client_master_seller_code ON public.client_master(seller_code);

-- Estas funciones no dependen de las politicas de lectura de profiles.
CREATE OR REPLACE FUNCTION public.wms_seller_role() RETURNS text
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public
 AS $$ SELECT role::text FROM public.profiles WHERE id=auth.uid() AND active IS TRUE LIMIT 1 $$;
CREATE OR REPLACE FUNCTION public.wms_seller_code() RETURNS text
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public
 AS $$ SELECT seller_code FROM public.profiles WHERE id=auth.uid() AND active IS TRUE LIMIT 1 $$;
REVOKE ALL ON FUNCTION public.wms_seller_role() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.wms_seller_code() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.wms_seller_role() TO authenticated;
GRANT EXECUTE ON FUNCTION public.wms_seller_code() TO authenticated;

-- RESTRICTIVE se combina con AND, incluso si otras politicas permisivas tienen USING(true).
-- Conserva los permisos de todos los roles actuales.
ALTER TABLE public.client_master ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS wms_seller_client_scope ON public.client_master;
CREATE POLICY wms_seller_client_scope ON public.client_master AS RESTRICTIVE
 FOR ALL TO authenticated USING (
  COALESCE(public.wms_seller_role(),'') <> 'VENDEDOR'
  OR (seller_code IS NOT NULL AND seller_code=public.wms_seller_code())
 ) WITH CHECK (public.wms_seller_role() <> 'VENDEDOR');
-- La politica permisiva client_master_read=true existente concede SELECT; la RESTRICTIVE limita al vendedor.

CREATE TABLE IF NOT EXISTS public.seller_visits (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 pdv text NOT NULL REFERENCES public.client_master(pdv),
 seller_id uuid NOT NULL REFERENCES public.profiles(id),
 started_at timestamptz NOT NULL DEFAULT now(),
 started_gps jsonb NOT NULL,
 ended_at timestamptz, ended_gps jsonb,
 notes text, incident boolean NOT NULL DEFAULT false,
 freezer_plate text, issue_description text, photo_path text,
 status text NOT NULL DEFAULT 'ABIERTA' CHECK(status IN ('ABIERTA','CERRADA')),
 review_status text NOT NULL DEFAULT 'PENDIENTE' CHECK(review_status IN ('PENDIENTE','AUTORIZADA','RECHAZADA')),
 reviewed_by uuid REFERENCES public.profiles(id), reviewed_at timestamptz,
 CONSTRAINT seller_visit_closed CHECK (
  (status='ABIERTA' AND ended_at IS NULL AND ended_gps IS NULL)
  OR (status='CERRADA' AND ended_at IS NOT NULL AND ended_gps IS NOT NULL)),
 CONSTRAINT seller_visit_incident CHECK (NOT incident OR (status='CERRADA' AND nullif(trim(issue_description),'') IS NOT NULL))
);
CREATE UNIQUE INDEX IF NOT EXISTS seller_visit_open_unique ON public.seller_visits(seller_id) WHERE status='ABIERTA';
CREATE INDEX IF NOT EXISTS seller_visits_pdv_date ON public.seller_visits(pdv,started_at DESC);
ALTER TABLE public.seller_visits ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS wms_seller_visits_select ON public.seller_visits;
DROP POLICY IF EXISTS wms_seller_visits_insert ON public.seller_visits;
DROP POLICY IF EXISTS wms_seller_visits_update ON public.seller_visits;
CREATE POLICY wms_seller_visits_select ON public.seller_visits FOR SELECT TO authenticated
 USING ((seller_id=auth.uid() AND public.wms_seller_role()='VENDEDOR') OR public.wms_seller_role() IN ('ADMIN','SUPERVISOR'));
CREATE POLICY wms_seller_visits_insert ON public.seller_visits FOR INSERT TO authenticated
 WITH CHECK (seller_id=auth.uid() AND public.wms_seller_role()='VENDEDOR'
  AND EXISTS (SELECT 1 FROM public.client_master c WHERE c.pdv=seller_visits.pdv AND c.seller_code=public.wms_seller_code())
  AND status='ABIERTA' AND ended_at IS NULL AND incident=false AND review_status='PENDIENTE');
CREATE POLICY wms_seller_visits_update ON public.seller_visits FOR UPDATE TO authenticated
 USING ((seller_id=auth.uid() AND public.wms_seller_role()='VENDEDOR' AND status='ABIERTA')
    OR public.wms_seller_role() IN ('ADMIN','SUPERVISOR'))
 WITH CHECK ((seller_id=auth.uid() AND public.wms_seller_role()='VENDEDOR' AND status='CERRADA' AND review_status='PENDIENTE')
    OR public.wms_seller_role() IN ('ADMIN','SUPERVISOR'));

-- Trigger impide cambios de PDV, autor, GPS de inicio y decisiones por vendedores.
CREATE OR REPLACE FUNCTION public.wms_validate_seller_visit() RETURNS trigger
 LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE r text := public.wms_seller_role();
BEGIN
 IF TG_OP='INSERT' THEN
   IF r <> 'VENDEDOR' OR NEW.seller_id<>auth.uid() OR NEW.status<>'ABIERTA'
      OR NEW.ended_at IS NOT NULL OR NEW.incident OR NEW.reviewed_by IS NOT NULL THEN
     RAISE EXCEPTION 'Alta de visita no permitida';
   END IF;
 ELSIF TG_OP='UPDATE' THEN
   IF r='VENDEDOR' THEN
     IF OLD.seller_id<>auth.uid() OR OLD.status<>'ABIERTA' OR NEW.status<>'CERRADA'
       OR NEW.id<>OLD.id OR NEW.pdv<>OLD.pdv OR NEW.seller_id<>OLD.seller_id
       OR NEW.started_at<>OLD.started_at OR NEW.started_gps<>OLD.started_gps
       OR NEW.review_status<>'PENDIENTE' OR NEW.reviewed_by IS NOT NULL
       OR NEW.reviewed_at IS NOT NULL THEN
       RAISE EXCEPTION 'Cambio de visita no permitido';
     END IF;
   ELSIF r IN ('ADMIN','SUPERVISOR') THEN
     IF NEW.id<>OLD.id OR NEW.pdv<>OLD.pdv OR NEW.seller_id<>OLD.seller_id
       OR NEW.started_at<>OLD.started_at OR NEW.started_gps<>OLD.started_gps
       OR NEW.status<>OLD.status OR NEW.ended_at IS DISTINCT FROM OLD.ended_at
       OR NEW.ended_gps IS DISTINCT FROM OLD.ended_gps OR NEW.notes IS DISTINCT FROM OLD.notes
       OR NEW.incident<>OLD.incident OR NEW.freezer_plate IS DISTINCT FROM OLD.freezer_plate
       OR NEW.issue_description IS DISTINCT FROM OLD.issue_description OR NEW.photo_path IS DISTINCT FROM OLD.photo_path
       OR OLD.review_status<>'PENDIENTE' OR NOT OLD.incident OR NEW.reviewed_by<>auth.uid()
       OR NEW.reviewed_at IS NULL OR NEW.review_status NOT IN ('AUTORIZADA','RECHAZADA') THEN
       RAISE EXCEPTION 'Solo se permite resolver incidencias pendientes';
     END IF;
   ELSE RAISE EXCEPTION 'Rol no autorizado'; END IF;
 END IF;
 RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS wms_validate_seller_visit_trg ON public.seller_visits;
CREATE TRIGGER wms_validate_seller_visit_trg BEFORE INSERT OR UPDATE ON public.seller_visits
 FOR EACH ROW EXECUTE FUNCTION public.wms_validate_seller_visit();
REVOKE ALL ON public.seller_visits FROM anon;
GRANT SELECT,INSERT,UPDATE ON public.seller_visits TO authenticated;

INSERT INTO storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
 VALUES('seller-visit-photos','seller-visit-photos',false,4194304,ARRAY['image/jpeg','image/png'])
 ON CONFLICT(id) DO NOTHING;
DROP POLICY IF EXISTS wms_seller_photo_insert ON storage.objects;
DROP POLICY IF EXISTS wms_seller_photo_select ON storage.objects;
CREATE POLICY wms_seller_photo_insert ON storage.objects FOR INSERT TO authenticated
 WITH CHECK (bucket_id='seller-visit-photos' AND public.wms_seller_role()='VENDEDOR'
 AND (storage.foldername(name))[1]=auth.uid()::text
 AND EXISTS(SELECT 1 FROM public.seller_visits v WHERE v.id::text=(storage.foldername(name))[2]
  AND v.seller_id=auth.uid() AND v.status='ABIERTA'));
CREATE POLICY wms_seller_photo_select ON storage.objects FOR SELECT TO authenticated
 USING (bucket_id='seller-visit-photos' AND ((storage.foldername(name))[1]=auth.uid()::text
 OR public.wms_seller_role() IN ('ADMIN','SUPERVISOR')));

-- Defensa adicional: vendedores sin acceso directo a tablas public fuera del modulo.
-- Las vistas SECURITY DEFINER y funciones RPC deben auditarse por separado.
DO $$ DECLARE t record; BEGIN
 FOR t IN SELECT c.relname FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
  WHERE n.nspname='public' AND c.relkind IN ('r','p')
   AND c.relname NOT IN ('profiles','client_master','seller_visits')
 LOOP
  EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY',t.relname);
  EXECUTE format('DROP POLICY IF EXISTS wms_deny_seller_all ON public.%I',t.relname);
  EXECUTE format('CREATE POLICY wms_deny_seller_all ON public.%I AS RESTRICTIVE FOR ALL TO authenticated USING (COALESCE(public.wms_seller_role(),'''') <> ''VENDEDOR'') WITH CHECK (COALESCE(public.wms_seller_role(),'''') <> ''VENDEDOR'')',t.relname);
 END LOOP;
END $$;

-- Resultado esperado: sin cambiar roles existentes, la cartera de vendedores queda aislada.
SELECT 'VENDEDOR' AS rol_agregado, count(*) AS pdv_con_codigo FROM public.client_master WHERE seller_code IS NOT NULL;
