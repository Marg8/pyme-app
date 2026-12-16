-- ---------------------------------------------------------------------
-- Zonas de reparto por kilómetros desde la ubicación de la sucursal.
-- El costo de cada zona es el gasto de envío que asume el restaurante.
-- ---------------------------------------------------------------------
alter table public.branches
  add column if not exists latitude  double precision
    check (latitude between -90 and 90),
  add column if not exists longitude double precision
    check (longitude between -180 and 180);

create table public.delivery_zones (
  id        uuid primary key default gen_random_uuid(),
  branch_id uuid not null references public.branches (id) on delete cascade,
  min_km    numeric(6,2) not null default 0 check (min_km >= 0),
  max_km    numeric(6,2) not null check (max_km > min_km),
  cost      numeric(12,2) not null check (cost >= 0),
  unique (branch_id, min_km)
);

create index idx_delivery_zones_branch on public.delivery_zones (branch_id);

alter table public.delivery_zones enable row level security;

create policy delivery_zones_owner_all on public.delivery_zones
  for all using (public.owns_branch(branch_id))
  with check (public.owns_branch(branch_id));

alter table public.deliveries
  add column if not exists customer_lat  double precision
    check (customer_lat between -90 and 90),
  add column if not exists customer_lng  double precision
    check (customer_lng between -180 and 180),
  add column if not exists distance_km   numeric(6,2),
  add column if not exists delivery_cost numeric(12,2) not null default 0;

-- Distancia en km entre dos coordenadas (fórmula de Haversine).
create or replace function public.haversine_km(
  lat1 double precision, lng1 double precision,
  lat2 double precision, lng2 double precision
)
returns double precision
language sql immutable
as $$
  select 2 * 6371 * asin(sqrt(
    power(sin(radians(lat2 - lat1) / 2), 2)
    + cos(radians(lat1)) * cos(radians(lat2))
      * power(sin(radians(lng2 - lng1) / 2), 2)
  ));
$$;

-- Calcula distancia y costo de envío al insertar o cambiar la ubicación del cliente.
-- Rechaza la entrega si la distancia cae fuera de todas las zonas.
create or replace function public.tg_deliveries_quote()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  v_lat  double precision;
  v_lng  double precision;
  v_km   numeric(6,2);
  v_cost numeric(12,2);
begin
  if new.customer_lat is null or new.customer_lng is null then
    new.distance_km := null;
    new.delivery_cost := 0;
    return new;
  end if;

  select b.latitude, b.longitude into v_lat, v_lng
  from public.orders o
  join public.branches b on b.id = o.branch_id
  where o.id = new.order_id;

  if v_lat is null or v_lng is null then
    raise exception 'La sucursal no tiene ubicación configurada' using errcode = '22023';
  end if;

  v_km := round(public.haversine_km(v_lat, v_lng, new.customer_lat, new.customer_lng)::numeric, 2);

  select z.cost into v_cost
  from public.delivery_zones z
  join public.orders o on o.id = new.order_id
  where z.branch_id = o.branch_id
    and v_km >= z.min_km and v_km < z.max_km
  order by z.min_km desc
  limit 1;

  if v_cost is null then
    raise exception 'Fuera de zona de reparto (%.2f km)', v_km using errcode = '22023';
  end if;

  new.distance_km := v_km;
  new.delivery_cost := v_cost;
  return new;
end;
$$;

create trigger trg_deliveries_quote
  before insert or update of customer_lat, customer_lng, order_id on public.deliveries
  for each row execute function public.tg_deliveries_quote();
