// =====================================================================
// DeliveryProfit — Edge Function: ingest-delivery-order
// Recibe payloads normalizados desde webhooks/integraciones de
// DiDi Food, Rappi y Uber Eats, valida el token compartido y persiste
// la orden + sus ítems. El trigger de PostgreSQL calcula la utilidad
// neta real automáticamente.
//
// Despliegue:
//   supabase functions deploy ingest-delivery-order
//   supabase secrets set INGEST_WEBHOOK_SECRET=<token-compartido>
//
// Ejemplo de payload esperado (JSON, POST):
// {
//   "platform": "rappi",
//   "branch_id": "c0000000-0000-4000-8000-000000000001",
//   "external_order_id": "RAP-123456",
//   "status": "completed",
//   "ordered_at": "2026-11-24T20:15:00Z",
//   "gross_subtotal": 358.00,          // opcional: se deriva de items
//   "promo_discount": 35.80,
//   "platform_commission": 96.66,      // opcional: se deriva de platform_configs
//   "refunds_amount": 0,
//   "items": [
//     { "sku": "BUR-002", "quantity": 2, "unit_price": 179.00 }
//   ]
// }
// =====================================================================

import { createClient } from "npm:@supabase/supabase-js@2";
import {
  computeCommission,
  type IncomingOrder,
  timingSafeEqual,
  validatePayload,
} from "./validation.ts";

const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-webhook-token",
};

function jsonResponse(status: number, data: unknown): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request): Promise<Response> => {
  // Preflight CORS.
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse(405, { error: "Método no permitido, usa POST" });
  }

  // --- Autenticación del webhook -------------------------------------
  const secret = Deno.env.get("INGEST_WEBHOOK_SECRET");
  if (!secret) {
    console.error("INGEST_WEBHOOK_SECRET no está configurado");
    return jsonResponse(500, { error: "Función mal configurada" });
  }
  const token = req.headers.get("x-webhook-token") ?? "";
  if (!timingSafeEqual(token, secret)) {
    return jsonResponse(401, { error: "Token de webhook inválido" });
  }

  // --- Parseo y validación -------------------------------------------
  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return jsonResponse(400, { error: "Cuerpo JSON inválido" });
  }
  const errors = validatePayload(body);
  if (errors.length > 0) {
    return jsonResponse(422, { error: "Payload inválido", details: errors });
  }
  const order = body as IncomingOrder;

  // Cliente con service role: la función es el backend de confianza.
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  try {
    // --- Sucursal y restaurante --------------------------------------
    const { data: branch, error: branchErr } = await supabase
      .from("branches")
      .select("id, restaurant_id")
      .eq("id", order.branch_id)
      .maybeSingle();
    if (branchErr) throw branchErr;
    if (!branch) {
      return jsonResponse(404, { error: `Sucursal ${order.branch_id} no existe` });
    }

    // --- Resolver platillos por SKU para obtener el costo de insumos --
    const skus = [...new Set(order.items.map((i) => i.sku))];
    const { data: menuItems, error: menuErr } = await supabase
      .from("menu_items")
      .select("id, sku, ingredient_cost")
      .eq("restaurant_id", branch.restaurant_id)
      .in("sku", skus);
    if (menuErr) throw menuErr;

    const bySku = new Map(menuItems!.map((m) => [m.sku, m]));
    const missing = skus.filter((s) => !bySku.has(s));
    if (missing.length > 0) {
      return jsonResponse(422, {
        error: "SKUs no registrados en el menú",
        details: missing,
      });
    }

    // --- Derivar montos faltantes ------------------------------------
    const gross = order.gross_subtotal ??
      order.items.reduce((acc, it) => acc + it.quantity * it.unit_price, 0);
    const promo = order.promo_discount ?? 0;
    const refunds = order.refunds_amount ?? 0;

    let commission = order.platform_commission;
    if (commission === undefined) {
      const { data: cfg, error: cfgErr } = await supabase
        .from("platform_configs")
        .select("commission_rate_pct, fixed_fee")
        .eq("branch_id", order.branch_id)
        .eq("platform_name", order.platform)
        .eq("is_active", true)
        .maybeSingle();
      if (cfgErr) throw cfgErr;
      if (!cfg) {
        return jsonResponse(422, {
          error:
            `No hay configuración activa de ${order.platform} para la sucursal; ` +
            "envía platform_commission explícito o da de alta platform_configs",
        });
      }
      commission = computeCommission(gross, promo, refunds, cfg);
    }

    // --- Persistir orden e ítems en una sola transacción (RPC) --------
    const { data: saved, error: saveErr } = await supabase.rpc(
      "ingest_order",
      {
        p_branch_id: order.branch_id,
        p_platform: order.platform,
        p_external_order_id: order.external_order_id,
        p_status: order.status ?? "completed",
        p_ordered_at: order.ordered_at,
        p_gross: gross,
        p_promo: promo,
        p_commission: commission,
        p_refunds: refunds,
        p_items: order.items.map((it) => ({
          menu_item_id: bySku.get(it.sku)!.id,
          quantity: it.quantity,
          unit_price: it.unit_price,
          unit_ingredient_cost: Number(bySku.get(it.sku)!.ingredient_cost),
        })),
      },
    );
    if (saveErr) throw saveErr;
    const { order_id, created } = saved as { order_id: string; created: boolean };

    // --- Leer la orden final con la utilidad calculada por el trigger --
    const { data: finalOrder, error: finalErr } = await supabase
      .from("orders")
      .select(
        "id, external_order_id, order_status, gross_subtotal, promo_discount, " +
          "platform_commission, refunds_amount, total_ingredient_cost, " +
          "net_payout_estimated, net_profit_real",
      )
      .eq("id", order_id)
      .single();
    if (finalErr) throw finalErr;

    return jsonResponse(created ? 201 : 200, {
      ok: true,
      created,
      order: finalOrder,
    });
  } catch (err) {
    console.error("ingest-delivery-order error:", err);
    return jsonResponse(500, {
      error: "Error interno al procesar la orden",
      details: err instanceof Error ? err.message : String(err),
    });
  }
});
