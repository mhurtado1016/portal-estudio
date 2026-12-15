-- =====================================================================
-- Portal de estudio · esquema de Supabase
-- Ejecútelo una sola vez en Supabase: SQL Editor → New query → Run.
-- =====================================================================

-- 1. Perfiles: un registro por usuario, creado automáticamente al registrarse.
create table if not exists public.perfiles (
  id         uuid primary key references auth.users(id) on delete cascade,
  nombre     text not null default '',
  email      text not null default '',
  rol        text not null default 'participante' check (rol in ('participante', 'admin')),
  creado_en  timestamptz not null default now()
);

-- 2. Avance: un documento JSON por usuario con secciones completadas y notas.
create table if not exists public.progreso (
  user_id        uuid primary key references auth.users(id) on delete cascade,
  datos          jsonb not null default '{}'::jsonb,
  actualizado_en timestamptz not null default now()
);

-- 3. Configuración: guarda el curso cargado desde el portal (clave 'curso').
create table if not exists public.config (
  clave          text primary key,
  valor          jsonb not null,
  actualizado_en timestamptz not null default now()
);

-- ¿El usuario actual es administrador? (security definer evita recursión en RLS)
create or replace function public.es_admin()
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (select 1 from public.perfiles where id = auth.uid() and rol = 'admin');
$$;

-- Crea el perfil al registrarse, con el nombre enviado desde el formulario.
create or replace function public.crear_perfil()
returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  insert into public.perfiles (id, nombre, email)
  values (new.id, coalesce(new.raw_user_meta_data->>'nombre', ''), coalesce(new.email, ''))
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists al_registrar_usuario on auth.users;
create trigger al_registrar_usuario
  after insert on auth.users
  for each row execute function public.crear_perfil();

-- Seguridad a nivel de fila ----------------------------------------------
alter table public.perfiles enable row level security;
alter table public.progreso enable row level security;
alter table public.config   enable row level security;

-- Perfiles: cada quien ve el suyo; el administrador ve todos. Nadie cambia su rol desde el portal.
drop policy if exists perfiles_leer on public.perfiles;
create policy perfiles_leer on public.perfiles
  for select to authenticated using (id = auth.uid() or public.es_admin());

-- Avance: cada quien lee y escribe el suyo; el administrador lee todos.
drop policy if exists progreso_leer on public.progreso;
create policy progreso_leer on public.progreso
  for select to authenticated using (user_id = auth.uid() or public.es_admin());

drop policy if exists progreso_crear on public.progreso;
create policy progreso_crear on public.progreso
  for insert to authenticated with check (user_id = auth.uid());

drop policy if exists progreso_actualizar on public.progreso;
create policy progreso_actualizar on public.progreso
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Configuración: todos los usuarios con sesión la leen; solo el administrador la cambia.
drop policy if exists config_leer on public.config;
create policy config_leer on public.config
  for select to authenticated using (true);

drop policy if exists config_escribir on public.config;
create policy config_escribir on public.config
  for all to authenticated using (public.es_admin()) with check (public.es_admin());

-- =====================================================================
-- Después de registrarse en el portal, conviértase en administrador
-- (cambie el correo y ejecute solo esta línea):
--
--   update public.perfiles set rol = 'admin' where email = 'su-correo@empresa.com';
-- =====================================================================
