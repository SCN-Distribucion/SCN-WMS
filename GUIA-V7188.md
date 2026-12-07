# V7.18.8 - Incidencias de vendedor

**Estado:** paquete para validar, no publicado automáticamente.

1. Respaldar V7.18.7 y Supabase.
2. Ejecutar solo `SUPABASE-V7188-AVISOS-PDV.sql` en SQL Editor (no repetir V7.18.5).
3. Publicar todos los archivos del ZIP en GitHub Pages.
4. Supervisor: abrir Incidencias PDV, localizar incidencia existente PDV 9732 y autorizar/rechazar. Probar también ADMIN.
5. Servicio Tecnico: iniciar sesión, abrir Incidencias PDV y comprobar que solo se muestran AUTORIZADAS, con foto si existe.
6. Vendedor: confirmar que la visita y su estado permanecen registrados.

Aviso en aplicación: indicador de pendientes con actualización periódica, no correo ni push en segundo plano. El técnico recibe visibilidad tras aprobación, pero NO se crea automáticamente orden de trabajo. La incidencia histórica permanece intacta.

No modificar datos de chapas. Si hay errores de RLS, no repetir SQL a ciegas: enviar mensaje completo.
