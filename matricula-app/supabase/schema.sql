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
  actualizado_por text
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
  cambiado_en   timestamptz not null default now()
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
begin
  if new.datos is distinct from old.datos then
    insert into public.fichas_historial (rut, datos_previos, cambiado_por)
    values (old.rut, old.datos, lower(auth.jwt() ->> 'email'));
  end if;
  new.actualizado_en := now();
  new.actualizado_por := lower(auth.jwt() ->> 'email');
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
  returning * into r;
  return r;
end;
$$;
revoke all on function public.guardar_ficha(text, jsonb) from public, anon;
grant execute on function public.guardar_ficha(text, jsonb) to authenticated;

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
