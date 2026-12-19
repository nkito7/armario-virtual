-- =========================================================
-- Armario Virtual - Esquema completo para Supabase (DB + Storage)
-- =========================================================
-- Cómo usarlo:
-- 1. Entra a tu proyecto en Supabase.
-- 2. En el menú izquierdo abre "SQL Editor" -> "New query".
-- 3. Pega todo este archivo y haz clic en "Run".
-- (Es seguro volver a ejecutarlo aunque ya hayas creado la tabla antes.)
-- =========================================================

-- 1) Tabla principal por usuario
create table if not exists public.armario_records (
  user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null check (kind in ('item', 'inspo', 'state')),
  record_id text not null,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  primary key (user_id, kind, record_id)
);

-- Índice para cargar rápido los datos de cada usuario
create index if not exists armario_records_user_kind_idx
  on public.armario_records (user_id, kind);

-- Actualiza updated_at automáticamente en cada cambio
create or replace function public.set_armario_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_armario_records_updated_at on public.armario_records;
create trigger trg_armario_records_updated_at
  before update on public.armario_records
  for each row
  execute function public.set_armario_updated_at();

-- Permisos explícitos para usuarios autenticados
grant usage on schema public to authenticated;
grant select, insert, update, delete on table public.armario_records to authenticated;

-- Row Level Security (RLS): cada usuario solo puede ver y modificar SUS propios datos
alter table public.armario_records enable row level security;

drop policy if exists "armario_select_own" on public.armario_records;
create policy "armario_select_own"
  on public.armario_records
  for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "armario_insert_own" on public.armario_records;
create policy "armario_insert_own"
  on public.armario_records
  for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "armario_update_own" on public.armario_records;
create policy "armario_update_own"
  on public.armario_records
  for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "armario_delete_own" on public.armario_records;
create policy "armario_delete_own"
  on public.armario_records
  for delete
  to authenticated
  using (auth.uid() = user_id);

-- =========================================================
-- 2) Bucket de Storage para fotos (más rápido y liviano que Base64)
-- =========================================================
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'armario-photos',
  'armario-photos',
  true,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

-- Políticas de Storage: cada usuario solo puede subir/editar/borrar en su propia carpeta (<user_id>/...)
drop policy if exists "armario_photos_public_read" on storage.objects;
create policy "armario_photos_public_read"
  on storage.objects
  for select
  using (bucket_id = 'armario-photos');

drop policy if exists "armario_photos_insert_own" on storage.objects;
create policy "armario_photos_insert_own"
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'armario-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "armario_photos_update_own" on storage.objects;
create policy "armario_photos_update_own"
  on storage.objects
  for update
  to authenticated
  using (
    bucket_id = 'armario-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'armario-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "armario_photos_delete_own" on storage.objects;
create policy "armario_photos_delete_own"
  on storage.objects
  for delete
  to authenticated
  using (
    bucket_id = 'armario-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
