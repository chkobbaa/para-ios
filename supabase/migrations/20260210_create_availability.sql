create table if not exists public.pharmacy_availability (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  pharmacy_id uuid not null references public.pharmacies(id) on delete cascade,
  in_stock boolean not null default false,
  price numeric(10, 3),
  stock_quantity integer not null default 0,
  last_updated timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (product_id, pharmacy_id)
);

create index if not exists pharmacy_availability_product_idx
  on public.pharmacy_availability (product_id);

create index if not exists pharmacy_availability_pharmacy_idx
  on public.pharmacy_availability (pharmacy_id);

alter table public.pharmacy_availability enable row level security;

drop policy if exists "availability_select_all" on public.pharmacy_availability;
create policy "availability_select_all"
  on public.pharmacy_availability
  for select
  using (true);

drop policy if exists "availability_write_own" on public.pharmacy_availability;
create policy "availability_write_own"
  on public.pharmacy_availability
  for all
  using (
    exists (
      select 1
      from public.pharmacies p
      where p.id = pharmacy_id
        and p.user_id = auth.uid()
    )
  )
  with check (
    exists (
      select 1
      from public.pharmacies p
      where p.id = pharmacy_id
        and p.user_id = auth.uid()
    )
  );

create or replace function public.set_updated_at()
returns trigger as $$
begin
  new.updated_at = now();
  return new;
end;
$$ language plpgsql;

drop trigger if exists pharmacy_availability_set_updated_at on public.pharmacy_availability;
create trigger pharmacy_availability_set_updated_at
before update on public.pharmacy_availability
for each row execute function public.set_updated_at();
