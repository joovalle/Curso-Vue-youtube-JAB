-- =====================================================================
-- Módulo ASISTENCIA Y CALIFICACIONES (cursos, estudiantes, asistencia diaria, notas)
-- Para bases YA instaladas: Supabase > SQL Editor > New query > pegar todo > Run.
-- Se puede ejecutar más de una vez sin problema. No toca las fichas de matrícula.
-- (Las instalaciones nuevas ya lo incluyen al final de schema.sql.)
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
