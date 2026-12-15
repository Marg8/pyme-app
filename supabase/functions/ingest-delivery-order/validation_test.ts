import { assertEquals } from "jsr:@std/assert@1";
import {
  computeCommission,
  timingSafeEqual,
  validatePayload,
} from "./validation.ts";

const validOrder = {
  platform: "rappi",
  branch_id: "c0000000-0000-4000-8000-000000000001",
  external_order_id: "RAP-1",
  ordered_at: "2026-11-24T20:15:00Z",
  items: [{ sku: "BUR-002", quantity: 2, unit_price: 179 }],
};

Deno.test("acepta un payload válido", () => {
  assertEquals(validatePayload(validOrder), []);
});

Deno.test("rechaza un ítem nulo sin lanzar excepción", () => {
  const errors = validatePayload({ ...validOrder, items: [null] });
  assertEquals(errors, ["items[0] debe ser un objeto"]);
});

Deno.test("rechaza cuerpos que no son objetos", () => {
  assertEquals(validatePayload(null).length, 1);
  assertEquals(validatePayload([]).length, 1);
  assertEquals(validatePayload("x").length, 1);
});

Deno.test("timingSafeEqual compara tokens", () => {
  assertEquals(timingSafeEqual("abc", "abc"), true);
  assertEquals(timingSafeEqual("abc", "abd"), false);
  assertEquals(timingSafeEqual("abc", "abcd"), false);
});

Deno.test("la comisión descuenta promos y reembolsos de la base", () => {
  const cfg = { commission_rate_pct: 27, fixed_fee: 10 };
  // (358 - 35.80 - 20) * 27% + 10 = 91.594 -> 91.59
  assertEquals(computeCommission(358, 35.8, 20, cfg), 91.59);
});

Deno.test("la base de comisión nunca es negativa", () => {
  const cfg = { commission_rate_pct: 27, fixed_fee: 10 };
  assertEquals(computeCommission(10, 50, 0, cfg), 10);
});
