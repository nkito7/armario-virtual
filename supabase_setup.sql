-- =========================================================
-- Armario Virtual - Esquema de base de datos para Supabase
-- =========================================================
-- Cómo usarlo:
-- 1. Entrá a tu proyecto en Supabase.
-- 2. En el menú izquierdo abrí "SQL Editor" -> "New query".
-- 3. Pegá todo este archivo y hacé clic en "Run".
-- =========================================================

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

-- Row Level Security (RLS): cada usuario solo puede ver y modificar SUS propios datos
alter table public.armario_records enable row level security;

drop policy if exists "armario_select_own" on public.armario_records;
create policy "armario_select_own"
  on public.armario_records
  for select
  using (auth.uid() = user_id);

drop policy if exists "armario_insert_own" on public.armario_records;
create policy "armario_insert_own"
  on public.armario_records
  for insert
  with check (auth.uid() = user_id);

drop policy if exists "armario_update_own" on public.armario_records;
create policy "armario_update_own"
  on public.armario_records
  for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "armario_delete_own" on public.armario_records;
create policy "armario_delete_own"
  on public.armario_records
  for delete
  using (auth.uid() = user_id);
