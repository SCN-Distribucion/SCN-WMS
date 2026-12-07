# SCN-WMS-V7.18.9

## Cambios
- Ficha de incidencia PDV ampliada: razón social, domicilio, localidad, vendedor, GPS, fechas y supervisor autorizante.
- Priorización por Supervisor/ADMIN.
- Asignación, programación, diagnóstico y cierre de visita por Servicio Técnico/ADMIN.
- Datos históricos conservados en `wms_technical_visits_v7189`; no modifica stock ni movimientos de freezers.
- Manifest PWA corregido, conservando el ícono original.

## Orden de instalación
1. **Respaldo** de la base Supabase y de los archivos GitHub actuales V7.18.8.
2. En Supabase SQL Editor ejecutar **solo** `SUPABASE-V7189-VISITAS-TECNICAS.sql`. No volver a ejecutar SQL de versiones anteriores. El SQL crea una tabla nueva, una función de gestión, un trigger de captura y recupera solicitudes autorizadas anteriores.
3. Verificar con `SELECT visit_id,pdv,pdv_name,pdv_address,seller_name,authorizer_name,priority,work_status FROM public.wms_technical_visits_v7189 ORDER BY authorized_at DESC LIMIT 10;`.
4. Si el SQL funciona, subir **todos los archivos descomprimidos** a la raíz del repositorio GitHub Pages y confirmar commit. No subir solamente el ZIP.
5. Comprobar que Inicio muestra V7.18.9 y que la PWA conserva el ícono.
6. Como SUPERVISOR: abrir Incidencias PDV, verificar datos de la incidencia histórica PDV 9732, asignar prioridad.
7. Como SERVICIO_TECNICO: consultar ficha, asignar técnico activo, programar, iniciar, guardar diagnóstico y finalizar una **incidencia de prueba**.
8. Confirmar que no cambian stock, chapas, movimientos, viajes ni carteras de vendedores.

## Límites de la versión
- La autorización crea un caso técnico, no una orden de trabajo formal ni una notificación por correo.
- La prioridad y el seguimiento quedan en la nueva tabla. No hay automatización de Outlook/Power Automate.
- Los datos de establecimiento y nombres se capturan al autorizar. Las solicitudes anteriores se completan con los datos disponibles actualmente, que podrían diferir de los históricos.
- El GPS es una evidencia con precisión informada, no prueba absoluta de presencia.
- La instalación y pruebas de permisos reales deben validarse en Supabase y dispositivos antes de uso general.
- Firma del responsable y PDF compartible del reclamo técnico siguen fuera del alcance de V7.18.9.
