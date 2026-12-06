# SCN-WMS-V7.18
Paquete completo basado en los 49 archivos originales V7.17.

Cambios: checklist con casillas (seleccionar solo tareas realizadas), submenú separado, mejoras móviles y PWA.
Las tareas no marcadas se guardan como PENDIENTE, equivalente operativo a NO REALIZADA en esta intervención, para respetar el esquema SQL existente. No se modifica Supabase.

## Instalación
Conservar copia de V7.17; subir todos los archivos de esta carpeta a la raíz de GitHub Pages y confirmar commit. No ejecutar SQL.

## Verificaciones antes de usar operativamente
Iniciar sesión; abrir Servicio Técnico > Checklist de reparaciones; seleccionar chapa válida; marcar una tarea y guardar con usuario de prueba autorizado; verificar historial y políticas RLS. Probar también PDV, menús, roles y caché PWA. No se ejecutaron pruebas reales contra Supabase.

## PWA
El navegador puede exigir ícono 512x512 para instalación según plataforma. Se incluye el 192x192 existente; el soporte de instalación depende del navegador.

V7.18.1: restored V7.18 navigation controller v703; separate checklist/history; claim list scroll capped. No database changes.

V7.18.2: carrusel informativo en Inicio, sin consultas nuevas a Supabase. Visitas VENDEDOR y firma PDF aun NO implementadas. No ejecutar SQL.

V7.18.3: carrusel fijo, deslizante, filtrado por rol y visible solo en Inicio. No agrega roles ni SQL.
