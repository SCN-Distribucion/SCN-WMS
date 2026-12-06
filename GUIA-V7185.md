# SCN-WMS-V7.18.5: orden de instalación

**No ejecutar el SQL viejo V7.18.4.** La migración V7.18.5 lo reemplaza.

1. Respaldar Supabase (base de datos y Storage) y guardar ZIP de la versión publicada en GitHub.
2. En Supabase SQL Editor pegar **todo** `SUPABASE-V7185-VENDEDOR.sql` y ejecutar. Si falla, detenerse y compartir el error: no publicar Git todavía. El ENUM puede persistir aunque falle una instrucción posterior.
3. Verificar `SELECT enumlabel FROM pg_enum JOIN pg_type ON pg_enum.enumtypid=pg_type.oid WHERE typname='app_role';` y `SELECT seller_code,count(*) FROM public.client_master GROUP BY 1 ORDER BY 1;`.
4. Crear usuario de prueba con rol VENDEDOR desde SCN-WMS o Auth/Profiles. Asignarle `seller_code` en Supabase (ejemplo: `UPDATE public.profiles SET seller_code='119' WHERE email='correo-del-vendedor@empresa.com' AND role='VENDEDOR';`). Sustituir el correo real. No usar un usuario productivo para la prueba.
5. Publicar **todo el contenido del ZIP** en la raíz de la rama de GitHub Pages, sin subir el ZIP como único archivo. Conservar configuración Supabase existente. Verificar que aparezca `vendedor-v7185.js` y que `index.html` lo cargue.
6. Probar con vendedor de prueba: solo su cartera; visita con GPS; cierre con foto opcional; incidencia con chapa opcional. Probar supervisor: ver incidencia y autorizar/rechazar. Comprobar que vendedor no puede ver otro PDV por consulta directa a API.
7. Si algo falla, conservar la versión publicada anterior y no habilitar vendedores. **No revertir el ENUM ni eliminar datos** automáticamente.

## Límites conocidos
- No se generó orden técnica ni email al aprobar; solo se registra la decisión.
- La visualización de fotos se hace con enlaces temporales de Storage.
- No hay comprobación contra el Supabase real ni prueba en celular desde este entorno.
- Auditar RPC y vistas `SECURITY DEFINER` antes de dar acceso a vendedores reales.
- La tabla de clientes de Supabase debe estar actualizada con KEUKEN. El XLSX de referencia muestra el formato `VENDEDOR [codigo]` pero no se importa automáticamente.
