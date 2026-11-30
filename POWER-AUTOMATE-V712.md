# SCN-WMS V7.12 - Power Automate

## Flujo 1 - TRIP_ASSIGNED
Trigger recomendado: recurrencia cada 1 minuto (fase inicial) leyendo public.power_automate_notifications con event_type = TRIP_ASSIGNED.
1. Obtener filas PENDIENTE.
2. Para cada TRIP_ASSIGNED usar recipient como destinatario.
3. Asunto: valor subject.
4. Cuerpo HTML: driver, type, pdv, business_name, address, delivery_plate/pickup_plate, vehicle, vehicle_plate y app_url desde payload.
5. Enviar correo con Outlook.
6. Actualizar notification_queue: status=ENVIADO, sent_at=utcNow(), error=null.
7. En error: attempts=attempts+1, status=ERROR y guardar error.

## Flujo 2 - TRIP_COMPLETED
Trigger inicial: misma recurrencia, event_type = TRIP_COMPLETED.
1. Agrupar por related_trip_id para evitar generar el PDF una vez por destinatario.
2. Obtener transport_trips por trip_id.
3. Generar una Constancia de Entrega a partir de payload/confirmation. Recomendación Power Automate: plantilla Word corporativa en SharePoint -> Populate a Microsoft Word template -> Convert Word Document to PDF.
4. Destinatarios: filas del mismo related_trip_id (LOGISTICA y SUPERVISOR activos).
5. Asunto: subject, por ejemplo “SCN-WMS · ENTREGA en PDV 1021 REALIZADO”.
6. Adjuntar el PDF con nombre attachment_name.
7. Enviar con Outlook.
8. Marcar todas las filas de ese related_trip_id como ENVIADO y sent_at=utcNow().

## Notificación en app
No requiere Power Automate. SCN-WMS lee notification_queue por recipient_user_id y muestra la campana. Al abrir, escribe read_at. Para el APK esta misma cola queda preparada como origen de push Android.
