# QuantaChain App ↔ Backend Contract

> The contract the Flutter app actually uses. Base path `/api/v1`; base URL from
> `--dart-define=API_BASE_URL` (host only). Source of truth for the client:
> `lib/core/backend/backend_gateway.dart` (`Endpoints`).
>
> The full live server reference is `docs/BACKEND_API_REFERENCE.md` (generated
> from `docs/openapi_quantachain.json`). The website reference is
> `reference/quantachain-web/src/modules/*/api.ts`.

## Conventions

- **Auth:** `Authorization: Bearer <access_token>` except auth calls marked
  *skip auth* (`/auth/login`, `/auth/register`, `/auth/mfa/verify`,
  `/auth/oauth/*`, `/auth/refresh`, `/auth/password/forgot`,
  `/auth/password/reset`).
- **Refresh:** on `401`, `POST /auth/refresh { refresh_token }` once
  (single-flight); retry the failed request once. On failure the session is
  cleared.
- **Money / quantity / percentages:** the backend sends JSON numbers. The app
  converts them to `Decimal` at the DTO boundary and never uses `double` for
  money.
- **Timestamps:** ISO-8601 UTC.
- **Pagination:** `{ items, total, limit, offset, has_more? }`.
- **Errors:** `{ "error": { code, message, details, request_id } }` or
  `{ "detail": ... }`; mapped to the sealed `Failure` model
  (`lib/core/errors/failure.dart`).
- **Files:** `GET /research/export/{symbol}` and report downloads return raw
  text/bytes, not JSON.

## Endpoints used by the app

| Module | Method | Path | Request | Response | Auth | Used by |
|---|---|---|---|---|---|---|
| Auth | POST | `/auth/register` | `{ email, password, full_name? }` | `AuthResponse` | no | Register |
| Auth | POST | `/auth/login` | `{ email, password }` | `AuthResponse` | no | Sign in |
| Auth | POST | `/auth/mfa/verify` | `{ mfa_token, code }` | `AuthResponse` | no | Verify identity |
| Auth | GET | `/auth/oauth/{provider}/start` | – | `{ provider, authorization_url, state }` | no | OAuth |
| Auth | GET | `/auth/oauth/{provider}/callback` | `?code=&state=` | `AuthResponse` | no | OAuth callback |
| Auth | POST | `/auth/refresh` | `{ refresh_token }` | `{ access_token, refresh_token, … }` | no | Token refresh |
| Auth | POST | `/auth/logout` | `{ refresh_token, all_devices }` | 204 | yes | Sign out |
| Auth | POST | `/auth/password/forgot` | `{ email }` | `{ message }` | no | Account recovery |
| Auth | POST | `/auth/password/reset` | `{ token, new_password }` | 204 | no | Reset password |
| Auth | PUT | `/auth/password` | `{ current_password, new_password }` | 204 | yes | Settings |
| Auth | GET | `/auth/me` | – | `UserPublic` | yes | Session restore, Settings |
| Auth | PATCH | `/auth/me` | `{ full_name?, preferences? }` | `UserPublic` | yes | Settings |
| Auth | DELETE | `/auth/me` | – | 204 | yes | Settings danger zone |
| Auth | POST | `/auth/mfa/setup` | – | `{ secret, otpauth_uri, issuer }` | yes | Settings |
| Auth | POST | `/auth/mfa/enable` | `{ code }` | `{ recovery_codes, message }` | yes | Settings |
| Auth | POST | `/auth/mfa/disable` | `{ code?, password? }` | 204 | yes | Settings |
| Auth | POST | `/auth/mfa/recovery-codes` | `{ code }` | `{ recovery_codes, message }` | yes | Settings |
| Auth | GET | `/auth/sessions` | – | `SessionPublic[]` | yes | Settings |
| Auth | DELETE | `/auth/sessions/{id}` | – | 204 | yes | Settings |
| Auth | GET | `/auth/api-keys` | – | `ApiKeyPublic[]` | yes | Settings |
| Auth | POST | `/auth/api-keys` | `{ name, scopes }` | `ApiKeyPublic` (with `key` once) | yes | Settings |
| Auth | DELETE | `/auth/api-keys/{id}` | – | 204 | yes | Settings |
| Auth | GET | `/auth/audit` | `?limit=&offset=` | `Page<AuditLogPublic>` | yes | Settings |
| Market | GET | `/market/overview` | `?limit=` | `MarketOverview` | – | Home |
| Market | GET | `/market/assets` | `?tab=&limit=` | `AssetRow[]` | – | Home, Markets |
| Market | GET | `/market/assets/{symbol}` | – | asset detail (`row`, `asset`, …) | – | Markets |
| Market | GET | `/market/assets/{symbol}/candles` | `?interval=&limit=` | `CandleSeries` | – | Markets, Trade |
| Market | GET | `/market/assets/{symbol}/indicators` | `?interval=` | `TechnicalIndicatorsOut` | – | Markets |
| Market | GET | `/market/assets/{symbol}/depth` | `?limit=` | `MarketDepthOut` | – | Markets, Trade |
| Market | GET | `/market/news` | `?symbol=&limit=&offset=` | `Page<NewsOut>` | – | Home, Sentiment |
| Market | GET | `/market/social` | `?symbol=&limit=&offset=` | `Page<SocialOut>` | – | Sentiment |
| On-chain | GET | `/onchain/transfers` | `?symbol=&min_usd=&limit=&offset=` | `Page<WhaleTransferOut>` | – | On-chain |
| On-chain | GET | `/onchain/transfers/{txHash}` | – | `WhaleTransferOut[]` | – | On-chain |
| On-chain | GET | `/onchain/wallets/{address}` | – | `WalletProfileOut` | – | On-chain |
| On-chain | GET | `/onchain/wallets/{address}/graph` | – | `ClusterGraphOut` | – | On-chain |
| On-chain | GET | `/onchain/clusters` | `?limit=` | `WalletProfileOut[]` | – | On-chain |
| On-chain | GET | `/onchain/netflow/{symbol}` | – | `NetflowOut` | – | On-chain |
| On-chain | WS | `/ws/onchain` | `?token=` | JSON frames | yes | On-chain status |
| Sentiment | GET | `/sentiment/overview` | – | `SentimentOverviewOut` | – | Sentiment |
| Sentiment | GET | `/sentiment/history` | `?symbol=&limit=` | `SentimentSnapshotOut[]` | – | Sentiment |
| Sentiment | GET | `/sentiment/heatmap` | – | `GeoHeatmapOut` | – | Sentiment |
| Sentiment | GET | `/sentiment/events` | `?limit=&offset=` | `Page<GeoEventOut>` | – | Sentiment |
| Sentiment | GET | `/sentiment/correlation` | `?symbol=` | `CorrelationOut` | – | Sentiment |
| Sentiment | POST | `/sentiment/analyze` | `{ text, symbol? }` | `TextAnalyzeOut` | yes | Sentiment |
| Prediction | GET | `/predictions` | – | `MatrixOut` | – | Forecasts |
| Prediction | GET | `/predictions/{symbol}` | – | `SymbolForecastOut` | – | Forecasts |
| Prediction | GET | `/predictions/{symbol}/history` | `?horizon=` | `HorizonOut[]` | – | Forecasts |
| Prediction | GET | `/predictions/{symbol}/volatility` | – | `VolatilityOut` | – | Forecasts |
| Prediction | GET | `/predictions/signals` | `?symbol=&limit=` | `SignalOut[]` | – | Forecasts |
| Prediction | GET | `/predictions/accuracy` | `?symbol=` | `AccuracyOut` | – | Forecasts |
| Prediction | GET | `/predictions/reports` | `?limit=&offset=` | `Page<ReportOut>` | yes | Forecasts |
| Prediction | POST | `/predictions/{symbol}/report` | – | `ReportOut` | yes | Forecasts |
| Prediction | GET | `/predictions/weights` | – | `WeightsOut` | – | (read-only) |
| Fraud | GET | `/fraud/stats` | – | `FraudStatsOut` | – | Risk |
| Fraud | GET | `/fraud/project-scores/{chain}/{address}` | – | `ProjectScoreOut` | – | Risk |
| Fraud | GET | `/fraud/alerts` | `?limit=&offset=` | `Page<FraudAlertOut>` | yes | Risk |
| Fraud | POST | `/fraud/alerts/{id}/acknowledge` | `{ note }` | `FraudAlertOut` | yes | Risk |
| Fraud | GET | `/fraud/watched-pairs` | – | `WatchedPairOut[]` | yes | Risk |
| Fraud | POST | `/fraud/watched-pairs` | `{ chain, pair_address, base_symbol? }` | `WatchedPairOut` | yes | Risk |
| Fraud | DELETE | `/fraud/watched-pairs/{id}` | – | 204 | yes | Risk |
| Fraud | GET | `/fraud/blacklist` | – | `BlacklistOut[]` | yes | Risk |
| Fraud | GET | `/fraud/blacklist/check/{address}` | – | `BlacklistOut \| null` | yes | Risk |
| Fraud | POST | `/fraud/scan` | `{ chain, address }` or `{ chain, source_code, contract_name? }` | `ScanOut` | yes | Risk |
| Research | GET | `/research/charts/{symbol}` | `?metrics=` | `ChartResponse` | – | Research |
| Research | GET | `/research/library` | – | `LibraryOut` | yes | (gateway) |
| Research | GET | `/research/insights` | – | `InsightOut[]` | – | Research |
| Research | GET | `/research/export/{symbol}` | `?format=csv\|json` | raw text | yes | Research |
| Research | GET | `/research/chat/sessions` | – | `ChatSessionOut[]` | yes | Research |
| Research | POST | `/research/chat/sessions` | `{ title? }` | `ChatSessionOut` | yes | Research |
| Research | GET | `/research/chat/sessions/{id}` | – | `SessionDetailOut` | yes | Research |
| Research | POST | `/research/chat/sessions/{id}/messages` | `{ content }` | `ChatReply` | yes | Research |
| Research | DELETE | `/research/chat/sessions/{id}` | – | 204 | yes | Research |
| Research | POST | `/research/chat/quick` | `{ content }` | `ChatReply` | yes | Research |
| Trading | GET | `/trading/mode` | – | `TradingCapabilities` | yes | Trade |
| Trading | GET | `/trading/portfolio` | `?mode=paper` | `PortfolioOut` | yes | Trade |
| Trading | GET | `/trading/portfolio/history` | `?mode=paper` | `{ points }` | yes | Trade |
| Trading | GET | `/trading/orders` | `?limit=&offset=` | `Page<OrderOut>` | yes | Trade |
| Trading | GET | `/trading/fills` | `?limit=&offset=` | `Page<FillOut>` | yes | Trade |
| Trading | POST | `/trading/orders` | `OrderCreateInput` | `OrderOut` | yes | Trade |
| Trading | DELETE | `/trading/orders/{orderId}` | – | `OrderOut` | yes | Trade |
| Trading | POST | `/trading/paper/reset` | – | `PaperResetOut` | yes | Trade |
| Notifications | GET | `/notifications` | `?limit=&offset=&unread_only=` | `Page<NotificationOut>` | yes | Alerts, Settings |
| Notifications | GET | `/notifications/unread-count` | – | `{ unread }` | yes | Alerts badge |
| Notifications | POST | `/notifications/{id}/read` | – | `NotificationOut` | yes | Alerts |
| Notifications | POST | `/notifications/read-all` | – | `{ unread }` | yes | Alerts |

## Admin console (role-gated)

| Module | Method | Path | Request | Response | Auth | Used by |
|---|---|---|---|---|---|---|
| Admin | GET | `/admin/overview` | – | `AdminOverviewOut` | admin | Health |
| Admin | GET | `/admin/system/metrics` | – | `SystemMetricsOut` | admin | Health |
| Admin | GET | `/admin/system/metrics/history` | `?range=&interval=` | `MetricPoint[]` | admin | Health |
| Admin | GET | `/admin/providers` | – | `ProviderOut[]` | admin | Health |
| Admin | POST | `/admin/alerts/test` | – | `{ email_sent, admins_notified }` | admin | Health |
| Admin | GET | `/market/ingestion` | – | `IngestionOverview` | yes | Sources |
| Admin | POST | `/market/ingestion/sources/{name}` | `{ enabled }` | `IngestionSourceOut` | admin | Sources |
| Admin | GET | `/admin/jobs` | – | `JobOut[]` | admin | Sources |
| Admin | POST | `/admin/jobs/{name}/pause` | – | `JobOut` | admin | Sources |
| Admin | POST | `/admin/jobs/{name}/resume` | – | `JobOut` | admin | Sources |
| Admin | POST | `/admin/jobs/{name}/run` | – | `JobOut` | admin | Sources |
| Admin | GET | `/admin/models` | – | `ModelControlOut[]` | admin | Models |
| Admin | POST | `/admin/models/{name}/pause` | `{ reason }` | `ModelControlOut` | admin | Models |
| Admin | POST | `/admin/models/{name}/resume` | – | `ModelControlOut` | admin | Models |
| Admin | PUT | `/admin/models/{name}/override` | `{ override, expires_in_minutes }` | `ModelControlOut` | admin | Models |
| Admin | DELETE | `/admin/models/{name}/override` | – | `ModelControlOut` | admin | Models |
| Admin | PUT | `/predictions/weights` | `{ technical, whale, sentiment }` | `WeightsOut` | admin | Models |
| Admin | POST | `/predictions/refresh` | `?symbol=` | – | admin | Models |
| Admin | GET | `/admin/users` | `?limit=&offset=` | `Page<UserAdminOut>` | admin | Users |
| Admin | PATCH | `/admin/users/{id}` | `{ role?, is_active? }` | `UserAdminOut` | admin | Users |
| Admin | POST | `/admin/users/{id}/revoke-sessions` | – | `Record<string, number>` | admin | Users |
| Admin | POST | `/admin/users/{id}/reset-mfa` | – | `UserAdminOut` | admin | Users |
| Admin | GET | `/admin/audit-logs` | `?limit=&offset=` | `Page<AuditLogAdminOut>` | admin | Audit |
| Admin | GET | `/admin/audit-logs/verify` | – | `{ valid, checked, message? }` | admin | Audit |
| Admin | GET | `/admin/audit-logs/export` | `?format=csv\|json` | raw text | admin | Audit |
| Admin | GET | `/admin/logs/recent` | `?limit=` | `LogRecordOut[]` | admin | Audit |
| KYC | GET | `/auth/kyc/status` | – | `{ kyc_status, kyc_verified_at, latest_submission }` | yes | Settings |
| KYC | POST | `/auth/kyc/submit` | `KycSubmitRequest` | `KycSubmissionPublic` | yes | (gateway) |
| Admin KYC | GET | `/admin/kyc` | `?status=&q=&limit=&offset=` | `Page<KycSubmissionAdminOut>` | admin | Users |
| Admin KYC | GET | `/admin/kyc/{submission_id}` | – | `KycSubmissionAdminOut` | admin | Users |
| Admin KYC | POST | `/admin/kyc/{submission_id}/review` | `{ decision, review_notes?, rejection_reason? }` | `KycSubmissionAdminOut` | admin | Users |
| Admin dataset | GET | `/admin/dataset/collections` | – | `DatasetCollectionInfo[]` | admin | Audit |
| Admin dataset | GET | `/admin/dataset/{collection}` | `?page=&page_size=&q=&sort_by=&sort_dir=&filter_field=&filter_value=` | `DatasetPageOut` | admin | Audit |
| Admin dataset | GET | `/admin/dataset/{collection}/export` | `?format=json\|csv&limit=` | raw text | admin | Audit |
| Admin feeds | GET | `/admin/feeds/live` | `?platform=&symbol=&q=&limit=` | `LiveFeedResponse` | admin | Sources |
| Trading | GET | `/trading/exchange-keys/{credential_id}/deposit-address` | – | `UsdtDepositAddressOut` | yes | (gateway, live trading) |

## Removed from the old contract

The previous contract listed paths the live backend does not have: `/me`,
`/markets`, `/forecast/*`, `/risk/*`, `/orders/*`, `/exchange/connection`,
`/auth/realtime-token`, `/signals/subscriptions`, `/reports/token/{symbol}`,
`/research/history`, `/audit/events`. The gateway no longer calls them.
