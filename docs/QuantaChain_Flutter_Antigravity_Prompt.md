# QuantaChain Mobile: Build Prompt for Antigravity

> **How to use this prompt**
> 1. Create an empty folder `quantachain_mobile/`. Open it in Antigravity.
> 2. Unzip `Quantachain — Mobile UI1.zip` into `quantachain_mobile/design/mobile/`, so you get `design/mobile/<Screen name>/Dark.png` (16 screens).
   Unzip `QuantaChain_Branding_Assets.zip` into `quantachain_mobile/`, so you get `assets/branding/` (app icon, splash and logo files).
> 3. Paste everything below the line into the Agent panel. Use Planning mode.
> 4. Approve the plan artifact, then let it run phase by phase. Review the screenshots it produces against the PNGs after each phase.

---

## 0. Role and goal

You are a senior Flutter engineer. Build **QuantaChain Mobile**, the Flutter client of QuantaChain. QuantaChain is an AI crypto analytics and trading platform built as a university final year project (COMSATS University Islamabad).

The app must:
- implement every **retail-user** requirement listed below,
- match the provided UI designs in `design/mobile/` pixel-close,
- support **dark mode and light mode**,
- handle all happy paths, edge cases and exceptions listed below,
- deliver push and in-app notifications,
- run fully on **mock data today**, and switch to the real FastAPI backend later by editing **one file only** (see §5),
- keep a **development log** and a **changelog** that you update after every change (see §9).

Admin features (system health, model override, API key management, audit trail, blacklist management) belong to the **React web admin panel**, not to this app. Do not build them here. The mobile app is for the **Retail User** role only. If an Admin account signs in on mobile, it gets the same retail experience plus a banner: "Admin tools are available on the web dashboard."

Work in phases (§11). Do not skip ahead. At the end of each phase, run `flutter analyze` and `flutter test`, launch the app, take screenshots, compare them with the design PNGs, and update the logs.

---

## 1. Tech stack (use exactly these unless a package is broken; if so, log why you replaced it)

- Flutter 3.24+ stable, Dart 3.5+, null safety, Material 3.
- State management: `flutter_riverpod` (+ `riverpod_annotation`, `riverpod_generator`).
- Routing: `go_router`, with an auth redirect guard and deep links.
- Networking: `dio` (REST), `web_socket_channel` (live prices, order updates, alerts).
- Models: `freezed` + `json_serializable`.
- Secure storage: `flutter_secure_storage` (tokens, exchange key reference). Never store secrets in SharedPreferences.
- Preferences: `shared_preferences` (theme mode, notification settings, last-seen alert id).
- Local cache: `hive` or `drift` for offline snapshot of markets, portfolio, alerts.
- Charts: `fl_chart` for line charts. Use a custom painter, or `candlesticks`/`interactive_chart`, for candle + volume charts like `Asset details` and `Trade`.
- Notifications and realtime: `supabase_flutter` (Supabase Realtime + the `notifications` table), `flutter_local_notifications` (shows banners and system notifications). For background and terminated-app delivery, use `firebase_messaging` **only as the device push transport** (FCM on Android, APNs through FCM on iOS). Do not use any other Firebase product: no Firestore, Firebase Auth, Analytics or Crashlytics. See §8.
- OAuth: `google_sign_in` and `flutter_appauth` (GitHub).
- Connectivity: `connectivity_plus`.
- Logging: `logger`, plus a custom file sink (§9.3) using `path_provider`.
- Formatting: `intl` (currency, number, UTC time).
- Branding: `flutter_launcher_icons` and `flutter_native_splash` (dev dependencies), `flutter_svg` (in-app logo). See §3.7.
- Testing: `flutter_test`, `mocktail`, `integration_test`, golden tests for key screens in both themes.
- Lints: `flutter_lints` (or `very_good_analysis`). Zero analyzer warnings.

Platforms: Android (minSdk 23) and iOS (15+). Portrait only.

---

## 2. Folder structure

```
lib/
  main.dart                     # bootstrap: Supabase.initialize, push transport, logger, Hive, ProviderScope
  app.dart                      # MaterialApp.router, themes, theme mode
  core/
    backend/
      backend_gateway.dart      # THE ONLY external-interface file (see §5)
    theme/                      # app_colors.dart, app_theme.dart, app_text.dart, spacing.dart
    router/                     # app_router.dart, route names, guards, deep links
    logging/                    # app_logger.dart, file_log_sink.dart
    errors/                     # failure.dart (sealed), error_mapper.dart
    notifications/              # notification_service.dart, payload parser, channels
    connectivity/               # connectivity + freshness monitor
    utils/                      # formatters, validators, debouncer
    widgets/                    # shared components (§3.4)
  features/
    auth/                       # sign_in, register, verify_identity (MFA), account_recovery, oauth
    home/
    markets/                    # markets list, asset_details
    alerts/                     # alerts inbox, alert_details
    onchain/                    # whale tracker, watchlist, wallet details, cluster graph
    sentiment/                  # sentiment heatmap, geopolitical score, news feed
    forecast/                   # price forecast, volatility, trade-signal subscription
    risk/                       # risk_evidence, contract scan, report suspicious token
    research/                   # AI assistant chat, research brief, reports export
    trade/                      # trade, review_order, order_status, open orders, order history
    portfolio/
    exchange/                   # exchange_setup
    settings/                   # settings, notification prefs, freshness status, theme
    system/                     # stale_feed, offline, maintenance, force-update screens
  l10n/                         # app_en.arb (English only for now, see LI-2)
test/  integration_test/
docs/
  DEV_LOG.md
  CHANGELOG.md
  REQUIREMENTS_TRACE.md
  BACKEND_CONTRACT.md
design/mobile/                  # provided PNGs (read-only reference)
```

Each feature uses `data/` (repository that calls `BackendGateway`), `domain/` (entities), and `presentation/` (screens, widgets, controllers). Screens never call `BackendGateway` directly. They go through a repository provider.

---

## 3. Design system (follow the PNGs in `design/mobile/`)

Open and study **every PNG** before writing UI code. Frame size is 390 × 844 (iPhone 14). Match spacing, radii, typography, copy, and component order. Reuse the exact UI copy from the PNGs.

### 3.1 Dark theme tokens (sampled from the designs)

| Token | Hex | Use |
|---|---|---|
| `bg` | `#0C1412` | scaffold background, input fill |
| `surface` | `#121F1A` | cards, bottom nav background |
| `surfaceAlt` | `#1A2B23` | secondary buttons, nav items, text fields |
| `border` | `#2A3D32` | 1 px card borders, dividers |
| `gridLine` | `#1E2E26` | chart grid lines |
| `primary` | `#176B45` | primary buttons, active nav item |
| `onPrimary` | `#EDF5F0` | text on primary |
| `textPrimary` | `#EDF5F0` | titles, values |
| `textSecondary` | `#A5B8AD` | labels, hints |
| `textMuted` | `#808A85` | captions, footnotes |
| `positive` | `#68D89E` | gains, "Confirmed", chart line |
| `negative` | `#FF8793` | losses, critical risk, blocked |
| `warning` | `#E9BD6A` | stale data, timeouts, "Assessment unavailable" |
| `disabledBg` | `#1A2B23` at 60% | disabled buttons ("Trading unavailable") |
| `disabledText` | `#646F6A` | disabled button text |

### 3.2 Light theme

Design a matching light theme with the same hierarchy and the same green identity. Starting values (adjust until all text meets WCAG AA contrast of 4.5:1):

| Token | Hex |
|---|---|
| `bg` | `#F4F7F5` |
| `surface` | `#FFFFFF` |
| `surfaceAlt` | `#E8EFEB` |
| `border` | `#D3DED8` |
| `gridLine` | `#E3EAE6` |
| `primary` | `#176B45` |
| `onPrimary` | `#FFFFFF` |
| `textPrimary` | `#0F1B16` |
| `textSecondary` | `#4A5C53` |
| `textMuted` | `#6B7771` |
| `positive` | `#1B8A55` |
| `negative` | `#C6303F` |
| `warning` | `#A56A00` |

Put tokens in a `ThemeExtension<AppColors>` so every widget reads colours through `context.colors`. Never hard-code a hex value inside a widget. Theme mode options are **System / Dark / Light**. Default is System. Store the choice in preferences and apply it before the first frame, so the app never flashes the wrong theme. Candle colours use `positive`/`negative` in both themes.

### 3.3 Typography and shape

- Font: Inter (bundle it). Screen title 24/600. Screen subtitle 12/400 muted. Card title 16/600. Hero number (price, portfolio value) 34/600 with tabular figures. Body 14/400. Caption 11–12/400.
- Card: radius 8, 1 px `border`, padding 16, gap 12 between cards.
- Buttons: height 40, radius 8, full width inside the card or screen padding. Primary uses `primary`. Secondary uses `surfaceAlt`. Disabled is described in §3.1.
- Inputs: height 44, fill `surfaceAlt`, no outline, radius 0–4 as in the PNG, hint in `textSecondary`.
- Screen padding is 18 horizontal. Title block: title, then 4 px gap, then subtitle line (for example "Demo snapshot · 14:32 UTC").
- Bottom nav: 5 equal pill items (Home, Markets, Alerts, Research, Portfolio) on a `surface` bar. The active item is filled `primary`. Inactive items are filled `surfaceAlt`. Show an unread badge on Alerts.

### 3.4 Shared widgets to build first

`AppScaffold` (title + subtitle + body + optional bottom nav), `AppCard`, `PrimaryButton`, `SecondaryButton` (both with loading and disabled states), `AppTextField`, `KeyValueRow` (label left, value right, as in Alert details and Review order), `ChangeText` (+/− coloured %), `PriceText`, `LineChartCard`, `CandleChartCard` (1h / 4h / 1D / 1W selector with the selected value in brackets), `StatusBanner` (info / warning / critical), `EmptyState`, `ErrorState` (with retry), `SkeletonLoader`, `FreshnessBadge`, `DemoBadge`, `ConfirmSheet`.

### 3.5 Fix these known design defects (do not copy them)

1. **Do not show the bottom nav** on Sign in, Verify identity, Register, Account recovery, Stale feed, or full-screen flows (Review order, Order status, Exchange setup).
2. On Home, Asset details, Exchange setup and Risk evidence, the bottom buttons are hidden behind the nav bar in the PNGs. Make those screens scrollable, with bottom padding equal to the nav height + 16, so every button is reachable.
3. The nav item for the current tab must always be highlighted. Detail screens highlight their parent tab (Asset details → Markets, Alert details → Alerts, Trade/Order screens → Portfolio).
4. Sign in must also show "Continue with Google" and "Continue with GitHub" (FE-1), plus a "Create account" link.
5. Trade must support **Buy / Sell**, and **Market / Limit / Stop-Loss** order types (BO-7, Module 9 FE-1). Fields change by type: Market has no price field. Limit has a price field. Stop-Loss has stop price and optional limit price.
6. Risk evidence shows "24 / 100" where a lower score means more risk. Rename the label to **"Safety score"** and keep the legend "0–39 High risk · 40–69 Moderate · 70–100 Lower risk".
7. Settings must show the signed-in user's real name and email from the backend. Never use a hard-coded email.

### 3.6 Screens that have no PNG

Build these in the same visual language (same cards, rows, buttons and spacing): Register, Account recovery, Whale tracker + Watchlist, Wallet details, Smart-money cluster graph, Sentiment heatmap, Geopolitical impact, News feed, Price forecast, Volatility, Trade-signal subscription, Contract scan, Report suspicious token, AI chat history, Reports (PDF/CSV export), Open orders, Order history, Notification preferences, Offline, Maintenance, Force update. Add the screens that do not fit the 5 tabs as entry cards on Home or Research, or as rows on Asset details.

### 3.7 App icon, splash screen and logo (assets are provided, do not redraw them)

The brand assets are in `assets/branding/`. The mark is a diamond with a "Q" tail and an inner block. Use these files as they are:

| File | Use |
|---|---|
| `app_icon.png` (1024², no transparency) | iOS icon, legacy Android icon, store listing |
| `app_icon_foreground.png` (1024², transparent) | Android adaptive icon foreground; background colour `#0C1412` |
| `app_icon_monochrome.png` (1024², white on transparent) | Android 13+ themed icon |
| `splash_logo_dark.png` / `splash_logo_light.png` (1152²) | Native splash centre image (dark / light); Android 12 splash icon |
| `splash_branding_dark.png` / `splash_branding_light.png` | "QuantaChain · Clarity in a complex market" wordmark at the bottom of the splash |
| `logo_mark.svg` | In-app logo. Replace the "◈" glyph next to "Quantachain" on Home with this, 24 px. Tint it `positive` in dark mode and `primary` in light mode. |
| `source/*.svg` | Editable vector sources. Do not ship them. |

Register `assets/branding/logo_mark.svg` under `flutter: assets:` in `pubspec.yaml`. Add this block too, then run `dart run flutter_launcher_icons` and `dart run flutter_native_splash:create`:

```yaml
flutter_launcher_icons:
  android: "launcher_icon"
  ios: true
  image_path: "assets/branding/app_icon.png"
  remove_alpha_ios: true
  adaptive_icon_background: "#0C1412"
  adaptive_icon_foreground: "assets/branding/app_icon_foreground.png"
  adaptive_icon_monochrome: "assets/branding/app_icon_monochrome.png"
  min_sdk_android: 23

flutter_native_splash:
  color: "#F4F7F5"
  image: "assets/branding/splash_logo_light.png"
  branding: "assets/branding/splash_branding_light.png"
  color_dark: "#0C1412"
  image_dark: "assets/branding/splash_logo_dark.png"
  branding_dark: "assets/branding/splash_branding_dark.png"
  android_12:
    color: "#F4F7F5"
    image: "assets/branding/splash_logo_light.png"
    icon_background_color: "#F4F7F5"
    color_dark: "#0C1412"
    image_dark: "assets/branding/splash_logo_dark.png"
    icon_background_color_dark: "#0C1412"
  ios_content_mode: center
  fullscreen: false
```

Splash behaviour:
- The **native** splash follows the **system** theme, because the user's saved theme cannot be read before Flutter starts.
- Call `FlutterNativeSplash.preserve()` in `main()`. Keep the splash while bootstrap runs: load preferences and theme, initialise Hive and Supabase, restore the session, and check for a pending order and an initial notification. Then call `FlutterNativeSplash.remove()` and route to Sign in, Verify identity, Home, or the deep-link target.
- **Maximum 3 seconds** on the splash. If bootstrap takes longer, remove the splash and show a skeleton Home, or show the Offline / Maintenance / Force update screen if one applies. Never leave the user stuck on the splash.
- If the saved theme is different from the system theme, fade from the splash to the first screen (200 ms) so the colour switch is not jarring.
- Set the app display name to **QuantaChain** on both platforms (`android:label`, `CFBundleDisplayName`). Set the Android notification small icon to a white silhouette made from `app_icon_monochrome.png` (`@drawable/ic_stat_quantachain`), with the accent colour `#176B45`.
- Add the splash (both themes) and the launcher icon to the Phase 2 screenshots.

---

## 4. Requirements to implement (Retail User)

Track every ID below in `docs/REQUIREMENTS_TRACE.md`. Use one row per ID with columns: ID | Requirement | Screen(s) | Files | Test(s) | Status.

### M1 Authentication & Access Control
- **M1-FE1** Email/password sign in. Google and GitHub OAuth. The backend issues a JWT access token and a refresh token.
- **M1-FE2** Role-based access: read `role` (retail/admin) from the token or profile. Hide what the role cannot use.
- **M1-FE3** Send audit-relevant user actions to the backend (sign in, sign out, MFA change, exchange connect/disconnect, order place/cancel). The backend stores the audit trail. The app only sends events.
- **M1-FE4** MFA with TOTP (Verify identity screen). Enable or disable MFA from Settings. Enabling shows a QR code / secret and asks for a code to confirm.
- Also: Register (name, email, password, confirm, accept terms), Account recovery (email → reset link), Sign out (clear tokens, cache, the Supabase realtime session and the push-device binding), Manage profile.

### M2 Market data
- Live prices over WebSocket (Home, Markets, Asset details, Trade). Search assets with a 300 ms debounce. Market overview list.
- **Freshness monitor:** if the newest price tick is older than **2,000 ms** (configurable in `backend_gateway.dart`), show the Stale feed state and **disable all order submission** app-wide.

### M3 On-chain intelligence
- Live on-chain transfer feed with "Get AI commentary" per transaction.
- Track whale wallets. Add or remove a wallet from the watchlist (validate the address format per chain).
- Wallet details and history. Smart-money cluster graph, with the note "Clusters are inferred from transaction patterns, not verified identities."
- Whale alerts (in the inbox and as push notifications).

### M4 Sentiment & geopolitics
- Sentiment heatmap with filters (token / sector / time range). Geopolitical impact score. Trending topics. News feed with a per-article sentiment label.
- Show the note: "Sentiment is an indicator, not a guaranteed predictor of price movement."

### M5 AI prediction
- Price forecast with a confidence score and an uncertainty band. Volatility prediction.
- Generate a token analysis PDF report (download and share).
- Subscribe or unsubscribe to trade signals per token. Signal notifications.
- Always show the model's limitations text. Never show "buy now" style wording.

### M6 Risk & fraud
- Token safety score with supporting factors (Risk evidence screen). Smart contract scan request with result. Fraud alerts. Report a suspicious token.
- If a token is flagged **critical**, the Trade screen for that token shows "Order submission disabled", and the warning cannot be dismissed.
- If no assessment exists, show "Assessment unavailable. This does not mean low risk."

### M8 Research portal
- AI research assistant (multi-turn chat). Every answer shows its supporting sources and limitations, as in the Research PNG.
- Saved chat history. Historical charts with a customizable range. Export market research report as PDF or CSV. Monthly and quarterly insights.

### M9 Trading
- Exchange setup: exchange picker, API key, API secret, permission review. **Reject keys that have withdrawal permission.** The secret is sent once over TLS to the backend, which encrypts and stores it. The app never stores the raw secret and only shows the masked last 4 characters.
- Trade → Review order → Confirm → Order status. Open orders (with cancel). Order history. Portfolio value, PnL (today, 1 month) and allocation.
- **Order status always comes from the exchange via the backend.** A timed-out submission becomes **"Execution status unknown"** (Order status PNG). Never resubmit automatically. Poll and listen until the status is confirmed.
- Every order carries a client order id (`QC-<uuid>`) as an idempotency key.

### Cross-cutting
- Demo mode: when `useMock = true`, show a small "Demo" badge and the PNG copy ("Demo snapshot", "No real funds move").
- English only (LI-2). All strings live in ARB files.
- Accessibility: Semantics labels on all interactive elements and charts (spoken summary of a chart). Minimum touch target 44×44. Support text scale up to 1.3 without overflow.

---

## 5. Backend and external interfaces: ONE file

**All** communication with anything outside the app must go through **`lib/core/backend/backend_gateway.dart`**. This rule covers REST, WebSocket, OAuth endpoints, **every Supabase call** (client creation, Realtime channels, table queries, Edge Function invocations) and push-device registration. No other file may contain a URL, endpoint path, header name, Supabase table or channel name, or a `Dio`/`WebSocketChannel`/`SupabaseClient` construction. `Supabase.initialize()` may be called from `main.dart`, but it must read its URL and anon key from `BackendConfig`.

The file contains, in this order, with clear `// ===== SECTION =====` headers:

1. **`BackendConfig`**: `useMock` (bool, default `true`), `restBaseUrl`, `wsBaseUrl`, `apiVersion` (`/api/v1`), timeouts (connect 10 s, receive 20 s, order submit 15 s), `staleThresholdMs = 2000`, retry policy (max 3, exponential backoff 0.5 s → 4 s with jitter, GET only), and `appMinVersion` check. Values come from `--dart-define` with fallbacks.
2. **`Endpoints`**: every REST path as a constant, grouped by module. Examples: `POST /auth/login`, `POST /auth/register`, `POST /auth/oauth/{provider}`, `POST /auth/refresh`, `POST /auth/mfa/verify`, `POST /auth/mfa/enable`, `POST /auth/mfa/disable`, `POST /auth/recover`, `POST /auth/logout`, `GET /me`, `PATCH /me`, `GET /markets`, `GET /markets/{symbol}`, `GET /markets/{symbol}/ohlc?interval=`, `GET /onchain/transfers`, `GET /onchain/transfers/{id}/commentary`, `GET/POST/DELETE /onchain/watchlist`, `GET /onchain/wallets/{address}`, `GET /onchain/clusters`, `GET /sentiment/heatmap`, `GET /sentiment/geo-impact`, `GET /sentiment/topics`, `GET /news`, `GET /forecast/{symbol}`, `GET /forecast/{symbol}/volatility`, `POST /reports/token/{symbol}`, `GET/POST/DELETE /signals/subscriptions`, `GET /risk/{tokenAddress}`, `POST /risk/scan`, `POST /risk/report`, `GET /alerts/{id}` (detail and evidence only; the list and read state come from Supabase), `POST /research/chat`, `GET /research/history`, `POST /research/export`, `GET /insights`, `GET/POST/DELETE /exchange/connection`, `POST /orders`, `GET /orders/open`, `GET /orders/history`, `GET /orders/{clientOrderId}`, `DELETE /orders/{clientOrderId}`, `GET /portfolio`, `POST /audit/events`, `GET /system/status`, `POST /auth/realtime-token` (see Supabase section).
   WebSocket channels: `/ws/prices`, `/ws/onchain`, `/ws/orders`, `/ws/alerts`.
3. **DTOs**: `freezed` request and response classes for every endpoint, with `fromJson`/`toJson`. Use `part` files for generated code. Generated files do not count as extra interface files. Money values are `String`/`Decimal` on the wire. Never use `double` for money or quantity. Use the `decimal` package.
4. **`abstract interface class BackendGateway`**: one method per endpoint, returning `Future<Result<T, Failure>>`. Streams return `Stream<T>`.
5. **`HttpBackendGateway implements BackendGateway`**: Dio with interceptors for auth header, **single-flight token refresh** on 401 (queue concurrent requests and retry them once), request id header, logging (redact secrets), retry, and error mapping. WebSocket manager with heartbeat (ping 20 s), auto-reconnect with backoff, resubscribe after reconnect, and a `connectionState` stream.
5b. **Supabase section** (in the same file): `SupabaseConfig` (url, anonKey, table and channel names), helpers to subscribe to Realtime `postgres_changes` on `notifications` filtered by `user_id`, read and mark notifications read, set user `notification_preferences`, and upsert or delete `push_devices`. **Auth link:** the FastAPI backend stays the source of identity. After sign in, call `POST /auth/realtime-token`. FastAPI returns a short-lived JWT signed with the Supabase project's JWT secret, with `sub = user id` and `role = authenticated`. The gateway passes it to Supabase with `realtime.setAuth()` and the request headers, and refreshes it before it expires. Do not use Supabase Auth for sign in.
6. **`MockBackendGateway implements BackendGateway`**: returns the exact data shown in the PNGs (BTC $67,432.80 +2.41%, ETH $3,521.42, SOL $168.24 −0.62%, LINK $18.72, USDC $1.00, portfolio $48,290.60, 1,250 BTC whale transfer $84.29M, DEMO token safety score 24, client order QC-DEMO-1042, and so on). Add realistic delays (300–900 ms). Simulate live ticks every 1 s. Add a **scenario switch** (`MockScenario.normal / slowNetwork / stale / offline / serverError / orderTimeout / criticalRisk / sessionExpired / rateLimited / mfaRequired`) that you can change from a hidden debug menu (long-press the app title on Settings, debug builds only).
7. **`backendGatewayProvider`**: Riverpod provider that returns the mock or HTTP implementation based on `BackendConfig.useMock`.

Also write `docs/BACKEND_CONTRACT.md`, generated from this file: a table of every endpoint with method, path, request, response, error codes, and auth required. Give it to the FastAPI team so both sides agree.

**Attaching the real backend later must only need:** set `useMock = false` and the URLs (or pass `--dart-define=API_BASE_URL=...`). Nothing else.

---

## 6. Error model and exception handling

Create a sealed `Failure` class: `NetworkFailure` (offline / DNS / timeout), `ServerFailure(statusCode)`, `UnauthorizedFailure`, `ForbiddenFailure`, `NotFoundFailure`, `ValidationFailure(fieldErrors)`, `RateLimitFailure(retryAfter)`, `ConflictFailure`, `StaleDataFailure`, `ExchangeFailure(code, message)`, `UnknownExecutionFailure(clientOrderId)`, `MaintenanceFailure`, `UpgradeRequiredFailure`, `ParseFailure`, `UnexpectedFailure`.

Rules:
- Map all Dio, socket, format and platform exceptions to a `Failure` inside the gateway. No raw exception may reach the UI.
- Every async screen has 4 states: loading (skeleton), data, empty (EmptyState with a reason), and error (ErrorState with a human message and Retry).
- Messages are plain and specific, for example: "You are offline. Showing data from 14:29 UTC." Never show a stack trace or a raw server message.
- Set `FlutterError.onError`, `PlatformDispatcher.instance.onError`, and `runZonedGuarded` to log uncaught errors to the log file (§9.3) and show a generic error screen instead of a red screen.
- Backend validation errors show under the matching field.

---

## 7. Edge cases (implement and test every one)

**Auth**
- Wrong password: generic message "Email or password is incorrect" (do not reveal which). Lock the button for 30 s after 5 failures, and show the countdown.
- Unverified email, suspended account (show a support message), MFA required → Verify identity.
- MFA: wrong code, expired code (30 s window), code pasted with spaces, too many attempts → back to Sign in.
- OAuth cancelled by the user (silent return), OAuth email already registered with a password (show a link-account message).
- Token expired mid-session → silent refresh. Refresh fails → sign out, keep the intended route, return there after sign in.
- The app restarts with a valid token → skip Sign in. Sign out on one device does not crash others.

**Network and data**
- Offline at launch → show the cached snapshot with "Offline · last updated HH:MM UTC". With no cache, show the Offline screen.
- Connectivity lost or restored → banner, auto-reconnect sockets, refetch the visible screen.
- WebSocket drops → reconnect with backoff, show the FreshnessBadge, and trigger Stale feed after 2,000 ms without ticks.
- 429 rate limit → respect `Retry-After` and show "Too many requests, retrying in Ns".
- 5xx / maintenance → Maintenance screen. 426 / below min version → Force update screen.
- Empty lists (no alerts, no watchlist, no orders, no holdings, no search results) → specific EmptyState copy.
- Very large and very small numbers: $84.29M compact, 0.000001 BTC precision, prices under $0.01 show 6+ decimals, negative PnL in `negative`.
- All timestamps are shown in **UTC** with a "UTC" suffix, as in the PNGs. Relative times ("2 min ago") refresh every minute.

**Trading (highest risk, test thoroughly)**
- No exchange connected → Trade shows a "Connect exchange" call to action instead of the form.
- Key with withdrawal permission → reject with the PNG warning. Invalid key → field error. Exchange unreachable → retry.
- Quantity or price is 0, negative, non-numeric, above available balance, below the exchange minimum notional, or has too many decimals for the step size → inline validation, and the Review button is disabled.
- Limit price more than 10% away from market → warning on Review order (allow, but confirm).
- Stop-loss price on the wrong side of market → validation error.
- Price moves between Review and Confirm → show the updated estimate and ask the user to confirm again.
- Double-tap on Confirm → the button disables on the first tap. The same client order id prevents duplicates.
- Submission timeout → "Execution status unknown", "Do not submit again", poll `GET /orders/{id}` and listen on `/ws/orders`. Never offer a resubmit button in this state.
- Partial fill, rejected by exchange (show the exchange reason), cancelled, cancel failing because it already filled.
- Stale feed or critical token risk → order submission disabled everywhere, with the reason shown.
- The app is killed during submission → on next launch, check pending client order ids stored locally and resolve their status.

**Alerts and notifications**
- The same alert arrives by Realtime and by push → show it once (dedupe by notification id).
- Realtime channel drops or the realtime token expires → resubscribe with a fresh token, then fetch notifications created since the last seen `created_at`, so nothing is missed.
- Supabase is unreachable → the inbox shows cached alerts with an "Offline" note. Trading and markets are not affected, because they use FastAPI.
- An alert id that no longer exists → "This alert is no longer available."
- Notification permission denied → explain the impact in Settings, with a button to open system settings.
- Tapping a notification while signed out → sign in first, then open the alert.

**UI**
- Small phones (360 × 640) and large phones: no overflow. Text scale 1.3: no overflow. Rotation is locked.
- Switching theme while on any screen updates instantly, including charts and the status bar icon colour.
- Android back button and iOS swipe-back behave correctly. The back gesture is blocked on Order status while the status is unknown, with a confirm dialog.
- Keyboard covers no input (scroll into view). Numeric keyboards for amounts. The 6-digit code field supports SMS/OTP autofill and paste.

---

## 8. Notifications

### 8.0 Architecture (Supabase instead of Firebase)

Supabase is the notification backend. The phone push transport is only the last step.

```
FastAPI (detects whale move / critical risk / signal / order change)
   └─ INSERT row into Supabase table `notifications` (service-role key, server side only)
        ├─ Supabase Realtime → app in FOREGROUND gets it instantly → in-app banner + inbox update
        └─ Database Webhook → Edge Function `send-push`
              └─ reads `push_devices` + `notification_preferences` for that user
              └─ sends via FCM HTTP v1 (Android) / APNs (iOS) → BACKGROUND or TERMINATED app gets a system notification
```

Create these files in the repo:
- `supabase/migrations/0001_notifications.sql`:
  - `notifications` (id uuid pk, user_id text, type text check in (critical_risk, whale, signal, order, security, insight), title, body, entity_id, payload jsonb, created_at timestamptz default now(), read_at timestamptz null, dedupe_key text unique)
  - `push_devices` (id, user_id, platform android|ios, token text unique, app_version, updated_at)
  - `notification_preferences` (user_id pk, whale bool, signal bool, order bool, insight bool, updated_at). critical_risk and security are always on, so they have no column.
  - **Row Level Security on all three tables.** Users can only select and update their own rows (`user_id = auth.jwt()->>'sub'`). Users can only update `read_at` on `notifications`. Inserts into `notifications` are service-role only.
  - Add `notifications` to the `supabase_realtime` publication.
- `supabase/functions/send-push/index.ts`: a Deno Edge Function triggered by a Database Webhook on `notifications` INSERT. It checks preferences and sends to every device of the user. It removes tokens that the push service reports as invalid, and logs the result.
- `docs/SUPABASE_SETUP.md`: step-by-step setup (create the project, run the migration, deploy the function, set its secrets for the FCM service account and APNs key, create the webhook, and set up the JWT secret shared with FastAPI).

The **inbox (Alerts screen) reads from the Supabase `notifications` table** through the gateway, so in-app history and pushes always match. The `GET /alerts` REST endpoint from §5 is replaced by the Supabase query. Keep `GET /alerts/{id}` on FastAPI for the full evidence detail.

### 8.1 App behaviour

- **Channels (Android):** `critical_risk` (high importance), `whale_moves`, `trade_signals`, `order_updates`, `security` (sign-in from a new device, MFA changes), `general`.
- **Payload contract** (the `payload` column and push data; document it in BACKEND_CONTRACT.md): `{ "type": "critical_risk|whale|signal|order|security|insight", "alertId": "...", "entityId": "...", "title": "...", "body": "...", "createdAt": "ISO-8601 UTC" }`.
- Handle all 3 states: **foreground** (the Supabase Realtime event shows an in-app banner via flutter_local_notifications and updates the Alerts badge; ignore the duplicate push for the same id), **background** (system notification), and **terminated** (`getInitialMessage` → route after app init).
- Tapping a notification deep-links to its detail screen: `quantachain://alerts/{id}`, `/orders/{clientOrderId}`, `/risk/{token}`, `/forecast/{symbol}`. Deep links also work from a cold start.
- Register the push token in Supabase `push_devices` after sign in, through the gateway. Refresh it on `onTokenRefresh`. Delete the row on sign out.
- Notification preferences (Settings): toggle each channel. Save them to the Supabase `notification_preferences` table, so the Edge Function respects them even when the app is closed. **Critical security and critical risk alerts cannot be turned off.** Show this text: "Critical security alerts are enabled. Each notification opens its specific detail."
- Ask for permission at a sensible time (after first sign in, with a short explanation screen), not on first launch. Handle Android 13+ `POST_NOTIFICATIONS` and iOS provisional authorisation.
- In mock mode, simulate pushes from the debug menu (one button per type) so all paths can be tested without Supabase or a push transport. Make the app run even if the push-transport config files are missing: log a warning and fall back to Supabase Realtime + local notifications only (foreground delivery still works).

---

## 9. Logs and change tracking

### 9.1 `docs/DEV_LOG.md` (your work log, append-only)
After **every** task or meaningful step, append one entry:
```
## 2026-11-11 18:40 PKT · Phase 2 · Theme system
- Did: created AppColors ThemeExtension (dark + light), Inter font, AppCard, PrimaryButton.
- Files: lib/core/theme/app_colors.dart (new), lib/core/theme/app_theme.dart (new), pubspec.yaml (edited)
- Decisions: light-mode warning colour darkened to #A56A00 for AA contrast.
- Checks: flutter analyze ✔ · flutter test 12/12 ✔ · golden home_dark/home_light updated
- Issues / TODO: candle chart package lacks volume bars → custom painter next.
```
Never delete or rewrite earlier entries. If something was wrong, add a correction entry.

### 9.2 `CHANGELOG.md` (repo root, Keep a Changelog format + SemVer)
Keep `## [Unreleased]` with `### Added / Changed / Fixed / Removed / Security` sections. Move items under a version heading (`## [0.1.0] – 2026-11-xx`) at the end of each phase, and bump the `version:` line in `pubspec.yaml` to match. Every user-visible change and every change to `backend_gateway.dart` must appear here. Reference requirement IDs (for example, "Added stale-feed order lock (M2, M9)").

### 9.3 Runtime log file (inside the app)
- `AppLogger` wraps `logger` with levels debug / info / warning / error. Output goes to the console and to a rotating file in the app documents directory: `logs/quantachain_YYYY-MM-DD.log`, max 5 files × 2 MB.
- Log every API call (method, path, status, duration, request id), socket connect/disconnect, notification received/tapped, navigation, order lifecycle events, and every caught failure.
- **Redact** tokens, API keys, secrets, passwords, MFA codes, full wallet addresses (keep the first 6 and last 4 characters) and email addresses.
- Settings → "Diagnostics" lets the user share the latest log file (`share_plus`) for bug reports.

---

## 10. Quality bar

- `flutter analyze` must show zero issues. Format with `dart format`.
- Unit tests: validators, formatters, error mapper, order validation rules, freshness monitor, notification payload parser, token refresh single-flight.
- Widget tests: each screen in loading / data / empty / error states.
- Golden tests in **dark and light** for: Sign in, Home, Markets, Asset details, Alerts, Alert details, Risk evidence, Trade, Review order, Order status, Portfolio, Settings, Stale feed.
- Integration test (mock gateway): sign in → MFA → Home → Markets → BTC → Trade → Review → Confirm → Order status (timeout scenario) → Portfolio.
- Keep the UI at 60 fps: build only what is visible. Throttle price ticks to UI updates at most every 250 ms. Do not rebuild the whole list on each tick.
- No secrets in the repo. Use `.env` / `--dart-define`. Pass the Supabase URL and anon key through `--dart-define` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`). **Never put the Supabase service-role key in the app.** Add the push-transport config files (`google-services.json`, `GoogleService-Info.plist`) to `.gitignore`, and add a README note on where to place them.

---

## 11. Phases (show the plan artifact first, then do one phase at a time)

1. **Setup:** project, packages, folder structure, lints, logger + file sink, error model, `docs/` files, CHANGELOG, README with run instructions.
2. **Design system:** tokens for both themes, typography, shared widgets, theme switching, app icon, native splash (§3.7). Build a widget gallery screen (debug only) showing every component in both themes.
3. **Backend gateway:** full `backend_gateway.dart` (config, endpoints, DTOs, interface, HTTP, mock with scenarios), repositories, `BACKEND_CONTRACT.md`.
4. **Auth:** Sign in, OAuth, Register, Verify identity, Account recovery, router guard, session handling.
5. **Core tabs:** Home, Markets, Asset details, Alerts, Alert details, Portfolio, freshness monitor, Stale feed, offline cache.
6. **Trading:** Exchange setup, Trade, Review order, Order status, open orders, history, all trading edge cases.
7. **Intelligence:** Research chat + exports, Risk evidence + scan + report, on-chain (whales, watchlist, cluster graph), sentiment, forecast, signals.
8. **Notifications:** Supabase tables + RLS SQL, Realtime inbox, `send-push` Edge Function, push transport, local notifications, channels, deep links, preferences, debug push simulator.
9. **Settings and polish:** Settings, theme mode, notification preferences, diagnostics, accessibility pass, small-screen pass.
10. **Hardening:** all tests, golden tests in both themes, integration test, performance check, final REQUIREMENTS_TRACE review, release `1.0.0` in CHANGELOG.

At the end of each phase, give me: a walkthrough artifact with screenshots of new screens in dark **and** light mode next to the matching PNG, the analyze/test results, and the CHANGELOG section for that phase.

---

## 12. Do not

- Do not call Binance, CoinGecko, Moralis, Alchemy, NewsAPI or OpenAI directly from the app. The FastAPI backend does that, and the app only talks to the backend.
- Do not put any URL or network code outside `backend_gateway.dart`.
- Do not ship the Supabase service-role key in the app, and do not disable RLS.
- Do not store raw exchange secrets, passwords or MFA codes on the device.
- Do not use `double` for money or quantities.
- Do not show predictions or signals as advice. Always show confidence and limitations.
- Do not auto-resubmit an order whose status is unknown.
- Do not redraw or replace the provided icon, splash or logo assets.
- Do not skip updating `DEV_LOG.md` and `CHANGELOG.md`.
- Do not invent features outside this prompt without asking. Put ideas under "Suggestions" in DEV_LOG instead.
