# SCN-WMS-V7.18.6 - conexion de clientes

1. Respaldar la version publicada y Supabase.
2. Publicar los archivos del ZIP en la raiz de GitHub Pages (rama main). No ejecutar otra vez el SQL V7.18.5.
3. Entrar como ADMIN a Base > Base de clientes. Confirmar 1740 registros. Pulsar Sincronizar Supabase y aceptar la confirmacion.
4. El proceso envia lotes de 100 y extrae seller_code de los corchetes de vendedor. Si se interrumpe, es seguro reintentar: upsert por PDV.
5. En Supabase SQL Editor ejecutar:
SELECT count(*) total, count(seller_code) con_vendedor FROM public.client_master;
SELECT pdv,business_name,seller,seller_code FROM public.client_master ORDER BY pdv LIMIT 10;
6. No habilitar usuarios VENDEDOR hasta probar RLS con dos cuentas de prueba y revisar funciones RPC / vistas SECURITY DEFINER.

No se tocan tablas de freezers, movimientos ni viajes. El SQL V7.18.5 permanece como migracion historica ya instalada.
