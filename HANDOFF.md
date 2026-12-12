# QuantaChain Mobile — Engineering Handoff

> Living handoff document for anyone (human or AI) picking up this codebase.
> Last synthesized: 2026-12-12 · Web parity rebuild.

---

## 0. Read this first (60 seconds)

**What it is:** the Flutter mobile client for *QuantaChain*, an AI-powered
crypto analytics + paper-trading app (COMSATS University Islamabad Final Year
Project). It is a mobile port of the QuantaChain website
(`reference/quantachain-web/`, Next.js) and talks to the same FastAPI backend.

**The one architectural rule you must never break:**
> All URLs, HTTP, WebSockets and external-interface code live in **exactly one
> file** — `lib/core/backend/backend_gateway.dart`. Nothing outside it may
> import `dio` / `web_socket_channel`, construct a client, or hardcode an
> endpoint. Enforced by `test/core/single_backend_file_test.dart`.

**Other non-negotiables:**
- Money/price/quantity/percent use `Decimal` (`package:decimal`), never `double`.
- All colours come from `context.colors` (`ThemeExtension`); zero raw hex
  outside `lib/core/theme/` (`test/core/theme_tokens_rule_test.dart`).
- Timestamps are UTC; format at the edge.
- No raw exception reaches the UI — everything maps to the sealed `Failure`.
- Paper trading is simulated: show the `SIMULATION MODE` banner, never present
  forecasts/signals as advice, and never auto-resubmit an order with an unknown
  status.
- Market feed is stale after **10 s**; paper orders are blocked when the quote
  is older than **5 s**.

**Current state:** `flutter analyze` → 0 issues. `flutter test` → 43 passing
tests (gateway adapters, single-flight refresh, validators, theme lock, full
sign-in → 5-tab widget flow). Live-verified against the FastAPI server at
`http://16.16.208.80` for the flows listed in `docs/WEB_PARITY_MAP.md`.

---

## 1. Quick start

```bash
flutter pub get
flutter analyze
flutter test

# Real backend (Android emulator reaches the PC at 10.0.2.2):
flutter run \
  --dart-define=API_BASE_URL=http://10.0.2.2:8000 \
  --dart-define=WS_BASE_URL=ws://10.0.2.2:8000

# Mock backend for demos/tests:
flutter run --dart-define=USE_MOCK=true

flutter build apk --release
```

`--dart-define` keys: `API_BASE_URL`, `WS_BASE_URL`, `USE_MOCK`,
`STALE_MARKET_SECONDS`, `STALE_QUOTE_SECONDS`, `APP_MIN_VERSION`,
`ENABLE_REMOTE_PUSH`. Full table in `README.md`.

---

## 2. Tech stack

| Layer | Choice |
|---|---|
| UI | Flutter 3.41, Material 3, custom design system |
| State | Riverpod 2 (`StateNotifier`, `FutureProvider`, `Provider`) |
| Routing | GoRouter 17 (`StatefulShellRoute.indexedStack`) |
| HTTP | Dio 5 (gateway file only) |
| Realtime | web_socket_channel (backend WS + Binance public streams) |
| Money | decimal 3 |
| Storage | shared_preferences (theme), flutter_secure_storage (JWT) |
| Charts | custom `CustomPainter` (candles, lines, donut, sparkline, graph) |
| Fonts | Anybody · Hanken Grotesk · Azeret Mono · Prosto One |
| Misc | intl, url_launcher, share_plus, path_provider, flutter_svg, app_links |

---

## 3. Repository layout

```
lib/
├── main.dart                    # bootstrap: splash, prefs, theme, session restore
├── app.dart                     # MaterialApp.router, themes, theme mode
├── core/
│   ├── backend/backend_gateway.dart   # THE single external-interface file
│   ├── errors/                       # sealed Failure + ErrorMapper
│   ├── logging/                      # AppLogger, FileLogSink, Redactor
│   ├── router/app_router.dart         # routes, auth guard, 5-tab shell
│   ├── theme/                        # AppColors, AppText, AppTheme, spacing
│   ├── utils/                        # formatters, validators, debouncer, share
│   └── widgets/                      # web-parity primitives + charts
├── features/
│   ├── auth/          # secure token storage, controller, sign-in/register/recovery
│   ├── home/          # market pulse, hero pair, price table, news
│   ├── markets/       # chart, order book, tape, indicators, tracked markets
│   ├── trade/         # paper terminal, order form, ledger, unknown-execution
│   ├── onchain/       # lookup, netflow, cluster graph, whale feed
│   ├── sentiment/     # vibe index, history, heatmap, classifier, events, news
│   ├── forecasts/     # volatility, trajectory, matrix, accuracy, signals, reports
│   ├── risk/          # stats, contract scan, project score, alerts, pairs, AML
│   ├── research/      # charts, sessions, assistant, insights, exports
│   ├── settings/      # profile, security, API keys/sessions, alerts/audit
│   ├── alerts/        # notification inbox
│   └── more/          # module index, theme, sign out
└── l10n/              # empty (English only; ARB extraction is a known gap)
reference/              # read-only website clone (gitignored)
docs/                   # parity map, backend contract/reference, dev log
test/                   # unit, adapter, validator, theme, widget-flow tests
```

---

## 4. The backend gateway

Sections inside `lib/core/backend/backend_gateway.dart`:

1. `BackendConfig` — `--dart-define` values, timeouts, 10 s/5 s thresholds,
   Binance REST/WS bases, `enableRemotePush = false`.
2. `Endpoints` — every REST path (auth, market, onchain, sentiment,
   predictions, fraud, research, trading, notifications) and `/ws/onchain`.
3. DTOs — hand-written immutable classes with `fromJson`, money as `Decimal`,
   UTC `DateTime`.
4. `BackendGateway` interface + `Result<T, Failure>` + `Page<T>`.
5. `BinanceMarketData` — public REST/WS market data (tickers, klines, depth,
   trades) with reconnect/backoff.
6. `HttpBackendGateway` — Dio, bearer auth, single-flight refresh on 401,
   error-body parsing, `/ws/onchain` socket with status stream.
7. `MockBackendGateway` — deterministic demo data for every method.
8. Riverpod providers (`backendGatewayProvider`, `unreadNotificationsProvider`).

Adding an endpoint: add it to `Endpoints`, the interface, both gateways and the
DTO section, then update `docs/BACKEND_CONTRACT.md`.

---

## 5. Routing

GoRouter with a `StatefulShellRoute.indexedStack`.

- 5 tabs: `/` Home · `/markets` · `/trade` · `/research` · `/more`.
- Full-screen: `/onchain`, `/sentiment`, `/forecasts`, `/risk`, `/settings`,
  `/alerts`.
- Auth: `/auth/login`, `/auth/register`, `/auth/forgot-password`,
  `/auth/reset?token=`.
- Redirect guard: signed-out users go to `/auth/login` (except auth routes);
  signed-in users leave auth routes for Home.

---

## 6. Theme

- `AppColors` is a `ThemeExtension`; dark values are copied from the website's
  `globals.css`, light values are the app's original palette (do not change).
- `AppGradients` / `AppShadows` hold the website's dark material treatment;
  light mode is flat.
- `AppText` uses `FontVariation` for the variable fonts.
- Default theme mode is **Dark**; System/Light/Dark are selectable from More
  and Settings.

---

## 7. Testing

- `test/core/backend_gateway_test.dart` — DTO adapters, pagination, order body,
  error mapping, single-flight refresh.
- `test/core/validators_test.dart` — paper-order validation, gaps, expiry,
  staleness, address/hash helpers.
- `test/core/theme_tokens_test.dart` — light palette lock, dark website
  palette, WCAG AA contrast.
- `test/features/app_flow_test.dart` — sign in → Home → all five tabs on the
  mock gateway.
- `test/widget_test.dart` — boots to Sign in when signed out.
- Guard tests: `single_backend_file_test.dart`, `theme_tokens_rule_test.dart`.

Goldens for the new screens are not yet regenerated (known gap).

---

## 8. Known gaps

1. **Push notifications** are limited to the backend inbox; background push
   needs backend device registration (see `docs/BACKEND_CHANGES_NEEDED.md`).
2. **Mobile OAuth** needs a mobile redirect URI registered by the backend.
3. **WebSockets** (Binance streams, `/ws/onchain`) are implemented but not
   live-verified; frame schemas are undocumented.
4. **X-L10N** ARB extraction is still deferred (English inline strings).
5. **Goldens** for web-parity screens are pending.
6. Several settings/risk/research actions are implemented but not exercised
   against the live backend (see the last column of `docs/WEB_PARITY_MAP.md`).
7. No iOS device verification; Android is primary.

---

## 9. Documentation index

| Doc | What it is |
|---|---|
| `README.md` | Run commands, dart-defines, mock mode |
| `reference/quantachain-web/` | Read-only website clone (source of truth) |
| `docs/WEB_PARITY_MAP.md` | Website feature → Flutter screen → status |
| `docs/BACKEND_CONTRACT.md` | Endpoints the app uses |
| `docs/BACKEND_API_REFERENCE.md` | Full live FastAPI reference (generated) |
| `docs/openapi_quantachain.json` | Raw OpenAPI spec |
| `docs/BACKEND_CHANGES_NEEDED.md` | Backend work the client cannot do |
| `docs/DEV_LOG.md` | Append-only work log |
| `CHANGELOG.md` | Release notes |
