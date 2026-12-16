// =====================================================================
// Adaptadores de plataformas (Rappi, DiDi Food, Uber Eats).
// Cada adaptador: revisa sus credenciales, consulta pedidos de una tienda
// y convierte cada pedido al formato de ingest-delivery-order.
//
// PENDIENTE (requiere credenciales y documentación del partner):
//   - fetchOrders: endpoints y autenticación reales.
//   - toIngestPayload: mapeo de campos del pedido de cada plataforma.
// Hasta entonces lanzan NotConfiguredError y el sync los reporta sin fallar.
// =====================================================================

import type { IncomingOrder, Platform } from "../ingest-delivery-order/validation.ts";

export class NotConfiguredError extends Error {}

export interface PlatformAdapter {
  platform: Platform;
  /** true si las variables de entorno de credenciales están definidas. */
  hasCredentials(): boolean;
  /** Pedidos de la tienda creados desde `since`. */
  fetchOrders(storeId: string, since: Date): Promise<unknown[]>;
  /** Convierte un pedido crudo de la plataforma al payload de ingesta. */
  toIngestPayload(raw: unknown, branchId: string): IncomingOrder;
}

function makeAdapter(platform: Platform, prefix: string): PlatformAdapter {
  return {
    platform,
    hasCredentials() {
      return Boolean(
        Deno.env.get(`${prefix}_CLIENT_ID`) &&
          Deno.env.get(`${prefix}_CLIENT_SECRET`),
      );
    },
    fetchOrders(_storeId: string, _since: Date): Promise<unknown[]> {
      return Promise.reject(
        new NotConfiguredError(
          `${platform}: consulta de pedidos pendiente de confirmar con la documentación del partner`,
        ),
      );
    },
    toIngestPayload(_raw: unknown, _branchId: string): IncomingOrder {
      throw new NotConfiguredError(
        `${platform}: mapeo de pedidos pendiente de confirmar con la documentación del partner`,
      );
    },
  };
}

export const ADAPTERS: PlatformAdapter[] = [
  makeAdapter("rappi", "RAPPI"),
  makeAdapter("didi", "DIDI"),
  makeAdapter("uber_eats", "UBER_EATS"),
];

export function getAdapter(platform: Platform): PlatformAdapter {
  const adapter = ADAPTERS.find((a) => a.platform === platform);
  if (!adapter) throw new Error(`Plataforma sin adaptador: ${platform}`);
  return adapter;
}
