-- V7.18.8: habilita a Servicio Tecnico a LEER SOLO visitas cerradas con incidencia autorizada.
-- No modifica registros ni stock. Los supervisores conservan permisos existentes.
BEGIN;
DROP POLICY IF EXISTS wms_technical_authorized_visits ON public.seller_visits;
CREATE POLICY wms_technical_authorized_visits ON public.seller_visits FOR SELECT TO authenticated
 USING (public.wms_seller_role()='SERVICIO_TECNICO' AND incident IS TRUE
 AND status='CERRADA' AND review_status='AUTORIZADA');
DROP POLICY IF EXISTS wms_technical_authorized_photo ON storage.objects;
CREATE POLICY wms_technical_authorized_photo ON storage.objects FOR SELECT TO authenticated
 USING (bucket_id='seller-visit-photos' AND public.wms_seller_role()='SERVICIO_TECNICO'
 AND EXISTS(SELECT 1 FROM public.seller_visits v
 WHERE v.id::text=(storage.foldername(name))[2] AND v.incident IS TRUE
 AND v.status='CERRADA' AND v.review_status='AUTORIZADA'));
COMMIT;
-- NOTA: verificar que otras politicas SELECT en storage.objects no concedan acceso adicional.
