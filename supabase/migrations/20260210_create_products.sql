create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  produit text not null,
  importateur text not null,
  provenance text,
  category text,
  avg_price numeric(10, 3) default 0,
  form text,
  format text,
  dosage text,
  subcategory text,
  is_reimbursed boolean default true,
  reimbursement_rate integer,
  atc_code text,
  prescription_required boolean default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists products_importateur_idx
  on public.products (importateur);

create index if not exists products_produit_idx
  on public.products (produit);

create index if not exists products_category_idx
  on public.products (category);

alter table public.products enable row level security;

drop policy if exists "products_select_all" on public.products;
create policy "products_select_all"
  on public.products
  for select
  using (true);

create or replace function public.set_updated_at()
returns trigger as $$
begin
  new.updated_at = now();
  return new;
end;
$$ language plpgsql;

drop trigger if exists products_set_updated_at on public.products;
create trigger products_set_updated_at
before update on public.products
for each row execute function public.set_updated_at();
