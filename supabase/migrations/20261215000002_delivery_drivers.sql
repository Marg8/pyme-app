-- ---------------------------------------------------------------------
-- Módulo de repartidores propios (sin comisión de plataforma).
-- Los repartidores no tienen cuenta: acceden con un token secreto
-- (access_token) mediante funciones RPC SECURITY DEFINER.
-- ---------------------------------------------------------------------
create table public.drivers (
  id             uuid primary key default gen_random_uuid(),
  restaurant_id  uuid not null references public.restaurants (id) on delete cascade,
  name           text not null check (length(trim(name)) > 0),
  phone          text not null check (phone ~ '^[0-9]{10,15}$'),
  access_token   uuid not null unique default gen_random_uuid(),
  is_active      boolean not null default true,
  created_at     timestamptz not null default now(),
  unique (restaurant_id, phone)
);

create table public.deliveries (
  id           uuid primary key default gen_random_uuid(),
  order_id     uuid not null unique references public.orders (id) on delete cascade,
  driver_id    uuid references public.drivers (id) on delete set null,
  status       text not null default 'pending'
               check (status in ('pending', 'accepted', 'picked_up', 'delivered', 'cancelled')),
  created_at   timestamptz not null default now(),
  accepted_at  timestamptz,
  delivered_at timestamptz
);

create index idx_drivers_restaurant  on public.drivers (restaurant_id);
create index idx_deliveries_driver   on public.deliveries (driver_id);
create index idx_deliveries_status   on public.deliveries (status);

alter table public.drivers    enable row level security;
alter table public.deliveries enable row level security;

create policy drivers_owner_all on public.drivers
  for all using (public.owns_restaurant(restaurant_id))
  with check (public.owns_restaurant(restaurant_id));

create policy deliveries_owner_all on public.deliveries
  for all using (exists (
    select 1 from public.orders o
    where o.id = order_id and public.owns_branch(o.branch_id)))
  with check (exists (
    select 1 from public.orders o
    where o.id = order_id and public.owns_branch(o.branch_id)));

-- Entregas visibles para el repartidor: pendientes de su restaurante
-- o ya aceptadas por él.
create or replace function public.driver_deliveries(p_token uuid)
returns table (
  delivery_id       uuid,
  delivery_status   text,
  external_order_id text,
  ordered_at        timestamptz,
  gross_subtotal    numeric
)
language sql stable security definer
set search_path = public
as $$
  select d.id, d.status, o.external_order_id, o.ordered_at, o.gross_subtotal
  from public.deliveries d
  join public.orders o    on o.id = d.order_id
  join public.branches b  on b.id = o.branch_id
  join public.drivers dr  on dr.restaurant_id = b.restaurant_id
  where dr.access_token = p_token
    and dr.is_active
    and (d.status = 'pending' or d.driver_id = dr.id)
  order by o.ordered_at;
$$;

-- El primer repartidor que acepta se queda con la entrega (atómico).
create or replace function public.driver_accept_delivery(
  p_token       uuid,
  p_delivery_id uuid
)
returns boolean
language plpgsql security definer
set search_path = public
as $$
declare
  v_driver uuid;
begin
  select dr.id into v_driver
  from public.drivers dr
  where dr.access_token = p_token and dr.is_active;
  if v_driver is null then
    raise exception 'Token de repartidor inválido' using errcode = '42501';
  end if;

  update public.deliveries d
     set driver_id   = v_driver,
         status      = 'accepted',
         accepted_at = now()
    from public.orders o
    join public.branches b on b.id = o.branch_id
    join public.drivers dr on dr.id = v_driver and dr.restaurant_id = b.restaurant_id
   where d.id = p_delivery_id
     and d.status = 'pending'
     and o.id = d.order_id;

  return found;
end;
$$;

-- Avance de estado solo por el repartidor asignado: accepted -> picked_up -> delivered.
create or replace function public.driver_update_delivery(
  p_token       uuid,
  p_delivery_id uuid,
  p_status      text
)
returns boolean
language plpgsql security definer
set search_path = public
as $$
declare
  v_driver uuid;
begin
  select dr.id into v_driver
  from public.drivers dr
  where dr.access_token = p_token and dr.is_active;
  if v_driver is null then
    raise exception 'Token de repartidor inválido' using errcode = '42501';
  end if;

  update public.deliveries d
     set status       = p_status,
         delivered_at = case when p_status = 'delivered' then now() else d.delivered_at end
   where d.id = p_delivery_id
     and d.driver_id = v_driver
     and ((d.status = 'accepted' and p_status = 'picked_up')
          or (d.status = 'picked_up' and p_status = 'delivered'));

  return found;
end;
$$;

revoke execute on function public.driver_deliveries(uuid) from public;
revoke execute on function public.driver_accept_delivery(uuid, uuid) from public;
revoke execute on function public.driver_update_delivery(uuid, uuid, text) from public;

grant execute on function public.driver_deliveries(uuid) to anon, authenticated;
grant execute on function public.driver_accept_delivery(uuid, uuid) to anon, authenticated;
grant execute on function public.driver_update_delivery(uuid, uuid, text) to anon, authenticated;
