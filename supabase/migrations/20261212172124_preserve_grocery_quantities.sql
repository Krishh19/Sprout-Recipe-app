-- Additive only. Existing rows, ownership policies, and primary keys stay intact.
alter table public.shopping_list
  add column if not exists display_quantity text,
  add column if not exists recipe_count integer not null default 1,
  add column if not exists category text,
  add column if not exists numeric_amount double precision,
  add column if not exists unit text;
