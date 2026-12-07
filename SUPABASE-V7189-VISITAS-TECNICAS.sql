-- SCN-WMS V7.18.9. Ejecutar UNA VEZ luego de respaldo. No modifica freezers ni movimientos.
BEGIN;
CREATE TABLE IF NOT EXISTS public.wms_technical_visits_v7189 (
 visit_id uuid PRIMARY KEY REFERENCES public.seller_visits(id) ON DELETE RESTRICT,
 pdv text NOT NULL, pdv_name text, pdv_address text, pdv_city text,
 seller_id uuid NOT NULL, seller_name text,
 authorized_by uuid, authorizer_name text, authorized_at timestamptz,
 priority text NOT NULL DEFAULT 'NORMAL' CHECK(priority IN ('URGENTE','NORMAL','BAJA')),
 technician_id uuid, technician_name text, scheduled_at timestamptz,
 work_status text NOT NULL DEFAULT 'PENDIENTE_ASIGNACION'
  CHECK(work_status IN ('PENDIENTE_ASIGNACION','TECNICO_ASIGNADO','PROGRAMADA','EN_CURSO','FINALIZADA','NO_REALIZADA')),
 diagnosis text, result_notes text,
 updated_at timestamptz NOT NULL DEFAULT now(), updated_by uuid
);
ALTER TABLE public.wms_technical_visits_v7189 ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.wms_technical_visits_v7189 FROM anon, authenticated;
GRANT SELECT ON public.wms_technical_visits_v7189 TO authenticated;
DROP POLICY IF EXISTS wms_technical_visits_read_7189 ON public.wms_technical_visits_v7189;
CREATE POLICY wms_technical_visits_read_7189 ON public.wms_technical_visits_v7189 FOR SELECT TO authenticated
 USING(public.wms_seller_role() IN ('ADMIN','SUPERVISOR','SERVICIO_TECNICO'));

-- Captura histórica de PDV, vendedor y supervisor al autorizar.
CREATE OR REPLACE FUNCTION public.wms_capture_technical_visit_v7189()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
BEGIN
 IF NEW.incident IS TRUE AND NEW.status='CERRADA' AND NEW.review_status='AUTORIZADA'
    AND (TG_OP='INSERT' OR OLD.review_status IS DISTINCT FROM NEW.review_status) THEN
  INSERT INTO public.wms_technical_visits_v7189
   (visit_id,pdv,pdv_name,pdv_address,pdv_city,seller_id,seller_name,authorized_by,authorizer_name,authorized_at)
  SELECT NEW.id,NEW.pdv,c.business_name,c.address,c.city,NEW.seller_id,
         COALESCE(s.full_name,s.email,'Vendedor no identificado'),NEW.reviewed_by,
         COALESCE(a.full_name,a.email,'Supervisor no identificado'),NEW.reviewed_at
  FROM (SELECT 1) dummy
  LEFT JOIN public.client_master c ON c.pdv=NEW.pdv
  LEFT JOIN public.profiles s ON s.id=NEW.seller_id
  LEFT JOIN public.profiles a ON a.id=NEW.reviewed_by
  ON CONFLICT(visit_id) DO NOTHING;
 END IF;
 RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS wms_capture_technical_visit_v7189 ON public.seller_visits;
CREATE TRIGGER wms_capture_technical_visit_v7189 AFTER UPDATE ON public.seller_visits
 FOR EACH ROW EXECUTE FUNCTION public.wms_capture_technical_visit_v7189();

-- Backfill de autorizaciones anteriores; preserva la fecha y quien autorizó.
INSERT INTO public.wms_technical_visits_v7189
 (visit_id,pdv,pdv_name,pdv_address,pdv_city,seller_id,seller_name,authorized_by,authorizer_name,authorized_at)
SELECT v.id,v.pdv,c.business_name,c.address,c.city,v.seller_id,
 COALESCE(s.full_name,s.email,'Vendedor no identificado'),v.reviewed_by,
 COALESCE(a.full_name,a.email,'Supervisor no identificado'),v.reviewed_at
FROM public.seller_visits v
LEFT JOIN public.client_master c ON c.pdv=v.pdv
LEFT JOIN public.profiles s ON s.id=v.seller_id
LEFT JOIN public.profiles a ON a.id=v.reviewed_by
WHERE v.incident IS TRUE AND v.status='CERRADA' AND v.review_status='AUTORIZADA'
ON CONFLICT(visit_id) DO NOTHING;

-- Operaciones controladas desde servidor, sin UPDATE directo a la tabla.
CREATE OR REPLACE FUNCTION public.wms_manage_technical_visit_v7189(
 p_visit_id uuid,p_action text,p_value text,p_note text DEFAULT NULL)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE r text; rec public.wms_technical_visits_v7189%ROWTYPE; t public.profiles%ROWTYPE; ts timestamptz;
BEGIN
 r:=public.wms_seller_role();
 IF r NOT IN ('ADMIN','SUPERVISOR','SERVICIO_TECNICO') THEN RAISE EXCEPTION 'No autorizado'; END IF;
 SELECT * INTO rec FROM public.wms_technical_visits_v7189 WHERE visit_id=p_visit_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Solicitud no encontrada'; END IF;
 IF p_action='PRIORIDAD' THEN
  IF r NOT IN ('ADMIN','SUPERVISOR') OR p_value NOT IN ('URGENTE','NORMAL','BAJA') THEN RAISE EXCEPTION 'Prioridad no autorizada'; END IF;
  UPDATE public.wms_technical_visits_v7189 SET priority=p_value,updated_by=auth.uid(),updated_at=now() WHERE visit_id=p_visit_id;
 ELSIF p_action='ASIGNAR' THEN
  IF r NOT IN ('ADMIN','SERVICIO_TECNICO') THEN RAISE EXCEPTION 'Asignación no autorizada'; END IF;
  IF rec.work_status IN ('FINALIZADA','NO_REALIZADA') THEN RAISE EXCEPTION 'Intervención cerrada'; END IF;
  SELECT * INTO t FROM public.profiles WHERE id=p_value::uuid AND active IS TRUE AND role::text='SERVICIO_TECNICO';
  IF NOT FOUND THEN RAISE EXCEPTION 'Técnico no válido'; END IF;
  UPDATE public.wms_technical_visits_v7189 SET technician_id=t.id,technician_name=COALESCE(t.full_name,t.email),
    work_status='TECNICO_ASIGNADO',updated_by=auth.uid(),updated_at=now() WHERE visit_id=p_visit_id;
 ELSIF p_action='PROGRAMAR' THEN
  IF r NOT IN ('ADMIN','SERVICIO_TECNICO') OR rec.technician_id IS NULL THEN RAISE EXCEPTION 'Primero asignar un técnico'; END IF;
  IF rec.work_status IN ('FINALIZADA','NO_REALIZADA') THEN RAISE EXCEPTION 'Intervención cerrada'; END IF;
  ts:=p_value::timestamptz;
  IF ts IS NULL THEN RAISE EXCEPTION 'Fecha requerida'; END IF;
  UPDATE public.wms_technical_visits_v7189 SET scheduled_at=ts,work_status='PROGRAMADA',updated_by=auth.uid(),updated_at=now() WHERE visit_id=p_visit_id;
 ELSIF p_action='ESTADO' THEN
  IF r NOT IN ('ADMIN','SERVICIO_TECNICO') OR rec.technician_id IS NULL THEN RAISE EXCEPTION 'Técnico no asignado'; END IF;
  IF rec.work_status IN ('FINALIZADA','NO_REALIZADA') THEN RAISE EXCEPTION 'Intervención cerrada'; END IF;
  IF p_value='EN_CURSO' AND rec.work_status IN ('TECNICO_ASIGNADO','PROGRAMADA') THEN
   UPDATE public.wms_technical_visits_v7189 SET work_status=p_value,updated_by=auth.uid(),updated_at=now() WHERE visit_id=p_visit_id;
  ELSIF p_value IN ('FINALIZADA','NO_REALIZADA') AND rec.work_status='EN_CURSO' AND nullif(btrim(p_note),'') IS NOT NULL THEN
   UPDATE public.wms_technical_visits_v7189 SET work_status=p_value,result_notes=btrim(p_note),updated_by=auth.uid(),updated_at=now() WHERE visit_id=p_visit_id;
  ELSE RAISE EXCEPTION 'Transición inválida o falta resultado'; END IF;
 ELSIF p_action='DIAGNOSTICO' THEN
  IF r NOT IN ('ADMIN','SERVICIO_TECNICO') OR rec.work_status IN ('FINALIZADA','NO_REALIZADA') OR nullif(btrim(p_note),'') IS NULL THEN RAISE EXCEPTION 'Diagnóstico no válido'; END IF;
  UPDATE public.wms_technical_visits_v7189 SET diagnosis=btrim(p_note),updated_by=auth.uid(),updated_at=now() WHERE visit_id=p_visit_id;
 ELSE RAISE EXCEPTION 'Acción no permitida'; END IF;
END $$;
REVOKE ALL ON FUNCTION public.wms_manage_technical_visit_v7189(uuid,text,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.wms_manage_technical_visit_v7189(uuid,text,text,text) TO authenticated;
COMMIT;
-- Verificar luego: SELECT count(*) FROM public.wms_technical_visits_v7189;
