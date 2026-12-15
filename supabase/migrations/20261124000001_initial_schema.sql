-- =====================================================================
-- DeliveryProfit — Esquema inicial (Supabase / PostgreSQL)
-- Multitenancy por restaurante con RLS, cálculo automático de
-- utilidad neta real y funciones RPC para el dashboard Flutter.
-- =====================================================================

create extension if not exists "pgcrypto";

-- ---------------------------------------------------------------------
-- 1. Tipos enumerados
-- ---------------------------------------------------------------------
create type public.platform_name as enum ('didi', 'rappi', 'uber_eats');
create type public.order_status  as enum ('completed', 'cancelled', 'refunded');
create type public.import_status as enum ('pending', 'processing', 'done', 'error');

-- ---------------------------------------------------------------------
-- 2. Tablas
-- ---------------------------------------------------------------------
create table public.restaurants (
  id         uuid primary key default gen_random_uuid(),
  owner_id   uuid not null references auth.users (id) on delete cascade,
  name       text not null,
  currency   char(3) not null default 'MXN',
  created_at timestamptz not null default now()
);

create table public.branches (
  id            uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants (id) on delete cascade,
  name          text not null,
  address       text,
  created_at    timestamptz not null default now()
);

create table public.menu_items (
  id              uuid primary key default gen_random_uuid(),
  restaurant_id   uuid not null references public.restaurants (id) on delete cascade,
  sku             text not null,
  name            text not null,
  base_price      numeric(12,2) not null check (base_price >= 0),
  ingredient_cost numeric(12,2) not null default 0 check (ingredient_cost >= 0),
  prep_time_min   integer not null default 0 check (prep_time_min >= 0),
  is_active       boolean not null default true,
  created_at      timestamptz not null default now(),
  unique (restaurant_id, sku)
);

create table public.platform_configs (
  id                  uuid primary key default gen_random_uuid(),
  branch_id           uuid not null references public.branches (id) on delete cascade,
  platform_name       public.platform_name not null,
  commission_rate_pct numeric(5,2) not null check (commission_rate_pct between 0 and 100),
  fixed_fee           numeric(12,2) not null default 0 check (fixed_fee >= 0),
  is_active           boolean not null default true,
  unique (branch_id, platform_name)
);

create table public.orders (
  id                    uuid primary key default gen_random_uuid(),
  branch_id             uuid not null references public.branches (id) on delete cascade,
  platform_name         public.platform_name not null,
  external_order_id     text not null,
  order_status          public.order_status not null default 'completed',
  gross_subtotal        numeric(12,2) not null default 0,
  promo_discount        numeric(12,2) not null default 0,
  platform_commission   numeric(12,2) not null default 0,
  refunds_amount        numeric(12,2) not null default 0,
  -- Suma de (cantidad x costo de insumos) de los order_items; la mantiene un trigger.
  total_ingredient_cost numeric(12,2) not null default 0,
  -- Pago estimado de la plataforma antes de descontar insumos.
  net_payout_estimated  numeric(12,2) generated always as
    (gross_subtotal - promo_discount - platform_commission - refunds_amount) stored,
  -- Utilidad neta REAL (payout estimado - costo de insumos); la mantiene un trigger.
  net_profit_real       numeric(12,2) not null default 0,
  ordered_at            timestamptz not null,
  created_at            timestamptz not null default now(),
  unique (platform_name, external_order_id)
);

create table public.order_items (
  id                   uuid primary key default gen_random_uuid(),
  order_id             uuid not null references public.orders (id) on delete cascade,
  menu_item_id         uuid references public.menu_items (id) on delete set null,
  quantity             integer not null check (quantity > 0),
  unit_price           numeric(12,2) not null check (unit_price >= 0),
  unit_ingredient_cost numeric(12,2) not null default 0 check (unit_ingredient_cost >= 0)
);

create table public.settlement_imports (
  id            uuid primary key default gen_random_uuid(),
  branch_id     uuid not null references public.branches (id) on delete cascade,
  platform_name public.platform_name not null,
  file_path     text not null,
  imported_at   timestamptz not null default now(),
  status        public.import_status not null default 'pending'
);

-- ---------------------------------------------------------------------
-- 3. Índices
-- ---------------------------------------------------------------------
create index idx_branches_restaurant        on public.branches (restaurant_id);
create index idx_menu_items_restaurant      on public.menu_items (restaurant_id);
create index idx_platform_configs_branch    on public.platform_configs (branch_id);
create index idx_orders_branch_ordered_at   on public.orders (branch_id, ordered_at desc);
create index idx_orders_platform            on public.orders (platform_name);
create index idx_order_items_order          on public.order_items (order_id);
create index idx_order_items_menu_item      on public.order_items (menu_item_id);
create index idx_settlement_imports_branch  on public.settlement_imports (branch_id);

-- ---------------------------------------------------------------------
-- 4. Cálculo automático de utilidad neta real
-- ---------------------------------------------------------------------
-- 4.1 Antes de insertar/actualizar una orden se recalcula la utilidad:
--     net_profit_real = gross - promos - comisión - reembolsos - insumos
create or replace function public.tg_compute_order_profit()
returns trigger
language plpgsql
as $$
begin
  new.net_profit_real := round(
    new.gross_subtotal
    - new.promo_discount
    - new.platform_commission
    - new.refunds_amount
    - new.total_ingredient_cost, 2);
  return new;
end;
$$;

create trigger trg_orders_compute_profit
  before insert or update on public.orders
  for each row execute function public.tg_compute_order_profit();

-- 4.2 Cualquier cambio en order_items sincroniza el costo total de insumos
--     de la orden padre (lo que a su vez dispara el recálculo de utilidad).
create or replace function public.tg_sync_order_ingredient_cost()
returns trigger
language plpgsql
as $$
declare
  v_order_id uuid := coalesce(new.order_id, old.order_id);
begin
  update public.orders o
     set total_ingredient_cost = coalesce((
           select sum(oi.quantity * oi.unit_ingredient_cost)
           from public.order_items oi
           where oi.order_id = v_order_id), 0)
   where o.id = v_order_id;
  return coalesce(new, old);
end;
$$;

create trigger trg_order_items_sync_cost
  after insert or update or delete on public.order_items
  for each row execute function public.tg_sync_order_ingredient_cost();

-- ---------------------------------------------------------------------
-- 5. Row Level Security (multitenancy)
-- ---------------------------------------------------------------------
-- Helpers SECURITY DEFINER para evitar recursión de políticas.
create or replace function public.owns_restaurant(p_restaurant_id uuid)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from restaurants r
    where r.id = p_restaurant_id and r.owner_id = auth.uid()
  );
$$;

create or replace function public.owns_branch(p_branch_id uuid)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1
    from branches b
    join restaurants r on r.id = b.restaurant_id
    where b.id = p_branch_id and r.owner_id = auth.uid()
  );
$$;

alter table public.restaurants        enable row level security;
alter table public.branches           enable row level security;
alter table public.menu_items         enable row level security;
alter table public.platform_configs   enable row level security;
alter table public.orders             enable row level security;
alter table public.order_items        enable row level security;
alter table public.settlement_imports enable row level security;

create policy restaurants_owner_all on public.restaurants
  for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());

create policy branches_owner_all on public.branches
  for all using (public.owns_restaurant(restaurant_id))
  with check (public.owns_restaurant(restaurant_id));

create policy menu_items_owner_all on public.menu_items
  for all using (public.owns_restaurant(restaurant_id))
  with check (public.owns_restaurant(restaurant_id));

create policy platform_configs_owner_all on public.platform_configs
  for all using (public.owns_branch(branch_id))
  with check (public.owns_branch(branch_id));

create policy orders_owner_all on public.orders
  for all using (public.owns_branch(branch_id))
  with check (public.owns_branch(branch_id));

create policy order_items_owner_all on public.order_items
  for all using (exists (
    select 1 from public.orders o
    where o.id = order_id and public.owns_branch(o.branch_id)))
  with check (exists (
    select 1 from public.orders o
    where o.id = order_id and public.owns_branch(o.branch_id)));

create policy settlement_imports_owner_all on public.settlement_imports
  for all using (public.owns_branch(branch_id))
  with check (public.owns_branch(branch_id));

-- ---------------------------------------------------------------------
-- 6. Storage: bucket para reportes de liquidación (CSV/Excel)
--    Convención de ruta: <restaurant_id>/<branch_id>/<archivo>
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('settlements', 'settlements', false)
on conflict (id) do nothing;

create policy settlements_owner_all on storage.objects
  for all using (
    bucket_id = 'settlements'
    and public.owns_restaurant(((storage.foldername(name))[1])::uuid))
  with check (
    bucket_id = 'settlements'
    and public.owns_restaurant(((storage.foldername(name))[1])::uuid));

-- ---------------------------------------------------------------------
-- 7. Funciones RPC para el dashboard (SECURITY INVOKER: respetan RLS)
-- ---------------------------------------------------------------------
-- 7.1 KPIs agregados por plataforma.
create or replace function public.dashboard_summary(
  p_from       timestamptz default (now() - interval '30 days'),
  p_to         timestamptz default now(),
  p_branch_id  uuid default null,
  p_platforms  public.platform_name[] default null
)
returns table (
  platform        public.platform_name,
  orders_count    bigint,
  gross_sales     numeric,
  promo_discounts numeric,
  commissions     numeric,
  refunds         numeric,
  ingredient_cost numeric,
  net_profit      numeric
)
language sql stable
set search_path = public
as $$
  select o.platform_name,
         count(*)::bigint,
         coalesce(sum(o.gross_subtotal), 0),
         coalesce(sum(o.promo_discount), 0),
         coalesce(sum(o.platform_commission), 0),
         coalesce(sum(o.refunds_amount), 0),
         coalesce(sum(o.total_ingredient_cost), 0),
         coalesce(sum(o.net_profit_real), 0)
  from orders o
  where o.ordered_at >= p_from
    and o.ordered_at <  p_to
    and (p_branch_id is null or o.branch_id = p_branch_id)
    and (p_platforms is null or o.platform_name = any (p_platforms))
  group by o.platform_name
  order by o.platform_name;
$$;

-- 7.2 Utilidad neta por día (para la gráfica de tendencia).
create or replace function public.profit_by_day(
  p_from       timestamptz default (now() - interval '30 days'),
  p_to         timestamptz default now(),
  p_branch_id  uuid default null,
  p_platforms  public.platform_name[] default null
)
returns table (day date, gross_sales numeric, net_profit numeric, orders_count bigint)
language sql stable
set search_path = public
as $$
  select o.ordered_at::date,
         coalesce(sum(o.gross_subtotal), 0),
         coalesce(sum(o.net_profit_real), 0),
         count(*)::bigint
  from orders o
  where o.ordered_at >= p_from
    and o.ordered_at <  p_to
    and (p_branch_id is null or o.branch_id = p_branch_id)
    and (p_platforms is null or o.platform_name = any (p_platforms))
  group by 1
  order by 1;
$$;

-- 7.3 Utilidad neta por hora del día (detección de horas pico).
create or replace function public.profit_by_hour(
  p_from       timestamptz default (now() - interval '30 days'),
  p_to         timestamptz default now(),
  p_branch_id  uuid default null,
  p_platforms  public.platform_name[] default null
)
returns table (hour_of_day int, net_profit numeric, orders_count bigint)
language sql stable
set search_path = public
as $$
  select extract(hour from o.ordered_at)::int,
         coalesce(sum(o.net_profit_real), 0),
         count(*)::bigint
  from orders o
  where o.ordered_at >= p_from
    and o.ordered_at <  p_to
    and (p_branch_id is null or o.branch_id = p_branch_id)
    and (p_platforms is null or o.platform_name = any (p_platforms))
  group by 1
  order by 1;
$$;

-- 7.4 Margen por platillo: prorratea promos/comisiones/reembolsos de cada
--     orden proporcionalmente al ingreso de cada ítem.
create or replace function public.margin_by_item(
  p_from       timestamptz default (now() - interval '30 days'),
  p_to         timestamptz default now(),
  p_branch_id  uuid default null,
  p_platforms  public.platform_name[] default null
)
returns table (
  menu_item_id    uuid,
  item_name       text,
  units_sold      bigint,
  revenue         numeric,
  allocated_fees  numeric,
  ingredient_cost numeric,
  net_profit      numeric,
  margin_pct      numeric
)
language sql stable
set search_path = public
as $$
  with base as (
    select oi.menu_item_id,
           sum(oi.quantity)::bigint as units,
           sum(oi.quantity * oi.unit_price) as revenue,
           sum(case when o.gross_subtotal > 0
                 then (oi.quantity * oi.unit_price) / o.gross_subtotal
                      * (o.promo_discount + o.platform_commission + o.refunds_amount)
                 else 0 end) as fees,
           sum(oi.quantity * oi.unit_ingredient_cost) as cost
    from order_items oi
    join orders o on o.id = oi.order_id
    where o.ordered_at >= p_from
      and o.ordered_at <  p_to
      and (p_branch_id is null or o.branch_id = p_branch_id)
      and (p_platforms is null or o.platform_name = any (p_platforms))
      and oi.menu_item_id is not null
    group by oi.menu_item_id
  )
  select b.menu_item_id,
         mi.name,
         b.units,
         round(b.revenue, 2),
         round(b.fees, 2),
         round(b.cost, 2),
         round(b.revenue - b.fees - b.cost, 2),
         case when b.revenue > 0
           then round((b.revenue - b.fees - b.cost) / b.revenue * 100, 1)
           else 0 end
  from base b
  join menu_items mi on mi.id = b.menu_item_id
  order by 7 desc;
$$;
