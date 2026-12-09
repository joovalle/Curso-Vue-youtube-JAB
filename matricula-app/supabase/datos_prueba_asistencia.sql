-- =====================================================================
-- DATOS DE PRUEBA del módulo Asistencia y calificaciones (ficticios)
-- Crea 2 cursos de ejemplo (1A PRUEBA y 2B PRUEBA, año 2027) con estudiantes inventados,
-- asistencia de las últimas 3 semanas (sin hoy, para que pruebes marcar), evaluaciones y notas.
-- Supabase > SQL Editor > New query > pegar todo > Run. Si ya existen, no hace nada.
-- Para quitarlos del todo: supabase/borrar_prueba_asistencia.sql
-- =====================================================================
do $$
declare
  c1 bigint; c2 bigint; ev1 bigint; ev2 bigint; ev3 bigint; ev4 bigint;
  hoy date := (now() at time zone 'America/Santiago')::date;
begin
  if exists (select 1 from public.cursos where anio = 2027 and nombre in ('1A PRUEBA', '2B PRUEBA')) then
    raise notice 'Los cursos de prueba ya existen: no se hizo nada.';
    return;
  end if;

  insert into public.cursos (anio, nombre) values (2027, '1A PRUEBA') returning id into c1;
  insert into public.cursos (anio, nombre) values (2027, '2B PRUEBA') returning id into c2;

  insert into public.estudiantes (curso_id, rut, nombre)
  select c1, v.rut, v.nombre from (values
    ('18200000-0', 'ÁLVAREZ SOTO CAMILA'),
    ('18337311-0', 'BRAVO RIVAS MATÍAS'),
    ('18474622-0', 'CONTRERAS DÍAZ SOFÍA'),
    ('18611933-9', 'DÍAZ FUENTES BENJAMÍN'),
    ('18749244-0', 'ESPINOZA ÑANCO VALENTINA'),
    ('18886555-0', 'FIGUEROA LEAL DIEGO'),
    ('19023866-0', 'GÓMEZ HERRERA ANTONIA'),
    ('19161177-2', 'HERRERA PINO JOAQUÍN'),
    ('19298488-2', 'IBÁÑEZ CORTÉS MARTINA'),
    ('19435799-0', 'JARA MUÑOZ TOMÁS'),
    ('19573110-1', 'LAGOS VEGA FLORENCIA'),
    ('19710421-K', 'MORALES SILVA NICOLÁS')
  ) as v(rut, nombre);
  insert into public.estudiantes (curso_id, rut, nombre)
  select c2, v.rut, v.nombre from (values
    ('17100000-9', 'NAVARRO ROJAS ISIDORA'),
    ('17237311-9', 'OLIVARES TAPIA VICENTE'),
    ('17374622-9', 'PEÑA ARAYA EMILIA'),
    ('17511933-7', 'QUEZADA LARA MAXIMILIANO'),
    ('17649244-9', 'RAMÍREZ GUZMÁN JOSEFA'),
    ('17786555-9', 'SEPÚLVEDA MORA LUCAS'),
    ('17923866-7', 'TORO VERGARA AMANDA'),
    ('18061177-0', 'URRUTIA CAMPOS SEBASTIÁN')
  ) as v(rut, nombre);
  -- un estudiante retirado del curso (para ver cómo se muestra)
  update public.estudiantes set activo = false where curso_id = c1 and nombre = 'MORALES SILVA NICOLÁS';

  -- Asistencia: días hábiles de las últimas 3 semanas, sin incluir hoy
  insert into public.asistencia (estudiante_id, fecha, estado)
  select e.id, d.fecha,
    case when (e.id * 7 + d.n * 3) % 13 = 0 or (e.id % 5 = 0 and d.n % 3 = 0) then 'A'
         when (e.id * 7 + d.n * 3) % 13 = 1 then 'J'
         when (e.id * 7 + d.n * 3) % 13 = 2 then 'T'
         else 'P' end
  from public.estudiantes e
  cross join (
    select g::date as fecha, row_number() over (order by g) as n
    from generate_series(hoy - 21, hoy - 1, interval '1 day') g
    where extract(isodow from g) < 6
  ) d
  where e.curso_id in (c1, c2) and e.activo;

  -- Evaluaciones
  insert into public.evaluaciones (curso_id, asignatura, nombre, fecha) values (c1, 'MATEMÁTICA', 'PRUEBA 1', hoy - 20) returning id into ev1;
  insert into public.evaluaciones (curso_id, asignatura, nombre, fecha) values (c1, 'MATEMÁTICA', 'PRUEBA 2', hoy - 8) returning id into ev2;
  insert into public.evaluaciones (curso_id, asignatura, nombre, fecha) values (c1, 'LENGUAJE', 'CONTROL 1', hoy - 12) returning id into ev3;
  insert into public.evaluaciones (curso_id, asignatura, nombre, fecha) values (c2, 'HISTORIA', 'PRUEBA 1', hoy - 10) returning id into ev4;

  -- Notas (entre 2.5 y 7.0; algunas celdas quedan en blanco a propósito)
  insert into public.notas (evaluacion_id, estudiante_id, nota)
  select ev.id, e.id, round(2.5 + ((e.id * 37 + ev.id * 11) % 46) / 10.0, 1)
  from public.evaluaciones ev
  join public.estudiantes e on e.curso_id = ev.curso_id and e.activo
  where ev.id in (ev1, ev2, ev3, ev4) and (e.id + ev.id) % 9 <> 0;

  raise notice 'Listo: cursos 1A PRUEBA y 2B PRUEBA creados.';
end $$;
