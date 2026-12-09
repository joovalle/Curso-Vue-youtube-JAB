-- =====================================================================
-- BORRA los datos de prueba del módulo Asistencia y calificaciones
-- (solo los cursos '1A PRUEBA' y '2B PRUEBA' y todo lo que cuelga de ellos).
-- Los cursos reales NO se tocan. Ejecutar en Supabase > SQL Editor.
-- =====================================================================
begin;
create temp table _c on commit drop as
  select id from public.cursos where anio = 2027 and nombre in ('1A PRUEBA', '2B PRUEBA');
delete from public.notas where evaluacion_id in (select id from public.evaluaciones where curso_id in (select id from _c));
delete from public.asistencia where estudiante_id in (select id from public.estudiantes where curso_id in (select id from _c));
delete from public.evaluaciones where curso_id in (select id from _c);
delete from public.estudiantes where curso_id in (select id from _c);
delete from public.cursos where id in (select id from _c);
select (select count(*) from public.cursos where nombre like '% PRUEBA') as cursos_de_prueba_restantes;
commit;
