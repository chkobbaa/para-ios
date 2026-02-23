create table if not exists public.pharmacies (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users on delete set null,
  name text not null,
  city text not null,
  address text not null,
  latitude double precision not null,
  longitude double precision not null,
  phone text,
  opening_hours text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists pharmacies_user_id_idx
  on public.pharmacies (user_id);

create index if not exists pharmacies_name_idx
  on public.pharmacies (name);

create index if not exists pharmacies_city_idx
  on public.pharmacies (city);

alter table public.pharmacies enable row level security;

drop policy if exists "pharmacies_select_all" on public.pharmacies;
create policy "pharmacies_select_all"
  on public.pharmacies
  for select
  using (true);

drop policy if exists "pharmacies_insert_own" on public.pharmacies;
create policy "pharmacies_insert_own"
  on public.pharmacies
  for insert
  with check (auth.uid() = user_id);

drop policy if exists "pharmacies_update_own" on public.pharmacies;
create policy "pharmacies_update_own"
  on public.pharmacies
  for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create or replace function public.set_updated_at()
returns trigger as $$
begin
  new.updated_at = now();
  return new;
end;
$$ language plpgsql;

drop trigger if exists pharmacies_set_updated_at on public.pharmacies;
create trigger pharmacies_set_updated_at
before update on public.pharmacies
for each row execute function public.set_updated_at();
