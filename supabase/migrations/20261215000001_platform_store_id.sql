-- ID de la tienda en la plataforma (Rappi, DiDi, Uber Eats) para sincronizar pedidos.
alter table public.platform_configs
  add column if not exists external_store_id text;
