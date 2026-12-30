-- Certificados de terminación con código de verificación.
-- Ejecútelo en Supabase: SQL Editor → New query → Run. Se puede ejecutar más de una vez.
begin;

create table if not exists public.certificados (
  codigo       text primary key,
  user_id      uuid not null references auth.users(id) on delete cascade,
  curso_id     text not null,
  nombre       text not null,
  curso_titulo text not null,
  modulos      int  not null,
  promedio     int,
  terminado_en timestamptz not null,
  emitido_en   timestamptz not null default now(),
  unique (user_id, curso_id)
);

alter table public.certificados enable row level security;
revoke all on public.certificados from anon, authenticated;
grant select on public.certificados to authenticated;

-- Cada quien ve los suyos; el administrador ve todos. Nadie los escribe desde la página.
drop policy if exists certificados_leer on public.certificados;
create policy certificados_leer on public.certificados for select to authenticated
  using (user_id = auth.uid()
         or exists (select 1 from public.perfiles p where p.id = auth.uid() and p.rol = 'admin'));

-- Las notas solo las escribe la función de calificación.
revoke insert, update, delete on public.intentos_evaluacion from anon, authenticated;

create or replace function public.emitir_certificado(p_curso text)
returns public.certificados
language plpgsql security definer set search_path = public
as $$
declare
  c public.certificados;
  yo uuid := auth.uid();
begin
  select * into c from certificados where user_id = yo and curso_id = p_curso;
  if found then return c; end if;   -- ya emitido: se conserva aunque el curso cambie después

  if not exists (select 1 from cursos where id = p_curso and publicado)
     or not exists (select 1 from secciones where curso_id = p_curso) then
    raise exception 'El curso no está disponible.';
  end if;

  if exists (
       select 1 from secciones s where s.curso_id = p_curso and not exists (
         select 1 from secciones_completadas x
          where x.user_id = yo and x.curso_id = p_curso and x.modulo_id = s.modulo_id and x.seccion_id = s.id))
     or exists (
       select 1 from preguntas q where q.curso_id = p_curso and not exists (
         select 1 from intentos_evaluacion i
          where i.user_id = yo and i.curso_id = p_curso and i.modulo_id = q.modulo_id and i.aprobada))
  then
    raise exception 'Todavía no ha completado el 100 %% del curso.';
  end if;

  insert into certificados (codigo, user_id, curso_id, nombre, curso_titulo, modulos, promedio, terminado_en)
  select 'UPC-' || upper(substr(h, 1, 4)) || '-' || upper(substr(h, 5, 4)),
         yo, p_curso,
         coalesce(nullif(trim(p.nombre), ''), p.email),
         cu.titulo,
         (select count(*) from modulos m where m.curso_id = p_curso),
         (select round(avg(mejor))::int from (
            select max(nota) as mejor from intentos_evaluacion
             where user_id = yo and curso_id = p_curso group by modulo_id) n),
         greatest(
           (select max(completada_en) from secciones_completadas where user_id = yo and curso_id = p_curso),
           (select max(primera) from (
              select min(creado_en) as primera from intentos_evaluacion
               where user_id = yo and curso_id = p_curso and aprobada group by modulo_id) a))
    from perfiles p, cursos cu, (select replace(gen_random_uuid()::text, '-', '') as h) g
   where p.id = yo and cu.id = p_curso
  on conflict (user_id, curso_id) do nothing;

  select * into c from certificados where user_id = yo and curso_id = p_curso;
  return c;
end;
$$;

revoke all on function public.emitir_certificado(text) from public, anon;
grant execute on function public.emitir_certificado(text) to authenticated;

commit;
