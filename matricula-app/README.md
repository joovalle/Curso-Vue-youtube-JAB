# Ficha de Matrícula (online, multiusuario)

App Vue 3 + Supabase (Postgres, Auth, Realtime) desplegable en Vercel.
Las 3 personas editan la misma ficha a la vez (se ve quién más está, y los cambios aparecen al instante);
todo se guarda solo. Buscas un RUT, la ficha se rellena sola, la editas y la imprimes (Imprimir / PDF).
El botón **Actualizar para 2027** deja la ficha lista para el siguiente proceso. El año se cambia en `src/campos.js`.

## Seguridad incluida
- Login con correo/contraseña; **registro público desactivado**; solo existen las 3 cuentas que tú creas.
- Lista blanca en la base de datos (`usuarios_autorizados`) + **Row Level Security**: aunque alguien obtenga la clave pública del front, no puede leer ni escribir nada.
- Sin borrado de fichas desde la app; **historial de cambios** (`fichas_historial`) con quién y cuándo.
- Cabeceras de seguridad y CSP en `vercel.json`, `noindex`, cierre de sesión tras 30 min inactivo, límite de intentos de login, mensajes de error genéricos.
- Los datos son de menores: usa contraseñas largas únicas y activa 2FA en Supabase/Vercel/GitHub.

## Puesta en marcha (≈15 min)
1. Crea un proyecto gratis en https://supabase.com (elige región cercana, ej. São Paulo).
2. **Authentication → Providers → Email**: desactiva **"Allow new users to sign up"**. (Opcional: exige contraseñas de 12+ caracteres en *Password strength*.)
3. **Authentication → Users → Add user**: crea las 3 cuentas (correo + contraseña, marca *Auto Confirm*).
4. Edita los 3 correos en `supabase/schema.sql` (sección 1) y ejecútalo completo en **SQL Editor**.
5. **Project Settings → API**: copia la *Project URL* y la clave *anon/publishable*.
6. Local: `cp .env.example .env.local`, pega los valores, `npm install && npm run dev`.
7. Vercel: importa el repo, **Root Directory = `matricula-app`**, agrega las variables `VITE_SUPABASE_URL` y `VITE_SUPABASE_KEY`, Deploy.
   Luego en Supabase → Authentication → URL Configuration, pon la URL de Vercel como *Site URL*.

> La clave anon es pública por diseño; **nunca** pongas la `service_role` en el front ni en Vercel.

## Backups
Plan gratis de Supabase no hace backups descargables: descarga de vez en cuando el Excel desde la app (Base de datos → Descargar Excel) o pasa a Pro.

## Actualizar una base ya instalada
`supabase/migracion_papelera.sql` agrega la papelera (eliminar/restaurar) y el tipo de acción en el historial. Es segura de ejecutar varias veces. Hay que correrla **antes** de publicar la versión de la app que la usa.

## Pruebas y datos de ejemplo
- `tests/seguridad.sql`: 38 pruebas automáticas de permisos (anónimo, intruso con sesión, usuario autorizado). Pegar en el SQL Editor; no deja datos (termina en ROLLBACK). Todas deben decir `ok = true`.
- `supabase/datos_prueba.sql`: crea 5 fichas ficticias. `supabase/borrar_prueba.sql`: las elimina (y permite borrar una ficha por RUT).
- `npm test`: pruebas del validador de RUT, del resumen de estados, de las mayúsculas y de la generación del Excel.
