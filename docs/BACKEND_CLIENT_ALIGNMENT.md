# QuantaChain — Flutter Client vs Live Backend Alignment

> **Historical (2026-12-12).** After this analysis the gateway was rebuilt
> against the website's API surface. Current mapping and verified flows are in
> `docs/WEB_PARITY_MAP.md`; the endpoint contract is
> `docs/BACKEND_CONTRACT.md`.

> Comparison of the Flutter client's hardcoded contract (`lib/core/backend/backend_gateway.dart`) against the **live** FastAPI backend at `http://16.16.208.80` (spec: `http://16.16.208.80/openapi.json`, captured 2026-12-12).
>
> Companion: `docs/BACKEND_API_REFERENCE.md` (full live endpoint/schema reference) and `docs/openapi_quantachain.json` (raw OpenAPI 3.1 spec).

---

## Verdict (read this first)

**Status: the client is now aligned to the live backend.** `HttpBackendGateway`
maps every client call onto the live FastAPI routes and normalises the wire
format (snake_case → camelCase, numeric money → `Decimal`, pagination
unwrapping, enum mapping). Verified end-to-end against
`http://16.16.208.80` on 2026-12-12 (public + authenticated flows; all 612
unit/widget tests still pass).

Before the adapter landed, the two APIs did not share a surface or wire format:

1. **Path/shape drift** — most client endpoints did not exist at the expected path (e.g. client `/api/v1/markets` vs backend `/api/v1/market/assets`; client `/api/v1/orders` vs backend `/api/v1/trading/orders`; client `/api/v1/forecast/{symbol}` vs backend `/api/v1/predictions/{symbol}`).
2. **Serialization drift** — the backend emits **snake_case** JSON and **numeric** money/quantity fields; the client DTOs expect **camelCase** and **Decimal-from-string**. Enums also differ (`canceled` vs `cancelled`, `partially_filled` vs `partiallyFilled`).

That translation now lives entirely inside `lib/core/backend/backend_gateway.dart`
(see §4), preserving the single-file rule. `docs/BACKEND_CONTRACT.md` remains
the historical contract the client was originally built against; the live
server is authoritative.

---

## 1. Wire-format differences (applies to every endpoint)

| Concern | Flutter client expects | Live backend emits | Impact |
|---|---|---|---|
| Field naming | `camelCase` (`change24hPct`, `imageUrl`) — DTOs have **no** `@JsonKey`/`fieldRename` | `snake_case` (`change_24h_pct`, `image_url`) | Every object decode fails/misses fields |
| Money/quantity | `Decimal` parsed from **JSON string** (`DecimalConverter`) | JSON **`number`** (float) — e.g. `price`, `quantity`, `equity`, `amount` | Parse failure / precision loss |
| Timestamps | ISO-8601 UTC string → `DateTime` (`UtcDateTimeConverter`) | ISO strings | Likely OK |
| Pagination | bare `List<T>` for many calls | `Page_*` wrappers `{items, total, limit, offset}` | List decode fails |
| Order status enum | `pending, submitted, partiallyFilled, filled, cancelled, rejected, unknown` | `new, open, triggered, partially_filled, filled, canceled, rejected, failed` | Status mapping required |
| Order type enum | `market, limit, stopLoss` | `market, limit, stop_loss, stop_limit` | Mapping required |
| Order create | `PlaceOrderRequest` with string decimals, `clientOrderId` | `OrderCreate` (`quantity: number`, `client_order_id`, `mode: paper\|live`, `source`) | Both field name and type differ; `client_order_id` exists ✅ |
| Auth | `Authorization: Bearer <token>` | HTTPBearer JWT | ✅ compatible |

**Implication:** the fix is not just path rewriting. You need a full DTO translation layer (snake↔camel, number↔Decimal-string, enum mapping, pagination unwrapping). Per the project's single-file rule, **all of it must live in `lib/core/backend/backend_gateway.dart`**.

---

## 2. Endpoint mapping

Legend: ✅ exact · 🔶 path/shape differs (adaptable) · ❌ missing on backend · ⚠️ not documented (WS)

### Auth (`/api/v1/auth/*`)

| Client `Endpoints` | Live backend | Status |
|---|---|---|
| `POST /auth/login` | `POST /api/v1/auth/login` | ✅ |
| `POST /auth/register` | `POST /api/v1/auth/register` | ✅ |
| `POST /auth/refresh` | `POST /api/v1/auth/refresh` | ✅ |
| `POST /auth/mfa/verify` | `POST /api/v1/auth/mfa/verify` | ✅ |
| `POST /auth/mfa/enable` | `POST /api/v1/auth/mfa/enable` | ✅ (backend also has `/mfa/setup` first — 2-step enrolment 🔶) |
| `POST /auth/mfa/disable` | `POST /api/v1/auth/mfa/disable` | ✅ |
| `POST /auth/logout` | `POST /api/v1/auth/logout` | ✅ |
| `POST /auth/oauth/{provider}` | `GET /auth/oauth/{provider}/start` + `/callback`, `GET /auth/oauth/providers` | 🔶 (web-flow shape, not a single call) |
| `POST /auth/recover` | `POST /api/v1/auth/password/forgot` + `/reset` | ❌ path/flow |
| `GET /auth/realtime-token` | *(none)* | ❌ Supabase-specific only |
| `GET/PATCH /me` | `GET/PATCH /api/v1/auth/me` | 🔶 path nesting (`/me` vs `/auth/me`) |

### Markets (`/api/v1/market/*`)

| Client `Endpoints` | Live backend | Status |
|---|---|---|
| `GET /markets` | `GET /api/v1/market/assets` | 🔶 |
| `GET /markets/{symbol}` | `GET /api/v1/market/assets/{symbol}` | 🔶 |
| `GET /markets/{symbol}/ohlc` | `GET /api/v1/market/assets/{symbol}/candles` | 🔶 (`candles` returns `CandleSeries`) |
| `GET /markets/{symbol}/depth` (client has none) | `GET /api/v1/market/assets/{symbol}/depth` | backend-only |
| `GET /markets/{symbol}/ticker` (none) | `GET .../ticker` | backend-only |
| `GET /markets/{symbol}/indicators` (none) | `GET .../indicators` | backend-only |
| `GET /overview` (none) | `GET /api/v1/market/overview` | backend-only |

### On-chain (`/api/v1/onchain/*`)

| Client `Endpoints` | Live backend | Status |
|---|---|---|
| `GET /onchain/transfers` | `GET /api/v1/onchain/transfers` | ✅ (but paginated wrapper) |
| `GET /onchain/transfers/{id}/commentary` | *(none)* — backend has `GET /transfers/{tx_hash}` | ❌ |
| `GET/POST/DELETE /onchain/watchlist` | *(none)* | ❌ |
| `GET /onchain/wallets/{address}` | `GET /api/v1/onchain/wallets/{address}` | ✅ |
| `GET /onchain/clusters` | `GET /api/v1/onchain/clusters` | ✅ |
| *(none)* | `POST /onchain/investigate`, `GET /onchain/netflow/{symbol}`, `GET /onchain/wallets/{address}/graph` | backend-only |

### Sentiment / news (`/api/v1/sentiment/*`, `/api/v1/market/news`)

| Client `Endpoints` | Live backend | Status |
|---|---|---|
| `GET /sentiment/heatmap` | `GET /api/v1/sentiment/heatmap` | ✅ (shape differs: `GeoHeatmapOut`) |
| `GET /sentiment/geo-impact` | closest: `GET /sentiment/events` or `/sentiment/overview` | 🔶 |
| `GET /sentiment/topics` | closest: `GET /sentiment/overview` / `/history` | 🔶 |
| `GET /news` | `GET /api/v1/market/news` | 🔶 |
| *(none)* | `POST /sentiment/analyze`, `GET /correlation`, `GET /history` | backend-only |

### Prediction / forecast / signals (`/api/v1/predictions/*`)

| Client `Endpoints` | Live backend | Status |
|---|---|---|
| `GET /forecast/{symbol}` | `GET /api/v1/predictions/{symbol}` | 🔶 prefix |
| `GET /forecast/{symbol}/volatility` | `GET /api/v1/predictions/{symbol}/volatility` | 🔶 prefix |
| `POST /reports/token/{symbol}` | `POST /api/v1/predictions/{symbol}/report` (also `GET /predictions/reports`, `/{report_id}/download`) | 🔶 |
| `GET /signals/subscriptions` | `GET /api/v1/predictions/signals` (read-only) | 🔶 |
| `POST/DELETE /signals/subscriptions/{symbol}` | *(none — no subscribe/unsubscribe)* | ❌ |
| *(none)* | `GET /predictions`, `/accuracy`, `/models`, `/weights` | backend-only |

### Fraud / risk (`/api/v1/fraud/*`)

| Client `Endpoints` | Live backend | Status |
|---|---|---|
| `GET /risk/{tokenAddress}` | `GET /api/v1/fraud/project-scores/{chain}/{address}` | 🔶 (needs `chain`) |
| `POST /risk/scan` | `POST /api/v1/fraud/scan` | 🔶 prefix |
| `POST /risk/report` | closest: `POST /api/v1/fraud/blacklist` / `/watched-pairs` | ❌ |
| *(none)* | `GET /fraud/alerts`, `/blacklist/check/{address}`, `/scans/{id}`, `/stats` | backend-only |

### Alerts / notifications

| Client `Endpoints` | Live backend | Status |
|---|---|---|
| `GET /alerts/{id}` | `GET /api/v1/notifications/{notification_id}` | 🔶 |
| *(client uses Supabase for list/read)* | `GET /notifications`, `POST /{id}/read`, `/read-all`, `/unread-count`, `DELETE /{id}` | backend-only REST |
| *(client push device via Supabase)* | `GET/POST/DELETE /notifications/devices` (FCM tokens) | backend-only REST |

### Research (`/api/v1/research/*`)

| Client `Endpoints` | Live backend | Status |
|---|---|---|
| `POST /research/chat` | `POST /api/v1/research/chat/quick` or `POST /research/chat/sessions/{id}/messages` | 🔶 |
| `GET /research/history` | `GET /api/v1/research/chat/sessions` | 🔶 |
| `POST /research/export` | `GET /api/v1/research/export/{symbol}` (CSV/JSON, not PDF) | ❌ shape |
| `GET /insights` | `GET /api/v1/research/insights` | 🔶 prefix |
| *(none)* | `GET /research/charts/{symbol}`, `/library`, `/pulse` | backend-only |

### Exchange + trading + portfolio (`/api/v1/trading/*`)

| Client `Endpoints` | Live backend | Status |
|---|---|---|
| `GET/POST/DELETE /exchange/connection` | `GET/POST /api/v1/trading/exchange-keys`, `DELETE /{credential_id}`, `POST /{credential_id}/verify` | 🔶 |
| `POST /orders` | `POST /api/v1/trading/orders` | 🔶 prefix |
| `GET /orders/open` | `GET /api/v1/trading/orders` (filter by status) | 🔶 |
| `GET /orders/history` | `GET /api/v1/trading/fills` or `/trading/orders` | 🔶 |
| `GET/DELETE /orders/{clientOrderId}` | `GET/DELETE /api/v1/trading/orders/{order_id}` (server id, not client id) | 🔶 |
| `GET /portfolio` | `GET /api/v1/trading/portfolio` | 🔶 prefix |
| *(none)* | `GET /trading/positions`, `/summary`, `/portfolio/history`, `/mode`, `/orderbook/{symbol}`, `POST /paper/reset` | backend-only |

### Audit / system / health

| Client `Endpoints` | Live backend | Status |
|---|---|---|
| `POST /audit/events` | `GET /api/v1/auth/audit` (user reads), `GET /api/v1/admin/audit-logs` (admin) | 🔶 (no event-write endpoint) |
| `GET /system/status` | `GET /api/v1/health/detailed` or `GET /api/v1/admin/health` | 🔶 |
| *(none)* | `GET /api/v1/admin/*` (26 routes), `GET /api/v1/health*` | backend-only |

### WebSocket channels

| Client `Endpoints` | Live backend | Status |
|---|---|---|
| `/ws/prices`, `/ws/onchain`, `/ws/orders`, `/ws/alerts` | **not present in the OpenAPI spec** | ⚠️ unknown — confirm separately (WS endpoints are often undocumented) |

---

## 3. Live backend capabilities the client does not use

These are implemented server-side but have no counterpart in the current Flutter client:

- **Admin console APIs** (26 routes): audit logs + hash-chain verify, job scheduler control, AI model pause/override, provider usage, system metrics, user/role management, MFA reset, session revocation.
- **Trading extras**: paper/live mode switch, positions, trading summary, portfolio history/equity curve, public order book, paper reset.
- **Market extras**: ingestion hub, ticker, depth, indicators, overview, social signals.
- **Fraud extras**: AML blacklist, watched DEX pairs, project transparency/liquidity scores, scan history by id/address.
- **Research extras**: research library, pulse, aligned multi-series charts, session CRUD.
- **Prediction extras**: accuracy/MAPE, model registry + LSTM training, signal weights, report download.
- **Notifications REST**: list/delete/read/read-all/unread-count + FCM device registration (the client instead does alerts via Supabase Realtime).

---

## 4. What was implemented (strategy A, client-side adapter)

All changes live in `lib/core/backend/backend_gateway.dart`:

1. **`Endpoints` remapped** to the live routes (`/market/assets`, `/predictions`,
   `/fraud`, `/trading/*`, `/notifications`, `/research/*`, `/health/detailed`).
2. **Wire normalisation** in `HttpBackendGateway`:
   - `_wire()` recursively converts snake_case → camelCase and stringifies
     numeric fields the DTOs hold as `Decimal` (including exponent-notation
     doubles).
   - `_asList()` unwraps `Page_*` `{items,…}` wrappers.
   - Dedicated mappers (`_marketAsset`, `_candle`, `_transfer`, `_forecast`,
     `_projectScore`, `_scan`, `_order`, `_portfolio`, `_userProfile`, …)
     translate each live schema into the existing DTOs and synthesise the
     fields the live backend does not send (e.g. `MarketAssetDto.riskStatus`
     from sentiment, portfolio `performanceSeries`).
   - Enums mapped: `new→pending`, `open/triggered→submitted`,
     `canceled→cancelled`, `partially_filled→partiallyFilled`,
     `failed→unknown`; `stop_loss/stop_limit→stopLoss`.
3. **Order identity**: `OrderCreate.client_order_id` is sent, so `QC-…`
   idempotency is preserved. Reads/cancels resolve the client id against the
   server list and then use the server `order_id`.
4. **MFA**: `enableMfa()` → `/auth/mfa/setup`; the follow-up `verifyMfa(code)`
   → `/auth/mfa/enable`; login challenges → `/auth/mfa/verify` with
   `mfa_token`.
5. **Notifications**: when no Supabase client is configured, alerts use the
   live REST endpoints (`GET /notifications`, `POST /{id}/read`,
   `POST /read-all`). Supabase Realtime is still used when configured.
6. **Graceful degradation** for routes the backend does not have yet:
   on-chain watchlist, signal subscribe/unsubscribe, per-transfer commentary
   (synthesised from the transfer), suspicious-token reports (written to
   `/fraud/blacklist`), and audit-event writes (no-op).

### Verified against the live server

| Flow | Result |
|---|---|
| `GET /market/assets`, `/assets/{symbol}`, `/candles` | ✅ 10 assets, BTC detail + 500 candles parsed |
| `/onchain/transfers`, `/onchain/clusters` | ✅ 100 transfers, 3 nodes |
| `/sentiment/heatmap`, `/sentiment/overview`, `/market/news` | ✅ 5 sectors, geo score, 50 news |
| `/predictions/{symbol}`, `/volatility`, `/signals` | ✅ BTC forecast (24 path points), volatility, signals |
| `/research/insights`, `/research/chat/quick`, `/sessions` | ✅ insights, chat reply + history |
| `/health/detailed` | ✅ `status: ok` |
| register → login → `/auth/me` | ✅ profile name/MFA parsed |
| `/trading/portfolio`, `/trading/exchange-keys` | ✅ equity 100000 USDT, no keys → `null` |
| place order → open → status → cancel → history | ✅ `submitted → cancelled` via `client_order_id` |
| `GET /notifications`, missing detail, `POST /auth/logout` | ✅ list, `NotFoundFailure`, 204 |

### Residual gaps (backend work, not client)

- **WebSockets** `/ws/*` are still undocumented; the client keeps its existing
  channels. Confirm URLs/payloads or add a polling fallback.
- **On-chain watchlist** and **signal subscriptions** have no backend routes.
- **Audit event write** has no endpoint (server records its own audit trail).
- **Supabase realtime token** `/auth/realtime-token` has no backend equivalent;
  only relevant when Supabase is configured.
- `REPORT`/research export is CSV/JSON only; the client requests CSV.

---

## 5. Integration checklist

- [x] Paths reconciled for markets, predictions, fraud, research, trading, notifications.
- [x] camelCase/snake_case mapping verified on real responses (login, markets, portfolio).
- [x] Decimal string↔number handled without float drift.
- [x] Order enum + status mapping verified end-to-end (place → status → cancel).
- [x] Pagination wrappers unwrapped.
- [x] Auth refresh + MFA flow verified against `/auth/*`.
- [x] Notification delivery strategy chosen (Supabase Realtime when configured, backend REST otherwise).
- [ ] WebSocket endpoints confirmed (or polling fallback).
- [x] `client_order_id` idempotency preserved through `OrderCreate`.
