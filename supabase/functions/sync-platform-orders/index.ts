// =====================================================================
// Edge Function: sync-platform-orders
// Consulta pedidos de Rappi, DiDi Food y Uber Eats para cada tienda activa
// (platform_configs.external_store_id) y los envía a ingest-delivery-order.
//
// Invocación (cron o manual):
//   POST /functions/v1/sync-platform-orders
//   x-webhook-token: <INGEST_WEBHOOK_SECRET>
//   { "since": "2026-12-14T00:00:00Z" }   // opcional, por defecto últimas 24 h
// =====================================================================

import { createClient } from "npm:@supabase/supabase-js@2";
import { getAdapter, NotConfiguredError } from "./adapters.ts";
import { timingSafeEqual } from "../ingest-delivery-order/validation.ts";
import type { Platform } from "../ingest-delivery-order/validation.ts";

const DEFAULT_WINDOW_MS = 24 * 60 * 60 * 1000;

interface StoreConfig {
  branch_id: string;
  platform_name: Platform;
  external_store_id: string | null;
}

interface SyncResult {
  branch_id: string;
  platform: Platform;
  status: "ok" | "skipped" | "error";
  fetched?: number;
  ingested?: number;
  message?: string;
}

function jsonResponse(status: number, data: unknown): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

async function syncStore(
  cfg: StoreConfig,
  since: Date,
  ingestUrl: string,
  secret: string,
): Promise<SyncResult> {
  const base = { branch_id: cfg.branch_id, platform: cfg.platform_name };
  const adapter = getAdapter(cfg.platform_name);

  if (!adapter.hasCredentials()) {
    return { ...base, status: "skipped", message: "Sin credenciales configuradas" };
  }
  if (!cfg.external_store_id) {
    return { ...base, status: "skipped", message: "Sin external_store_id" };
  }

  try {
    const rawOrders = await adapter.fetchOrders(cfg.external_store_id, since);
    let ingested = 0;
    for (const raw of rawOrders) {
      const payload = adapter.toIngestPayload(raw, cfg.branch_id);
      const res = await fetch(ingestUrl, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "x-webhook-token": secret,
        },
        body: JSON.stringify(payload),
      });
      if (!res.ok) {
        throw new Error(`ingesta respondió ${res.status}: ${await res.text()}`);
      }
      ingested++;
    }
    return { ...base, status: "ok", fetched: rawOrders.length, ingested };
  } catch (err) {
    const status = err instanceof NotConfiguredError ? "skipped" : "error";
    return {
      ...base,
      status,
      message: err instanceof Error ? err.message : String(err),
    };
  }
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== "POST") {
    return jsonResponse(405, { error: "Método no permitido, usa POST" });
  }

  const secret = Deno.env.get("INGEST_WEBHOOK_SECRET");
  if (!secret) {
    return jsonResponse(500, { error: "Función mal configurada" });
  }
  if (!timingSafeEqual(req.headers.get("x-webhook-token") ?? "", secret)) {
    return jsonResponse(401, { error: "Token inválido" });
  }

  let since = new Date(Date.now() - DEFAULT_WINDOW_MS);
  try {
    const body = await req.json().catch(() => ({}));
    if (body?.since) {
      const parsed = new Date(body.since);
      if (isNaN(parsed.getTime())) {
        return jsonResponse(422, { error: "since debe ser ISO-8601" });
      }
      since = parsed;
    }
  } catch {
    return jsonResponse(400, { error: "Cuerpo JSON inválido" });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const supabase = createClient(
    supabaseUrl,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );
  const { data: configs, error } = await supabase
    .from("platform_configs")
    .select("branch_id, platform_name, external_store_id")
    .eq("is_active", true);
  if (error) {
    console.error("sync-platform-orders: error leyendo configs", error);
    return jsonResponse(500, { error: "No se pudieron leer las configuraciones" });
  }

  const ingestUrl = `${supabaseUrl}/functions/v1/ingest-delivery-order`;
  const results: SyncResult[] = [];
  for (const cfg of (configs ?? []) as StoreConfig[]) {
    results.push(await syncStore(cfg, since, ingestUrl, secret));
  }

  return jsonResponse(200, {
    since: since.toISOString(),
    stores: results.length,
    results,
  });
});
