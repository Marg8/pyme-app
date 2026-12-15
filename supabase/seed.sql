-- =====================================================================
-- DeliveryProfit — Datos demo (solo para entorno local / staging)
-- Usuario demo: demo@deliveryprofit.app / demo1234
-- Genera ~30 días de órdenes para 2 sucursales en las 3 plataformas.
-- =====================================================================

-- 1. Usuario demo en Supabase Auth -------------------------------------
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password,
  email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
  created_at, updated_at
) values (
  '00000000-0000-0000-0000-000000000000',
  'a0000000-0000-4000-8000-000000000001',
  'authenticated', 'authenticated',
  'demo@deliveryprofit.app',
  extensions.crypt('demo1234', extensions.gen_salt('bf')),
  now(),
  '{"provider":"email","providers":["email"]}'::jsonb,
  '{"full_name":"Demo DeliveryProfit"}'::jsonb,
  now(), now()
) on conflict (id) do nothing;

insert into auth.identities (
  id, user_id, provider_id, identity_data, provider,
  last_sign_in_at, created_at, updated_at
) values (
  gen_random_uuid(),
  'a0000000-0000-4000-8000-000000000001',
  'a0000000-0000-4000-8000-000000000001',
  jsonb_build_object(
    'sub', 'a0000000-0000-4000-8000-000000000001',
    'email', 'demo@deliveryprofit.app',
    'email_verified', true),
  'email', now(), now(), now()
) on conflict do nothing;

-- 2. Restaurante, sucursales, menú y comisiones ------------------------
insert into public.restaurants (id, owner_id, name, currency) values
  ('b0000000-0000-4000-8000-000000000001',
   'a0000000-0000-4000-8000-000000000001',
   'Burger Hermanos MX', 'MXN');

insert into public.branches (id, restaurant_id, name, address) values
  ('c0000000-0000-4000-8000-000000000001',
   'b0000000-0000-4000-8000-000000000001',
   'Sucursal Centro', 'Av. Juárez 123, Centro, CDMX'),
  ('c0000000-0000-4000-8000-000000000002',
   'b0000000-0000-4000-8000-000000000001',
   'Sucursal Narvarte', 'Eje 5 Sur 456, Narvarte, CDMX');

insert into public.menu_items
  (restaurant_id, sku, name, base_price, ingredient_cost, prep_time_min) values
  ('b0000000-0000-4000-8000-000000000001', 'BUR-001', 'Hamburguesa Clásica', 139.00, 38.00, 12),
  ('b0000000-0000-4000-8000-000000000001', 'BUR-002', 'Burger Doble Queso', 179.00, 52.00, 14),
  ('b0000000-0000-4000-8000-000000000001', 'ALI-001', 'Alitas BBQ 8pz',     149.00, 47.00, 16),
  ('b0000000-0000-4000-8000-000000000001', 'BON-001', 'Boneless 10pz',      169.00, 55.00, 15),
  ('b0000000-0000-4000-8000-000000000001', 'PAP-001', 'Papas Gajo',          69.00, 14.00,  8),
  ('b0000000-0000-4000-8000-000000000001', 'BEB-001', 'Refresco 600ml',      35.00,  9.00,  1);

insert into public.platform_configs
  (branch_id, platform_name, commission_rate_pct, fixed_fee) values
  ('c0000000-0000-4000-8000-000000000001', 'didi',      28.00, 0.00),
  ('c0000000-0000-4000-8000-000000000001', 'rappi',     30.00, 2.50),
  ('c0000000-0000-4000-8000-000000000001', 'uber_eats', 30.50, 0.00),
  ('c0000000-0000-4000-8000-000000000002', 'didi',      28.00, 0.00),
  ('c0000000-0000-4000-8000-000000000002', 'rappi',     30.00, 2.50),
  ('c0000000-0000-4000-8000-000000000002', 'uber_eats', 30.50, 0.00);

-- 3. Órdenes demo de los últimos 30 días -------------------------------
do $$
declare
  v_branch   record;
  v_cfg      record;
  v_day      date;
  v_item     record;
  v_order_id uuid;
  v_hours    int[] := array[12,13,13,14,14,15,18,19,19,20,20,21,21,22];
  v_hour     int;
  v_per_day  int;
  v_n_items  int;
  v_qty      int;
  v_gross    numeric;
  v_promo    numeric;
  v_comm     numeric;
  v_refund   numeric;
  v_rand     numeric;
  v_status   public.order_status;
  v_counter  int := 0;
  i          int;
begin
  for v_branch in select b.* from public.branches b loop
    for v_cfg in
      select pc.* from public.platform_configs pc
      where pc.branch_id = v_branch.id and pc.is_active
    loop
      for v_day in
        select gs::date from generate_series(
          current_date - 29, current_date, interval '1 day') gs
      loop
        v_per_day := 2 + floor(random() * 5)::int;
        for i in 1..v_per_day loop
          v_counter := v_counter + 1;
          -- Hora ponderada hacia horas pico (comida y cena).
          v_hour := v_hours[1 + floor(random() * array_length(v_hours, 1))::int];

          -- 90% completadas, 5% canceladas, 5% con reembolso parcial.
          v_rand := random();
          v_status := case
            when v_rand < 0.90 then 'completed'::public.order_status
            when v_rand < 0.95 then 'cancelled'::public.order_status
            else 'refunded'::public.order_status end;

          insert into public.orders
            (branch_id, platform_name, external_order_id, order_status, ordered_at)
          values
            (v_branch.id, v_cfg.platform_name,
             'DEMO-' || v_cfg.platform_name || '-' || v_counter,
             v_status,
             v_day + make_interval(hours => v_hour, mins => floor(random() * 60)::int))
          returning id into v_order_id;

          -- 1 a 3 platillos aleatorios por orden.
          v_n_items := 1 + floor(random() * 3)::int;
          for v_item in
            select * from public.menu_items mi
            where mi.restaurant_id = v_branch.restaurant_id
            order by random() limit v_n_items
          loop
            v_qty := 1 + floor(random() * 2)::int;
            insert into public.order_items
              (order_id, menu_item_id, quantity, unit_price, unit_ingredient_cost)
            values
              (v_order_id, v_item.id, v_qty, v_item.base_price, v_item.ingredient_cost);
          end loop;

          select coalesce(sum(quantity * unit_price), 0)
            into v_gross
            from public.order_items where order_id = v_order_id;

          -- 35% de las órdenes traen promoción de 5-15%.
          v_promo := case when random() < 0.35
            then round((v_gross * (0.05 + random() * 0.10))::numeric, 2)
            else 0 end;
          v_comm := round((v_gross - v_promo) * v_cfg.commission_rate_pct / 100
                          + v_cfg.fixed_fee, 2);

          if v_status = 'cancelled' then
            -- La plataforma no paga la orden: se pierde el costo de insumos.
            v_comm   := 0;
            v_refund := v_gross - v_promo;
          elsif v_status = 'refunded' then
            v_refund := round(v_gross * 0.30, 2);
          else
            v_refund := 0;
          end if;

          -- El trigger recalcula net_profit_real automáticamente.
          update public.orders
             set gross_subtotal      = v_gross,
                 promo_discount      = v_promo,
                 platform_commission = v_comm,
                 refunds_amount      = v_refund
           where id = v_order_id;
        end loop;
      end loop;
    end loop;
  end loop;
end $$;
