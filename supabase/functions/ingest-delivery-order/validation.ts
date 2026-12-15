// =====================================================================
// Lógica pura de la Edge Function ingest-delivery-order (sin I/O),
// separada para poder probarla con `deno test`.
// =====================================================================

export const PLATFORMS = ["didi", "rappi", "uber_eats"] as const;
export const STATUSES = ["completed", "cancelled", "refunded"] as const;

export type Platform = (typeof PLATFORMS)[number];
export type OrderStatus = (typeof STATUSES)[number];

export interface IncomingItem {
  sku: string;
  quantity: number;
  unit_price: number;
}

export interface IncomingOrder {
  platform: Platform;
  branch_id: string;
  external_order_id: string;
  status?: OrderStatus;
  ordered_at: string;
  gross_subtotal?: number;
  promo_discount?: number;
  platform_commission?: number;
  refunds_amount?: number;
  items: IncomingItem[];
}

export interface CommissionConfig {
  commission_rate_pct: number;
  fixed_fee: number;
}

/** Comparación en tiempo constante para evitar timing attacks. */
export function timingSafeEqual(a: string, b: string): boolean {
  const enc = new TextEncoder();
  const bufA = enc.encode(a);
  const bufB = enc.encode(b);
  if (bufA.length !== bufB.length) return false;
  let diff = 0;
  for (let i = 0; i < bufA.length; i++) diff |= bufA[i] ^ bufB[i];
  return diff === 0;
}

/** Valida el payload y regresa la lista de errores encontrados. */
export function validatePayload(input: unknown): string[] {
  if (typeof input !== "object" || input === null || Array.isArray(input)) {
    return ["El cuerpo debe ser un objeto JSON"];
  }
  const body = input as Partial<IncomingOrder>;
  const errors: string[] = [];
  if (!body.platform || !PLATFORMS.includes(body.platform)) {
    errors.push(`platform debe ser uno de: ${PLATFORMS.join(", ")}`);
  }
  if (!body.branch_id) errors.push("branch_id es requerido");
  if (!body.external_order_id) errors.push("external_order_id es requerido");
  if (!body.ordered_at || isNaN(Date.parse(body.ordered_at))) {
    errors.push("ordered_at debe ser una fecha ISO-8601 válida");
  }
  if (body.status && !STATUSES.includes(body.status)) {
    errors.push(`status debe ser uno de: ${STATUSES.join(", ")}`);
  }
  if (!Array.isArray(body.items) || body.items.length === 0) {
    errors.push("items debe ser un arreglo con al menos un elemento");
  } else {
    body.items.forEach((it, i) => {
      if (typeof it !== "object" || it === null) {
        errors.push(`items[${i}] debe ser un objeto`);
        return;
      }
      if (!it.sku) errors.push(`items[${i}].sku es requerido`);
      if (!Number.isFinite(it.quantity) || it.quantity <= 0) {
        errors.push(`items[${i}].quantity debe ser > 0`);
      }
      if (!Number.isFinite(it.unit_price) || it.unit_price < 0) {
        errors.push(`items[${i}].unit_price debe ser >= 0`);
      }
    });
  }
  return errors;
}

/**
 * Comisión derivada: tasa sobre la base neta de promos y reembolsos,
 * más la cuota fija. La base nunca es negativa.
 */
export function computeCommission(
  gross: number,
  promo: number,
  refunds: number,
  cfg: CommissionConfig,
): number {
  const base = Math.max(0, gross - promo - refunds);
  return Number(
    (base * Number(cfg.commission_rate_pct) / 100 + Number(cfg.fixed_fee))
      .toFixed(2),
  );
}
