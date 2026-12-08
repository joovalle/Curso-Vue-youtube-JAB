-- =====================================================================
-- PRUEBAS DE SEGURIDAD de la base de datos (no deja datos: termina en ROLLBACK)
-- Supabase > SQL Editor > New query > pegar todo > Run.
-- Resultado: una tabla con cada prueba. Todas deben decir ok = true.
-- Requiere que supabase/schema.sql ya esté ejecutado y que haya >= 1 correo
-- en usuarios_autorizados.
-- =====================================================================
begin;
create temp table res (n serial, prueba text, ok boolean, detalle text);
grant all on res to public;
grant usage, select on sequence res_n_seq to public;

-- Datos de apoyo (se descartan al final)
insert into public.fichas (rut, datos) values ('99999999-9', '{"nombre":"SOLO PRUEBA"}');
create temp table ctx as select (select email from public.usuarios_autorizados order by email limit 1) as ok_email;
grant select on ctx to public;

-- ---------- 1) Usuario ANÓNIMO (sin sesión) ----------
set local role anon;
set local request.jwt.claims = '{"role":"anon"}';
do $$ declare n int; begin
  begin select count(*) into n from public.fichas;
    insert into res(prueba, ok, detalle) values ('anon: no lee fichas', n = 0, 'filas visibles: ' || n);
  exception when insufficient_privilege then insert into res(prueba, ok, detalle) values ('anon: no lee fichas', true, 'permiso denegado'); end;
  begin insert into public.fichas (rut, datos) values ('88888888-8', '{}');
    insert into res(prueba, ok, detalle) values ('anon: no inserta fichas', false, 'INSERTÓ');
  exception when others then insert into res(prueba, ok, detalle) values ('anon: no inserta fichas', true, sqlerrm); end;
  begin perform public.guardar_ficha('88888888-8', '{"nombre":"x"}');
    insert into res(prueba, ok, detalle) values ('anon: no ejecuta guardar_ficha', false, 'EJECUTÓ');
  exception when others then insert into res(prueba, ok, detalle) values ('anon: no ejecuta guardar_ficha', true, sqlerrm); end;
  begin perform public.eliminar_ficha('99999999-9');
    insert into res(prueba, ok, detalle) values ('anon: no ejecuta eliminar_ficha', false, 'EJECUTÓ');
  exception when others then insert into res(prueba, ok, detalle) values ('anon: no ejecuta eliminar_ficha', true, sqlerrm); end;
  begin perform public.es_autorizado();
    insert into res(prueba, ok, detalle) values ('anon: no ejecuta es_autorizado', false, 'EJECUTÓ');
  exception when others then insert into res(prueba, ok, detalle) values ('anon: no ejecuta es_autorizado', true, sqlerrm); end;
  begin select count(*) into n from public.usuarios_autorizados;
    insert into res(prueba, ok, detalle) values ('anon: no lee lista de autorizados', n = 0, 'filas: ' || n);
  exception when insufficient_privilege then insert into res(prueba, ok, detalle) values ('anon: no lee lista de autorizados', true, 'permiso denegado'); end;
end $$;
reset role;

-- ---------- 2) Usuario CON SESIÓN pero NO autorizado (intruso) ----------
set local role authenticated;
set local request.jwt.claims = '{"role":"authenticated","email":"intruso@ejemplo.com"}';
do $$ declare n int; begin
  select count(*) into n from public.fichas;
  insert into res(prueba, ok, detalle) values ('intruso: no ve fichas', n = 0, 'filas visibles: ' || n);
  begin insert into public.fichas (rut, datos) values ('88888888-8', '{}');
    insert into res(prueba, ok, detalle) values ('intruso: no inserta fichas', false, 'INSERTÓ');
  exception when others then insert into res(prueba, ok, detalle) values ('intruso: no inserta fichas', true, sqlerrm); end;
  update public.fichas set datos = '{"nombre":"HACKEADO"}' where rut = '99999999-9';
  get diagnostics n = row_count;
  insert into res(prueba, ok, detalle) values ('intruso: no modifica fichas', n = 0, 'filas modificadas: ' || n);
  begin perform public.guardar_ficha('99999999-9', '{"nombre":"HACKEADO"}');
    insert into res(prueba, ok, detalle) values ('intruso: guardar_ficha rechazado', false, 'EJECUTÓ');
  exception when others then insert into res(prueba, ok, detalle) values ('intruso: guardar_ficha rechazado', true, sqlerrm); end;
  begin delete from public.fichas where rut = '99999999-9';
    get diagnostics n = row_count;
    insert into res(prueba, ok, detalle) values ('intruso: no borra fichas', n = 0, 'filas borradas: ' || n);
  exception when insufficient_privilege then insert into res(prueba, ok, detalle) values ('intruso: no borra fichas', true, 'permiso denegado'); end;
  select count(*) into n from public.fichas_historial;
  insert into res(prueba, ok, detalle) values ('intruso: no ve historial', n = 0, 'filas visibles: ' || n);
  begin select count(*) into n from public.usuarios_autorizados;
    insert into res(prueba, ok, detalle) values ('intruso: no ve lista de autorizados', n = 0, 'filas: ' || n);
  exception when insufficient_privilege then insert into res(prueba, ok, detalle) values ('intruso: no ve lista de autorizados', true, 'permiso denegado'); end;
  begin
    insert into res(prueba, ok, detalle) values ('intruso: eliminar_ficha no tiene efecto', public.eliminar_ficha('99999999-9') is null, '');
  exception when others then insert into res(prueba, ok, detalle) values ('intruso: eliminar_ficha no tiene efecto', true, sqlerrm); end;
  insert into res(prueba, ok, detalle) values ('intruso: es_autorizado() = false', public.es_autorizado() = false, '');
end $$;
reset role;

-- ---------- 3) Sesión SIN correo en el token ----------
set local role authenticated;
set local request.jwt.claims = '{"role":"authenticated"}';
do $$ begin
  insert into res(prueba, ok, detalle) values ('sin correo: es_autorizado() = false', public.es_autorizado() = false, '');
end $$;
reset role;

-- ---------- 4) Usuario AUTORIZADO ----------
select set_config('request.jwt.claims', json_build_object('role','authenticated','email', upper(ok_email))::text, true) from ctx;
set local role authenticated;
do $$ declare n int; r public.fichas; h int; begin
  insert into res(prueba, ok, detalle) values ('autorizado: es_autorizado() = true (aunque el correo venga en MAYÚSCULAS)', public.es_autorizado(), '');
  select count(*) into n from public.fichas where rut = '99999999-9';
  insert into res(prueba, ok, detalle) values ('autorizado: ve fichas', n = 1, '');
  r := public.guardar_ficha('77777777-7', '{"nombre":"Ana","curso_nuevo":"1A"}');
  insert into res(prueba, ok, detalle) values ('autorizado: crea ficha', r.datos->>'nombre' = 'Ana', '');
  r := public.guardar_ficha('77777777-7', '{"celular":"123"}');
  insert into res(prueba, ok, detalle) values ('autorizado: guardado por campo CONSERVA lo anterior (merge)', r.datos->>'nombre' = 'Ana' and r.datos->>'celular' = '123', r.datos::text);
  r := public.guardar_ficha('77777777-7', '{"nombre":"Ana María"}');
  insert into res(prueba, ok, detalle) values ('autorizado: edita un campo sin tocar los otros', r.datos->>'nombre' = 'Ana María' and r.datos->>'celular' = '123', '');
  insert into res(prueba, ok, detalle) values ('autorizado: queda registrado quién editó', r.actualizado_por = lower((select ok_email from ctx)), coalesce(r.actualizado_por, 'NULL'));
  select count(*) into h from public.fichas_historial where rut = '77777777-7';
  insert into res(prueba, ok, detalle) values ('autorizado: cada cambio queda en el historial', h = 2, 'entradas: ' || h);
  -- Papelera
  select count(*) into n from public.fichas where rut = '99999999-9' and eliminada_en is null;
  insert into res(prueba, ok, detalle) values ('el intruso NO logró eliminar la ficha 99999999-9', n = 1, '');
  r := public.eliminar_ficha('77777777-7');
  insert into res(prueba, ok, detalle) values ('autorizado: eliminar manda a la papelera (no borra)', r.eliminada_en is not null and r.rut = '77777777-7', '');
  insert into res(prueba, ok, detalle) values ('autorizado: queda registrado quién eliminó', r.eliminada_por = lower((select ok_email from ctx)), coalesce(r.eliminada_por,'NULL'));
  r := public.guardar_ficha('77777777-7', '{"nombre":"NO DEBE CAMBIAR"}');
  insert into res(prueba, ok, detalle) values ('autorizado: una ficha en la papelera no se puede editar', r.rut is null, '');
  update public.fichas set eliminada_por = 'otra.persona@ejemplo.com' where rut = '77777777-7';
  select count(*) into n from public.fichas where rut = '77777777-7' and eliminada_por = lower((select ok_email from ctx));
  insert into res(prueba, ok, detalle) values ('autorizado: no puede falsificar quién eliminó', n = 1, '');
  select count(*) into n from public.fichas_historial where rut = '77777777-7' and accion = 'eliminación';
  insert into res(prueba, ok, detalle) values ('autorizado: la eliminación queda en el historial', n = 1, '');
  r := public.restaurar_ficha('77777777-7');
  insert into res(prueba, ok, detalle) values ('autorizado: restaurar saca de la papelera', r.eliminada_en is null and r.rut = '77777777-7', '');
  insert into res(prueba, ok, detalle) values ('autorizado: ficha restaurada conserva sus datos', r.datos->>'nombre' = 'Ana María', r.datos::text);
  select count(*) into n from public.fichas_historial where rut = '77777777-7' and accion = 'restauración';
  insert into res(prueba, ok, detalle) values ('autorizado: la restauración queda en el historial', n = 1, '');
  begin delete from public.fichas where rut = '77777777-7';
    get diagnostics n = row_count;
    insert into res(prueba, ok, detalle) values ('autorizado: NO puede borrar fichas', n = 0, 'filas borradas: ' || n);
  exception when insufficient_privilege then insert into res(prueba, ok, detalle) values ('autorizado: NO puede borrar fichas', true, 'permiso denegado'); end;
  begin update public.fichas set rut = '66666666-6' where rut = '77777777-7';
    select count(*) into n from public.fichas where rut = '77777777-7';
    insert into res(prueba, ok, detalle) values ('autorizado: no puede cambiar el RUT de una ficha', n = 1, '');
  exception when others then insert into res(prueba, ok, detalle) values ('autorizado: no puede cambiar el RUT de una ficha', true, sqlerrm); end;
  begin perform public.guardar_ficha('abc', '{}');
    insert into res(prueba, ok, detalle) values ('autorizado: rechaza RUT con formato inválido', false, 'ACEPTÓ');
  exception when check_violation then insert into res(prueba, ok, detalle) values ('autorizado: rechaza RUT con formato inválido', true, 'check_violation'); end;
  begin perform public.guardar_ficha('55555555-5', '[1,2]');
    insert into res(prueba, ok, detalle) values ('autorizado: rechaza cambios que no son objeto', false, 'ACEPTÓ');
  exception when others then insert into res(prueba, ok, detalle) values ('autorizado: rechaza cambios que no son objeto', true, sqlerrm); end;
  begin insert into public.fichas_historial (rut, datos_previos) values ('77777777-7', '{}');
    insert into res(prueba, ok, detalle) values ('autorizado: NO puede escribir en el historial', false, 'ESCRIBIÓ');
  exception when others then insert into res(prueba, ok, detalle) values ('autorizado: NO puede escribir en el historial', true, sqlerrm); end;
  begin insert into public.usuarios_autorizados values ('nuevo@ejemplo.com');
    insert into res(prueba, ok, detalle) values ('autorizado: NO puede agregarse/agregar usuarios a la lista', false, 'INSERTÓ');
  exception when others then insert into res(prueba, ok, detalle) values ('autorizado: NO puede agregarse/agregar usuarios a la lista', true, sqlerrm); end;
end $$;
reset role;

select n, prueba, ok, detalle from res order by n;
select case when bool_and(ok) then '✅ TODAS LAS PRUEBAS PASARON (' || count(*) || ')' else '❌ HAY PRUEBAS FALLIDAS: ' || count(*) filter (where not ok) end as resumen from res;
rollback;
