-- =====================================================================
-- Ficha de Matrícula · esquema de base de datos (Supabase / PostgreSQL)
-- Ejecutar completo en: Supabase > SQL Editor > New query > Run
-- =====================================================================

-- 1) Lista blanca de personas con acceso (las 3 del equipo) ------------
create table if not exists public.usuarios_autorizados (
  email text primary key check (email = lower(email))
);
alter table public.usuarios_autorizados enable row level security;
-- Sin políticas: nadie puede leerla/modificarla desde la API; solo tú desde el SQL Editor.

-- >>> EDITA ESTOS 3 CORREOS (en minúsculas) antes de ejecutar <<<
insert into public.usuarios_autorizados (email) values
  ('colega1@ejemplo.cl'),
  ('colega2@ejemplo.cl'),
  ('colega3@ejemplo.cl')
on conflict do nothing;

create or replace function public.es_autorizado()
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.usuarios_autorizados
    where email = lower(coalesce(auth.jwt() ->> 'email', ''))
  );
$$;
revoke all on function public.es_autorizado() from public, anon;
grant execute on function public.es_autorizado() to authenticated;

-- 2) Fichas: una fila por RUT del estudiante -------------------------------
create table if not exists public.fichas (
  rut            text primary key check (rut ~ '^[0-9]{7,8}-[0-9K]$'),
  datos          jsonb not null default '{}'::jsonb,
  creado_en      timestamptz not null default now(),
  actualizado_en timestamptz not null default now(),
  actualizado_por text,
  eliminada_en   timestamptz,        -- papelera: la ficha no se borra, se oculta
  eliminada_por  text
);
alter table public.fichas enable row level security;

create policy fichas_select on public.fichas for select to authenticated
  using (public.es_autorizado());
create policy fichas_insert on public.fichas for insert to authenticated
  with check (public.es_autorizado());
create policy fichas_update on public.fichas for update to authenticated
  using (public.es_autorizado()) with check (public.es_autorizado());
-- No hay política DELETE: nadie puede borrar fichas desde la aplicación.

-- 3) Historial de cambios (auditoría: quién cambió qué y cuándo) ----------
create table if not exists public.fichas_historial (
  id            bigint generated always as identity primary key,
  rut           text not null,
  datos_previos jsonb not null,
  cambiado_por  text,
  cambiado_en   timestamptz not null default now(),
  accion        text not null default 'edición'
);
alter table public.fichas_historial enable row level security;
create policy historial_select on public.fichas_historial for select to authenticated
  using (public.es_autorizado());
-- Solo lectura desde la app; se escribe únicamente vía trigger.

create or replace function public.fichas_before_update()
returns trigger
language plpgsql security definer
set search_path = public
as $$
declare
  v_accion text;
  v_email  text := lower(auth.jwt() ->> 'email');
begin
  -- Papelera: quién y cuándo se elimina / restaura (no se puede falsificar desde la app)
  if new.eliminada_en is distinct from old.eliminada_en then
    if new.eliminada_en is null then
      new.eliminada_por := null;  v_accion := 'restauración';
    else
      new.eliminada_en := now();  new.eliminada_por := v_email;  v_accion := 'eliminación';
    end if;
  else
    new.eliminada_en  := old.eliminada_en;
    new.eliminada_por := old.eliminada_por;
  end if;
  if v_accion is null and new.datos is distinct from old.datos then v_accion := 'edición'; end if;

  if v_accion is not null then
    insert into public.fichas_historial (rut, datos_previos, cambiado_por, accion)
    values (old.rut, old.datos, v_email, v_accion);
  end if;
  new.actualizado_en := now();
  new.actualizado_por := v_email;
  new.rut := old.rut;            -- el RUT (clave) no se puede cambiar
  new.creado_en := old.creado_en;
  return new;
end;
$$;
drop trigger if exists trg_fichas_before_update on public.fichas;
create trigger trg_fichas_before_update before update on public.fichas
  for each row execute function public.fichas_before_update();

create or replace function public.fichas_before_insert()
returns trigger language plpgsql
as $$
begin
  new.actualizado_por := lower(auth.jwt() ->> 'email');
  return new;
end;
$$;
drop trigger if exists trg_fichas_before_insert on public.fichas;
create trigger trg_fichas_before_insert before insert on public.fichas
  for each row execute function public.fichas_before_insert();

-- 4) Guardado por campo: mezcla atómica para que 3 personas editen a la vez
--    sin pisarse (solo se sobreescriben los campos que cada quien cambió).
create or replace function public.guardar_ficha(p_rut text, p_cambios jsonb)
returns public.fichas
language plpgsql security invoker
set search_path = public
as $$
declare
  r public.fichas;
begin
  if jsonb_typeof(p_cambios) <> 'object' or pg_column_size(p_cambios) > 50000 then
    raise exception 'cambios inválidos';
  end if;
  insert into public.fichas (rut, datos) values (p_rut, p_cambios)
  on conflict (rut) do update set datos = public.fichas.datos || excluded.datos
    where public.fichas.eliminada_en is null     -- una ficha en la papelera no se edita
  returning * into r;
  return r;
end;
$$;
revoke all on function public.guardar_ficha(text, jsonb) from public, anon;
grant execute on function public.guardar_ficha(text, jsonb) to authenticated;

-- 4b) Eliminar (a la papelera) y restaurar. No hay borrado definitivo desde la app.
create or replace function public.eliminar_ficha(p_rut text)
returns public.fichas
language plpgsql security invoker
set search_path = public
as $$
declare r public.fichas;
begin
  update public.fichas set eliminada_en = now() where rut = p_rut and eliminada_en is null
  returning * into r;
  return r;
end;
$$;
create or replace function public.restaurar_ficha(p_rut text)
returns public.fichas
language plpgsql security invoker
set search_path = public
as $$
declare r public.fichas;
begin
  update public.fichas set eliminada_en = null where rut = p_rut and eliminada_en is not null
  returning * into r;
  return r;
end;
$$;
revoke all on function public.eliminar_ficha(text), public.restaurar_ficha(text) from public, anon;
grant execute on function public.eliminar_ficha(text), public.restaurar_ficha(text) to authenticated;

-- 5) Tiempo real: los demás ven los cambios al instante -------------------
alter publication supabase_realtime add table public.fichas;

-- 6) Cierra el acceso del rol anónimo por completo ------------------------
revoke all on all tables in schema public from anon;
revoke all on all functions in schema public from anon;

-- 7) Permisos explícitos para usuarios con sesión iniciada -------------------
-- (los proyectos nuevos de Supabase ya no exponen las tablas automáticamente;
--  igual siguen mandando las políticas RLS y la lista blanca)
grant usage on schema public to authenticated;
-- Primero se quita todo (Supabase puede dar permisos amplios por defecto, p. ej. DELETE/TRUNCATE)
revoke all on public.fichas, public.fichas_historial, public.usuarios_autorizados from anon, authenticated;
grant select, insert, update on public.fichas to authenticated;
grant select on public.fichas_historial to authenticated;

-- =====================================================================
-- 8) MÓDULO ASISTENCIA Y CALIFICACIONES (cursos, estudiantes, asistencia diaria, notas)
--    (misma base de usuarios y seguridad; no toca las fichas de matrícula)
-- =====================================================================
-- Máximo de estudiantes ACTIVOS por curso. Para cambiarlo: edita el 40 y ejecuta solo esta función.
create or replace function public.limite_estudiantes_curso()
returns int language sql immutable as $$ select 40 $$;

-- 1) Cursos (uno por nombre y año: 1A, 2B, …) -------------------------------
create table if not exists public.cursos (
  id        bigint generated always as identity primary key,
  anio      int  not null check (anio between 2020 and 2100),
  nombre    text not null check (nombre = upper(nombre) and length(nombre) between 1 and 12),
  creado_en timestamptz not null default now(),
  creado_por text,
  unique (anio, nombre)
);

-- 2) Estudiantes de cada curso (no son las fichas de matrícula) --------------
create table if not exists public.estudiantes (
  id        bigint generated always as identity primary key,
  curso_id  bigint not null references public.cursos(id) on delete restrict,
  rut       text   not null check (rut ~ '^[0-9]{7,8}-[0-9K]$'),
  nombre    text   not null check (length(nombre) between 1 and 120),
  activo    boolean not null default true,          -- false = retirado del curso (no se borra)
  creado_en timestamptz not null default now(),
  actualizado_por text,
  unique (curso_id, rut)
);
create index if not exists estudiantes_curso_idx on public.estudiantes (curso_id);

-- 3) Asistencia diaria: una fila por estudiante y día ------------------------
--    P = presente, A = ausente, J = ausencia justificada, T = atraso (cuenta como presente)
create table if not exists public.asistencia (
  estudiante_id bigint not null references public.estudiantes(id) on delete restrict,
  fecha         date   not null,
  estado        text   check (estado in ('P','A','J','T')),   -- null = sin registro
  actualizado_por text,
  actualizado_en  timestamptz not null default now(),
  primary key (estudiante_id, fecha)
);
create index if not exists asistencia_fecha_idx on public.asistencia (fecha);

-- 4) Evaluaciones y notas (escala 1.0 a 7.0) ---------------------------------
create table if not exists public.evaluaciones (
  id         bigint generated always as identity primary key,
  curso_id   bigint not null references public.cursos(id) on delete restrict,
  asignatura text   not null check (length(asignatura) between 1 and 60),
  nombre     text   not null check (length(nombre) between 1 and 80),
  fecha      date,
  creado_en  timestamptz not null default now(),
  creado_por text,
  unique (curso_id, asignatura, nombre)
);
create table if not exists public.notas (
  evaluacion_id bigint not null references public.evaluaciones(id) on delete restrict,
  estudiante_id bigint not null references public.estudiantes(id) on delete restrict,
  nota          numeric(2,1) check (nota between 1.0 and 7.0),  -- null = sin nota
  actualizado_por text,
  actualizado_en  timestamptz not null default now(),
  primary key (evaluacion_id, estudiante_id)
);
create index if not exists notas_estudiante_idx on public.notas (estudiante_id);

-- 5) Triggers: normalizan textos, sellan quién/cuándo y protegen las claves ---
create or replace function public.cursos_antes()
returns trigger language plpgsql set search_path = public as $$
begin
  new.nombre := upper(btrim(new.nombre));
  if tg_op = 'INSERT' then
    new.creado_por := lower(auth.jwt() ->> 'email');
  else
    new.anio := old.anio; new.creado_en := old.creado_en; new.creado_por := old.creado_por;
  end if;
  return new;
end $$;
drop trigger if exists trg_cursos_antes on public.cursos;
create trigger trg_cursos_antes before insert or update on public.cursos
  for each row execute function public.cursos_antes();

create or replace function public.estudiantes_antes()
returns trigger language plpgsql set search_path = public as $$
declare n int;
begin
  new.nombre := upper(btrim(new.nombre));
  new.actualizado_por := lower(auth.jwt() ->> 'email');
  if tg_op = 'UPDATE' then new.rut := old.rut; new.creado_en := old.creado_en; end if;
  -- Tope de estudiantes activos por curso (con candado para que 2 personas no lo superen a la vez)
  if new.activo and (tg_op = 'INSERT' or not old.activo or old.curso_id is distinct from new.curso_id) then
    perform pg_advisory_xact_lock(new.curso_id);
    select count(*) into n from public.estudiantes
      where curso_id = new.curso_id and activo and id is distinct from new.id;
    if n >= public.limite_estudiantes_curso() then
      raise exception 'LIMITE_CURSO: el curso ya tiene el máximo de % estudiantes activos', public.limite_estudiantes_curso()
        using errcode = 'check_violation';
    end if;
  end if;
  return new;
end $$;
drop trigger if exists trg_estudiantes_antes on public.estudiantes;
create trigger trg_estudiantes_antes before insert or update on public.estudiantes
  for each row execute function public.estudiantes_antes();

create or replace function public.asistencia_antes()
returns trigger language plpgsql set search_path = public as $$
begin
  if tg_op = 'UPDATE' then new.estudiante_id := old.estudiante_id; new.fecha := old.fecha; end if;
  if new.fecha > (now() at time zone 'America/Santiago')::date then
    raise exception 'No se puede registrar asistencia de una fecha futura' using errcode = 'check_violation';
  end if;
  if new.fecha < date '2020-01-01' then
    raise exception 'Fecha demasiado antigua' using errcode = 'check_violation';
  end if;
  new.actualizado_por := lower(auth.jwt() ->> 'email');
  new.actualizado_en  := now();
  return new;
end $$;
drop trigger if exists trg_asistencia_antes on public.asistencia;
create trigger trg_asistencia_antes before insert or update on public.asistencia
  for each row execute function public.asistencia_antes();

create or replace function public.evaluaciones_antes()
returns trigger language plpgsql set search_path = public as $$
begin
  new.asignatura := upper(btrim(new.asignatura));
  new.nombre     := upper(btrim(new.nombre));
  if tg_op = 'INSERT' then
    new.creado_por := lower(auth.jwt() ->> 'email');
  else
    new.curso_id := old.curso_id; new.creado_en := old.creado_en; new.creado_por := old.creado_por;
  end if;
  return new;
end $$;
drop trigger if exists trg_evaluaciones_antes on public.evaluaciones;
create trigger trg_evaluaciones_antes before insert or update on public.evaluaciones
  for each row execute function public.evaluaciones_antes();

create or replace function public.notas_antes()
returns trigger language plpgsql set search_path = public as $$
begin
  if tg_op = 'UPDATE' then new.evaluacion_id := old.evaluacion_id; new.estudiante_id := old.estudiante_id; end if;
  -- el estudiante debe ser del mismo curso que la evaluación
  if (select curso_id from public.evaluaciones where id = new.evaluacion_id)
     is distinct from (select curso_id from public.estudiantes where id = new.estudiante_id) then
    raise exception 'El estudiante no pertenece al curso de esta evaluación' using errcode = 'check_violation';
  end if;
  new.actualizado_por := lower(auth.jwt() ->> 'email');
  new.actualizado_en  := now();
  return new;
end $$;
drop trigger if exists trg_notas_antes on public.notas;
create trigger trg_notas_antes before insert or update on public.notas
  for each row execute function public.notas_antes();

-- 6) Seguridad por fila: solo los correos autorizados; nadie puede BORRAR ------
alter table public.cursos       enable row level security;
alter table public.estudiantes  enable row level security;
alter table public.asistencia   enable row level security;
alter table public.evaluaciones enable row level security;
alter table public.notas        enable row level security;

do $$
declare t text;
begin
  foreach t in array array['cursos','estudiantes','asistencia','evaluaciones','notas'] loop
    execute format('drop policy if exists %I on public.%I', t || '_select', t);
    execute format('drop policy if exists %I on public.%I', t || '_insert', t);
    execute format('drop policy if exists %I on public.%I', t || '_update', t);
    execute format('create policy %I on public.%I for select to authenticated using (public.es_autorizado())', t || '_select', t);
    execute format('create policy %I on public.%I for insert to authenticated with check (public.es_autorizado())', t || '_insert', t);
    execute format('create policy %I on public.%I for update to authenticated using (public.es_autorizado()) with check (public.es_autorizado())', t || '_update', t);
  end loop;
end $$;

revoke all on public.cursos, public.estudiantes, public.asistencia, public.evaluaciones, public.notas from anon, authenticated;
grant select, insert, update on public.cursos, public.estudiantes, public.asistencia, public.evaluaciones, public.notas to authenticated;

-- 7) Funciones de guardado (atómicas; así 3 personas trabajan a la vez sin pisarse) --
create or replace function public.marcar_asistencia(p_estudiante bigint, p_fecha date, p_estado text)
returns public.asistencia language plpgsql security invoker set search_path = public as $$
declare r public.asistencia;
begin
  insert into public.asistencia (estudiante_id, fecha, estado) values (p_estudiante, p_fecha, p_estado)
  on conflict (estudiante_id, fecha) do update set estado = excluded.estado
  returning * into r;
  return r;
end $$;

-- Marca "Presente" a todos los activos del curso que aún no tienen registro ese día.
create or replace function public.marcar_curso_presente(p_curso bigint, p_fecha date)
returns int language plpgsql security invoker set search_path = public as $$
declare n int;
begin
  insert into public.asistencia (estudiante_id, fecha, estado)
    select id, p_fecha, 'P' from public.estudiantes where curso_id = p_curso and activo
  on conflict (estudiante_id, fecha) do update set estado = 'P' where public.asistencia.estado is null;
  get diagnostics n = row_count;
  return n;
end $$;

create or replace function public.poner_nota(p_evaluacion bigint, p_estudiante bigint, p_nota numeric)
returns public.notas language plpgsql security invoker set search_path = public as $$
declare r public.notas;
begin
  insert into public.notas (evaluacion_id, estudiante_id, nota) values (p_evaluacion, p_estudiante, p_nota)
  on conflict (evaluacion_id, estudiante_id) do update set nota = excluded.nota
  returning * into r;
  return r;
end $$;

-- Agrega varios estudiantes de una vez (pegados desde Excel). Los RUT que ya están en el curso se omiten.
create or replace function public.importar_estudiantes(p_curso bigint, p_lista jsonb)
returns jsonb language plpgsql security invoker set search_path = public as $$
declare e jsonb; nuevos int := 0;
begin
  if jsonb_typeof(p_lista) <> 'array' or jsonb_array_length(p_lista) > 200 then
    raise exception 'lista inválida';
  end if;
  for e in select * from jsonb_array_elements(p_lista) loop
    if not exists (select 1 from public.estudiantes where curso_id = p_curso and rut = e ->> 'rut') then
      insert into public.estudiantes (curso_id, rut, nombre) values (p_curso, e ->> 'rut', e ->> 'nombre');
      nuevos := nuevos + 1;
    end if;
  end loop;
  return jsonb_build_object('nuevos', nuevos, 'omitidos', jsonb_array_length(p_lista) - nuevos);
end $$;

revoke all on function public.marcar_asistencia(bigint, date, text), public.marcar_curso_presente(bigint, date),
  public.poner_nota(bigint, bigint, numeric), public.importar_estudiantes(bigint, jsonb) from public, anon;
grant execute on function public.marcar_asistencia(bigint, date, text), public.marcar_curso_presente(bigint, date),
  public.poner_nota(bigint, bigint, numeric), public.importar_estudiantes(bigint, jsonb) to authenticated;

-- 8) Tiempo real: ver al instante lo que marcan los demás ---------------------
do $$
declare t text;
begin
  foreach t in array array['asistencia','notas'] loop
    begin
      execute format('alter publication supabase_realtime add table public.%I', t);
    exception when duplicate_object then null;
    end;
  end loop;
end $$;
