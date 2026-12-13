# Changelog

All notable changes to QuantaChain Mobile are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [SemVer](https://semver.org/).

## [Unreleased] — Web Parity Rebuild

> The Flutter app was rebuilt against the QuantaChain website
> (`reference/quantachain-web/`), which is now the source of truth for
> features, data and API calls. See `docs/WEB_PARITY_MAP.md`.

### Added
- **New backend surface (2026-12-12 spec refresh)**: KYC status/submission for users plus admin KYC review, dataset explorer (redacted collection browse + JSON/CSV export), unified live feeds (RSS/NewsAPI/Reddit/X/Bluesky) and USDT deposit addresses. The admin console gained a KYC review queue (Users), Dataset Explorer (Audit) and Live Intelligence Feeds (Sources); Settings shows the user's KYC status. No existing endpoint was removed.
- **Admin console in the app** (website parity): the five admin sections (Health, Sources & Jobs, Models & Policies, Users, Audit & Logs) backed by the full `/admin/*` API surface, reachable from More → Admin Console. The Sign in screen now has a **Researcher / Administrator** option; admins land in the console and non-admins see a server-enforced access-required card.
- Website-parity gateway surface in `lib/core/backend/backend_gateway.dart`: auth/account (`/auth/me`, MFA setup/enable/disable/recovery codes, sessions, API keys, personal audit), market (`/market/overview`, assets, candles, indicators, depth, news, social), on-chain (transfers, wallet profile/graph, clusters, netflow, `/ws/onchain`), sentiment (overview, history, heatmap, events, correlation, text analyzer), predictions (matrix, per-symbol forecast, history, volatility, signals, accuracy, reports, PDF report), fraud/risk (stats, project scores, alerts + acknowledge, watched DEX pairs, blacklist check, contract scan), research (aligned charts, library, insights, chat sessions/messages, quick chat, CSV/JSON export), paper trading (mode, portfolio, equity history, orders, fills, place/cancel, reset) and notifications (list, unread count, mark read, read all).
- Binance **public** market data inside the gateway (REST tickers/klines/depth/trades and ticker/kline/depth/aggTrade streams with 1 s→15 s reconnect backoff), replacing the old "never call Binance from the app" rule, as the website does.
- Web-parity UI: Home, Markets (chart, order book, trade tape, indicators, tracked markets), Trade (paper terminal, positions/orders/fills/equity, review & confirm, unknown-execution state), On-chain (lookup, netflow, cluster graph + table, whale feed), Sentiment & News, Forecasts, Risk, Research, Settings (profile/security/access/activity), Alerts inbox, and web-style Sign in / Register / Account recovery.
- `docs/WEB_PARITY_MAP.md` (website feature → Flutter screen → verification status), `docs/BACKEND_CONTRACT.md` regenerated for the real endpoints, and `docs/BACKEND_CHANGES_NEEDED.md`.
- Bundled fonts: Anybody (headings), Hanken Grotesk (body), Azeret Mono (numbers/kickers), Prosto One (logo).

### Changed
- Brand wordmark now reads "QuantaChain" (capital Q and C) with "Chain" in the primary colour everywhere it is displayed, and the admin console uses a persistent bottom navigation bar (Health · Sources · Models · Users · Audit) instead of tabs.
- Charts now match the website: the candlestick/volume chart on Markets and Trade uses `swm_chart` (TradingView Lightweight Charts port) with EMA 9 / EMA 21 / SMA 50 / Bollinger overlays, an OHLC read-out driven by the crosshair, pan/pinch/double-tap reset, and live last-bar updates; the forecast trajectory (uncertainty band + cutoff), research multi-metric (dual axis), sentiment history and paper-equity charts use a shared `fl_chart` `AppLineChart`; the Home sparkline and On-chain cluster graph are dedicated `CustomPainter`s. Added `lib/features/markets/domain/indicators.dart` and bundled `swm_chart` 0.20.0 (Apache-2.0, locally patched at `third_party/swm_chart` for an upstream dispose bug).
- Dark theme now uses the website's tokens (`#0B0D10` canvas, `#12151A` surface, `#10B981` accent, gradient cards/buttons/inputs, radius 22 cards / 12 controls). The light theme keeps its existing palette (locked by `test/core/theme_tokens_test.dart`).
- Default theme is **Dark** (System / Dark / Light still available).
- Default backend is the real API (`USE_MOCK=false`); mock mode stays for demos/tests.
- Freshness now follows the website: market feed stale after **10 s**, paper orders blocked when the quote is older than **5 s** (replacing the 2,000 ms threshold).
- Bottom navigation is **Home · Markets · Trade · Research · More** (website parity) instead of the old five tabs.

### Removed
- The pre-parity feature layer, Supabase/FCM push infrastructure, and their tests/goldens, which were superseded by the web-parity rebuild. Background push is documented in `docs/BACKEND_CHANGES_NEEDED.md` and stays disabled until the backend supports device registration.

### Security
- Tokens remain in `flutter_secure_storage` only; the gateway redacts secrets in logs; no service-role keys are shipped.

## [Unreleased] — Phase 8 Pending Live Device UAT

> Note: Phase 8 Notifications & Supabase Realtime is code-complete and automated-test verified, pending live Supabase push/deploy and Android device checks in `.gsd/phases/8/HUMAN-UAT.md`.

### Added
- Phase 8 Notifications & Supabase Realtime (`N-RT`, `M3-ALERT`, `M5-SIGNAL`): Realtime alerts inbox with connection status, reconnect backfill and pagination; in-app notification banners; Android notification channels; `quantachain://` deep links with auth-aware routing; notification settings and permission priming; debug notification simulator (`/debug/notifications`); `docs/SUPABASE_SETUP.md` runbook.
- Phase 11 Flutter SRS-Compliant Charts (`REQ-11`, `M2-LIVE`, `M4-SENT`, `M5-FORECAST`, `M6-SAFETY`, `M9-PORTFOLIO`, `X-A11Y`):
  - Extended `lib/core/backend/backend_gateway.dart` (plus regenerated `.freezed.dart` / `.g.dart`) with backwards-compatible optional DTOs (`SentimentTrendPointDto`, `ForecastPointDto`, `PortfolioTimeframeSeriesDto`, `RiskFactorDto.riskScore`/`weightPct`) and deterministic pure-`Decimal` `MockBackendGateway` fixtures (32-candle OHLC series across `1h`/`4h`/`1D`/`1W`, 15-point forecast fan series, 7-point sentiment/geopolitical trend + composite score, scored risk factors, and `1D`/`1W`/`1M`/`1Y` portfolio series).
  - Upgraded `CandleChartCard` (`lib/core/widgets/candle_chart_card.dart`) with `EMA(12)`/`EMA(26)`, `BOLL(20, 2)`, and `RSI(14)` oscillator sub-pane toggles, multi-touch pinch-zoom, horizontal pan windowing, `'Reset'` chip, and `OhlcCandle.timestamp` wiring in `AssetDetailsScreen`, `TradeScreen`, and `InsightsScreen`.
  - Upgraded `ForecastConfidenceBandCard` (`lib/features/forecast/presentation/widgets/forecast_confidence_band_card.dart`) with an interactive `fl_chart` Forecast Fan Chart (historical trajectory, predicted trajectory, shaded `BetweenBarsData` uncertainty cone, touch scrubber, and zero-span/legacy fallback).
  - Added `SentimentGaugeCard` (`lib/features/sentiment/presentation/widgets/sentiment_gauge_card.dart` `0–100` radial gauge with `Decimal` fallback averaging) and `SentimentTrendCard` (`lib/features/sentiment/presentation/widgets/sentiment_trend_card.dart` dual-series `Sentiment index` vs `Geopolitical risk` chart) inside `SentimentScreen`.
  - Upgraded `SafetyScoreCard` (`lib/features/risk/presentation/widgets/safety_score_card.dart`) with a `0–100` `CustomPainter` radial safety gauge and upright multi-factor `fl_chart` `BarChart` preserving critical-risk lockouts and unavailable fallbacks.
  - Added `PortfolioAllocationDonutCard` (`lib/features/portfolio/presentation/widgets/portfolio_allocation_donut_card.dart` interactive `fl_chart` `PieChart` donut) and `1D`/`1W`/`1M`/`1Y` timeframe switching in `PortfolioController` & `PortfolioScreen`.
  - Expanded `test/features/accessibility_audit_test.dart` (`360x640 @ 1.3x` chart `Semantics` + `>= 44x44` hit targets), `test/core/performance_budget_test.dart` (`< 250 ms` warm frames across 8 screens including `ForecastScreen`, `SentimentScreen`, and `RiskEvidenceScreen`), chart unit/widget suites, and refreshed all `66` dark/light golden PNGs in `test/goldens/goldens/`.
### Changed
- Set `duration: Duration.zero` on `LineChartCard` (`lib/core/widgets/line_chart_card.dart`) and new/upgraded `fl_chart` widgets for deterministic golden rendering.
- Phase 11 sequential host verification gate: `dart format --output=none --set-exit-if-changed lib test integration_test` (`Formatted 222 files (0 changed) in 2.62 seconds.`), `flutter analyze` (`No issues found! (ran in 13.9s)`), `accessibility_audit_test.dart` (`6/6`), `performance_budget_test.dart` (`3/3`), standalone `flutter test --no-pub` without `--update-goldens` (`612/612` passed, including `66` dark/light goldens), and `flutter test --no-pub -d flutter-tester integration_test/app_release_smoke_test.dart` (`1/1` passed in `57s`).
### Fixed
- Phase 8 review fixes: no spurious "session expired" while signed out; Realtime channels no longer leak or flap across sign-out/reconnect; previous user's JWT cleared from the Supabase client on sign-out; release Android build now declares `INTERNET`; inbox pagination no longer skips equal-timestamp alerts; preference toggles saved in order.
### Removed
### Security
- `send-push` webhook now fails closed when `WEBHOOK_SECRET` is unset and uses private lock-screen visibility; deep links no longer mark alerts read on dispatch.
- Column-level `grant update (read_at)` on `public.notifications` (migration `0002`), realtime token caching and pre-sign-out channel/device teardown.

## [1.0.0] – 2026-11-25

> Note: Phase 8 live Supabase push/deploy (`supabase db push`, `supabase functions deploy send-push`), FCM (deferred per D-01), and physical Android device UAT remain pending in `.gsd/phases/8/HUMAN-UAT.md` and `docs/RELEASE_CHECKLIST.md`.

### Added
- Phase 10 Hardening & Release (`REQ-10`):
  - Unified end-to-end release smoke integration test (`integration_test/app_release_smoke_test.dart`) driving Auth → Core Tabs → Trading timeout (`Execution status unknown`) → Intelligence → Settings (`1.0.0`) → Sign out inside `QuantaChainApp`.
  - Automated lifecycle & disposal leak suite (`test/core/lifecycle_disposal_test.dart`) verifying zero leaked timers, stream subscriptions, or `WidgetsBindingObserver` registrations across 10 per-owner probes and 3 consecutive full-app mount/sign-out cycles.
  - Automated performance budget suite (`test/core/performance_budget_test.dart`) verifying `LivePricesNotifier` 250 ms burst coalescing (200 ticks across 10 symbols), `MarketsScreen` per-symbol rebuild isolation, and warm frame-build timing budgets across `HomeScreen`, `MarketsScreen`, `AssetDetailsScreen`, `PortfolioScreen`, and `SettingsScreen`.
  - Automated Theme Token Rule guard (`test/core/theme_tokens_rule_test.dart`) scanning `lib/` outside `lib/core/theme/` for raw `Color(0x...)` and `Colors.*` usages.
  - Release `/debug/*` route-guard tests (`isDebugRoute` and `computeAuthRedirect(allowDebugRoutes: false/true)` across `/debug/notifications`, `/debug/gallery`, `/debug/backend`, and `/debug/sample-home`) in `test/features/auth/auth_unit_test.dart`.
  - Expanded `Redactor` (`lib/core/logging/redactor.dart`) and `test/core/redactor_test.dart` coverage for `%40`-encoded `otpauth://` emails, standalone JWTs, `access_token`/`refresh_token`/`otp`/`x-webhook-secret`, Bitcoin `bc1`/`1`/`3` addresses, and `AppLogger` + `FileLogSink` disk integration.
  - Conditional `android/key.properties` release keystore signing in `android/app/build.gradle.kts` with automatic debug-signing fallback when `key.properties` is absent.
  - Release verification, keystore signing, on-device 60 fps profile smoke, and Phase 8 handoff checklist in `docs/RELEASE_CHECKLIST.md`.

### Changed
- Bumped `pubspec.yaml` to `1.0.0+10` and `BackendConfig.currentAppVersion` to `'1.0.0'` in `lib/core/backend/backend_gateway.dart` (preserving root GSD framework `VERSION` at `1.6.0`).
- Aligned `NotificationsCoordinator` `kAppVersion` default (`lib/core/notifications/notifications_coordinator.dart`) to `BackendConfig.currentAppVersion` (preserving `--dart-define=APP_VERSION` overrides) with unit verification in `test/core/notifications/notifications_coordinator_test.dart`.
- Renamed Android `namespace`, `applicationId`, and `MainActivity` package from `com.example.quantachain` to `com.quantachain.mobile` (`android/app/build.gradle.kts`, `android/app/src/main/kotlin/com/quantachain/mobile/MainActivity.kt`), and updated ADB `force-stop` runbooks in `docs/SUPABASE_SETUP.md`, `.gsd/phases/8/HUMAN-UAT.md`, and `.planning/phases/08-notifications-supabase-realtime/08-HUMAN-UAT.md`.
- Updated `README.md` (`v1.0.0+10`, retail/admin role summary, `com.quantachain.mobile` APK build & signing docs, and all `--dart-define` keys including `APP_VERSION` and `APP_MIN_VERSION`).
- Finalized `docs/REQUIREMENTS_TRACE.md` with `REQ-10` hardening traceability, smoke/performance test links, and the formal post-`1.0.0` `X-L10N` waiver recorded in `.gsd/DECISIONS.md`.

### Fixed
- Hardened `Redactor` (`lib/core/logging/redactor.dart`) with `_encodedEmail` masking so `%40`-encoded emails inside `otpauth://` URIs redact cleanly to `[REDACTED_EMAIL]`.
- Hardened root `.gitignore` to exclude `*.keystore` alongside `*.jks` and `key.properties`.

### Verification
- `dart format --output=none --set-exit-if-changed lib test integration_test`: exit `0` (`Formatted 218 files (0 changed) in 3.19 seconds.`).
- `flutter analyze`: exit `0` (`No issues found! (ran in 80.4s)`).
- `flutter test` (full suite without `--update-goldens`): exit `0` (`590/590` passed, including all `66` dark & light goldens across 6 golden files, `lifecycle_disposal_test.dart`, `performance_budget_test.dart`, `theme_tokens_rule_test.dart`, `redactor_test.dart`, `accessibility_audit_test.dart`, and all feature E2E flows).
- `flutter test -d flutter-tester integration_test/app_release_smoke_test.dart`: exit `0` (`1/1` passed in `22s`).
- `flutter build apk --release`: exit `0` (`build/app/outputs/flutter-apk/app-release.apk`, `58.4MB`, package ID `com.quantachain.mobile`).
- Static architecture invariants: `0` raw color matches outside `lib/core/theme/`, `0` external URL/network matches outside `lib/core/backend/`, `0` `com.example.quantachain` matches across `android/`, `lib/`, `test/`, `integration_test/`, and `docs/SUPABASE_SETUP.md` (outside Gradle build caches).
- Pending live UAT: Phase 8 live Supabase `db push`, `send-push` deploy, FCM (deferred per D-01), and physical Android device checks remain open in `.gsd/phases/8/HUMAN-UAT.md`.

## [0.9.0] – 2026-11-25

### Added
- Phase 9 Settings, Diagnostics & Accessibility (`REQ-09`, `M1-FE2`, `M1-FE3`, `M1-FE4`, `M1-EXTRA`, `L-LOG`, `X-DEMO`, `X-A11Y`):
  - Complete `SettingsScreen` (`lib/features/settings/presentation/settings_screen.dart`) matching `Design/mobile/Settings/Dark.png` with `DemoBadge`, `auth.isAdmin` notice banner, account & preference summary rows, `Exchange connection` / `Review freshness status` / `Notifications` / `Preview alert inbox` navigation, OS-disabled notification warning banner + `Open system settings` + resume-lifecycle refresh, `ThemeModeSelector`, Diagnostics section (app version `0.9.0`, environment, feed status, realtime status, log summary, share & `ConfirmSheet`-guarded clear), `kDebugMode` `MockScenarioSheet` hook, and `'Sign out'` CTA.
  - `SettingsController` (`lib/features/settings/presentation/settings_controller.dart`) with parallel load, generation guard, `realtimeStatus` stream subscription, `exchangeConnectionRevisionProvider` reactivity, diagnostics bundle summary building, and log clearing.
  - `ManageProfileSheet` (`lib/features/settings/presentation/widgets/manage_profile_sheet.dart`), `MfaEnableSheet` & `MfaDisableSheet` (`lib/features/settings/presentation/widgets/mfa_sheets.dart` with deterministic 21x21 `CustomPainter` QR preview, clipboard copy, and TOTP verification), and debug `MockScenarioSheet` (`lib/features/settings/presentation/widgets/mock_scenario_sheet.dart`).
  - `DiagnosticsShareService` (`lib/core/logging/diagnostics_share_service.dart`) and `FileLogSink` extensions (`listFiles`, `totalSizeBytes`, `readRedactedTail`, `clearLogs` in `lib/core/logging/file_log_sink.dart`) + `AppLogger.sink` / `fileLogSinkProvider` (`lib/core/logging/app_logger.dart`) guaranteeing `Redactor.redact` sanitization across diagnostics summaries and log tails before sharing via `share_plus`.
  - `MockBackendGateway` & `AuthController` Phase 9 extensions (`_pendingMfaEnable` gating until `verifyMfa('123456')`, validated `disableMfa` and `updateProfile`, `recordedAuditEvents` inspection, and `profile_update`/`mfa_enable`/`mfa_disable` audit events).
  - Phase 9 test suites: `test/core/diagnostics_share_service_test.dart`, `test/features/settings/settings_controller_test.dart`, `test/features/settings/settings_screen_test.dart`, `test/features/settings_flow_test.dart`, `test/features/accessibility_audit_test.dart` (`360x640` @ `1.3x` dark/light overflow, `>= 44x44` hit targets, and chart/risk `Semantics`), and `test/goldens/settings_golden_test.dart` (dark/light goldens for `SettingsScreen` and `NotificationSettingsScreen`).

### Changed
- `pubspec.yaml` version bumped to `0.9.0+9` and `BackendConfig.currentAppVersion` synced to `'0.9.0'` in `lib/core/backend/backend_gateway.dart`.
- Updated `AccountQuickScreen` (`lib/features/settings/presentation/account_quick_screen.dart`) to delegate to `SettingsScreen`.
- Reconciled `docs/REQUIREMENTS_TRACE.md` (`N-PUSH`, `N-RT`, `M1-FE2`, `M1-FE3`, `M1-FE4`, `M1-EXTRA`, `X-DEMO`, `X-A11Y`, `L-LOG`, keeping `X-L10N` unextracted) and logged Phase 9 in `docs/DEV_LOG.md` (full-suite host gate verification and `test/goldens/settings_golden_test.dart` refresh queued immediately after Plan 9.8's version bump).

### Fixed
- Hardened `AppScaffold` (`onTitleLongPress`), `AppBottomNav` (`99+` / `1.3x` text-scale badge clearance preserving `1.0x` goldens), `ThemeModeMenuButton` (`>= 44x44` touch target & `Semantics`), `ConfirmSheet` (scrollable with `viewInsets` clearance), `NotificationSettingsScreen` (`DemoBadge`, full-row `>= 44px` tap target, merged `Semantics`), and explicit `>= 44x44` hit-target constraints across `AlertsScreen`, `AlertDetailsScreen`, `MarketsScreen`, `AssetDetailsScreen`, `SignInScreen`, and `RegisterScreen`.

## [0.7.0] – 2026-11-23

### Added
- Phase 7 Intelligence & On-Chain Analytics (`REQ-07`, `M3-FEED`, `M3-WATCH`, `M3-WALLET`, `M4-SENT`, `M5-FORECAST`, `M5-REPORT`, `M5-SIGNAL`, `M6-SAFETY`, `M6-SCAN`, `M6-LOCK`, `M8-CHAT`, `M8-EXPORT`, `X-DEMO`):
  - Enriched `MockBackendGateway` Phase 7 endpoints (`scanContract` 7-factor breakdown, `getSentimentHeatmap` sector/range filtering, `getNews` symbol filtering, `getOnchainTransfers` + `@visibleForTesting emitMockOnchainTransfer`, multi-turn `sendResearchChat` + `getResearchHistory` seeded with PNG-aligned `'conv-demo-1'`), `ReportShareService` (`DeviceReportShareService` + `reportShareServiceProvider` with path-traversal sanitization in `lib/core/utils/report_share_service.dart`), and `OnchainAddressValidator` (`lib/features/onchain/domain/onchain_address_validator.dart`) for Bitcoin, EVM, and Solana addresses.
  - Research Portal (`lib/features/research/presentation/`): `ResearchChatController`, `ResearchHistoryController`, `ResearchExportController`, `InsightsController`, `ResearchChatScreen` matching `Design/mobile/Research/Dark.png`, numbered `ResearchSourceCard` citations, `UserQuestionBubble`, `ResearchBriefCard`, `ResearchExportSheet` (PDF/CSV via `ReportShareService`), `ResearchHistoryScreen`, `InsightsScreen` (`1h`/`4h`/`1D`/`1W` OHLC chart + asset selector), and 6-item Intelligence Hub.
  - Risk & Fraud (`lib/features/risk/presentation/`): `RiskEvidenceController`, `ContractScanController`, `ReportTokenController`, `SafetyScoreCard` with 3-zone score bar & unavailable fallback, `RiskEvidenceScreen` matching `Design/mobile/Risk evidence/Dark.png` with non-dismissible critical risk lockout, `ContractScanScreen` with structured vulnerability breakdown (`Compiler`, `Honeypot`, `Mintable`, `Liquidity lock`, `Owner privileges`, `Liquidity`, `Contract audit`), and `ReportSuspiciousTokenSheet` + standalone `ReportSuspiciousTokenScreen`.
  - On-Chain Analytics (`lib/features/onchain/presentation/`): `WhaleTrackerController` (live transfer stream + 100-entry cap + `Decimal` threshold filters), `WatchlistController`, `WalletDetailController`, `ClusterGraphController`, `WhaleTrackerScreen`, `WhaleTransferTile`, `TransferCommentarySheet` (with interpretation limitations banner), `WatchlistScreen` (chain-validated add sheet & `ConfirmSheet`/swipe removal), `WalletDetailScreen`, and `ClusterGraphScreen` + `ClusterGraphPainter` (`CustomPainter` with pattern-inference warning banner).
  - Sentiment & Macro (`lib/features/sentiment/presentation/`): `SentimentController` (parallel `.wait` loading and sector/range/token filtering), `SentimentHeatmapMatrix` (responsive 2/3-column `Decimal` color-graded tiles), and `SentimentScreen` with mandatory indicator-only disclaimer, geopolitical impact card, trending topics, and filtered news feed.
  - Forecasts & Trade Signals (`lib/features/forecast/presentation/`): `ForecastController`, `SignalSubscriptionController`, `ForecastConfidenceBandCard` (pure `Decimal` implied delta & custom uncertainty band), `ForecastScreen` (confidence band, volatility outlook, model limitations, token PDF export), and `SignalSubscriptionScreen` (4h/24h/Weekly cadences with zero financial-advice wording).
  - Complete Phase 7 routing & deep links in `lib/core/router/app_router.dart` (replacing `ResearchPlaceholderScreen` in Shell Branch 3 with `ResearchChatScreen`, `/research/history`, `/research/insights`, `/risk/:tokenAddress`, `/risk/scan` & `/risk/report` redirects, `/contract-scan`, `/report-token`, `/whales`, `/watchlist`, `/wallet/:address`, `/clusters`, `/sentiment`, `/forecast/:symbol`, `/signals`), plus Intelligence Hub entry points on `HomeScreen` and `AssetDetailsScreen`.
  - Phase 7 unit, widget, router/auth, E2E flow & `360x640` @ `1.3x` dark/light overflow matrix (`test/features/intelligence_flow_test.dart`), and 26-case dark/light golden test suite (`test/goldens/intelligence_golden_test.dart`).

### Changed
- `pubspec.yaml` version bumped to `0.7.0+7` and `BackendConfig.currentAppVersion` synced to `'0.7.0'` in `lib/core/backend/backend_gateway.dart`.
- Removed `lib/features/research/presentation/research_placeholder_screen.dart` upon wiring `ResearchChatScreen` into Shell Branch 3.
- Updated `docs/REQUIREMENTS_TRACE.md` and `docs/DEV_LOG.md` for Phase 7 completion (`dart format`, `flutter analyze`, and `flutter test` full host quality gate queued outside sandbox).

## [0.6.0] – 2026-11-23

### Added
- Phase 6 Trading Execution (`REQ-06`, `M1-FE3`, `M2-FRESH`, `M6-LOCK`, `M9-EXCH`, `M9-ORDER`, `M9-UNKNOWN`, `X-DEMO`):
  - Hardened `MockBackendGateway` order fixtures (`QC-DEMO-1042` unknown, `QC-DEMO-1041` partial fill, `QC-DEMO-1040` filled, `QC-DEMO-1039` rejected), client order ID idempotency, `DEMO` critical-risk enforcement, withdrawal-permission validation, `logAudit` hooks in `ExchangeRepository` & `TradeRepository`, and `PendingOrderStorage` (`PrefsPendingOrderStorage`) in `lib/features/trade/data/pending_order_storage.dart`.
  - Pure `Decimal` trading domain validation & quote engine (`lib/features/trade/domain/trade_validation.dart` with `ExchangeTradeRules`, `ClientOrderIdGenerator`, `TradeQuote`, `TradeValidator`, and `TradeDriftHelper` 0.5% threshold) plus `ExchangeValidators` (`lib/features/exchange/domain/exchange_validators.dart`).
  - `ExchangeSetupController` & `ExchangeSetupScreen` (`lib/features/exchange/presentation/`) with withdrawal-permission rejection, masked secrets, controller wiping, `ConfirmSheet` disconnect, and M1-FE3 `exchange_connect` / `exchange_disconnect` audit logging.
  - `TradeController` & `TradeScreen` (`lib/features/trade/presentation/`) with `CandleChartCard`, `Buy`/`Sell` and `Market`/`Limit`/`Stop-Loss` dynamic order forms, pure `Decimal` inline validation, disconnected `'Connect exchange'` CTA, and stale-feed/critical-risk `'Order submission disabled'` lockouts.
  - `ReviewOrderController` & `ReviewOrderScreen` (`lib/features/trade/presentation/`) without `AppBottomNav`, enforcing >= 0.5% live price-drift re-confirmation, >10% far-from-market confirmation checkbox, pre-submit `PendingOrderStorage` persistence, synchronous single-flight double-tap protection, `order_place` audit events, and timeout routing.
  - `OrderStatusController`, `OrderStatusScreen`, and `PendingOrderResolver` (`lib/features/trade/presentation/`) handling `Execution status unknown` without auto-resubmission, `PopScope` + `ConfirmSheet` back-navigation warning while unknown, live `/ws/orders` + polling sync, `ConfirmSheet`-guarded order cancellation, and cold-start resolution wired into `lib/main.dart`.
  - `OrdersListController`, `OpenOrdersScreen`, and `OrderHistoryScreen` (`lib/features/trade/presentation/`) with live `/ws/orders` updates, `ConfirmSheet`-guarded cancellation, `ConflictFailure` refresh, and rejected-reason visibility.
  - Full Phase 6 routing (`lib/core/router/app_router.dart`) and `PortfolioScreen` (`lib/features/portfolio/presentation/portfolio_screen.dart`) `'Trading & orders'` section & unresolved-order banner.
  - Phase 6 unit, widget, E2E flow & `360x640` @ `1.3x` overflow matrix (`test/features/trading_flow_test.dart`), spec §10 integration test (`integration_test/trading_flow_test.dart`), and dark/light golden test suite (`test/goldens/trading_golden_test.dart`).

### Changed
- `pubspec.yaml` version bumped to `0.6.0+6` and `BackendConfig.currentAppVersion` synced to `'0.6.0'` in `lib/core/backend/backend_gateway.dart`.
- Updated `docs/REQUIREMENTS_TRACE.md` and `docs/DEV_LOG.md` for Phase 6 completion (`dart format`: 132 files, 0 changed; `flutter analyze`: 0 issues; `flutter test`: `270/270` passed including dark & light trading goldens).

## [0.5.0] – 2026-11-22

### Added
- Phase 5 Core Tabs (`REQ-05`, `M2-LIVE`, `M2-FRESH`, `M3-ALERT`, `M9-PORTFOLIO`, `X-DEMO`):
  - `AppFormatters` (`lib/core/utils/formatters.dart`) with `Decimal`-only price, compact USD, 8-decimal quantity, signed USD/percent, integer, latency, UTC timestamp, and relative time formatting, plus `Debouncer` (`lib/core/utils/debouncer.dart`) for 300 ms query coalescing.
  - `FeedStatusBanner` and `orderLockReasonProvider` (`lib/core/widgets/freshness_banner.dart`) surfacing stale-feed (> 2,000 ms) and offline-cached warnings across all core tabs.
  - `OfflineCache` (`HiveOfflineCache` and `InMemoryOfflineCache` in `lib/core/cache/offline_cache.dart`) warmed during startup in `main.dart` and cleared on sign out in `AuthController.signOut()`.
  - 250 ms trailing-window throttled `LivePricesNotifier`, `livePricesProvider`, and `livePriceForSymbolProvider` (`lib/features/markets/presentation/live_prices_provider.dart`).
  - Live `HomeScreen` and `HomeController` (`lib/features/home/presentation/`) with BTC glance chart, BTC/ETH watchlist, critical risk alert summary card, admin notice banner, and offline/cache fallback.
  - `MarketsScreen`, `MarketsController`, `AssetDetailsScreen`, and `AssetDetailsController` (`lib/features/markets/presentation/`) with 300 ms debounced search, candle + volume chart (`1h`/`4h`/`[1D]`/`1W`), market metrics, risk evidence card, and stale/critical order submission lockout.
  - `AlertsScreen`, `AlertsController`, `AlertDetailsScreen`, and `AlertDetailsController` (`lib/features/alerts/presentation/`) with unread count badge, Realtime `id`/`dedupeKey` deduplication, optimistic read marking, 1-minute relative timestamp refresh, and `NotFoundFailure` handling.
  - `PortfolioScreen` and `PortfolioController` (`lib/features/portfolio/presentation/`) with hero total value, today + 1M PnL, 1M performance chart, holdings allocation drill-down, offline fallback, and exchange connection inspection sheet.
  - Full-screen `StaleFeedScreen` and `OfflineScreen` (`lib/features/system/presentation/`) without `AppBottomNav`, disabling trading during staleness and supporting demo recovery and cached-snapshot checks.
  - 5-tab `MainShellScreen` (`StatefulShellRoute.indexedStack`), `ResearchPlaceholderScreen`, `AccountQuickScreen` (`/settings`), and Phase 5 router integration (`lib/core/router/app_router.dart`), replacing `PlaceholderHomeScreen`.
  - Phase 5 unit, widget, router, end-to-end Core Tabs journey & `360x640` @ `1.3x` overflow matrix (`test/features/core_tabs_flow_test.dart`), and dark/light golden suite (`test/goldens/core_tabs_golden_test.dart`).

### Changed
- `pubspec.yaml` version bumped to `0.5.0+5` and `BackendConfig.currentAppVersion` synced to `'0.5.0'` in `lib/core/backend/backend_gateway.dart`.
- Updated `docs/REQUIREMENTS_TRACE.md` and `docs/DEV_LOG.md` for Phase 5 completion (`dart format`, `flutter analyze` 0 issues, and `174/174` `flutter test` cases passing including dark & light goldens).

## [0.4.0] – 2026-11-11

### Added
- System / Dark / Light 3-way `ThemeModeSelector` and `ThemeModeMenuButton` (`lib/core/widgets/theme_mode_selector.dart`) plus `cycleThemeMode()` on `ThemeModeNotifier`, wired into Placeholder Home, Widget Gallery, and Sample Home.
- Phase 4 authentication (`M1-FE1`–`M1-FE4`):
  - `AuthValidators` (`lib/core/utils/validators.dart`) for email, password (8+ chars, strength rating), confirm password, name, and OTP paste space/dash cleaning.
  - `SecureTokenStorage` (`lib/features/auth/data/token_storage.dart`) persisting JWT access/refresh tokens exclusively in `flutter_secure_storage`.
  - `AuthController` (`lib/features/auth/presentation/auth_controller.dart`) managing cold-start session restore, 5-attempt 30 s login lockout countdown, double-tap submit guard, OAuth cancel/conflict handling, MFA 5-attempt reset, `sessionExpired` notice + intended-route resume, audit events (`sign_in`, `mfa_verify`, `sign_out`), and clean sign out (clearing tokens, Hive cache, Supabase realtime, and Riverpod state).
  - Screens (`SignInScreen`, `RegisterScreen`, `VerifyIdentityScreen`, `AccountRecoveryScreen`, `PlaceholderHomeScreen`) matching `design/mobile/Sign in/Dark.png` and `Verify identity/Dark.png` with §3.5 fixes (no bottom nav on auth screens, Google/GitHub OAuth, Create account link, admin banner).
  - `go_router` auth redirect guard (`computeAuthRedirect`) with `refreshListenable` and deep-link `intendedRoute` preservation.
  - Mock accounts in `MockBackendGateway` (`demo@quantachain.app`, `admin@quantachain.app`, `locked@quantachain.app`, `unverified@quantachain.app`), documented in `README.md`.
  - Unit, widget, dark/light golden (`SignInScreen`, `VerifyIdentityScreen`, `RegisterScreen`, `AccountRecoveryScreen`, lockout & session-expired), and integration tests (`integration_test/auth_flow_test.dart`).

### Changed
- `pubspec.yaml` version bumped to `0.4.0+4`; `main.dart` initializes `Hive` and restores auth session inside the 3 s native splash cap.

## [0.3.0] – 2026-11-11

### Added
- Phase 3 backend gateway in single interface file `lib/core/backend/backend_gateway.dart` (plus generated `.freezed.dart` / `.g.dart`):
  - `BackendConfig` reading `USE_MOCK`, `API_BASE_URL`, `WS_BASE_URL`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `APP_MIN_VERSION` from `--dart-define`.
  - `Endpoints` covering all REST paths, WebSocket channels (`/ws/prices`, `/ws/onchain`, `/ws/orders`, `/ws/alerts`), and Supabase table/channel names.
  - `freezed` + `json_serializable` DTOs for every endpoint using `Decimal` strings for all money, prices, quantities, and percentages, and UTC `DateTime` timestamps.
  - `HttpBackendGateway` with `Authorization` + `X-Request-Id` headers, single-flight 401 token refresh, GET-only exponential backoff retry, `AppLogger` redacted logging, full `Failure` mapping (including `UnknownExecutionFailure` on order submit timeout), WebSocket manager (20 s heartbeat, backoff reconnect, auto-resubscribe, `connectionStateStream`), and Supabase Realtime/notifications/preferences/push-device integration via `POST /auth/realtime-token`.
  - `MockBackendGateway` with exact PNG fixtures, 1 s live price ticks, and all 10 `MockScenario` modes (`normal`, `slowNetwork`, `stale`, `offline`, `serverError`, `orderTimeout`, `criticalRisk`, `sessionExpired`, `rateLimited`, `mfaRequired`).
  - `backendGatewayProvider` and stream providers.
- `FreshnessMonitor` in `lib/core/connectivity/freshness_monitor.dart` tracking `staleThresholdMs` (2,000 ms) and `connectivity_plus` `isOnline`.
- Thin feature repositories in `lib/features/<feature>/data/` (14 features) delegating exclusively to `BackendGateway`.
- Supabase SQL migration (`supabase/migrations/0001_notifications.sql` with RLS and `supabase_realtime` publication) and `send-push` Deno Edge Function (`supabase/functions/send-push/index.ts`).
- Complete FastAPI team specification in `docs/BACKEND_CONTRACT.md`.
- Debug-only `/debug/backend` diagnostic screen (`DebugBackendScreen`) with live ticks, `isStale`, connection state, and scenario switching.
- Unit & widget tests for error mapping, single-flight refresh, GET-only retry, `Decimal` JSON round-trip, all 10 `MockScenario` modes, WebSocket reconnect/resubscribe, `FreshnessMonitor`, `DebugBackendScreen`, and static single-backend-file enforcement (`single_backend_file_test.dart`).

### Changed
- `pubspec.yaml` version bumped to `0.3.0+3`; `main.dart` calls `SupabaseConfig.initializeIfConfigured()`.

## [0.2.0] – 2026-11-11

### Added
- Phase 2 design system: `AppColors` `ThemeExtension` (dark §3.1 and WCAG AA light §3.2), `AppText` with bundled Inter (400/500/600) and tabular figures, `AppSpacing`, `AppTheme` (Material 3 dark & light), and pre-launch `ThemeMode` persistence (X-DEMO).
- Shared widgets in `lib/core/widgets/`: `AppScaffold`, `AppCard`, `PrimaryButton`, `SecondaryButton`, `AppTextField`, `KeyValueRow`, `PriceText`, `ChangeText`, `LineChartCard`, `CandleChartCard` (1h/4h/1D/1W selector + volume bars), `StatusBanner`, `EmptyState`, `ErrorState`, `SkeletonLoader`, `FreshnessBadge`, `DemoBadge`, `ConfirmSheet`, `AppBottomNav`, and `AppLogoMark`.
- Branding & native splash: adaptive/monochrome launcher icons, dark/light native splash with 3 s bootstrap cap and 200 ms crossfade when saved theme differs from system, and Android notification small icon (`ic_stat_quantachain`, accent `#176B45`).
- Debug-only widget gallery at `/debug/gallery` (`kDebugMode`) with live dark/light toggle, plus static `SampleHomeScreen` matching `design/mobile/Home/Dark.png`.
- Unit, widget, and dark/light golden tests for theme loading, WCAG AA contrast, shared widgets, gallery, and sample Home.

### Changed
- `pubspec.yaml` version bumped to `0.2.0+2`; moved `flutter_native_splash` to runtime dependencies.
- Light-mode `textMuted` (`#5E6A64`), `positive` (`#157848`), and `warning` (`#945E00`) darkened for WCAG AA 4.5:1 contrast across `bg`, `surface`, and `surfaceAlt`.

### Fixed
- Replaced `Colors.transparent` in `AppBottomNav`, `PrimaryButton`/`SecondaryButton`, and `AppCard` with `MaterialType.transparency` so zero `Color(0x` or `Colors.` references exist outside `lib/core/theme/`.
- Wrapped chart x-axis `timeLabels` in `Flexible` + `FittedBox` inside `LineChartCard` and `CandleChartCard` to eliminate a 74 px `RenderFlex` overflow on 360×640 screens at text scale 1.3.
- Refined `SampleHomeScreen`, `LineChartCard` (6 gridlines, `textSecondary` labels, 112 px height, removed unprompted top-right `DemoBadge`), and `AppBottomNav` (2 px pill gap, `gridLine` top border) to match `design/mobile/Home/Dark.png`.

## [0.1.0] – 2026-11-11

### Added
- Phase 1 setup: package set, folder structure, strict lints (E-FAIL, L-LOG).
- `AppLogger` with console output and a rotating file sink (5 files x 2 MB) and redaction of emails, tokens, secrets, MFA codes and wallet addresses (L-LOG).
- Sealed `Failure` hierarchy and `ErrorMapper` (E-FAIL).
- Global error hooks (`FlutterError.onError`, `PlatformDispatcher.onError`, `runZonedGuarded`) and a generic error widget instead of the red screen.
- `lib/core/backend/backend_gateway.dart` placeholder: the single external-interface file (§5). No endpoints yet.
- Docs: `DEV_LOG.md`, `REQUIREMENTS_TRACE.md`, `BACKEND_CONTRACT.md` (stub), `README.md` run instructions.
- Registered `assets/branding/logo_mark.svg`.

### Changed
- Android: minSdk 23, app label "QuantaChain", portrait only, core library desugaring.
- iOS: display name "QuantaChain", portrait only on iPhone.
- Moved branding files from `assets/branding/assets/branding/` to `assets/branding/`.
- `pubspec.yaml` version set to `0.1.0+1`.
- Dropped `riverpod_annotation`/`riverpod_generator`: they conflict with `freezed` 3 and `json_serializable` on Dart 3.11. Plain Riverpod providers are used.
- Android build: Gradle wrapper set to 9.5.0 (AGP 8.11.1 is not compatible with Gradle 9.6+). `appAuthRedirectScheme` placeholder added for `flutter_appauth`.
- Upgraded `flutter_native_splash` to 2.4.7 and `flutter_launcher_icons` to 0.14.4.

### Security
- `.gitignore` now excludes `.env`, `google-services.json`, `GoogleService-Info.plist`, keystores.

