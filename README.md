# DeliveryProfit 🛵💰

Aplicación multiplataforma (**Flutter** Web/iOS/Android + **Supabase**) para
restaurantes PyME que venden en **DiDi Food, Rappi y Uber Eats**. Calcula y
muestra la **utilidad neta REAL** — no solo ventas brutas — descontando
comisiones, promociones, reembolsos/cancelaciones y el costo de insumos
(food cost) de cada platillo.

```text
net_profit_real = gross_subtotal − promo_discount − platform_commission
                  − refunds_amount − total_ingredient_cost
```

## Arquitectura

```text
Pymes/
├── supabase/
│   ├── migrations/
│   │   └── 20261124000001_initial_schema.sql   # Tablas, triggers, RLS, RPCs, Storage
│   ├── seed.sql                                # Usuario demo + 30 días de órdenes
│   └── functions/
│       └── ingest-delivery-order/
│           ├── index.ts                        # Webhook de ingesta (Deno/TS)
│           ├── validation.ts                   # Validación, comisión, token
│           └── validation_test.ts              # Pruebas (deno test)
└── app/                                        # Flutter (Riverpod + fl_chart)
    ├── pubspec.yaml
    └── lib/
        ├── main.dart                           # Init Supabase + AuthGate
        ├── core/                               # Env, tema, formateadores
        ├── models/                             # OrderModel, MenuItemModel,
        │                                       # DashboardSummaryModel, etc.
        └── features/
            ├── auth/                           # Login (password / magic link)
            ├── home/                           # Shell responsive (rail/bottom nav)
            ├── dashboard/                      # KPIs, gráficas, margen por platillo
            ├── menu/                           # CRUD de platillos y food cost
            └── settings/                       # % comisión por plataforma
```

### Flujo de datos

1. **Webhooks** de DiDi/Rappi/Uber Eats (o un integrador) llaman a la Edge
   Function `ingest-delivery-order` con un payload normalizado.
2. La función valida el token, resuelve los platillos por SKU (para tomar su
   `ingredient_cost`), deriva la comisión desde `platform_configs` si no viene
   en el payload y persiste orden + ítems con la RPC transaccional
   `ingest_order` (upsert idempotente; responde 201 si se creó, 200 si ya existía).
3. Triggers de PostgreSQL mantienen `total_ingredient_cost` y recalculan
   `net_profit_real` en cada cambio.
4. El dashboard Flutter consume 4 RPCs (`dashboard_summary`, `profit_by_day`,
   `profit_by_hour`, `margin_by_item`) que **respetan RLS**: cada dueño solo ve
   sus restaurantes/sucursales.
5. Los reportes de liquidación CSV/Excel se suben al bucket privado
   `settlements` (ruta `restaurant_id/branch_id/archivo`) y se registran en
   `settlement_imports` para conciliar pagos reales vs. estimados.

### Seguridad (RLS)

- Todas las tablas tienen RLS activo; las políticas usan los helpers
  `owns_restaurant()` / `owns_branch()` (SECURITY DEFINER) para validar la
  cadena de propiedad `auth.uid() → restaurants → branches → orders`.
- La Edge Function usa `SERVICE_ROLE_KEY` (backend de confianza) y autentica
  los webhooks con un token compartido comparado en tiempo constante.

## Puesta en marcha

### Requisitos

- [Flutter SDK](https://docs.flutter.dev/get-started/install) ≥ 3.50 (usa `package:material_ui`)
- [Supabase CLI](https://supabase.com/docs/guides/cli) + Docker (para local)

### 1. Backend (Supabase local)

```bash
cd Pymes
supabase init          # solo la primera vez (genera config.toml)
supabase start         # levanta Postgres/Auth/Storage locales
supabase db reset      # aplica migrations/ + seed.sql (datos demo)
```

Usuario demo: `demo@deliveryprofit.app` / `demo1234`.

### 2. Edge Function

```bash
supabase secrets set INGEST_WEBHOOK_SECRET=super-token-secreto
supabase functions deploy ingest-delivery-order   # o `supabase functions serve` local
```

Pruebas de la función (validación, comisión, token):

```bash
cd supabase/functions/ingest-delivery-order && deno test validation_test.ts
```

Prueba manual:

```bash
curl -X POST "http://127.0.0.1:54321/functions/v1/ingest-delivery-order" \
  -H "Content-Type: application/json" \
  -H "x-webhook-token: super-token-secreto" \
  -d '{
    "platform": "rappi",
    "branch_id": "c0000000-0000-4000-8000-000000000001",
    "external_order_id": "RAP-TEST-001",
    "ordered_at": "2026-11-24T20:15:00Z",
    "promo_discount": 17.90,
    "items": [{ "sku": "BUR-002", "quantity": 2, "unit_price": 179.00 }]
  }'
```

La respuesta incluye `net_profit_real` ya calculado por el trigger.

### 2.1 Sincronización con Rappi, DiDi Food y Uber Eats

La Edge Function `sync-platform-orders` consulta pedidos de cada tienda activa
(`platform_configs` con `external_store_id`) y los envía a `ingest-delivery-order`.
Una plataforma se omite si no tiene credenciales. Variables de entorno (secretos
de la función, no en el código):

```bash
supabase secrets set RAPPI_CLIENT_ID=... RAPPI_CLIENT_SECRET=...
supabase secrets set DIDI_CLIENT_ID=...  DIDI_CLIENT_SECRET=...
supabase secrets set UBER_EATS_CLIENT_ID=... UBER_EATS_CLIENT_SECRET=...
supabase functions deploy sync-platform-orders
```

> Pendiente: los endpoints y el mapeo de campos de cada plataforma se confirman
> con su documentación de socio (`adapters.ts`). Hasta entonces, la función
> reporta esas plataformas como `skipped`.

### 2.2 Repartidores propios (sin comisión de plataforma)

El restaurante da de alta choferes con nombre y teléfono (pestaña **Repartidores**)
y envía pedidos a reparto. Cada chofer tiene un enlace con su token
(`?driver=<token>`, botón de copiar) y lo usa para aceptar entregas y marcarlas
como recogidas y entregadas, sin cuenta. Las funciones RPC `driver_deliveries`,
`driver_accept_delivery` y `driver_update_delivery` validan el token en el servidor.

> Pendiente: el envío de enlaces al chofer se hace manualmente (copiar y pegar).

Zonas de envío: la pestaña **Zonas** guarda la ubicación del restaurante y las zonas
por kilómetros con su costo. Al crear un reparto se captura la ubicación del cliente
(latitud, longitud); el trigger `tg_deliveries_quote` calcula la distancia con
Haversine, asigna el costo de la zona y rechaza entregas fuera de zona.

### 3. App Flutter

```bash
cd app
flutter create . --project-name delivery_profit --platforms web,ios,android
flutter pub get
flutter run -d chrome \
  --dart-define=SUPABASE_URL=http://127.0.0.1:54321 \
  --dart-define=SUPABASE_ANON_KEY=<anon-key de `supabase status`>
```

> `flutter create .` solo genera las carpetas de plataforma (web/, ios/,
> android/); no sobrescribe `lib/` ni `pubspec.yaml` existentes.

## Dashboard

- **KPIs:** Ventas Brutas · Comisiones + Promos (incluye reembolsos) ·
  Costo de Insumos · **Utilidad Neta Real** (con margen %).
- **Comparativa por plataforma:** barras de ventas vs. utilidad para DiDi,
  Rappi y Uber Eats.
- **Tendencia diaria:** línea de utilidad neta por día (RPC también disponible
  por hora pico: `profit_by_hour`).
- **Margen por platillo:** prorratea comisiones/promos/reembolsos por el
  ingreso de cada ítem para detectar productos poco rentables.
- **Filtros:** sucursal, plataformas y rango de fechas.
- **CRUD:** platillos con costo de receta y configuración de comisiones.
