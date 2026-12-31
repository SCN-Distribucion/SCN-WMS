# SCN-WMS-V8 - primera maqueta visual sobre V7.18.11

Esta entrega es una **vista previa visual**, NO una V8 operativa ni instalable en Supabase V8.

Cambios: estilos en styles.css, barra inferior en index.html y nuevo v8-visual.js. No se cambiaron los JS de negocio, Supabase, permisos, notificaciones, Service Worker ni base de datos.

**IMPORTANTE**: conserva la configuración Supabase de V7 y los enlaces externos originales. NO desplegar en GitHub Pages público ni usar con credenciales reales. Para probar diseño, usar una copia aislada y datos ficticios, luego revisar conexión y service worker antes de cualquier publicación.

Módulos a adaptar antes de V8 funcional:
- app.js, supabase-client.js, supabase-config.js, users.js: sesión, roles, persistencia compartida y proyecto aislado.
- data.js, ops-v669.js, v63.js, claims-v7101.js: freezers, movimientos, reclamos y trazabilidad; no depender de localStorage para datos compartidos.
- home-v790.js, menu-v772.js: navegación y dashboard por rol.
- vendedor-v7185.js, gestion-pdv-v71810.js, incidencias-v7189.js: visitas, solicitudes e incidentes.
- notifications-v712.js, scn-services.js: notificaciones, sin endpoints de producción.
- sw-v718.js, manifest.webmanifest, android-shell: caché/PWA/móvil, revisar antes de publicar.
- qr-engine.js, qr-v7.js, delivery-certificates-v710.js: QR, evidencias y comprobantes.

Pruebas pendientes: navegación por todos los roles, pantallas 320px/desktop, login real en Supabase V8, RLS, Auth, Storage, viajes, reclamos, sincronización y notificaciones.

## Rediseño escritorio
Se agregaron encabezado, barra lateral, hero y accesos rapidos. No hay datos inventados en indicadores. Se requiere validacion en navegador.
