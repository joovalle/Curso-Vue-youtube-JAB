-- =====================================================================
-- MIGRACIÓN: papelera (eliminar/restaurar) + historial con tipo de acción
-- Para quien YA ejecutó schema.sql antes. Segura de ejecutar más de una vez.
-- Supabase > SQL Editor > New query > pegar todo > Run
-- =====================================================================
alter table public.fichas add column if not exists eliminada_en timestamptz;
alter table public.fichas add column if not exists eliminada_por text;
alter table public.fichas_historial add column if not exists accion text not null default 'edición';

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


-- Permisos (por si no estaban)
grant select, insert, update on public.fichas to authenticated;
grant select on public.fichas_historial to authenticated;
