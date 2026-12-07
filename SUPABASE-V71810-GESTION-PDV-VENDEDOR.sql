-- V7.18.10: ejecutar después de respaldar y validar estructura de Supabase.
BEGIN;
ALTER TABLE public.wms_pdv_requests_v717 ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS wms_pdv_seller_scope_71810 ON public.wms_pdv_requests_v717;
CREATE POLICY wms_pdv_seller_scope_71810 ON public.wms_pdv_requests_v717 AS RESTRICTIVE FOR ALL TO authenticated
USING (COALESCE(public.wms_seller_role(),'') <> 'VENDEDOR' OR created_by=auth.uid())
WITH CHECK (COALESCE(public.wms_seller_role(),'') <> 'VENDEDOR' OR (created_by=auth.uid() AND status='PENDIENTE' AND reviewed_by IS NULL AND reviewed_at IS NULL AND review_note IS NULL AND EXISTS (SELECT 1 FROM public.client_master c WHERE c.pdv=wms_pdv_requests_v717.pdv AND c.seller_code=public.wms_seller_code())));
COMMIT;
-- La validación en servidor restringe altas de vendedor a su cartera, incluso mediante API directa.
