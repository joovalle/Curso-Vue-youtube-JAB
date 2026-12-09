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

-- =====================================================================
-- 5) MÓDULO ASISTENCIA Y CALIFICACIONES (requiere migracion_asistencia.sql)
-- =====================================================================
create temp table ids (k text primary key, v bigint);
grant select on ids to public;
do $$ declare c bigint; e1 bigint; e2 bigint; ev bigint; c2 bigint; e3 bigint; begin
  insert into public.cursos (anio, nombre) values (2099, 'ZT') returning id into c;
  insert into public.cursos (anio, nombre) values (2099, 'ZU') returning id into c2;
  insert into public.estudiantes (curso_id, rut, nombre) values (c, '11111111-1', 'Uno') returning id into e1;
  insert into public.estudiantes (curso_id, rut, nombre) values (c, '22222222-2', 'Dos') returning id into e2;
  insert into public.estudiantes (curso_id, rut, nombre) values (c2, '33333333-3', 'Tres') returning id into e3;
  insert into public.evaluaciones (curso_id, asignatura, nombre) values (c, 'Matemática', 'Prueba 1') returning id into ev;
  insert into ids values ('c', c), ('c2', c2), ('e1', e1), ('e2', e2), ('e3', e3), ('ev', ev);
end $$;

-- 5a) anónimo
set local role anon;
set local request.jwt.claims = '{"role":"anon"}';
do $$ declare t text; n int; begin
  foreach t in array array['cursos','estudiantes','asistencia','evaluaciones','notas'] loop
    begin execute format('select count(*) from public.%I', t) into n;
      insert into res(prueba, ok, detalle) values ('anon: no lee ' || t, n = 0, 'filas: ' || n);
    exception when insufficient_privilege then insert into res(prueba, ok, detalle) values ('anon: no lee ' || t, true, 'permiso denegado'); end;
  end loop;
  begin perform public.marcar_asistencia((select v from ids where k='e1'), current_date, 'P');
    insert into res(prueba, ok, detalle) values ('anon: no ejecuta marcar_asistencia', false, 'EJECUTÓ');
  exception when others then insert into res(prueba, ok, detalle) values ('anon: no ejecuta marcar_asistencia', true, sqlerrm); end;
end $$;
reset role;

-- 5b) intruso (con sesión pero sin autorización)
set local role authenticated;
set local request.jwt.claims = '{"role":"authenticated","email":"intruso@ejemplo.com"}';
do $$ declare t text; n int; begin
  foreach t in array array['cursos','estudiantes','asistencia','evaluaciones','notas'] loop
    execute format('select count(*) from public.%I', t) into n;
    insert into res(prueba, ok, detalle) values ('intruso: no ve ' || t, n = 0, 'filas: ' || n);
  end loop;
  begin insert into public.cursos (anio, nombre) values (2099, 'HACK');
    insert into res(prueba, ok, detalle) values ('intruso: no crea cursos', false, 'INSERTÓ');
  exception when others then insert into res(prueba, ok, detalle) values ('intruso: no crea cursos', true, sqlerrm); end;
  begin perform public.marcar_asistencia((select v from ids where k='e1'), current_date, 'A');
    insert into res(prueba, ok, detalle) values ('intruso: no marca asistencia', false, 'MARCÓ');
  exception when others then insert into res(prueba, ok, detalle) values ('intruso: no marca asistencia', true, sqlerrm); end;
  begin perform public.poner_nota((select v from ids where k='ev'), (select v from ids where k='e1'), 7.0);
    insert into res(prueba, ok, detalle) values ('intruso: no pone notas', false, 'PUSO');
  exception when others then insert into res(prueba, ok, detalle) values ('intruso: no pone notas', true, sqlerrm); end;
  begin perform public.importar_estudiantes((select v from ids where k='c'), '[{"rut":"44444444-4","nombre":"X"}]');
    insert into res(prueba, ok, detalle) values ('intruso: no importa estudiantes', false, 'IMPORTÓ');
  exception when others then insert into res(prueba, ok, detalle) values ('intruso: no importa estudiantes', true, sqlerrm); end;
  update public.estudiantes set nombre = 'HACKEADO';
  get diagnostics n = row_count;
  insert into res(prueba, ok, detalle) values ('intruso: no modifica estudiantes', n = 0, 'filas: ' || n);
end $$;
reset role;

-- 5c) autorizado
select set_config('request.jwt.claims', json_build_object('role','authenticated','email', upper(ok_email))::text, true) from ctx;
set local role authenticated;
do $$ declare
  c bigint := (select v from ids where k='c'); c2 bigint := (select v from ids where k='c2');
  e1 bigint := (select v from ids where k='e1'); e2 bigint := (select v from ids where k='e2');
  e3 bigint := (select v from ids where k='e3'); ev bigint := (select v from ids where k='ev');
  hoy date := (now() at time zone 'America/Santiago')::date; a public.asistencia; nt public.notas; n int; j jsonb; i int; mail text := lower((select ok_email from ctx));
begin
  select count(*) into n from public.estudiantes where curso_id = c;
  insert into res(prueba, ok, detalle) values ('autorizado: ve cursos y estudiantes', n = 2, 'estudiantes: ' || n);
  -- asistencia
  a := public.marcar_asistencia(e1, hoy, 'P');
  insert into res(prueba, ok, detalle) values ('autorizado: marca asistencia', a.estado = 'P', '');
  insert into res(prueba, ok, detalle) values ('autorizado: queda registrado quién marcó', a.actualizado_por = mail, coalesce(a.actualizado_por, 'NULL'));
  a := public.marcar_asistencia(e1, hoy, 'A');
  select count(*) into n from public.asistencia where estudiante_id = e1 and fecha = hoy;
  insert into res(prueba, ok, detalle) values ('autorizado: corregir cambia el estado sin duplicar', a.estado = 'A' and n = 1, '');
  a := public.marcar_asistencia(e1, hoy, null);
  insert into res(prueba, ok, detalle) values ('autorizado: puede dejar el día sin registro (estado nulo)', a.estado is null, '');
  begin perform public.marcar_asistencia(e1, hoy, 'X');
    insert into res(prueba, ok, detalle) values ('autorizado: rechaza un estado de asistencia inválido', false, 'ACEPTÓ');
  exception when check_violation then insert into res(prueba, ok, detalle) values ('autorizado: rechaza un estado de asistencia inválido', true, 'check_violation'); end;
  begin perform public.marcar_asistencia(e1, hoy + 3, 'P');
    insert into res(prueba, ok, detalle) values ('autorizado: rechaza fechas futuras', false, 'ACEPTÓ');
  exception when check_violation then insert into res(prueba, ok, detalle) values ('autorizado: rechaza fechas futuras', true, 'check_violation'); end;
  begin perform public.marcar_asistencia(-5, hoy, 'P');
    insert into res(prueba, ok, detalle) values ('autorizado: rechaza estudiante inexistente', false, 'ACEPTÓ');
  exception when foreign_key_violation then insert into res(prueba, ok, detalle) values ('autorizado: rechaza estudiante inexistente', true, 'foreign_key_violation'); end;
  -- "todos presentes" no pisa lo ya marcado
  perform public.marcar_asistencia(e2, hoy - 1, 'A');
  perform public.marcar_curso_presente(c, hoy - 1);
  select count(*) into n from public.asistencia where fecha = hoy - 1 and estudiante_id = e2 and estado = 'A';
  insert into res(prueba, ok, detalle) values ('autorizado: "todos presentes" NO pisa lo ya marcado', n = 1, '');
  select count(*) into n from public.asistencia where fecha = hoy - 1 and estudiante_id = e1 and estado = 'P';
  insert into res(prueba, ok, detalle) values ('autorizado: "todos presentes" marca a los que faltaban', n = 1, '');
  begin delete from public.asistencia;
    get diagnostics n = row_count;
    insert into res(prueba, ok, detalle) values ('autorizado: NO puede borrar asistencia', n = 0, 'filas borradas: ' || n);
  exception when insufficient_privilege then insert into res(prueba, ok, detalle) values ('autorizado: NO puede borrar asistencia', true, 'permiso denegado'); end;
  update public.asistencia set actualizado_por = 'otra@ejemplo.com' where estudiante_id = e2 and fecha = hoy - 1;
  select count(*) into n from public.asistencia where actualizado_por = 'otra@ejemplo.com';
  insert into res(prueba, ok, detalle) values ('autorizado: no puede falsificar quién marcó', n = 0, '');
  -- notas
  nt := public.poner_nota(ev, e1, 5.5);
  insert into res(prueba, ok, detalle) values ('autorizado: pone una nota', nt.nota = 5.5 and nt.actualizado_por = mail, '');
  nt := public.poner_nota(ev, e1, 6.0);
  select count(*) into n from public.notas where evaluacion_id = ev and estudiante_id = e1;
  insert into res(prueba, ok, detalle) values ('autorizado: corregir una nota no duplica', nt.nota = 6.0 and n = 1, '');
  nt := public.poner_nota(ev, e1, null);
  insert into res(prueba, ok, detalle) values ('autorizado: puede borrar el contenido de una nota (nulo)', nt.nota is null, '');
  begin perform public.poner_nota(ev, e1, 7.5);
    insert into res(prueba, ok, detalle) values ('autorizado: rechaza nota sobre 7.0', false, 'ACEPTÓ');
  exception when check_violation then insert into res(prueba, ok, detalle) values ('autorizado: rechaza nota sobre 7.0', true, 'check_violation'); end;
  begin perform public.poner_nota(ev, e1, 0.9);
    insert into res(prueba, ok, detalle) values ('autorizado: rechaza nota bajo 1.0', false, 'ACEPTÓ');
  exception when check_violation then insert into res(prueba, ok, detalle) values ('autorizado: rechaza nota bajo 1.0', true, 'check_violation'); end;
  begin perform public.poner_nota(ev, e3, 5.0);
    insert into res(prueba, ok, detalle) values ('autorizado: rechaza nota de un estudiante de OTRO curso', false, 'ACEPTÓ');
  exception when check_violation then insert into res(prueba, ok, detalle) values ('autorizado: rechaza nota de un estudiante de OTRO curso', true, 'check_violation'); end;
  begin delete from public.notas;
    get diagnostics n = row_count;
    insert into res(prueba, ok, detalle) values ('autorizado: NO puede borrar notas', n = 0, 'filas borradas: ' || n);
  exception when insufficient_privilege then insert into res(prueba, ok, detalle) values ('autorizado: NO puede borrar notas', true, 'permiso denegado'); end;
  begin delete from public.estudiantes;
    get diagnostics n = row_count;
    insert into res(prueba, ok, detalle) values ('autorizado: NO puede borrar estudiantes', n = 0, 'filas borradas: ' || n);
  exception when insufficient_privilege then insert into res(prueba, ok, detalle) values ('autorizado: NO puede borrar estudiantes', true, 'permiso denegado'); end;
  begin delete from public.cursos;
    get diagnostics n = row_count;
    insert into res(prueba, ok, detalle) values ('autorizado: NO puede borrar cursos', n = 0, 'filas borradas: ' || n);
  exception when insufficient_privilege then insert into res(prueba, ok, detalle) values ('autorizado: NO puede borrar cursos', true, 'permiso denegado'); end;
  begin delete from public.evaluaciones;
    get diagnostics n = row_count;
    insert into res(prueba, ok, detalle) values ('autorizado: NO puede borrar evaluaciones', n = 0, 'filas borradas: ' || n);
  exception when insufficient_privilege then insert into res(prueba, ok, detalle) values ('autorizado: NO puede borrar evaluaciones', true, 'permiso denegado'); end;
  -- estudiantes
  begin insert into public.estudiantes (curso_id, rut, nombre) values (c, 'abc', 'Mal Rut');
    insert into res(prueba, ok, detalle) values ('autorizado: rechaza RUT inválido en estudiantes', false, 'ACEPTÓ');
  exception when check_violation then insert into res(prueba, ok, detalle) values ('autorizado: rechaza RUT inválido en estudiantes', true, 'check_violation'); end;
  begin insert into public.estudiantes (curso_id, rut, nombre) values (c, '11111111-1', 'Repetido');
    insert into res(prueba, ok, detalle) values ('autorizado: rechaza RUT repetido en el mismo curso', false, 'ACEPTÓ');
  exception when unique_violation then insert into res(prueba, ok, detalle) values ('autorizado: rechaza RUT repetido en el mismo curso', true, 'unique_violation'); end;
  update public.estudiantes set rut = '99999998-K', nombre = 'dos editado' where id = e2;
  select count(*) into n from public.estudiantes where id = e2 and rut = '22222222-2' and nombre = 'DOS EDITADO';
  insert into res(prueba, ok, detalle) values ('autorizado: el RUT no se cambia y el nombre queda en MAYÚSCULAS', n = 1, '');
  begin insert into public.cursos (anio, nombre) values (2099, 'zt');
    insert into res(prueba, ok, detalle) values ('autorizado: no repite un curso (se normaliza a mayúsculas)', false, 'ACEPTÓ');
  exception when unique_violation then insert into res(prueba, ok, detalle) values ('autorizado: no repite un curso (se normaliza a mayúsculas)', true, 'unique_violation'); end;
  -- tope de estudiantes por curso: ya hay 2 activos; se importan 38 más = 40
  select jsonb_agg(jsonb_build_object('rut', (10000000 + g)::text || '-K', 'nombre', 'Alumno ' || g)) into j from generate_series(1, 38) g;
  j := public.importar_estudiantes(c, j);
  insert into res(prueba, ok, detalle) values ('autorizado: importa estudiantes en bloque', (j->>'nuevos')::int = 38, j::text);
  j := public.importar_estudiantes(c, '[{"rut":"11111111-1","nombre":"Uno"}]');
  insert into res(prueba, ok, detalle) values ('autorizado: importar omite los RUT que ya están (aunque el curso esté lleno)', (j->>'omitidos')::int = 1 and (j->>'nuevos')::int = 0, j::text);
  begin insert into public.estudiantes (curso_id, rut, nombre) values (c, '12345678-5', 'Número 41');
    insert into res(prueba, ok, detalle) values ('autorizado: el curso no admite más de 40 estudiantes activos', false, 'ACEPTÓ');
  exception when check_violation then insert into res(prueba, ok, detalle) values ('autorizado: el curso no admite más de 40 estudiantes activos', sqlerrm like 'LIMITE_CURSO%', sqlerrm); end;
  begin perform public.importar_estudiantes(c, '[{"rut":"12345678-5","nombre":"Número 41"}]');
    insert into res(prueba, ok, detalle) values ('autorizado: importar tampoco supera el tope de 40', false, 'ACEPTÓ');
  exception when check_violation then insert into res(prueba, ok, detalle) values ('autorizado: importar tampoco supera el tope de 40', true, 'check_violation'); end;
  update public.estudiantes set activo = false where id = e2;
  insert into public.estudiantes (curso_id, rut, nombre) values (c, '12345678-5', 'Número 41');
  select count(*) into n from public.estudiantes where curso_id = c and activo;
  insert into res(prueba, ok, detalle) values ('autorizado: al retirar a un estudiante se libera un cupo (los retirados no cuentan)', n = 40, 'activos: ' || n);
  begin update public.estudiantes set activo = true where id = e2;
    insert into res(prueba, ok, detalle) values ('autorizado: reactivar tampoco supera el tope', false, 'ACEPTÓ');
  exception when check_violation then insert into res(prueba, ok, detalle) values ('autorizado: reactivar tampoco supera el tope', true, 'check_violation'); end;
  begin update public.estudiantes set curso_id = c where id = e3;
    insert into res(prueba, ok, detalle) values ('autorizado: cambiar de curso tampoco supera el tope', false, 'ACEPTÓ');
  exception when check_violation then insert into res(prueba, ok, detalle) values ('autorizado: cambiar de curso tampoco supera el tope', true, 'check_violation'); end;
  update public.evaluaciones set curso_id = c2, asignatura = 'lenguaje' where id = ev;
  select count(*) into n from public.evaluaciones where id = ev and curso_id = c and asignatura = 'LENGUAJE';
  insert into res(prueba, ok, detalle) values ('autorizado: una evaluación no cambia de curso y su asignatura queda en MAYÚSCULAS', n = 1, '');
end $$;
reset role;

select n, prueba, ok, detalle from res order by n;
select case when bool_and(ok) then '✅ TODAS LAS PRUEBAS PASARON (' || count(*) || ')' else '❌ HAY PRUEBAS FALLIDAS: ' || count(*) filter (where not ok) end as resumen from res;
rollback;
