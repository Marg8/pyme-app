-- ---------------------------------------------------------------------
-- RPC transaccional para ingestar una orden con sus ítems.
-- Upsert de la orden + reemplazo de ítems en una sola transacción:
-- si cualquier paso falla, no queda una orden sin ítems.
-- Solo la usa el backend (service_role) vía la Edge Function.
-- ---------------------------------------------------------------------
create or replace function public.ingest_order(
  p_branch_id          uuid,
  p_platform           public.platform_name,
  p_external_order_id  text,
  p_status             public.order_status,
  p_ordered_at         timestamptz,
  p_gross              numeric,
  p_promo              numeric,
  p_commission         numeric,
  p_refunds            numeric,
  p_items              jsonb
)
returns jsonb
language plpgsql
as $$
declare
  v_order_id uuid;
  v_created  boolean;
begin
  insert into public.orders as o (
    branch_id, platform_name, external_order_id, order_status,
    gross_subtotal, promo_discount, platform_commission, refunds_amount, ordered_at
  ) values (
    p_branch_id, p_platform, p_external_order_id, p_status,
    p_gross, p_promo, p_commission, p_refunds, p_ordered_at
  )
  on conflict (platform_name, external_order_id) do update set
    branch_id           = excluded.branch_id,
    order_status        = excluded.order_status,
    gross_subtotal      = excluded.gross_subtotal,
    promo_discount      = excluded.promo_discount,
    platform_commission = excluded.platform_commission,
    refunds_amount      = excluded.refunds_amount,
    ordered_at          = excluded.ordered_at
  returning o.id, (xmax = 0) into v_order_id, v_created;

  delete from public.order_items where order_id = v_order_id;

  insert into public.order_items (
    order_id, menu_item_id, quantity, unit_price, unit_ingredient_cost
  )
  select
    v_order_id,
    (i->>'menu_item_id')::uuid,
    (i->>'quantity')::integer,
    (i->>'unit_price')::numeric,
    (i->>'unit_ingredient_cost')::numeric
  from jsonb_array_elements(p_items) as i;

  return jsonb_build_object('order_id', v_order_id, 'created', v_created);
end;
$$;

revoke execute on function public.ingest_order(
  uuid, public.platform_name, text, public.order_status, timestamptz,
  numeric, numeric, numeric, numeric, jsonb
) from public, anon, authenticated;

grant execute on function public.ingest_order(
  uuid, public.platform_name, text, public.order_status, timestamptz,
  numeric, numeric, numeric, numeric, jsonb
) to service_role;
