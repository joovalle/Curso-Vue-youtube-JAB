-- =====================================================================
-- LIMPIEZA: borra las fichas de prueba y (opcional) fichas que tú crees al probar.
-- Ejecutar en Supabase > SQL Editor (solo tú puedes borrar; la app no puede).
-- =====================================================================

-- A) Borra las 5 fichas de prueba (marcadas con "_prueba") y su historial
delete from public.fichas_historial where rut in (select rut from public.fichas where datos ? '_prueba');
delete from public.fichas where datos ? '_prueba';

-- B) Para borrar una ficha creada por error al probar:
--    1) Mira primero qué hay (RUT, nombre, quién la editó):
select rut, datos->>'nombre' as nombre, actualizado_por, actualizado_en from public.fichas order by actualizado_en desc;
--    2) Quita el "--" de las 2 líneas de abajo y pon el RUT EXACTO (con guion, sin puntos):
-- delete from public.fichas_historial where rut = '00000000-0';
-- delete from public.fichas where rut = '00000000-0';
