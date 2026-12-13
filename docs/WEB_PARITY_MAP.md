# Web Parity Map

> Source of truth: `reference/quantachain-web/` (read-only clone of
> `https://github.com/m-usman-k/quantachain-web`). This table records how each
> website feature maps onto the Flutter app and whether it has been exercised
> against the real FastAPI backend at `http://16.16.208.80`.
>
> Legend: **done** = implemented and covered, **partial** = implemented with a
> noted gap, **skipped** = deliberately not built (reason given).

## Cross-cutting

| Website page / section | Website file | Endpoint(s) | Flutter screen / widget | Flutter file(s) | Status | Tested against real backend |
|---|---|---|---|---|---|---|
| Dark theme tokens, gradients, radii, shadows | `src/app/globals.css` | – | `AppColors.dark`, `AppGradients`, `AppShadows` | `lib/core/theme/app_colors.dart` | done | n/a |
| Light theme preserved | `globals.css` `[data-theme=light]` | – | `AppColors.light` (existing palette) | `lib/core/theme/app_colors.dart` | done (locked by `test/core/theme_tokens_test.dart`) | n/a |
| Fonts: Anybody / Hanken Grotesk / Azeret Mono / Prosto One | `src/app/layout.tsx` | – | `AppText`, bundled TTFs | `lib/core/theme/app_text.dart`, `assets/fonts/`, `pubspec.yaml` | done | n/a |
| Theme default dark, toggle | `src/lib/theme-context.tsx` | – | `ThemeModeNotifier` (System/Dark/Light) | `lib/core/theme/theme_mode_provider.dart` | done | n/a |
| Header nav, profile menu, sign out | `src/components/layout/AppShell.tsx` | – | `AppBottomNav` (Home/Markets/Trade/Research/More), More profile card | `lib/core/widgets/app_bottom_nav.dart`, `lib/features/more/` | done | n/a |
| Card / Badge / StatusPill / DataState / ConfirmDialog / SimulationBanner / DisclaimerFooter | `src/components/ui/Primitives.tsx` | – | `AppCard`, `AppBadge`, `StatusPill`, `DataStateView`, `showConfirmSheet`, `SimulationBanner`, `DisclaimerFooter` | `lib/core/widgets/` | done | n/a |
| Error body `{error:{code,message,details,request_id}}` and `detail`; status mapping | `src/lib/api-client.ts` | – | `_failureFromResponse`, `ErrorMapper` | `lib/core/backend/backend_gateway.dart`, `lib/core/errors/` | done (unit) | no |
| Bearer auth, single-flight refresh on 401 | `src/lib/api-client.ts` | `POST /auth/refresh` | Dio interceptor + `_refreshSingleFlight` | `lib/core/backend/backend_gateway.dart` | done (unit) | no |
| `Page<T>` pagination | `src/lib/api-client.ts` | – | `Page<T>` | `lib/core/backend/backend_gateway.dart` | done | n/a |
| Market stale 10 s / quote stale 5 s | `src/lib/config.ts`, `src/lib/format.ts` | – | `isMarketStale`, `isQuoteStale` | `lib/core/utils/formatters.dart` | done (unit) | n/a |
| Binance public tickers / klines / depth / trades (REST) | `src/lib/binance.ts` | Binance public API | `BinanceMarketData` | `lib/core/backend/backend_gateway.dart` | done | yes (tickers) |
| Binance public streams (ticker, kline, depth, aggTrade) | `src/lib/binance.ts` | Binance public WS | `BinanceMarketData.*Stream` | `lib/core/backend/backend_gateway.dart` | partial (implemented, no live WS harness) | no |
| Backend WebSocket `/ws/onchain` with token + backoff | `src/lib/ws-client.ts` | `WS /ws/onchain` | `HttpBackendGateway.onchainStream` / `onchainStatusStream` | `lib/core/backend/backend_gateway.dart` | partial (implemented, not live-verified) | no |
| Price flash animation | `globals.css` keyframes | – | – | – | skipped (cosmetic; not required for data parity) | – |
| Admin console `/admin/*` (Health, Sources & Jobs, Models & Policies, Users, Audit & Logs) | `src/app/admin/*`, `src/components/layout/AdminShell.tsx` | `/admin/*` (see `BACKEND_CONTRACT.md`) | `AdminShell` + 5 admin screens; entered from More → Admin Console or the Administrator login option | `lib/features/admin/presentation/*` | done | no (mock widget tests only; no admin credentials for the live server) |
| Admin sign-in option | `src/app/auth/login/page.tsx` + `AdminShell` guard | `POST /auth/login` | `SignInScreen` Researcher/Administrator toggle; non-admins get the access-required card | `lib/features/auth/presentation/auth_screens.dart`, `lib/features/admin/presentation/admin_shell.dart` | done | no |
| KYC review queue (new backend endpoints, no website page yet) | – | `GET /admin/kyc`, `/admin/kyc/{id}`, `POST /admin/kyc/{id}/review` | Users → KYC Submissions card + review sheet | `lib/features/admin/presentation/admin_users_screen.dart` | done | no (mock) |
| Dataset explorer (new backend endpoints) | – | `GET /admin/dataset/collections`, `/admin/dataset/{collection}`, `/export` | Audit → Dataset Explorer card | `lib/features/admin/presentation/admin_audit_screen.dart` | done | no (mock) |
| Unified live feeds (new backend endpoints) | – | `GET /admin/feeds/live` | Sources → Live Intelligence Feeds card | `lib/features/admin/presentation/admin_sources_screen.dart` | done | no (mock) |
| KYC status for the signed-in user (new backend endpoints) | – | `GET /auth/kyc/status`, `POST /auth/kyc/submit` | Settings → Security → Identity Verification card (status only) | `lib/features/settings/presentation/settings_screen.dart` | partial (status shown; document upload needs file inputs) | no |
| USDT deposit address (new backend endpoint) | – | `GET /trading/exchange-keys/{id}/deposit-address` | Gateway only (live exchange keys are hidden while `live_enabled=false`) | `lib/core/backend/backend_gateway.dart` | done | no |

## Auth

| Website page / section | Website file | Endpoint(s) | Flutter screen / widget | Flutter file(s) | Status | Tested against real backend |
|---|---|---|---|---|---|---|
| Sign in, MFA challenge, active-session state | `src/app/auth/login/page.tsx` | `POST /auth/login`, `POST /auth/mfa/verify` | `SignInScreen` | `lib/features/auth/presentation/auth_screens.dart` | done | yes (login; MFA not exercised) |
| Register | `src/app/auth/register/page.tsx` | `POST /auth/register` | `RegisterScreen` | `lib/features/auth/presentation/auth_screens.dart` | done | yes |
| Forgot / reset password | `src/app/auth/forgot-password/page.tsx` | `POST /auth/password/forgot`, `POST /auth/password/reset` | `AccountRecoveryScreen`, `/auth/reset` route | `lib/features/auth/presentation/auth_screens.dart` | partial (OS deep link not wired; route accepts `?token=`) | no |
| OAuth Google / GitHub | `src/app/auth/oauth/[provider]/callback/page.tsx` | `GET /auth/oauth/{provider}/start`, `GET /auth/oauth/{provider}/callback` | Gateway methods + external-browser launch with a clear message | `lib/core/backend/backend_gateway.dart`, `auth_screens.dart` | partial (mobile redirect URI is backend work; see `BACKEND_CHANGES_NEEDED.md`) | no |
| Session restore | `src/lib/auth-context.tsx` | `GET /auth/me` | `AuthController.restoreSession` | `lib/features/auth/presentation/auth_controller.dart` | done | yes |
| Sign out / sign out all devices | `src/lib/auth-context.tsx` | `POST /auth/logout` | `logout(allDevices:)` | `lib/features/auth/` | done | yes (single device) |

## Home

| Website page / section | Website file | Endpoint(s) | Flutter screen / widget | Flutter file(s) | Status | Tested against real backend |
|---|---|---|---|---|---|---|
| Split hero + market pulse stats | `src/app/page.tsx` | `GET /market/overview` | `HomeScreen` hero | `lib/features/home/presentation/home_screen.dart` | done | yes |
| Live pair card (BTC/ETH/SOL) with sparkline, range, volume | `src/app/page.tsx` | Binance klines + tickers | `HomeScreen` hero card | same | done | yes (tickers; klines via Binance) |
| Today's crypto prices table with hot/gainers/losers/volume tabs | `src/app/page.tsx` | `GET /market/assets?tab=` + Binance | `HomeScreen` table | same | done | yes |
| Platform cards (Market Intelligence / Paper Trading / Security) | `src/app/page.tsx` | – | `_PlatformCards` | same | done | n/a |
| Latest market news | `src/app/page.tsx` | `GET /market/news` | `HomeScreen` news cards | same | done | yes |

## Markets

| Website page / section | Website file | Endpoint(s) | Flutter screen / widget | Flutter file(s) | Status | Tested against real backend |
|---|---|---|---|---|---|---|
| Pair header, live price, high/low/volume, live/stale pill | `src/app/markets/page.tsx` | Binance tickers, backend candles | `MarketsScreen` header card | `lib/features/markets/presentation/markets_screen.dart` | done | yes |
| Candle gap warning | `src/app/markets/page.tsx` | – | `detectCandleGaps` + `DataStateView(partial)` | `lib/core/utils/validators.dart` | done (unit) | n/a |
| Candlestick chart with interval selector and overlays | `src/components/charts/CandlestickChart.tsx` | Binance klines, backend candles | `CandleChartWidget` (EMA 9/21, SMA 50, BOLL, volume) | `lib/core/widgets/charts.dart` | done | yes (backend candles) |
| Order book / live trades with bid pressure and tap-to-price | `src/app/markets/page.tsx` | Binance depth/trades, backend depth | `OrderBookView`, `TradeTapeView` | `lib/core/widgets/charts.dart` | done | yes (backend depth; Binance depth via REST) |
| Technical indicators tiles + signal summary | `src/app/markets/page.tsx` | `GET /market/assets/{symbol}/indicators` | `MarketsScreen` indicators card | `markets_screen.dart` | done | yes |
| All tracked markets with search and tabs | `src/app/markets/page.tsx` | `GET /market/assets?tab=` | `MarketsScreen` table | same | done | yes |

## Trading (paper)

| Website page / section | Website file | Endpoint(s) | Flutter screen / widget | Flutter file(s) | Status | Tested against real backend |
|---|---|---|---|---|---|---|
| Simulation banner | `src/app/trading/page.tsx` | – | `SimulationBanner` | `lib/core/widgets/simulation_banner.dart` | done | n/a |
| Pair ticker, equity/cash/unrealised, reset balance | `src/app/trading/page.tsx` | `GET /trading/portfolio`, `POST /trading/paper/reset` | `TradeScreen` summary | `lib/features/trade/presentation/trade_screen.dart` | done (reset unit-tested via mock) | yes (portfolio) / no (reset) |
| Order book with tap-to-price, trade tape | `src/app/trading/page.tsx` | Binance depth/trades | `OrderBookView`, `TradeTapeView` | `lib/core/widgets/charts.dart` | done | yes (REST depth) |
| Candlestick chart + intervals | `src/app/trading/page.tsx` | Binance klines, backend candles | `CandleChartWidget` | `lib/core/widgets/charts.dart` | done | yes (backend candles) |
| Spot order form: buy/sell, market/limit/stop-loss, 25/50/75/100%, est. total/fee, quote-age block | `src/app/trading/page.tsx` | – | `TradeScreen` order card + `validatePaperOrder` | `trade_screen.dart`, `lib/core/utils/validators.dart` | done (unit-tested) | n/a |
| Review & confirm dialog, `client_order_id` idempotency | `src/app/trading/page.tsx` | `POST /trading/orders` | `showConfirmSheet` + `_submitOrder` | `trade_screen.dart` | done | yes (market order placed) |
| Timeout = "Execution status unknown", never resubmit, resolve by client id | parity prompt §5.3 | `GET /trading/orders` | `_unknownClientOrderId` banner + `_resolveUnknownOrder` | `trade_screen.dart` | done (not exercised live) | no |
| Positions / Orders / Fills / Equity tabs, cancel order, equity curve | `src/app/trading/page.tsx` | `GET /trading/orders`, `/fills`, `/portfolio/history`, `DELETE /trading/orders/{id}` | `TradeScreen` ledger | `trade_screen.dart` | done | yes (orders/fills/history) / no (cancel) |
| Live mode / exchange setup | – (website is paper only) | `GET /trading/mode` | Hidden when `live_enabled=false`; no exchange screen in the web-parity build | – | skipped (website has no exchange setup; mode flag is read) | – |

## On-chain

| Website page / section | Website file | Endpoint(s) | Flutter screen / widget | Flutter file(s) | Status | Tested against real backend |
|---|---|---|---|---|---|---|
| Address / tx hash lookup with validation | `src/app/onchain/page.tsx` | `GET /onchain/wallets/{address}`, `/graph`, `/transfers/{hash}` | `OnchainScreen` lookup card | `lib/features/onchain/presentation/onchain_screen.dart` | done | no (validation unit-tested) |
| Netflow tiles | `src/app/onchain/page.tsx` | `GET /onchain/netflow/{symbol}` | `OnchainScreen` netflow tiles | same | done | yes |
| Wallet profile | `src/app/onchain/page.tsx` | `GET /onchain/wallets/{address}` | wallet profile card | same | done | no |
| Cluster graph + accessible table alternative | `src/app/onchain/page.tsx` | `GET /onchain/wallets/{address}/graph` | `_ClusterPainter` + edge table | same | done | no |
| Whale transfer feed with filters and paging | `src/app/onchain/page.tsx` | `GET /onchain/transfers` | transfers card | same | done | yes |
| Smart-money wallets | `src/app/onchain/page.tsx` | `GET /onchain/clusters` | clusters card | same | done | yes |
| Live whale feed status | `src/app/onchain/page.tsx` | `WS /ws/onchain` | `onchainStatusStream` | `lib/core/backend/backend_gateway.dart` | partial (implemented, not live-verified) | no |

## Sentiment & News

| Website page / section | Website file | Endpoint(s) | Flutter screen / widget | Flutter file(s) | Status | Tested against real backend |
|---|---|---|---|---|---|---|
| Vibe Index card | `src/app/sentiment/page.tsx` | `GET /sentiment/overview` | `SentimentScreen` vibe card | `lib/features/sentiment/presentation/sentiment_screen.dart` | done | yes |
| Asset sentiment leaders + fear & greed | `src/app/sentiment/page.tsx` | `GET /sentiment/overview` | leaders card | same | done | yes |
| Correlation card | `src/app/sentiment/page.tsx` | `GET /sentiment/correlation` | correlation card | same | done | yes |
| Sentiment history chart | `src/app/sentiment/page.tsx` | `GET /sentiment/history` | `MultiLineChart` | same | done | yes |
| Geopolitical & sector heatmap | `src/app/sentiment/page.tsx` | `GET /sentiment/heatmap` | sector cells | same | done | yes |
| On-demand text classifier | `src/app/sentiment/page.tsx` | `POST /sentiment/analyze` | classifier card | same | done | no |
| Geopolitical events list | `src/app/sentiment/page.tsx` | `GET /sentiment/events` | events card | same | done | yes |
| Social signals list | `src/app/sentiment/page.tsx` | `GET /market/social` | social card | same | done | no |
| Grouped news evidence with Published vs Analyzed times | `src/app/sentiment/page.tsx` | `GET /market/news` | news card | same | done | yes |

## Forecasts

| Website page / section | Website file | Endpoint(s) | Flutter screen / widget | Flutter file(s) | Status | Tested against real backend |
|---|---|---|---|---|---|---|
| Symbol switch + PDF report generation | `src/app/forecasts/page.tsx` | `POST /predictions/{symbol}/report` | `ForecastsScreen` header | `lib/features/forecasts/presentation/forecasts_screen.dart` | done | no |
| 24h forecast volatility / realised / forecaster tiles | `src/app/forecasts/page.tsx` | `GET /predictions/{symbol}` | volatility tiles | same | done | yes |
| Expired forecast state | `src/app/forecasts/page.tsx` | – | `isForecastExpired` + `DataStateView(stale)` | same, `lib/core/utils/validators.dart` | done (unit) | n/a |
| Forecast trajectory & interval chart | `src/app/forecasts/page.tsx` | `GET /predictions/{symbol}` | `MultiLineChart` (upper/point/lower) | same | done | yes |
| Cross-timeframe matrix | `src/app/forecasts/page.tsx` | `GET /predictions` | matrix table | same | done | yes |
| Accuracy by horizon | `src/app/forecasts/page.tsx` | `GET /predictions/accuracy` | accuracy table | same | done | no |
| Automated signals | `src/app/forecasts/page.tsx` | `GET /predictions/signals` | signals list | same | done | yes (empty list) |
| Past forecast history | `src/app/forecasts/page.tsx` | `GET /predictions/{symbol}/history` | history table | same | done | no |
| Generated PDF reports + download/share | `src/app/forecasts/page.tsx` | `GET /predictions/reports`, file download | reports list + `ReportShareService` | same, `lib/core/utils/report_share_service.dart` | done | no |

## Risk

| Website page / section | Website file | Endpoint(s) | Flutter screen / widget | Flutter file(s) | Status | Tested against real backend |
|---|---|---|---|---|---|---|
| Fraud stats tiles | `src/app/risk/page.tsx` | `GET /fraud/stats` | `RiskScreen` stats | `lib/features/risk/presentation/risk_screen.dart` | done | yes |
| Contract scan by address or source | `src/app/risk/page.tsx` | `POST /fraud/scan` | scan card | same | done (mock unit) | no |
| Project score + component tiles | `src/app/risk/page.tsx` | `GET /fraud/project-scores/{chain}/{address}` | score tiles | same | done | no |
| Static-analysis findings with severity | `src/app/risk/page.tsx` | `POST /fraud/scan` | findings card | same | done | no |
| Fraud alerts with acknowledge | `src/app/risk/page.tsx` | `GET /fraud/alerts`, `POST /{id}/acknowledge` | alerts card | same | done | yes (list) / no (ack) |
| Watched DEX pairs add / remove | `src/app/risk/page.tsx` | `GET/POST /fraud/watched-pairs`, `DELETE /{id}` | watched pairs card | same | done | no |
| AML blacklist lookup + registry | `src/app/risk/page.tsx` | `GET /fraud/blacklist`, `/blacklist/check/{address}` | blacklist card | same | done | no |

## Research

| Website page / section | Website file | Endpoint(s) | Flutter screen / widget | Flutter file(s) | Status | Tested against real backend |
|---|---|---|---|---|---|---|
| Symbol switch + CSV/JSON export (save & share) | `src/app/research/page.tsx` | `GET /research/export/{symbol}` | `ResearchScreen` header | `lib/features/research/presentation/research_screen.dart` | done | no |
| Aligned multi-metric chart (price + sentiment) | `src/app/research/page.tsx` | `GET /research/charts/{symbol}` | `MultiLineChart` | same | done | yes |
| Session list, new, open, delete | `src/app/research/page.tsx` | `/research/chat/sessions` CRUD | sessions card | same | done | no (list yes) |
| Bounded multi-turn assistant, quick intents, message thread | `src/app/research/page.tsx` | `POST /research/chat/quick`, `POST /sessions/{id}/messages` | assistant card | same | done | yes (quick chat) |
| Macro insights | `src/app/research/page.tsx` | `GET /research/insights` | insights card | same | done | no |
| Research library | `src/modules/research/api.ts` | `GET /research/library` | gateway + mock only | `lib/core/backend/backend_gateway.dart` | partial (gateway method; not surfaced on screen) | no |

## Settings

| Website page / section | Website file | Endpoint(s) | Flutter screen / widget | Flutter file(s) | Status | Tested against real backend |
|---|---|---|---|---|---|---|
| Signed-in profile header, badges, sign out all devices | `src/app/settings/page.tsx` | `GET /auth/me`, `POST /auth/logout` | `SettingsScreen` header | `lib/features/settings/presentation/settings_screen.dart` | done | yes (profile) / no (sign out all) |
| Profile tab: name, timezone, theme, watchlist, alert toggles, save | `src/app/settings/page.tsx` | `PATCH /auth/me` | `_profileTab` | same | done | no |
| Security tab: MFA setup/enable/disable/recovery codes, change password, delete account | `src/app/settings/page.tsx` | `/auth/mfa/*`, `PUT /auth/password`, `DELETE /auth/me` | `_securityTab` | same | done | no |
| Access tab: API keys create/revoke, sessions revoke | `src/app/settings/page.tsx` | `/auth/api-keys`, `/auth/sessions` | `_accessTab` | same | done | no |
| Activity tab: notifications with filters/mark read, audit trail | `src/app/settings/page.tsx` | `/notifications`, `GET /auth/audit` | `_activityTab` | same | done | yes (notifications) / no (audit) |

## Alerts inbox

| Website page / section | Website file | Endpoint(s) | Flutter screen / widget | Flutter file(s) | Status | Tested against real backend |
|---|---|---|---|---|---|---|
| Inbox with unread filter, mark read, mark all, detail sheet, deep links | `src/app/settings/page.tsx` (alerts) | `/notifications` | `AlertsScreen` | `lib/features/alerts/presentation/alerts_screen.dart` | done | yes (list) |

## Charts

| Website page / section | Website file | Endpoint(s) | Flutter screen / widget | Flutter file(s) | Status | Tested against real backend |
|---|---|---|---|---|---|---|
| Candlestick + volume + EMA 9/21, SMA 50, Bollinger, OHLC crosshair read-out, pan/pinch/double-tap reset, live last bar | `src/components/charts/CandlestickChart.tsx` | Binance klines, `GET /market/assets/{symbol}/candles` | `CandleChart` | `lib/core/widgets/charts/candle_chart.dart` | done (`swm_chart` 0.20.0, vendored patch) | yes (REST data) / no (live WS) |
| Home hero sparkline | `src/app/page.tsx` `buildSparkGeometry` | Binance klines | `Sparkline` | `lib/core/widgets/charts/sparkline.dart` | done | yes |
| Forecast trajectory area chart with interval | `src/app/forecasts/page.tsx` | `GET /predictions/{symbol}` | `AppLineChart` + band + cutoff | `lib/core/widgets/charts/app_line_chart.dart` | done | yes (data) |
| Research multi-metric chart (price + sentiment, two Y axes) | `src/app/research/page.tsx` | `GET /research/charts/{symbol}` | `AppLineChart` | `lib/core/widgets/charts/app_line_chart.dart` | done | yes |
| Sentiment history chart | `src/app/sentiment/page.tsx` | `GET /sentiment/history` | `AppLineChart` | `lib/core/widgets/charts/app_line_chart.dart` | done | yes |
| Paper equity history chart | `src/app/trading/page.tsx` | `GET /trading/portfolio/history` | `AppLineChart` (right axis) | `lib/core/widgets/charts/app_line_chart.dart` | done | yes |
| On-chain wallet cluster graph + table | `src/app/onchain/page.tsx` | `GET /onchain/wallets/{address}/graph` | `ClusterGraph` (+ existing table) | `lib/core/widgets/charts/cluster_graph.dart` | done | no (mock unit) |

## Known deviations from the website

- The app keeps its own light palette (parity prompt §3.4) instead of the website's light tokens.
- Web tables become single-column cards on narrow screens; all columns are still present.
- `research/charts` is requested with `price,sentiment,whale_volume` because the backend rejects the website's `whale` metric name (documented in `BACKEND_CHANGES_NEEDED.md`).
- The website's noise texture overlay and hover animations are not ported (cosmetic, phone-irrelevant).
- The admin console is now part of the mobile app (More → Admin Console, or the Administrator option on Sign in) with the same five sections as the website.
