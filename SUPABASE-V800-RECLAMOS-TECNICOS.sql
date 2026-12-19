-- SCN-WMS V8.0 - circuito de reclamos técnicos.
-- Preparar y revisar antes de ejecutar manualmente en Supabase.
BEGIN;

DO $$
DECLARE
  missing_claim_columns text;
  missing_profile_columns text;
  missing_client_columns text;
  claim_id_type text;
  items_type text;
  identity_column text;
  identity_type text;
BEGIN
  SELECT string_agg(required.column_name, ', ')
  INTO missing_claim_columns
  FROM (VALUES
    ('id'), ('status'), ('created_by'), ('created_by_name'), ('created_at'), ('updated_at'),
    ('supervisor_id'), ('supervisor_name'), ('supervisor_note'), ('supervisor_at'),
    ('admin_id'), ('admin_name'), ('admin_note'), ('admin_at'),
    ('chapa'), ('pdv'), ('incident_date'), ('reason'), ('evidence'), ('items'),
    ('gross_total'), ('net_subtotal'), ('commercial_agreement'), ('commercial_discount'),
    ('net_after_discount'), ('vat_amount'), ('total'), ('client_snapshot')
  ) AS required(column_name)
  WHERE NOT EXISTS (
    SELECT 1 FROM pg_attribute a
    WHERE a.attrelid = to_regclass('public.technical_claims')
      AND a.attname = required.column_name
      AND a.attnum > 0 AND NOT a.attisdropped
  );
  IF missing_claim_columns IS NOT NULL THEN
    RAISE EXCEPTION 'technical_claims no tiene las columnas requeridas por V8.0: %', missing_claim_columns;
  END IF;

  SELECT format_type(a.atttypid, a.atttypmod) INTO claim_id_type
  FROM pg_attribute a
  WHERE a.attrelid = to_regclass('public.technical_claims') AND a.attname = 'id'
    AND a.attnum > 0 AND NOT a.attisdropped;
  IF claim_id_type <> 'uuid' THEN
    RAISE EXCEPTION 'technical_claims.id debe ser uuid; tipo encontrado: %', claim_id_type;
  END IF;
  FOREACH identity_column IN ARRAY ARRAY['created_by', 'supervisor_id', 'admin_id'] LOOP
    SELECT format_type(a.atttypid, a.atttypmod) INTO identity_type
    FROM pg_attribute a
    WHERE a.attrelid = to_regclass('public.technical_claims')
      AND a.attname = identity_column AND a.attnum > 0 AND NOT a.attisdropped;
    IF identity_type <> 'uuid' THEN
      RAISE EXCEPTION 'technical_claims.% debe ser uuid; tipo encontrado: %', identity_column, identity_type;
    END IF;
  END LOOP;

  SELECT t.typname INTO items_type
  FROM pg_attribute a JOIN pg_type t ON t.oid = a.atttypid
  WHERE a.attrelid = to_regclass('public.technical_claims') AND a.attname = 'items'
    AND a.attnum > 0 AND NOT a.attisdropped;
  IF items_type NOT IN ('json', 'jsonb') THEN
    RAISE EXCEPTION 'technical_claims.items debe ser json/jsonb; tipo encontrado: %', items_type;
  END IF;

  SELECT string_agg(required.column_name, ', ')
  INTO missing_profile_columns
  FROM (VALUES ('id'), ('full_name'), ('email'), ('active')) AS required(column_name)
  WHERE NOT EXISTS (
    SELECT 1 FROM pg_attribute a
    WHERE a.attrelid = to_regclass('public.profiles')
      AND a.attname = required.column_name
      AND a.attnum > 0 AND NOT a.attisdropped
  );
  IF missing_profile_columns IS NOT NULL THEN
    RAISE EXCEPTION 'profiles no tiene las columnas requeridas por V8.0: %', missing_profile_columns;
  END IF;

  SELECT string_agg(required.column_name, ', ')
  INTO missing_client_columns
  FROM (VALUES ('pdv'), ('commercial_agreement'), ('active')) AS required(column_name)
  WHERE NOT EXISTS (
    SELECT 1 FROM pg_attribute a
    WHERE a.attrelid = to_regclass('public.client_master')
      AND a.attname = required.column_name
      AND a.attnum > 0 AND NOT a.attisdropped
  );
  IF missing_client_columns IS NOT NULL THEN
    RAISE EXCEPTION 'client_master no tiene las columnas requeridas por V8.0: %', missing_client_columns;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid = to_regclass('public.technical_claims')
      AND tgname = 'audit_claims' AND NOT tgisinternal
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid = to_regclass('public.technical_claims')
      AND tgname = 'claims_touch' AND NOT tgisinternal
  ) THEN
    RAISE EXCEPTION 'Faltan audit_claims o claims_touch; V8.0 no continuará sin los triggers existentes';
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'technical_claims'
      AND permissive = 'RESTRICTIVE' AND cmd IN ('INSERT', 'UPDATE', 'ALL')
  ) THEN
    RAISE EXCEPTION 'Hay políticas RLS restrictivas previas para INSERT/UPDATE; revisar compatibilidad antes de aplicar V8.0';
  END IF;
END;
$$;

ALTER TABLE public.technical_claims
  ADD COLUMN IF NOT EXISTS rejection_count integer NOT NULL DEFAULT 0;

DO $$
DECLARE
  rejection_count_type text;
BEGIN
  SELECT format_type(a.atttypid, a.atttypmod) INTO rejection_count_type
  FROM pg_attribute a
  WHERE a.attrelid = 'public.technical_claims'::regclass
    AND a.attname = 'rejection_count' AND a.attnum > 0 AND NOT a.attisdropped;
  IF rejection_count_type <> 'integer' THEN
    RAISE EXCEPTION 'technical_claims.rejection_count debe ser integer; tipo encontrado: %', rejection_count_type;
  END IF;
  IF EXISTS (SELECT 1 FROM public.technical_claims WHERE rejection_count IS NULL) THEN
    RAISE EXCEPTION 'Hay reclamos sin rejection_count; revisar su historial antes de migrar';
  END IF;
  ALTER TABLE public.technical_claims
    ALTER COLUMN rejection_count SET DEFAULT 0,
    ALTER COLUMN rejection_count SET NOT NULL;
END;
$$;

-- Initial products.js snapshot. Later catalog changes use the ADMIN-only sync
-- function below; claim rows retain their original JSON price snapshots.
CREATE TABLE IF NOT EXISTS public.technical_claim_product_prices_v80 (
  product_code text PRIMARY KEY,
  alternate_code text NOT NULL,
  description text NOT NULL,
  units integer NOT NULL CHECK (units > 0),
  price_vat numeric(14,2) NOT NULL CHECK (price_vat > 0),
  unit_price_vat numeric(14,6) NOT NULL CHECK (unit_price_vat > 0),
  active boolean NOT NULL DEFAULT true
);

INSERT INTO public.technical_claim_product_prices_v80
  (product_code, alternate_code, description, units, price_vat, unit_price_vat)
VALUES
  ('15157', '31020204', 'FRIGOR DDL + VAINILLA + CHOCO 1KG x1 un', 1, 11285.89, 11285.89),
  ('15150', '31001081', 'FRIGOR DDL CREMA & CHOCO 1KG x1 un', 1, 12857.13, 12857.13),
  ('15154', '31020205', 'FRIGOR DDL FRUT AME GRANIZ 1,5KG x1 un', 1, 14857.54, 14857.54),
  ('15153', '31001082', 'FRIGOR DDL FRUT CHOCO 1,5KG x1 un', 1, 16785.72, 16785.72),
  ('15160', '31001084', 'FRIGOR DDL FRUT VLLA 1.5KG x1 un', 1, 16785.72, 16785.72),
  ('15152', '31001080', 'FRIGOR DDL GRAN FRUT & CHOCO 1KG x1 un', 1, 12857.13, 12857.13),
  ('15242', '31001096', 'NOEL DDL FRUTILLA & CHOCOLATE 1KG x1 un', 1, 10714.3, 10714.3),
  ('15240', '31001095', 'NOEL DDL GRANIZADO & CHOCO 1KG x1 un', 1, 10714.3, 10714.3),
  ('15241', '31001094', 'NOEL DDL VAINILLA & FRUTILLA 1KG x1 un', 1, 10714.3, 10714.3),
  ('15006', '31001069', 'EPA CRUNCHY 18X88G x18 un', 18, 90000.0, 5000.0),
  ('15005', '31005480', 'EPA DDL MAX 18X88G x18 un', 18, 90000.0, 5000.0),
  ('15004', '31001067', 'EPA ROCKER 18X88G x18 un', 18, 90000.0, 5000.0),
  ('15405', '31001127', 'MULTIPACK EPA DDL MAX 6X3X88G x1 ds', 6, 15000.0, 2500.0),
  ('15411', '33000032', 'COMBO SUPER PRECIO x1 un', 1, 78859.53, 78859.53),
  ('15019', '31001073', 'FRIGOR PALITO BOMBON 30X36.5G x30 un', 30, 42857.15, 1428.571667),
  ('15306', '31022048', 'MULTIPACK FRIGOR BOMBON 6X18X36.5G x1 ds', 6, 18514.77, 3085.795),
  ('15409', '33000021', 'SUPER 7 CAJA 1 x1 un', 1, 75216.26, 75216.26),
  ('15408', '33000022', 'SUPER 7 CAJA 2 x1 un', 1, 143575.53, 143575.53),
  ('15041', '31000936', 'KIT KAT PALITO 20X61G x20 un', 20, 100000.0, 5000.0),
  ('15011', '31001125', 'LA FRUTTA FRUTILLA 24X69G x24 un', 24, 60000.01, 2500.000417),
  ('15048', '31001137', 'LA FRUTTA LIMONADA MENTA Y GENGIBRE 24X6 x24 un', 24, 60000.01, 2500.000417),
  ('15025', '31001635', 'LUXOR BARRITA 40X48G x40 un', 40, 71430.56, 1785.764),
  ('15012', '31001079', 'LUXOR BOMBON 24X53G x24 un', 24, 51428.57, 2142.857083),
  ('15050', '31001185', 'LUXOR CHANTILLY 24X40G x24 un', 24, 27429.33, 1142.88875),
  ('15013', '31001071', 'LUXOR CONO AMERIC 18X83G x18 un', 18, 32142.86, 1785.714444),
  ('15024', '31001074', 'LUXOR SUPER DDL  24X53G x24 un', 24, 51428.57, 2142.857083),
  ('15303', '31017685', 'MULTIPACK CONO LUXOR 6X3X83G x1 ds', 6, 5893.01, 982.168333),
  ('15309', '31001865', 'MULTIPACK LUXOR BARRITA 10X6X48G x1 ds', 10, 11071.43, 1107.143),
  ('15302', '31005466', 'MULTIPACK LUXOR BOMBON 10X5X53G x1 ds', 10, 9962.41, 996.241),
  ('15029', '31000931', 'MEGA ALMENDRAS 20X73 x20 un', 20, 100000.0, 5000.0),
  ('15028', '31000932', 'MEGA CLASICO 20X73G x20 un', 20, 100000.0, 5000.0),
  ('15037', '31001057', 'MEGA PISTACHO 20X74G x20 un', 20, 100000.0, 5000.0),
  ('15049', '31001153', 'AMERICANA  MILKA PALITO 20X65G x20 un', 20, 100000.0, 5000.0),
  ('15047', '31001128', 'MILKA PALITO 20X60G x20 un', 20, 100000.0, 5000.0),
  ('15406', '31024285', 'MULTIPACK MILKA DDL X3 x1 ds', 10, 12643.2, 1264.32),
  ('15304', '31022136', 'MULTIPACK NESQUIK CHOCOLATE 10X6X34G x1 ds', 10, 6428.54, 642.854),
  ('15018', '31001117', 'NESQUIK CHOCOLATE  24X34G x24 un', 24, 30857.15, 1285.714583),
  ('15051', '31001058', 'MULTIPACK OREO PALITO 12X4 x1 ds', 12, 20000.0, 1666.666667),
  ('15034', '31000933', 'OREO PALITO 20X65G x20 un', 20, 100000.0, 5000.0),
  ('15031', '31001001', 'OREO SANDWICH 20X81G x20 un', 20, 100000.0, 5000.0),
  ('15026', '31001131', 'OREO TACITA 18X95G x20 un', 18, 70714.28, 3928.571111),
  ('15307', '31022047', 'MULTIPACK POPSY TUTTI NARANJA 6X10X36 x1 ds', 6, 12986.78, 2164.463333),
  ('15022', '31001070', 'POPSY ESP AGUA & CREMA 30X37.5G x30 un', 30, 38571.43, 1285.714333),
  ('15020', '31001072', 'POPSY TUTTI & NARANJA 40X45G x40 un', 40, 37142.85, 928.57125),
  ('15009', '31001156', 'SIN PARAR CHOCO & DDL 18X90G x18 un', 18, 32143.74, 1785.763333),
  ('15008', '31001157', 'SIN PARAR DDL & AMERIC 18X90G x18 un', 18, 32143.74, 1785.763333),
  ('15010', '31001158', 'SIN PARAR FRUT CREMA 18X90G x18 un', 18, 32143.74, 1785.763333),
  ('15300', '31001123', 'MULTIPACK TORPEDO FRUTILLA 10X5X63G x1 ds', 10, 7142.86, 714.286),
  ('15301', '31001124', 'MULTIPACK TORPEDO LIMON 10X5X63G x1 ds', 10, 7142.86, 714.286),
  ('15015', '31001121', 'TORPEDO FRUTILLA 30X63G x30 un', 30, 42857.15, 1428.571667),
  ('15014', '31001122', 'TORPEDO LIMON 30X63G x30 un', 30, 42857.15, 1428.571667),
  ('15042', '31001129', 'TORPEDO SLIME 30X54G x30 un', 30, 42857.15, 1428.571667),
  ('15209', '31001165', 'CHOMP ALMENDRA CON SALSA 6X180G x1 un', 6, 8214.29, 1369.048333),
  ('15216', '31001091', 'CHOMP CHOCO CON DDL 6X180G x1 un', 6, 8214.29, 1369.048333),
  ('15218', '31001065', 'CHOMP DDL CON SALSA DDL 6X180G x1 un', 6, 8214.29, 1369.048333),
  ('15214', '31001101', 'CHOMP FRAMBUESA 6X160G x1 un', 6, 8214.29, 1369.048333),
  ('15219', '31001155', 'CHOMP MANI 6X180G x1 un', 6, 8214.29, 1369.048333),
  ('15207', '31001066', 'CHOMP TOFFE 6X160G x1 un', 6, 8214.29, 1369.048333),
  ('15217', '31001092', 'CHOMP TOFFEE CON DDL 6X180G x1 un', 6, 8214.29, 1369.048333),
  ('15211', '31005641', 'FRIGOR ALMENDRAS CROCANTE 6X600G x1 un', 6, 8333.12, 1388.853333),
  ('15204', '31001088', 'NOVELTY BOMBON AMERICANA Y DDL 6X465G x1 un', 6, 14285.71, 2380.951667),
  ('15200', '31001093', 'POSTRE NOVELTY ALMENDRADO 6X600G x1 un', 6, 14285.71, 2380.951667),
  ('15205', '31001102', 'POSTRE NOVELTY BOMBON DDL 6X465G x1 un', 6, 14285.71, 2380.951667),
  ('15104', '31001098', 'NOVELTY BARRA CHOCOLATE C/DDL 6X535G x1 un', 6, 22497.9, 3749.65),
  ('15103', '31001097', 'NOVELTY BARRA CREMA Y DDL 6X535GR x1 un', 6, 22497.9, 3749.65),
  ('15410', '31001190', 'OREO BITES 12X72G x1 un', 12, 3928.68, 327.39),
  ('15111', '31001086', 'FRIGOR AMERICANA 6X500 CREMOSO x1 un', 6, 8928.57, 1488.095),
  ('15110', '31001085', 'FRIGOR LIMON 6X500 CREMOSO x1 un', 6, 8928.57, 1488.095),
  ('15159', '31001130', 'POTE MILKA 6X515GR x1 un', 6, 10714.29, 1785.715),
  ('15105', '31017327', 'NOVELTY POTE FRUTILLA 6X500G x1 un', 6, 9642.86, 1607.143333),
  ('15156', '31001132', 'POTE OREO 6X500G x1 un', 6, 10714.29, 1785.715)
ON CONFLICT (product_code) DO NOTHING;

ALTER TABLE public.technical_claim_product_prices_v80 ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.technical_claim_product_prices_v80 FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.sync_technical_claim_product_prices_v80(p_products jsonb)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
  product_count integer;
BEGIN
  IF auth.uid() IS NULL
     OR COALESCE(public.current_profile_role(), '') <> 'ADMIN'
     OR NOT EXISTS (
       SELECT 1 FROM public.profiles
       WHERE id = auth.uid() AND active IS TRUE
     ) THEN
    RAISE EXCEPTION 'Solo un usuario ADMIN activo puede sincronizar el catálogo';
  END IF;
  IF jsonb_typeof(p_products) IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'El catálogo debe ser un arreglo JSON';
  END IF;
  product_count := jsonb_array_length(p_products);
  IF product_count < 1 OR product_count > 500 THEN
    RAISE EXCEPTION 'El catálogo debe contener entre 1 y 500 productos';
  END IF;
  IF EXISTS (
    SELECT 1
    FROM jsonb_array_elements(p_products) AS product(item)
    WHERE NULLIF(btrim(product.item->>'code'), '') IS NULL
       OR NULLIF(btrim(product.item->>'alt'), '') IS NULL
       OR NULLIF(btrim(product.item->>'description'), '') IS NULL
       OR NULLIF(product.item->>'units', '') IS NULL
       OR NULLIF(product.item->>'priceVat', '') IS NULL
       OR NULLIF(product.item->>'unitPriceVat', '') IS NULL
       OR (product.item->>'units')::numeric <= 0
       OR (product.item->>'units')::numeric <> trunc((product.item->>'units')::numeric)
       OR (product.item->>'priceVat')::numeric <= 0
       OR (product.item->>'unitPriceVat')::numeric <= 0
  ) THEN
    RAISE EXCEPTION 'El catálogo contiene productos incompletos o precios inválidos';
  END IF;
  IF EXISTS (
    SELECT product.item->>'code'
    FROM jsonb_array_elements(p_products) AS product(item)
    GROUP BY btrim(product.item->>'code')
    HAVING count(*) > 1
  ) THEN
    RAISE EXCEPTION 'El catálogo contiene códigos duplicados';
  END IF;

  UPDATE public.technical_claim_product_prices_v80 SET active = false;
  INSERT INTO public.technical_claim_product_prices_v80
    (product_code, alternate_code, description, units, price_vat, unit_price_vat, active)
  SELECT btrim(product.item->>'code'), btrim(product.item->>'alt'), product.item->>'description',
         (product.item->>'units')::integer, (product.item->>'priceVat')::numeric,
         (product.item->>'unitPriceVat')::numeric, true
  FROM jsonb_array_elements(p_products) AS product(item)
  ON CONFLICT (product_code) DO UPDATE SET
    alternate_code = EXCLUDED.alternate_code,
    description = EXCLUDED.description,
    units = EXCLUDED.units,
    price_vat = EXCLUDED.price_vat,
    unit_price_vat = EXCLUDED.unit_price_vat,
    active = true;
END;
$$;

REVOKE ALL ON FUNCTION public.sync_technical_claim_product_prices_v80(jsonb)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sync_technical_claim_product_prices_v80(jsonb) TO authenticated;
-- From an authenticated ADMIN session after changing products.js:
-- window.scnSupabase.rpc('sync_technical_claim_product_prices_v80', {p_products: window.WMS_PRODUCTS})

CREATE OR REPLACE FUNCTION public.scn_validate_technical_claim_amounts_v80(claim_row public.technical_claims)
RETURNS void
LANGUAGE plpgsql
STABLE
SET search_path = pg_catalog, public
AS $$
DECLARE
  items_json jsonb := claim_row.items::jsonb;
  gross_value numeric(14,2);
  net_value numeric(14,2);
  discount_value numeric(14,2);
  net_after_value numeric(14,2);
  vat_value numeric(14,2);
  total_value numeric(14,2);
  expected_agreement numeric(8,5);
BEGIN
  IF jsonb_typeof(items_json) <> 'array' OR jsonb_array_length(items_json) = 0 THEN
    RAISE EXCEPTION 'El reclamo debe incluir productos';
  END IF;
  IF EXISTS (
    SELECT 1
    FROM jsonb_array_elements(items_json) AS product(item)
    WHERE NULLIF(product.item->>'qty', '') IS NULL
       OR NULLIF(product.item->>'unitPriceVat', '') IS NULL
       OR (product.item->>'qty')::numeric <= 0
       OR (product.item->>'qty')::numeric <> trunc((product.item->>'qty')::numeric)
       OR (product.item->>'unitPriceVat')::numeric <= 0
  ) THEN
    RAISE EXCEPTION 'Producto, cantidad o precio inválido';
  END IF;
  IF EXISTS (
    SELECT 1
    FROM jsonb_array_elements(items_json) AS product(item)
    WHERE NOT EXISTS (
      SELECT 1
      FROM public.technical_claim_product_prices_v80 catalog
      WHERE catalog.product_code = product.item->>'code'
        AND catalog.active IS TRUE
        AND catalog.alternate_code = product.item->>'alt'
        AND catalog.description = product.item->>'description'
        AND catalog.units = (product.item->>'units')::integer
        AND catalog.price_vat = (product.item->>'priceVat')::numeric
        AND catalog.unit_price_vat = (product.item->>'unitPriceVat')::numeric
    )
  ) THEN
    RAISE EXCEPTION 'Producto o precio unitario no coincide con el catálogo autorizado';
  END IF;
  IF claim_row.commercial_agreement IS NULL
     OR claim_row.commercial_agreement < 0 OR claim_row.commercial_agreement > 1 THEN
    RAISE EXCEPTION 'Acuerdo comercial fuera de rango';
  END IF;
  SELECT commercial_agreement INTO expected_agreement
  FROM public.client_master
  WHERE pdv = claim_row.pdv AND active IS TRUE;
  IF FOUND THEN
    IF claim_row.commercial_agreement IS DISTINCT FROM expected_agreement THEN
      RAISE EXCEPTION 'El acuerdo comercial no coincide con client_master';
    END IF;
  ELSIF claim_row.commercial_agreement <> 0 THEN
    RAISE EXCEPTION 'El PDV no tiene un acuerdo comercial sincronizado';
  END IF;

  SELECT trunc(sum((product.item->>'qty')::numeric * (product.item->>'unitPriceVat')::numeric), 2)
  INTO gross_value
  FROM jsonb_array_elements(items_json) AS product(item);
  net_value := trunc(gross_value / 1.21, 2);
  discount_value := trunc(net_value * claim_row.commercial_agreement, 2);
  net_after_value := trunc(net_value - discount_value, 2);
  vat_value := trunc(net_after_value * 0.21, 2);
  total_value := trunc(net_after_value + vat_value, 2);

  IF claim_row.gross_total IS DISTINCT FROM gross_value
     OR claim_row.net_subtotal IS DISTINCT FROM net_value
     OR claim_row.commercial_discount IS DISTINCT FROM discount_value
     OR claim_row.net_after_discount IS DISTINCT FROM net_after_value
     OR claim_row.vat_amount IS DISTINCT FROM vat_value
     OR claim_row.total IS DISTINCT FROM total_value THEN
    RAISE EXCEPTION 'Los importes no coinciden con el detalle de productos';
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.scn_validate_technical_claim_amounts_v80(public.technical_claims)
  FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.scn_guard_technical_claim_v80()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
  actor_role text := COALESCE(public.current_profile_role(), '');
  decision_actor_name text;
  creator_name text;
  decision_time timestamptz := now();
  claim_data_changed boolean;
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.profiles WHERE id = auth.uid() AND active IS TRUE
  ) THEN
    RAISE EXCEPTION 'Se requiere una sesión activa';
  END IF;

  IF TG_OP = 'INSERT' THEN
    IF NEW.created_by IS DISTINCT FROM auth.uid() THEN
      RAISE EXCEPTION 'El creador del reclamo no coincide con la sesión';
    END IF;
    SELECT COALESCE(NULLIF(btrim(full_name), ''), email)
    INTO creator_name FROM public.profiles WHERE id = auth.uid() AND active IS TRUE;
    IF creator_name IS NULL THEN
      RAISE EXCEPTION 'No se encontró el perfil del creador';
    END IF;
    IF NEW.status NOT IN ('BORRADOR', 'PENDIENTE_SUPERVISOR') THEN
      RAISE EXCEPTION 'Estado inicial de reclamo no permitido';
    END IF;
    PERFORM public.scn_validate_technical_claim_amounts_v80(NEW);
    NEW.created_at := now();
    NEW.created_by_name := creator_name;
    NEW.supervisor_id := NULL;
    NEW.supervisor_name := NULL;
    NEW.supervisor_note := NULL;
    NEW.supervisor_at := NULL;
    NEW.admin_id := NULL;
    NEW.admin_name := NULL;
    NEW.admin_note := NULL;
    NEW.admin_at := NULL;
    NEW.rejection_count := 0;
    RETURN NEW;
  END IF;

  IF OLD.created_by IS DISTINCT FROM auth.uid()
     AND actor_role NOT IN ('ADMIN', 'SUPERVISOR') THEN
    RAISE EXCEPTION 'No autorizado para modificar este reclamo';
  END IF;

  IF NEW.created_by IS DISTINCT FROM OLD.created_by
     OR NEW.created_by_name IS DISTINCT FROM OLD.created_by_name
     OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
    RAISE EXCEPTION 'No se puede cambiar el creador ni la fecha de creación';
  END IF;

  claim_data_changed :=
    ROW(NEW.chapa, NEW.pdv, NEW.incident_date, NEW.reason, NEW.evidence, NEW.items,
        NEW.gross_total, NEW.net_subtotal, NEW.commercial_agreement, NEW.commercial_discount,
        NEW.net_after_discount, NEW.vat_amount, NEW.total, NEW.client_snapshot)
    IS DISTINCT FROM
    ROW(OLD.chapa, OLD.pdv, OLD.incident_date, OLD.reason, OLD.evidence, OLD.items,
        OLD.gross_total, OLD.net_subtotal, OLD.commercial_agreement, OLD.commercial_discount,
        OLD.net_after_discount, OLD.vat_amount, OLD.total, OLD.client_snapshot);

  IF claim_data_changed THEN
    PERFORM public.scn_validate_technical_claim_amounts_v80(NEW);
  END IF;

  IF NEW.status IS DISTINCT FROM OLD.status THEN
    IF OLD.status = 'PENDIENTE_SUPERVISOR' AND NEW.status IN ('AUTORIZADO', 'RECHAZADO') THEN
      IF actor_role NOT IN ('ADMIN', 'SUPERVISOR') THEN
        RAISE EXCEPTION 'Solo ADMIN o SUPERVISOR pueden decidir reclamos';
      END IF;
      SELECT COALESCE(NULLIF(btrim(full_name), ''), email)
      INTO decision_actor_name FROM public.profiles WHERE id = auth.uid() AND active IS TRUE;
      IF decision_actor_name IS NULL THEN
        RAISE EXCEPTION 'No se encontró el perfil del responsable';
      END IF;
      NEW.supervisor_id := auth.uid();
      NEW.supervisor_name := decision_actor_name;
      NEW.supervisor_at := decision_time;
      IF claim_data_changed
         OR auth.uid() IS NULL
         OR NULLIF(btrim(NEW.supervisor_note), '') IS NULL
         OR NEW.admin_id IS DISTINCT FROM OLD.admin_id
         OR NEW.admin_name IS DISTINCT FROM OLD.admin_name
         OR NEW.admin_note IS DISTINCT FROM OLD.admin_note
         OR NEW.admin_at IS DISTINCT FROM OLD.admin_at THEN
        RAISE EXCEPTION 'Decisión no autorizada o incompleta';
      END IF;
      IF NEW.status = 'RECHAZADO' THEN
        IF OLD.rejection_count >= 2 OR NEW.rejection_count <> OLD.rejection_count + 1 THEN
          RAISE EXCEPTION 'El reclamo alcanzó el máximo de rechazos';
        END IF;
      ELSIF NEW.rejection_count <> OLD.rejection_count THEN
        RAISE EXCEPTION 'No se puede alterar el contador de rechazos';
      END IF;
    ELSIF OLD.status IN ('BORRADOR', 'RECHAZADO')
       AND NEW.status = 'PENDIENTE_SUPERVISOR'
       AND OLD.created_by = auth.uid()
       AND (OLD.status = 'BORRADOR' OR OLD.rejection_count = 1) THEN
      IF NEW.rejection_count <> OLD.rejection_count
         OR NEW.supervisor_id IS DISTINCT FROM OLD.supervisor_id
         OR NEW.supervisor_name IS DISTINCT FROM OLD.supervisor_name
         OR NEW.supervisor_note IS DISTINCT FROM OLD.supervisor_note
         OR NEW.supervisor_at IS DISTINCT FROM OLD.supervisor_at
         OR NEW.admin_id IS DISTINCT FROM OLD.admin_id
         OR NEW.admin_name IS DISTINCT FROM OLD.admin_name
         OR NEW.admin_note IS DISTINCT FROM OLD.admin_note
         OR NEW.admin_at IS DISTINCT FROM OLD.admin_at THEN
        RAISE EXCEPTION 'No se puede alterar el contador de rechazos';
      END IF;
    ELSIF OLD.status = 'AUTORIZADO' AND NEW.status = 'NC_PENDIENTE' THEN
      IF actor_role <> 'ADMIN' THEN
        RAISE EXCEPTION 'La gestión de Notas de Crédito está reservada a ADMIN';
      END IF;
      SELECT COALESCE(NULLIF(btrim(full_name), ''), email)
      INTO decision_actor_name FROM public.profiles WHERE id = auth.uid() AND active IS TRUE;
      IF decision_actor_name IS NULL THEN
        RAISE EXCEPTION 'No se encontró el perfil del responsable';
      END IF;
      NEW.admin_id := auth.uid();
      NEW.admin_name := decision_actor_name;
      NEW.admin_at := decision_time;
      IF claim_data_changed
         OR auth.uid() IS NULL
         OR NULLIF(btrim(NEW.admin_note), '') IS NULL
         OR NEW.rejection_count <> OLD.rejection_count
         OR NEW.supervisor_id IS DISTINCT FROM OLD.supervisor_id
         OR NEW.supervisor_name IS DISTINCT FROM OLD.supervisor_name
         OR NEW.supervisor_note IS DISTINCT FROM OLD.supervisor_note
         OR NEW.supervisor_at IS DISTINCT FROM OLD.supervisor_at THEN
        RAISE EXCEPTION 'La gestión de Notas de Crédito está reservada a ADMIN';
      END IF;
    ELSIF OLD.status = 'NC_PENDIENTE' AND NEW.status = 'NC_EMITIDA' THEN
      IF actor_role <> 'ADMIN' THEN
        RAISE EXCEPTION 'La gestión de Notas de Crédito está reservada a ADMIN';
      END IF;
      SELECT COALESCE(NULLIF(btrim(full_name), ''), email)
      INTO decision_actor_name FROM public.profiles WHERE id = auth.uid() AND active IS TRUE;
      IF decision_actor_name IS NULL THEN
        RAISE EXCEPTION 'No se encontró el perfil del responsable';
      END IF;
      NEW.admin_id := auth.uid();
      NEW.admin_name := decision_actor_name;
      NEW.admin_at := decision_time;
      IF claim_data_changed
         OR auth.uid() IS NULL
         OR NULLIF(btrim(NEW.admin_note), '') IS NULL
         OR NEW.rejection_count <> OLD.rejection_count
         OR NEW.supervisor_id IS DISTINCT FROM OLD.supervisor_id
         OR NEW.supervisor_name IS DISTINCT FROM OLD.supervisor_name
         OR NEW.supervisor_note IS DISTINCT FROM OLD.supervisor_note
         OR NEW.supervisor_at IS DISTINCT FROM OLD.supervisor_at THEN
        RAISE EXCEPTION 'La gestión de Notas de Crédito está reservada a ADMIN';
      END IF;
    ELSE
      RAISE EXCEPTION 'Transición de estado de reclamo no permitida';
    END IF;
  ELSE
    IF NEW.rejection_count IS DISTINCT FROM OLD.rejection_count THEN
      RAISE EXCEPTION 'El contador de rechazos solo cambia al rechazar';
    END IF;
    IF NEW.supervisor_id IS DISTINCT FROM OLD.supervisor_id
       OR NEW.supervisor_name IS DISTINCT FROM OLD.supervisor_name
       OR NEW.supervisor_note IS DISTINCT FROM OLD.supervisor_note
       OR NEW.supervisor_at IS DISTINCT FROM OLD.supervisor_at
       OR NEW.admin_id IS DISTINCT FROM OLD.admin_id
       OR NEW.admin_name IS DISTINCT FROM OLD.admin_name
       OR NEW.admin_note IS DISTINCT FROM OLD.admin_note
       OR NEW.admin_at IS DISTINCT FROM OLD.admin_at THEN
      RAISE EXCEPTION 'No se pueden modificar los datos de autorización fuera de una decisión';
    END IF;
    IF claim_data_changed AND NOT (
      OLD.created_by = auth.uid()
      AND (OLD.status = 'BORRADOR' OR (OLD.status = 'RECHAZADO' AND OLD.rejection_count = 1))
    ) THEN
      RAISE EXCEPTION 'El reclamo está bloqueado y no admite modificaciones';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS scn_guard_technical_claim_v80 ON public.technical_claims;
CREATE TRIGGER scn_guard_technical_claim_v80
  BEFORE INSERT OR UPDATE ON public.technical_claims
  FOR EACH ROW EXECUTE FUNCTION public.scn_guard_technical_claim_v80();

-- Remove only the decision-audit trigger from the earlier draft. Keep the
-- existing audit_claims and claims_touch triggers untouched.
DROP TRIGGER IF EXISTS scn_audit_technical_claim_v80 ON public.technical_claims;

-- Add permissive write paths without removing existing policies. The guard
-- trigger remains authoritative if an older permissive policy is broader.
ALTER TABLE public.technical_claims ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS technical_claims_v80_insert_allow ON public.technical_claims;
DROP POLICY IF EXISTS technical_claims_v80_update_allow ON public.technical_claims;
CREATE POLICY technical_claims_v80_insert_allow
  ON public.technical_claims AS PERMISSIVE FOR INSERT TO authenticated
  WITH CHECK (created_by = auth.uid());
CREATE POLICY technical_claims_v80_update_allow
  ON public.technical_claims AS PERMISSIVE FOR UPDATE TO authenticated
  USING (created_by = auth.uid() OR public.current_profile_role() IN ('ADMIN', 'SUPERVISOR'))
  WITH CHECK (created_by = auth.uid() OR public.current_profile_role() IN ('ADMIN', 'SUPERVISOR'));

REVOKE ALL ON public.technical_claims FROM PUBLIC, anon;
GRANT SELECT, INSERT, UPDATE ON public.technical_claims TO authenticated;
REVOKE DELETE, TRUNCATE ON public.technical_claims FROM authenticated;

CREATE OR REPLACE FUNCTION public.scn_decide_technical_claim(
  p_claim_id uuid,
  p_action text,
  p_reason text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
  claim_row public.technical_claims%ROWTYPE;
  actor_role text := COALESCE(public.current_profile_role(), '');
  actor_name text;
  decision_at timestamptz := now();
  clean_reason text := NULLIF(btrim(p_reason), '');
BEGIN
  IF auth.uid() IS NULL OR clean_reason IS NULL THEN
    RAISE EXCEPTION 'Se requiere sesión y motivo de decisión';
  END IF;

  SELECT * INTO claim_row
  FROM public.technical_claims
  WHERE id = p_claim_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Reclamo no encontrado';
  END IF;

  SELECT COALESCE(NULLIF(btrim(full_name), ''), email)
  INTO actor_name FROM public.profiles WHERE id = auth.uid() AND active IS TRUE;
  IF actor_name IS NULL THEN
    RAISE EXCEPTION 'No se encontró el perfil del usuario';
  END IF;

  IF p_action IN ('AUTORIZAR', 'RECHAZAR') THEN
    IF actor_role NOT IN ('ADMIN', 'SUPERVISOR') OR claim_row.status <> 'PENDIENTE_SUPERVISOR' THEN
      RAISE EXCEPTION 'Solo ADMIN o SUPERVISOR pueden decidir reclamos pendientes';
    END IF;
    IF p_action = 'RECHAZAR' AND claim_row.rejection_count >= 2 THEN
      RAISE EXCEPTION 'El reclamo ya alcanzó el máximo de rechazos';
    END IF;
    UPDATE public.technical_claims
    SET status = CASE p_action WHEN 'AUTORIZAR' THEN 'AUTORIZADO' ELSE 'RECHAZADO' END,
        rejection_count = CASE WHEN p_action = 'RECHAZAR' THEN rejection_count + 1 ELSE rejection_count END,
        supervisor_id = auth.uid(), supervisor_name = actor_name,
        supervisor_note = clean_reason, supervisor_at = decision_at,
        updated_at = decision_at
    WHERE id = p_claim_id;
  ELSIF p_action = 'NC_PENDIENTE' THEN
    IF actor_role <> 'ADMIN' OR claim_row.status <> 'AUTORIZADO' THEN
      RAISE EXCEPTION 'La gestión de Notas de Crédito está reservada a ADMIN';
    END IF;
    UPDATE public.technical_claims
    SET status = 'NC_PENDIENTE', admin_id = auth.uid(), admin_name = actor_name,
        admin_note = clean_reason, admin_at = decision_at, updated_at = decision_at
    WHERE id = p_claim_id;
  ELSIF p_action = 'NC_EMITIDA' THEN
    IF actor_role <> 'ADMIN' OR claim_row.status <> 'NC_PENDIENTE' THEN
      RAISE EXCEPTION 'La gestión de Notas de Crédito está reservada a ADMIN';
    END IF;
    UPDATE public.technical_claims
    SET status = 'NC_EMITIDA', admin_id = auth.uid(), admin_name = actor_name,
        admin_note = clean_reason, admin_at = decision_at, updated_at = decision_at
    WHERE id = p_claim_id;
  ELSE
    RAISE EXCEPTION 'Acción de reclamo no válida';
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.scn_decide_technical_claim(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.scn_decide_technical_claim(uuid, text, text) TO authenticated;

COMMIT;
