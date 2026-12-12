# QuantaChain Mobile: Web Parity Update Prompt for Antigravity

> **How to use this prompt**
> 1. Open the existing Flutter project `D:\University\fyp\development\quantachain` in Antigravity.
> 2. Save this file as `quantachain/docs/PROMPT_WEB_PARITY.md`. Keep the older `docs/PROMPT.md` for history.
> 3. In the Agent panel, choose **Planning mode** and write: *"Read docs/PROMPT_WEB_PARITY.md and follow it phase by phase."*
> 4. Approve the plan artifact. Review the screenshots after each phase before you let it continue.
> 5. Start the backend (`quantachain-backend`, FastAPI) on your PC first, so the agent can test against real endpoints.

---

## 0. Goal in one paragraph

The QuantaChain website (`https://github.com/m-usman-k/quantachain-web`, Next.js) is now the **source of truth** for features, screens, data and API calls. Update the **existing** Flutter app so that it has the **same functionality** as the website, talks to the **same FastAPI backend with the same endpoints**, and uses the website's **dark theme**. The **light theme stays exactly as it is in the app today.** When you finish, every screen in the app must load real data from the backend. No screen may depend on mock data when `useMock = false`.

---

## 1. Hard rules (read first, never break them)

1. **Do not change the website repo.** Clone it into `quantachain/reference/quantachain-web/` as a **read-only reference**. Add `reference/` to `.gitignore`. Never edit, commit, push, open a PR, or run `npm install` inside it. You only read its files.
   ```
   git clone --depth 1 https://github.com/m-usman-k/quantachain-web.git reference/quantachain-web
   ```
2. **Update the existing Flutter project in place.** Do not run `flutter create`. Do not delete the project. Keep the folder structure (`lib/core/...`, `lib/features/...`), the package name, the bundle id `com.quantachain.app`, the app icon, the splash, the logs and the CHANGELOG.
3. **Update, do not rebuild.** Reuse the existing screens, widgets, router, repositories and `backend_gateway.dart`. Change what is needed. Delete a file only when the website has no matching feature, and log why in `DEV_LOG.md`.
4. **Light theme: no change.** Do not touch any light colour token, including the light background `#F4F7F5`. The light splash also stays the same.
5. **Dark theme: copy it from the website** (§3). Every dark token comes from `reference/quantachain-web/src/app/globals.css` (`:root, [data-theme="dark"]` block).
6. **Admin console is out of scope.** The website's `/admin/*` pages (system health, jobs, models, users, audit logs, sources) are not built in the app. An admin who signs in gets the normal app plus a banner: "Admin tools are available on the web dashboard."
7. **No secrets in the repo.** URLs come from `--dart-define`. Tokens go in `flutter_secure_storage` only.
8. **Keep the single gateway rule.** All network code (backend REST, backend WebSocket, Binance public market data) lives in `lib/core/backend/backend_gateway.dart` (DTOs may go in `part` files). No other file may contain a URL, an endpoint path or a `Dio` / `WebSocketChannel` construction.
9. Log every step in `docs/DEV_LOG.md` and every user-visible change in `CHANGELOG.md`, as the old prompt describes.

---

## 2. Read the website before you write code

Study these files in `reference/quantachain-web/` first. Write a short summary of each into `docs/WEB_PARITY_MAP.md` (§9) before Phase 2.

| Website file | What to take from it |
|---|---|
| `README.md`, `docs/ARCHITECTURE.md` | Module list, rules (honest data states, freshness, simulation clarity, accessibility) |
| `src/app/globals.css` | Dark theme tokens, gradients, radii, shadows, button / card / input / pill styles |
| `src/app/layout.tsx` | Fonts: Anybody (headings), Hanken Grotesk (body), Azeret Mono (numbers, kickers), Prosto One (logo) |
| `src/lib/config.ts`, `.env.example` | Base URLs and stale thresholds |
| `src/lib/api-client.ts` | Bearer auth, single-flight refresh on 401, error body shape `{ "error": { code, message, details, request_id } }` or `{ "detail": ... }`, `Page<T>` shape |
| `src/lib/auth-context.tsx` | `UserPublic`, `TokenPair`, `AuthResponse` (with `mfa_required` + `mfa_token`), `UserPreferences`, logout body |
| `src/lib/ws-client.ts` | Backend WebSocket: `?token=` auth, backoff 1 s → 15 s, statuses `connecting / live / degraded / disconnected` |
| `src/lib/binance.ts` | Live tickers, klines, depth and trades from Binance **public** market data (no keys), REST and WS base URLs with fallback |
| `src/lib/format.ts`, `src/lib/validators.ts` | Number, currency, percent, UTC date formatting, stale checks, address checks, paper order validation, candle gap detection, forecast expiry |
| `src/components/ui/Primitives.tsx` | `Card`, `Badge` (tones), `StatusPill`, `DataState` (7 states), `ConfirmDialog`, `SimulationBanner`, `DisclaimerFooter` |
| `src/components/layout/AppShell.tsx` | Navigation items, profile menu, theme toggle |
| `src/modules/*/api.ts` | **Every endpoint, request body and response type.** These are the DTOs you must match. |
| `src/app/**/page.tsx` | Every screen: sections, copy, empty / error states, disclaimers, user flows |

If anything in this prompt disagrees with the website code, **the website code wins**. Log the difference in `DEV_LOG.md`.

---

## 3. Dark theme (copy from the website)

Replace only the dark `AppColors` values. Keep the token names the app already uses, and add new tokens where the website has more. Widgets keep reading colours through `context.colors`.

### 3.1 Dark colour tokens

| App token | Website variable | Hex |
|---|---|---|
| `bg` (scaffold) | `--bg-canvas` | `#0B0D10` |
| `rail` (bottom nav, app bar) | `--bg-rail` | `#090B0E` |
| `surface` (cards) | `--bg-surface` | `#12151A` |
| `surfaceAlt` / `elevated` | `--bg-elevated` | `#191D24` |
| `hover` / pressed | `--bg-hover` | `#222731` |
| `border` | `--border-subtle` | `#232933` |
| `borderStrong` (inputs, secondary buttons) | `--border-strong` | `#353D4B` |
| `gridLine` (charts) | `--border-subtle` | `#232933` |
| `textPrimary` | `--text-primary` | `#F1F5F9` |
| `textSecondary` | `--text-secondary` | `#CBD5E1` |
| `textMuted` | `--text-muted` | `#8B95A7` |
| `primary` | `--accent-primary` | `#10B981` |
| `primaryPressed` | `--accent-hover` | `#059669` |
| `onPrimary` | `--accent-on-primary` | `#06140E` |
| `accentSoft` (selected chips, tinted backgrounds) | `--accent-soft` | `#10B981` at 13% |
| `accentText` (links, active tab text, positive values) | `--accent-text` | `#34D399` |
| `positive` | `--accent-text` | `#34D399` |
| `negative` / `danger` | `--danger` | `#F87171` |
| `dangerSoft` | `--danger-soft` | `#F87171` at 13% |
| `warning` | `--warning` | `#FBBF24` |
| `warningSoft` | `--warning-soft` | `#FBBF24` at 13% |
| `info` | `--info` | `#38BDF8` |
| `infoSoft` | `--info-soft` | `#38BDF8` at 13% |
| `disabledBg` | `--bg-elevated` at 60% | |
| `disabledText` | `--text-muted` at 70% | |

### 3.2 Dark gradients, shadows and shape

- **Page background:** `LinearGradient` at 155° from `#0F1217` to `#0A0C0F` (stop 0.65). Apply it behind the scaffold in dark mode only.
- **Card surface:** gradient 150° `#161A21` → `#111419`, 1 px `border`, **radius 22**, shadow `elevation-1` (`0 2 5 rgba(0,0,0,.22)` + `0 8 20 rgba(0,0,0,.16)`), plus a 1 px inner highlight `rgba(255,255,255,.055)`.
- **Raised surface** (pressed card, selected row): gradient 150° `#1E232C` → `#171B22`.
- **Primary button:** gradient 155° `#22C55E` → `#10B981`, text `onPrimary`, **radius 12**, weight 600. Pressed: `#34D399` → `#059669` plus a 4 px glow `rgba(16,185,129,.16)`.
- **Secondary button:** card gradient, 1 px `borderStrong`, radius 12. Pressed: border `primary`, text `accentText`.
- **Input:** gradient 155° `#0E1116` → `#12161C`, 1 px `borderStrong`, radius 12. Focused: border `primary` plus a 4 px glow.
- **Pill / badge:** fully rounded, Azeret Mono, `xxSoft` background with the matching tone text.
- **Kicker label** (small caps above section titles): Azeret Mono, 10 px, letter spacing 0.12 em, uppercase, `textMuted`.
- **Price flash:** when a live price goes up, flash the row background with `rgba(52,211,153,.25)` fading out in 400 ms. When it goes down, use `rgba(242,109,125,.25)`.
- Motion: 180 ms ease for colour and elevation changes.
- Skip the website's noise texture overlay. It costs performance and adds little on a phone.

### 3.3 Fonts (both themes)

Bundle these from Google Fonts in `assets/fonts/` and register them in `pubspec.yaml` (do not use the `google_fonts` runtime download):

| Role | Font | Weights | Use |
|---|---|---|---|
| Heading | Anybody | 500, 600, 700, 800 | Screen titles, card titles, letter spacing −0.035 em |
| Body | Hanken Grotesk | 400, 500, 600, 700 | Body text, buttons, inputs |
| Mono | Azeret Mono | 400, 500, 600 | Prices, numbers, tables, kickers, pills, with tabular figures |
| Logo | Prosto One | 400 | The "QuantaChain" wordmark |

Fonts are shared by both themes. Changing the font family is not a light colour change, so it is allowed. Do not change any light colour while doing it.

### 3.4 Light theme

Keep the current light `AppColors` values exactly. Only add the new token names from §3.1 to the light theme, using the closest existing light colour (for example `rail` = current light `surface`, `accentText` = current light `primary`, `info` = `#0F766E`). Light mode uses flat colours, not gradients, as it does today. Write a golden test that fails if any existing light token value changes.

### 3.5 Theme switching

The website stores `dark` or `light` (default `dark`). The app keeps **System / Dark / Light**, but change the **default to Dark** to match the website. Keep the no-flash startup behaviour.

---

## 4. Backend connection

### 4.1 Configuration (`BackendConfig` in `backend_gateway.dart`)

| Setting | Value | Source |
|---|---|---|
| `apiBaseUrl` | `http://10.0.2.2:8000/api/v1` (Android emulator to PC localhost) | `--dart-define=API_BASE_URL` |
| `wsBaseUrl` | `ws://10.0.2.2:8000` | `--dart-define=WS_BASE_URL` |
| `binanceRestBases` | `https://data-api.binance.vision/api/v3`, then `https://api.binance.com/api/v3` | constant (from `binance.ts`) |
| `binanceWsBases` | `wss://data-stream.binance.vision`, then `wss://stream.binance.com:9443` | constant |
| `staleMarketSeconds` | `10` | `--dart-define=STALE_MARKET_SECONDS` |
| `staleQuoteSeconds` | `5` | `--dart-define=STALE_QUOTE_SECONDS` |
| `useMock` | **`false`** by default now | `--dart-define=USE_MOCK` |

- Remove the old `staleThresholdMs = 2000`. Use the website's two thresholds: a market feed is **stale after 10 s** without a valid event. A paper order is **blocked when the quote is older than 5 s**.
- For a real phone on the same Wi-Fi, the developer passes the PC's LAN IP, for example `--dart-define=API_BASE_URL=http://192.168.1.20:8000/api/v1`. Document this in `README.md`.
- Allow cleartext HTTP **in debug builds only**: `android/app/src/debug/AndroidManifest.xml` with `android:usesCleartextTraffic="true"`, and an iOS `NSAppTransportSecurity` exception for local networking in debug. Release builds stay HTTPS only.
- Add a `.vscode/launch.json` (or a `run_dev.ps1` script) with the dart-defines for emulator and real device.

### 4.2 HTTP client rules (copy `api-client.ts`)

- Header `Authorization: Bearer <access_token>` on every request except auth calls marked `skipAuth`.
- On **401**: run a **single-flight** refresh with `POST /auth/refresh` body `{ "refresh_token": "..." }`. It returns `{ access_token, refresh_token }`. Save both, retry the failed request **once**. If refresh fails, clear tokens, fire a `sessionExpired` event, and send the user to Sign in while keeping the intended route.
- Error parsing: if the body has `error`, map `error.code`, `error.message`, `error.details`, `error.request_id`. Otherwise use `detail` (string or validation list). Network failure maps to `NetworkFailure` (`NETWORK_OFFLINE`). Map status codes to the existing sealed `Failure` classes (401, 403, 404, 409, 422 with field errors, 429 with `Retry-After`, 5xx).
- `204` returns `null`. Non-JSON responses (CSV, JSON export, PDF) return raw text or bytes.
- Pagination: `Page<T>` = `{ items, total, limit, offset, has_more? }`. Lists use infinite scroll with `limit` and `offset`.
- Use `decimal` for money and quantity in the app. The backend sends JSON numbers, so parse them with `Decimal.parse(value.toString())` in the DTO converters.

### 4.3 WebSockets

- **Backend:** `/ws/onchain` (live whale transfers). Add `?token=<access_token>` when the stream needs auth (copy `ws-client.ts`). Reconnect with backoff 1 s, 2 s, 4 s ... max 15 s. Expose status `connecting / live / degraded / disconnected`.
- **Binance public streams** (as the website does, no API keys): `/ws/<pair>@kline_<interval>`, `/ws/<pair>@depth<levels>@100ms`, `/ws/<pair>@aggTrade`, and the live ticker stream used by `useBinanceTickers`. Pairs are `<SYMBOL>USDT` lowercase. Try the first base URL, then fall back to the second. Read `binance.ts` and copy the exact stream names, parsing, fallback order and symbol list (`DEFAULT_BINANCE_SYMBOLS`, `BINANCE_NAMES`, `CANONICAL_SYMBOL_RANK`).
- This replaces the old rule "never call Binance from the app". The website reads Binance public market data directly, so the app does the same. All other providers (CoinGecko, news, OpenAI, Etherscan) are still reached only through the backend.
- Throttle UI updates from ticks to at most once every 250 ms. Stop streams when their screen is not visible, and when the app goes to the background.

### 4.4 Endpoint list (the app must call all of these)

Base path is `/api/v1`. Copy the exact request and response types from `reference/quantachain-web/src/modules/<module>/api.ts` into `freezed` DTOs. Field names stay `snake_case` on the wire (`@JsonKey`).

**Auth and account** (`modules/auth/api.ts`, `lib/auth-context.tsx`)
| Method | Path | Used by |
|---|---|---|
| POST | `/auth/register` `{ email, password, full_name? }` | Register |
| POST | `/auth/login` `{ email, password }` → `AuthResponse` | Sign in |
| POST | `/auth/mfa/verify` `{ mfa_token, code }` | Verify identity |
| GET | `/auth/oauth/{google\|github}/start` → `{ authorization_url, state }` | OAuth (§6.1) |
| GET | `/auth/oauth/{provider}/callback?code=&state=` → `AuthResponse` | OAuth (§6.1) |
| POST | `/auth/refresh` | Token refresh |
| POST | `/auth/logout` `{ refresh_token, all_devices }` | Sign out / sign out everywhere |
| POST | `/auth/password/forgot` `{ email }` | Account recovery |
| POST | `/auth/password/reset` `{ token, new_password }` | Reset password (deep link) |
| PUT | `/auth/password` `{ current_password, new_password }` | Settings |
| GET / PATCH / DELETE | `/auth/me` | Profile, preferences, delete account |
| POST | `/auth/mfa/setup` → `{ secret, otpauth_uri, issuer }` | Settings, enable MFA |
| POST | `/auth/mfa/enable` `{ code }` → recovery codes | Settings |
| POST | `/auth/mfa/disable` `{ code? , password? }` | Settings |
| POST | `/auth/mfa/recovery-codes` `{ code }` | Settings |
| GET / DELETE | `/auth/sessions`, `/auth/sessions/{id}` | Settings, active sessions |
| GET / POST / DELETE | `/auth/api-keys`, `/auth/api-keys/{id}` | Settings, API keys |
| GET | `/auth/audit?limit=&offset=` | Settings, personal audit trail |

**Market** (`modules/market/api.ts`)
| GET | `/market/overview?limit=` (pulse, assets, global sentiment) |
|---|---|
| GET | `/market/assets?tab=hot\|gainers\|losers\|volume\|new\|market_cap&limit=` |
| GET | `/market/assets/{symbol}/candles?interval=&limit=` |
| GET | `/market/assets/{symbol}/indicators?interval=` |
| GET | `/market/assets/{symbol}/depth?limit=` |
| GET | `/market/news?symbol=&limit=&offset=` |
| GET | `/market/social?symbol=&limit=&offset=` |

Also check `src/app/markets/page.tsx` for the asset detail call (`/market/assets/{symbol}`).

**On-chain** (`modules/onchain/api.ts`)
| GET | `/onchain/transfers?symbol=&min_usd=&limit=&offset=` |
|---|---|
| GET | `/onchain/transfers/{txHash}` |
| GET | `/onchain/wallets/{address}` and `/onchain/wallets/{address}/graph` |
| GET | `/onchain/clusters?limit=` |
| GET | `/onchain/netflow/{symbol}` |
| WS | `/ws/onchain` |

**Sentiment** (`modules/sentiment/api.ts`)
| GET | `/sentiment/overview`, `/sentiment/history?symbol=&limit=`, `/sentiment/heatmap`, `/sentiment/events?limit=&offset=`, `/sentiment/correlation?symbol=` |
|---|---|
| POST | `/sentiment/analyze` `{ text, symbol? }` |

**Predictions** (`modules/prediction/api.ts`)
| GET | `/predictions`, `/predictions/{symbol}`, `/predictions/{symbol}/history?horizon=`, `/predictions/{symbol}/volatility`, `/predictions/signals?symbol=&limit=`, `/predictions/accuracy?symbol=`, `/predictions/reports?limit=&offset=` |
|---|---|
| POST | `/predictions/{symbol}/report` (PDF report) |

`/predictions/weights` (PUT) and `/predictions/refresh` are admin controls. Read `forecasts/page.tsx`: if the page shows them to normal users, show them read-only. Otherwise skip them.

**Risk and fraud** (`modules/fraud/api.ts`)
| GET | `/fraud/stats`, `/fraud/project-scores/{chain}/{address}`, `/fraud/alerts?limit=&offset=`, `/fraud/watched-pairs`, `/fraud/blacklist`, `/fraud/blacklist/check/{address}` |
|---|---|
| POST | `/fraud/scan` `{ chain, address }` or `{ chain, source_code, contract_name? }` |
| POST | `/fraud/alerts/{id}/acknowledge` `{ note }` |
| POST / DELETE | `/fraud/watched-pairs`, `/fraud/watched-pairs/{id}` |

Blacklist **add / remove** are admin actions. Normal users only check an address.

**Research** (`modules/research/api.ts`)
| GET | `/research/charts/{symbol}?metrics=price,sentiment,whale`, `/research/library`, `/research/insights`, `/research/export/{symbol}?format=csv\|json` |
|---|---|
| GET / POST / DELETE | `/research/chat/sessions`, `/research/chat/sessions/{id}` |
| POST | `/research/chat/sessions/{id}/messages` `{ content }`, `/research/chat/quick` `{ content }` |

**Trading (paper)** (`modules/trading/api.ts`)
| GET | `/trading/mode`, `/trading/portfolio?mode=paper`, `/trading/portfolio/history?mode=paper`, `/trading/orders?limit=&offset=`, `/trading/fills?limit=&offset=` |
|---|---|
| POST | `/trading/orders` `{ symbol, side, type: market\|limit\|stop_loss, quantity, price?, stop_price?, mode: "paper", client_order_id }` |
| DELETE | `/trading/orders/{orderId}` |
| POST | `/trading/paper/reset` |

**Notifications** (`modules/notifications/api.ts`)
| GET | `/notifications?limit=&offset=&unread_only=`, `/notifications/unread-count` |
|---|---|
| POST | `/notifications/{id}/read`, `/notifications/read-all` |

Write every endpoint into `docs/BACKEND_CONTRACT.md` (method, path, request, response, auth, used by which screen). Replace the old contract, which listed paths the backend does not have (for example `/me`, `/forecast/*`, `/risk/*`, `/orders/*`, `/exchange/connection`, `/auth/realtime-token`). Remove those calls from the gateway.

---

## 5. Screen map: website page → Flutter screen

Every website page becomes one or more mobile screens. Keep each website section, its copy, its disclaimers and its data states. Change the layout from wide multi-column grids to one scrollable column of cards, with horizontal chip filters and tab bars where the website uses side-by-side panels.

### 5.1 Navigation

Website nav: Home, Markets, Trade, On-chain, News (sentiment), Forecasts, Risk, Research, plus Settings and a theme toggle in the profile menu.

Mobile bottom nav (5 items): **Home · Markets · Trade · Research · More**.
- **More** opens a list: On-chain, Sentiment & News, Forecasts, Risk, Alerts (with unread badge), Settings, Theme switch, Sign out.
- App bar on top-level screens: QuantaChain logo (Prosto One wordmark), a bell icon with the unread count from `/notifications/unread-count` (poll every 60 s and on app resume), and the profile avatar.
- Detail screens highlight their parent tab.
- Keep the old rules: no bottom nav on auth screens and full-screen flows, and bottom padding so the last button is never hidden.

### 5.2 Screens

| Website page | Flutter screen(s) | Must include |
|---|---|---|
| `/auth/login` | Sign in | Email + password, Google, GitHub, links to Register and Forgot password. `mfa_required` → Verify identity with `mfa_token`. |
| `/auth/register` | Register | Same fields and validation as the web page. |
| `/auth/forgot-password` | Account recovery + Reset password | Request link. Reset with token (deep link `quantachain://auth/reset?token=`). |
| `/auth/oauth/[provider]/callback` | OAuth handling (no visible page) | §6.1 |
| `/` (home) | Home | Market Pulse (fear & greed, total market cap, volume, BTC / ETH dominance), live tickers from Binance with a "Binance WS" live dot, focus assets, global sentiment, latest market news. |
| `/markets` | Markets list + Asset details | Tabs hot / gainers / losers / volume / new / market cap, search, live prices. Detail: candles (intervals as on web), volume, order book depth, recent trades, technical indicators (SMA, EMA, RSI, MACD, Bollinger, ATR) with signal summary and reasons, sentiment badge, news for the symbol. Stale badge after 10 s. |
| `/trading` | Trade, Review & confirm sheet, Portfolio, Orders, Fills, Equity history | **Persistent "SIMULATION MODE" banner.** Market / Limit / Stop-loss, buy / sell, live order book and trade tape, quote age check (block when older than 5 s), validation copied from `validatePaperOrder`, `client_order_id` idempotency key, confirm dialog, open positions, order history with cancel, fills, equity chart, reset paper account (confirm). |
| `/onchain` | On-chain | Address or tx hash lookup (validate with the web regex), large-transfer filter by min USD, live whale feed from `/ws/onchain` with status, wallet profile, cluster graph **and** an accessible list alternative, netflow per symbol. |
| `/sentiment` | Sentiment & News | Vibe Index 0–100, sentiment history chart, Pearson correlation with price, geopolitical heatmap and events, grouped news with **Published vs Available** times, free-text sentiment analyzer. |
| `/forecasts` | Forecasts | Matrix of symbols, 24 h realised volatility and trajectory charts, prediction cutoff and horizon markers, model vs baseline, accuracy, trade signals, PDF report generate + download + share, limitations text. Expired forecasts marked as expired. |
| `/risk` | Risk | Stats, project score with category-separated evidence (Market, Liquidity, Concentration, Contract / Slither, Data quality), **"Not assessed" and "Unclassified" states**, contract scan by address or source, scan findings with severity, fraud alerts with acknowledge, DEX watched pairs (add / remove), blacklist check. |
| `/research` | Research | Multi-metric aligned charts (price, sentiment, whale), research library, chat sessions (list, new, open, delete), message thread with evidence links, quick chat, macro insights, CSV / JSON export (save and share the file). |
| `/settings` | Settings (sections) | Profile and preferences (name, timezone, default exchange, favourite symbols, notification preferences including min whale USD), theme, TOTP MFA (setup with QR from `otpauth_uri`, enable, disable, recovery codes shown once with copy), change password, active sessions with revoke, API keys (create shows the key once, revoke), in-app notifications list with mark read / read all, personal audit trail, danger zone (delete account with confirm). |
| (notifications in settings) | Alerts inbox + Alert detail | Uses `/notifications`. Tapping opens the related screen using `data` (symbol, alert id, tx hash). |

### 5.3 Screens from the old prompt that the website does not have

- **Exchange setup (live exchange API keys):** the website trades in **paper mode only**. Read `/trading/mode`. If `live_enabled` is `false` (expected), hide Exchange setup and show "Live trading is not enabled. Orders are simulated." Keep the code behind this flag. Do not delete it.
- **"Execution status unknown" order state:** keep it for request timeouts on `POST /trading/orders`. Never resubmit automatically. Check the result with `GET /trading/orders` by `client_order_id`.
- **Stale feed screen:** keep it, now triggered by the 10 s market rule and the 5 s quote rule.

### 5.4 Data states (copy `DataState` from `Primitives.tsx`)

Every async section shows one of the website's 7 states: **loading, empty, partial, stale, disconnected, failed, unsupported**, with the same titles and messages as the website. Never show fake numbers when the backend is down (website rule "Honest states"). Copy `DisclaimerFooter` text onto Forecasts, Sentiment, Risk and Research.

---

## 6. Special flows

### 6.1 OAuth on mobile

The web flow is: `GET /auth/oauth/{provider}/start` → open `authorization_url` → provider redirects to the web callback with `code` and `state` → call `GET /auth/oauth/{provider}/callback?code=&state=`.

On mobile:
1. Call `/start`, open `authorization_url` with `flutter_web_auth_2` (Custom Tabs / ASWebAuthenticationSession, never a WebView, because Google blocks WebViews).
2. Catch the redirect, read `code` and `state`, and call `/callback`. Handle `mfa_required` like normal sign in.
3. The redirect URI is set in the backend, not in the website. Check the backend `.env` / settings for the OAuth redirect URI. If it only allows the web URL, **do not change any repo yourself**. Write the exact change the backend needs (allow `com.quantachain.app://oauth/{provider}` as an extra redirect URI and register it in the Google and GitHub consoles) in `docs/BACKEND_CHANGES_NEEDED.md`, and show a clear message in the app ("Google sign-in is not set up for mobile yet") until it is done. Email sign in must work without it.

### 6.2 Session restore

On launch: read tokens from secure storage, call `GET /auth/me`. Success → Home (or the deep-link target). 401 → refresh flow → Sign in. Keep the 3 s splash limit.

### 6.3 Notifications

- The **inbox comes from the backend** (`/notifications`), as on the website. Badge count from `/notifications/unread-count`.
- Show a local notification (`flutter_local_notifications`) when a poll finds new unread items while the app is open, and for new whale transfers on `/ws/onchain` above the user's `min_whale_usd` when whale alerts are on.
- Notification preferences are saved with `PATCH /auth/me` (`preferences.notifications`), not in Supabase.
- The backend has no Supabase tables and no push-device endpoint. Put the Supabase and FCM push code behind `BackendConfig.enableRemotePush = false`. Do not delete it. The app must start and work fully with Supabase and Firebase config missing. List what the backend would need for background push in `docs/BACKEND_CHANGES_NEEDED.md`.

### 6.4 File exports

PDF reports (`/predictions/{symbol}/report`), research CSV / JSON exports, and audit data are saved to the app documents folder with `path_provider` and opened or shared with `share_plus`.

---

## 7. Mock mode

Keep `MockBackendGateway`, but update it so its DTOs and data shapes match the new endpoints exactly. Mock mode is for UI tests and demos only. Default is `useMock = false`. When mock is on, show the "Demo" badge. Keep the debug scenario menu.

---

## 8. Phases

Do one phase at a time. At the end of each phase run `dart format .`, `flutter analyze` (zero issues), `flutter test`, launch the app on the Android emulator, take screenshots in **dark and light**, and update `DEV_LOG.md` and `CHANGELOG.md`.

1. **Reference and audit.** Clone the website into `reference/`. Read §2 files. Audit the current Flutter app. Write `docs/WEB_PARITY_MAP.md` (§9). Show it to me in the plan artifact before you change code.
2. **Theme.** Dark tokens, gradients, card / button / input / pill styles, fonts, default theme Dark. Light theme unchanged (golden test proves it). Update the widget gallery.
3. **Gateway and auth.** `BackendConfig`, HTTP client rules, all DTOs, new `BACKEND_CONTRACT.md`, remove old paths. Sign in, Register, MFA verify, forgot / reset password, OAuth, session restore, logout. Test against the running backend.
4. **Market.** Binance streams, Home, Markets, Asset details, freshness rules.
5. **Trading.** Paper trading screens and every validation and confirm step from the website.
6. **Intelligence.** On-chain, Sentiment & News, Forecasts, Risk.
7. **Research.** Charts, library, chat sessions, quick chat, insights, exports.
8. **Settings and notifications.** All settings sections, inbox, badge, local notifications, preferences.
9. **Polish and checks.** Small phone (360 × 640) and text scale 1.3 with no overflow, accessibility labels, offline and backend-down states, performance (60 fps, tick throttle), final parity review.

At the end of each phase give me: screenshots of new or changed screens (dark and light) next to the matching website page screenshot, the analyze and test results, and the CHANGELOG section.

---

## 9. `docs/WEB_PARITY_MAP.md`

One table row per website feature:

| Website page / section | Website file | Endpoint(s) | Flutter screen / widget | Flutter file(s) | Status (todo / done / skipped + reason) | Tested against real backend (yes / no) |

The work is finished only when every row is **done** or **skipped with a reason**, and every **done** row says **yes** in the last column.

---

## 10. Testing

- Unit tests: error parsing (both error body shapes), single-flight refresh, `validatePaperOrder` port (same cases as the website), stale checks (10 s, 5 s), formatters (copy `format.ts` behaviour), address and tx hash checks, candle gap detection, forecast expiry, Binance message parsing.
- Widget tests: each screen in loading, empty, failed and data states.
- Golden tests: Home, Markets, Asset details, Trade, Forecasts, Risk, Research, Settings, in dark and light. One golden test locks the light colour tokens.
- Integration test against the **real backend** (`integration_test/live_backend_test.dart`, skipped when `API_BASE_URL` is not set): register a test user → sign in → load Home → open BTC → place a paper market order → see it in Orders → mark notifications read → sign out.

---

## 11. Do not

- Do not edit, commit to, or push the website repo. It is read-only reference.
- Do not change any light theme colour or the light splash.
- Do not invent endpoints. If the app needs data the backend does not give, write it in `docs/BACKEND_CHANGES_NEEDED.md` and show an "unsupported" data state.
- Do not build the admin console.
- Do not show predictions or signals as advice. Always show the website's limitations and disclaimer text.
- Do not auto-resubmit an order. Always send a new `client_order_id` only for a new order.
- Do not put URLs or network code outside `backend_gateway.dart` (and its `part` files).
- Do not store tokens, passwords, MFA codes or API keys outside `flutter_secure_storage`.
- Do not skip `DEV_LOG.md`, `CHANGELOG.md` and `WEB_PARITY_MAP.md` updates.
