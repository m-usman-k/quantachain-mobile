# QuantaChain Backend — FastAPI API Reference

> Auto-generated from the live OpenAPI 3.1 spec at `https://16.16.208.80.nip.io/openapi.json`.
> Source docs: `https://16.16.208.80.nip.io/docs` (Swagger UI) · `https://16.16.208.80.nip.io/redoc` (ReDoc).
> Generated: 2026-12-12T15:42:11.176Z

## Overview

- **Title:** Quantachain Backend
- **Version:** 0.1.0
- **OpenAPI:** 3.1.0
- **Base URL:** `http://16.16.208.80` (no `servers` block in spec)
- **Paths:** 142 · **Operations:** 159 · **Tags:** 11 · **Schemas:** 200
- **Auth:** HTTP Bearer JWT (`HTTPBearer`). Public routes are `/health*`, `/api/v1/auth/register`, `/api/v1/auth/login`, `/api/v1/auth/refresh`, `/api/v1/auth/password/forgot`, `/api/v1/auth/password/reset`, `/api/v1/auth/mfa/verify`.
- **Path convention:** the Flutter client calls the `/api/v1/*` prefixed routes (`BackendConfig.apiVersion = /api/v1`). Unprefixed `/health*` probes are infra-only.

### Base URL / client note

`lib/core/backend/backend_gateway.dart` sets `restBaseUrl` from `API_BASE_URL` and appends `/api/v1`.
To target this backend, run with:

```bash
flutter run --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=https://16.16.208.80.nip.io --dart-define=WS_BASE_URL=wss://16.16.208.80.nip.io
```

### Security scheme

- **HTTPBearer** — type `http`, scheme `bearer`

### Module index

| Tag | Operations |
|---|---|
| [admin](#admin) | 33 |
| [auth](#auth) | 26 |
| [fraud](#fraud) | 12 |
| [health](#health) | 6 |
| [market](#market) | 15 |
| [notifications](#notifications) | 8 |
| [onchain](#onchain) | 8 |
| [prediction](#prediction) | 15 |
| [research](#research) | 13 |
| [sentiment](#sentiment) | 6 |
| [trading](#trading) | 17 |

## Endpoint matrix

| Method | Path | Summary | Tag |
|---|---|---|---|
| `GET` | `/api/v1/admin/alerts/config` | Automated alert configuration | admin |
| `POST` | `/api/v1/admin/alerts/test` | Send a test alert to administrators | admin |
| `GET` | `/api/v1/admin/audit-logs` | Immutable audit trail | admin |
| `GET` | `/api/v1/admin/audit-logs/export` | Export audit logs as CSV or JSON | admin |
| `GET` | `/api/v1/admin/audit-logs/verify` | Verify the audit hash chain | admin |
| `GET` | `/api/v1/admin/dataset/{collection}` | Traverse and filter any collection (secrets redacted) | admin |
| `GET` | `/api/v1/admin/dataset/{collection}/export` | Export collection slice as redacted JSON or CSV | admin |
| `GET` | `/api/v1/admin/dataset/collections` | List all MongoDB collections and counts | admin |
| `GET` | `/api/v1/admin/feeds/live` | Unified live feed from RSS, NewsAPI, Reddit, X and Bluesky | admin |
| `GET` | `/api/v1/admin/health` | Centralised health dashboard | admin |
| `GET` | `/api/v1/admin/jobs` | Scheduler jobs and their state | admin |
| `POST` | `/api/v1/admin/jobs/{name}/pause` | Pause Job | admin |
| `POST` | `/api/v1/admin/jobs/{name}/resume` | Resume Job | admin |
| `POST` | `/api/v1/admin/jobs/{name}/run` | Ask the worker to run a job immediately | admin |
| `GET` | `/api/v1/admin/kyc` | List KYC submissions for admin review | admin |
| `GET` | `/api/v1/admin/kyc/{submission_id}` | Full KYC submission with documents | admin |
| `POST` | `/api/v1/admin/kyc/{submission_id}/review` | Approve or reject KYC submission | admin |
| `GET` | `/api/v1/admin/logs/export` | Export recent application + ingestion logs | admin |
| `GET` | `/api/v1/admin/logs/recent` | Recent application log records | admin |
| `GET` | `/api/v1/admin/models` | AI model controls (pause / override) | admin |
| `DELETE` | `/api/v1/admin/models/{name}/override` | Clear Override | admin |
| `PUT` | `/api/v1/admin/models/{name}/override` | Pin a manual value instead of model output | admin |
| `POST` | `/api/v1/admin/models/{name}/pause` | Pause Model | admin |
| `POST` | `/api/v1/admin/models/{name}/resume` | Resume Model | admin |
| `GET` | `/api/v1/admin/overview` | Admin landing cards (nodes, throughput, uptime, users) | admin |
| `GET` | `/api/v1/admin/providers` | Third-party API usage and rate limits | admin |
| `GET` | `/api/v1/admin/system/metrics` | Live CPU / RAM / process metrics | admin |
| `GET` | `/api/v1/admin/system/metrics/history` | Sampled system metrics series | admin |
| `GET` | `/api/v1/admin/users` | User & access management | admin |
| `GET` | `/api/v1/admin/users/{user_id}` | User | admin |
| `PATCH` | `/api/v1/admin/users/{user_id}` | Change role, activation or name | admin |
| `POST` | `/api/v1/admin/users/{user_id}/reset-mfa` | Reset Mfa | admin |
| `POST` | `/api/v1/admin/users/{user_id}/revoke-sessions` | Revoke Sessions | admin |
| `GET` | `/api/v1/auth/api-keys` | List my API keys | auth |
| `POST` | `/api/v1/auth/api-keys` | Create an API key | auth |
| `DELETE` | `/api/v1/auth/api-keys/{key_id}` | Revoke an API key | auth |
| `GET` | `/api/v1/auth/audit` | My audit trail | auth |
| `GET` | `/api/v1/auth/kyc/status` | Current user KYC status and latest submission | auth |
| `POST` | `/api/v1/auth/kyc/submit` | Submit identity verification documents for admin review | auth |
| `POST` | `/api/v1/auth/login` | Log in; returns tokens or an MFA challenge | auth |
| `POST` | `/api/v1/auth/logout` | Revoke the current or all sessions | auth |
| `DELETE` | `/api/v1/auth/me` | Delete user account and revoke all sessions | auth |
| `GET` | `/api/v1/auth/me` | Current user profile | auth |
| `PATCH` | `/api/v1/auth/me` | Update profile and preferences | auth |
| `POST` | `/api/v1/auth/mfa/disable` | Disable MFA | auth |
| `POST` | `/api/v1/auth/mfa/enable` | Confirm enrolment with a code | auth |
| `POST` | `/api/v1/auth/mfa/recovery-codes` | Regenerate recovery codes | auth |
| `POST` | `/api/v1/auth/mfa/setup` | Start TOTP enrolment (Google Authenticator) | auth |
| `POST` | `/api/v1/auth/mfa/verify` | Complete an MFA challenge with a TOTP or recovery code | auth |
| `GET` | `/api/v1/auth/oauth/{provider}/callback` | OAuth 2.0 callback (code exchange) | auth |
| `GET` | `/api/v1/auth/oauth/{provider}/start` | Begin OAuth 2.0 login | auth |
| `GET` | `/api/v1/auth/oauth/providers` | OAuth providers configured on this server | auth |
| `PUT` | `/api/v1/auth/password` | Change password (revokes other sessions) | auth |
| `POST` | `/api/v1/auth/password/forgot` | Request a password recovery link | auth |
| `POST` | `/api/v1/auth/password/reset` | Reset password using single-use expiring token (revokes all prior sessions) | auth |
| `POST` | `/api/v1/auth/refresh` | Rotate a refresh token | auth |
| `POST` | `/api/v1/auth/register` | Create an account with email and password | auth |
| `GET` | `/api/v1/auth/sessions` | Active sessions (refresh tokens) | auth |
| `DELETE` | `/api/v1/auth/sessions/{session_id}` | Revoke one session | auth |
| `GET` | `/api/v1/fraud/alerts` | List fraud & threat alerts | fraud |
| `POST` | `/api/v1/fraud/alerts/{alert_id}/acknowledge` | Acknowledge a fraud alert | fraud |
| `GET` | `/api/v1/fraud/blacklist` | List AML blacklisted addresses | fraud |
| `POST` | `/api/v1/fraud/blacklist` | Add address to AML blacklist (admin) | fraud |
| `GET` | `/api/v1/fraud/blacklist/check/{address}` | Check if an address is blacklisted | fraud |
| `GET` | `/api/v1/fraud/project-scores/{chain}/{address}` | Get or calculate Transparency & Liquidity Score | fraud |
| `POST` | `/api/v1/fraud/scan` | Scan smart contract for security vulnerabilities | fraud |
| `GET` | `/api/v1/fraud/scans/{scan_id}` | Retrieve scan results by scan ID | fraud |
| `GET` | `/api/v1/fraud/scans/address/{chain}/{address}` | Get latest scan for a contract address | fraud |
| `GET` | `/api/v1/fraud/stats` | Fraud & risk summary statistics | fraud |
| `GET` | `/api/v1/fraud/watched-pairs` | List monitored DEX pairs | fraud |
| `POST` | `/api/v1/fraud/watched-pairs` | Add DEX pair to fraud monitoring | fraud |
| `GET` | `/api/v1/health` | Basic health probe | health |
| `GET` | `/api/v1/health/detailed` | Detailed system & operational health | health |
| `GET` | `/api/v1/health/ready` | Kubernetes / Docker readiness probe | health |
| `GET` | `/health` | Basic health probe | health |
| `GET` | `/health/detailed` | Detailed system & operational health | health |
| `GET` | `/health/ready` | Kubernetes / Docker readiness probe | health |
| `GET` | `/api/v1/market/assets` | Markets table (Hot / Gainers / Losers / Volume / New) | market |
| `POST` | `/api/v1/market/assets` | Track a new asset (admin) | market |
| `DELETE` | `/api/v1/market/assets/{symbol}` | Stop tracking an asset (admin) | market |
| `GET` | `/api/v1/market/assets/{symbol}` | Asset profile with latest stats | market |
| `GET` | `/api/v1/market/assets/{symbol}/candles` | OHLCV candles | market |
| `GET` | `/api/v1/market/assets/{symbol}/depth` | Public market order book depth | market |
| `GET` | `/api/v1/market/assets/{symbol}/indicators` | Technical analysis indicators for an asset | market |
| `GET` | `/api/v1/market/assets/{symbol}/ticker` | Latest price and 24h statistics | market |
| `GET` | `/api/v1/market/ingestion` | Data Ingestion Hub status (admin) | market |
| `GET` | `/api/v1/market/ingestion/logs` | Recent live ingestion log lines (admin) | market |
| `POST` | `/api/v1/market/ingestion/sources/{name}` | Enable or disable a source (admin) | market |
| `GET` | `/api/v1/market/news` | Aggregated news with sentiment analysis | market |
| `GET` | `/api/v1/market/news/{article_id}` | Article | market |
| `GET` | `/api/v1/market/overview` | Dashboard header: market pulse + top assets | market |
| `GET` | `/api/v1/market/social` | Deduplicated social signals | market |
| `GET` | `/api/v1/notifications` | My notifications | notifications |
| `DELETE` | `/api/v1/notifications/{notification_id}` | Delete Notification | notifications |
| `POST` | `/api/v1/notifications/{notification_id}/read` | Mark Read | notifications |
| `GET` | `/api/v1/notifications/devices` | Registered push devices | notifications |
| `POST` | `/api/v1/notifications/devices` | Register an FCM device token | notifications |
| `DELETE` | `/api/v1/notifications/devices/{token}` | Remove Device | notifications |
| `POST` | `/api/v1/notifications/read-all` | Mark every notification as read | notifications |
| `GET` | `/api/v1/notifications/unread-count` | Unread Count | notifications |
| `GET` | `/api/v1/onchain/clusters` | List top smart-money wallets and whale clusters | onchain |
| `POST` | `/api/v1/onchain/investigate` | Investigate transaction or wallet address relationships | onchain |
| `GET` | `/api/v1/onchain/netflow/{symbol}` | Exchange netflow summary and trend (inflow vs outflow) | onchain |
| `GET` | `/api/v1/onchain/transfers` | List on-chain whale transfers | onchain |
| `GET` | `/api/v1/onchain/transfers/{tx_hash}` | Get transfers by transaction hash | onchain |
| `GET` | `/api/v1/onchain/wallets/{address}` | Get wallet profile and smart money score | onchain |
| `GET` | `/api/v1/onchain/wallets/{address}/graph` | Generate D3 visual cluster network graph for a wallet | onchain |
| `POST` | `/api/v1/onchain/webhooks/moralis` | Moralis Streams webhook for live on-chain transfers | onchain |
| `GET` | `/api/v1/predictions` | Cross-timeframe matrix for every tracked asset | prediction |
| `GET` | `/api/v1/predictions/{symbol}` | Latest forecasts, path, volatility, signals and model info | prediction |
| `GET` | `/api/v1/predictions/{symbol}/history` | Past forecasts with realised outcomes | prediction |
| `POST` | `/api/v1/predictions/{symbol}/report` | Generate a confidence-scored PDF forecast report | prediction |
| `GET` | `/api/v1/predictions/{symbol}/volatility` | Volatility estimators, 24h forecast and regime | prediction |
| `GET` | `/api/v1/predictions/accuracy` | Measured directional accuracy / MAPE of evaluated forecasts | prediction |
| `POST` | `/api/v1/predictions/evaluate` | Evaluate matured forecasts against realised prices (admin) | prediction |
| `GET` | `/api/v1/predictions/models` | Forecaster status and trained LSTM models (admin) | prediction |
| `POST` | `/api/v1/predictions/models/{symbol}/train` | Train the LSTM for a symbol (admin; requires TensorFlow) | prediction |
| `POST` | `/api/v1/predictions/refresh` | Run a forecast refresh now (admin) | prediction |
| `GET` | `/api/v1/predictions/reports` | My generated reports | prediction |
| `GET` | `/api/v1/predictions/reports/{report_id}/download` | Download a generated report | prediction |
| `GET` | `/api/v1/predictions/signals` | Automated trade signals | prediction |
| `GET` | `/api/v1/predictions/weights` | Model signal weights (technical / whale / sentiment) | prediction |
| `PUT` | `/api/v1/predictions/weights` | Update signal weights (admin; must sum to 1) | prediction |
| `GET` | `/api/v1/research/charts/{symbol}` | Aligned price / sentiment / whale / forecast series | research |
| `POST` | `/api/v1/research/chat/quick` | One-shot question (creates a session) | research |
| `GET` | `/api/v1/research/chat/sessions` | List Sessions | research |
| `POST` | `/api/v1/research/chat/sessions` | Create Session | research |
| `DELETE` | `/api/v1/research/chat/sessions/{session_id}` | Delete Session | research |
| `GET` | `/api/v1/research/chat/sessions/{session_id}` | Session Detail | research |
| `PATCH` | `/api/v1/research/chat/sessions/{session_id}` | Update Session | research |
| `POST` | `/api/v1/research/chat/sessions/{session_id}/messages` | Ask the research assistant (multi-turn) | research |
| `GET` | `/api/v1/research/export/{symbol}` | Export research data snapshot as CSV or JSON (FR8.3, EV-12) | research |
| `GET` | `/api/v1/research/insights` | Monthly / quarterly macro insights | research |
| `POST` | `/api/v1/research/insights/refresh` | Recompute insights now (admin) | research |
| `GET` | `/api/v1/research/library` | Research library sidebar: sessions, saved reports, trending, latest insight | research |
| `GET` | `/api/v1/research/pulse` | Research Pulse: assistant load and mode | research |
| `POST` | `/api/v1/sentiment/analyze` | Analyze arbitrary crypto text for sentiment, NER entities, and sector impact | sentiment |
| `GET` | `/api/v1/sentiment/correlation` | Programmatically correlate sentiment with historical price movements | sentiment |
| `GET` | `/api/v1/sentiment/events` | List geopolitical and regulatory news events | sentiment |
| `GET` | `/api/v1/sentiment/heatmap` | Geopolitical impact heatmap across crypto sectors and regions | sentiment |
| `GET` | `/api/v1/sentiment/history` | Historical sentiment snapshots for chart series | sentiment |
| `GET` | `/api/v1/sentiment/overview` | Market sentiment overview & Vibe Index | sentiment |
| `GET` | `/api/v1/trading/exchange-keys` | List Keys | trading |
| `POST` | `/api/v1/trading/exchange-keys` | Store exchange API keys (encrypted at rest) | trading |
| `DELETE` | `/api/v1/trading/exchange-keys/{credential_id}` | Delete Key | trading |
| `GET` | `/api/v1/trading/exchange-keys/{credential_id}/deposit-address` | Fetch a USDT-only deposit address from the connected exchange | trading |
| `POST` | `/api/v1/trading/exchange-keys/{credential_id}/verify` | Verify Key | trading |
| `GET` | `/api/v1/trading/fills` | List Fills | trading |
| `GET` | `/api/v1/trading/mode` | Trading capabilities (paper always on, live behind a kill switch) | trading |
| `GET` | `/api/v1/trading/orderbook/{symbol}` | Live order book (public market data) | trading |
| `GET` | `/api/v1/trading/orders` | My orders, newest first | trading |
| `POST` | `/api/v1/trading/orders` | Place a market, limit, stop-loss or stop-limit order | trading |
| `DELETE` | `/api/v1/trading/orders/{order_id}` | Cancel a working order | trading |
| `GET` | `/api/v1/trading/orders/{order_id}` | Get Order | trading |
| `POST` | `/api/v1/trading/paper/reset` | Reset the paper account to its starting balance | trading |
| `GET` | `/api/v1/trading/portfolio` | Equity, PnL and allocation | trading |
| `GET` | `/api/v1/trading/portfolio/history` | Equity curve | trading |
| `GET` | `/api/v1/trading/positions` | Positions | trading |
| `GET` | `/api/v1/trading/summary` | Summary | trading |

## admin

### `GET /api/v1/admin/alerts/config`

**Summary:** Automated alert configuration
**operationId:** `alert_config_api_v1_admin_alerts_config_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | AlertConfigOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/admin/alerts/test`

**Summary:** Send a test alert to administrators
**operationId:** `test_alert_api_v1_admin_alerts_test_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | AlertTestOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/audit-logs`

**Summary:** Immutable audit trail
**operationId:** `audit_logs_api_v1_admin_audit_logs_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `actor_id` | query | no | string \| null |   |
| `action` | query | no | string \| null |  Prefix match, e.g. 'user.' or 'mfa.' |
| `resource` | query | no | string \| null |   |
| `outcome` | query | no | string \| null |   |
| `since` | query | no | string (date-time) \| null |   |
| `until` | query | no | string (date-time) \| null |   |
| `limit` | query | no | integer | default=50, min=1, max=500 Page size |
| `offset` | query | no | integer | default=0, min=0 Items to skip |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | Page_AuditLogAdminOut_ | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/audit-logs/export`

**Summary:** Export audit logs as CSV or JSON
**operationId:** `export_audit_api_v1_admin_audit_logs_export_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `format` | query | no | string | default="csv", pattern=^(csv|json)$  |
| `since` | query | no | string (date-time) \| null |   |
| `until` | query | no | string (date-time) \| null |   |
| `action` | query | no | string \| null |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | object | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/audit-logs/verify`

**Summary:** Verify the audit hash chain
**operationId:** `verify_audit_api_v1_admin_audit_logs_verify_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | AuditChainVerification | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/dataset/{collection}`

**Summary:** Traverse and filter any collection (secrets redacted)
**operationId:** `dataset_rows_api_v1_admin_dataset__collection__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `collection` | path | yes | string |   |
| `page` | query | no | integer | default=1, min=1  |
| `page_size` | query | no | integer | default=25, min=1, max=100  |
| `q` | query | no | string \| null |   |
| `sort_by` | query | no | string \| null |   |
| `sort_dir` | query | no | string | default="desc", pattern=^(asc|desc)$  |
| `filter_field` | query | no | string \| null |   |
| `filter_value` | query | no | string \| null |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | DatasetPageOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/dataset/{collection}/export`

**Summary:** Export collection slice as redacted JSON or CSV
**operationId:** `dataset_export_api_v1_admin_dataset__collection__export_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `collection` | path | yes | string |   |
| `format` | query | no | string | default="json", pattern=^(json|csv)$  |
| `limit` | query | no | integer | default=1000, min=1, max=2000  |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | object | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/dataset/collections`

**Summary:** List all MongoDB collections and counts
**operationId:** `dataset_collections_api_v1_admin_dataset_collections_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<DatasetCollectionInfo> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/feeds/live`

**Summary:** Unified live feed from RSS, NewsAPI, Reddit, X and Bluesky
**operationId:** `live_feeds_api_v1_admin_feeds_live_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `platform` | query | no | string \| null |   |
| `symbol` | query | no | string \| null |   |
| `q` | query | no | string \| null |   |
| `limit` | query | no | integer | default=50, min=1, max=200  |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | LiveFeedResponse | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/health`

**Summary:** Centralised health dashboard
**operationId:** `health_api_v1_admin_health_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | HealthDashboard | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/jobs`

**Summary:** Scheduler jobs and their state
**operationId:** `jobs_api_v1_admin_jobs_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<JobOut> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/admin/jobs/{name}/pause`

**Summary:** Pause Job
**operationId:** `pause_job_api_v1_admin_jobs__name__pause_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `name` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | JobOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/admin/jobs/{name}/resume`

**Summary:** Resume Job
**operationId:** `resume_job_api_v1_admin_jobs__name__resume_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `name` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | JobOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/admin/jobs/{name}/run`

**Summary:** Ask the worker to run a job immediately
**operationId:** `run_job_api_v1_admin_jobs__name__run_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `name` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | JobOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/kyc`

**Summary:** List KYC submissions for admin review
**operationId:** `list_kyc_api_v1_admin_kyc_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `status` | query | no | KycStatus \| null |   |
| `q` | query | no | string \| null |   |
| `limit` | query | no | integer | default=50, min=1, max=500 Page size |
| `offset` | query | no | integer | default=0, min=0 Items to skip |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | Page_KycSubmissionAdminOut_ | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/kyc/{submission_id}`

**Summary:** Full KYC submission with documents
**operationId:** `get_kyc_api_v1_admin_kyc__submission_id__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `submission_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | KycSubmissionAdminOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/admin/kyc/{submission_id}/review`

**Summary:** Approve or reject KYC submission
**operationId:** `review_kyc_api_v1_admin_kyc__submission_id__review_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `submission_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `KycReviewRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `decision` | enum("approved", "rejected") | yes |   |
| `review_notes` | string \| null | no |   |
| `rejection_reason` | string \| null | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | KycSubmissionAdminOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/logs/export`

**Summary:** Export recent application + ingestion logs
**operationId:** `export_logs_api_v1_admin_logs_export_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `format` | query | no | string | default="csv", pattern=^(csv|json)$  |
| `limit` | query | no | integer | default=1000, min=1, max=5000  |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | object | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/logs/recent`

**Summary:** Recent application log records
**operationId:** `recent_logs_api_v1_admin_logs_recent_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `limit` | query | no | integer | default=100, min=1, max=500  |
| `level` | query | no | string \| null |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<LogRecordOut> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/models`

**Summary:** AI model controls (pause / override)
**operationId:** `models_api_v1_admin_models_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<ModelControlOut> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `DELETE /api/v1/admin/models/{name}/override`

**Summary:** Clear Override
**operationId:** `clear_override_api_v1_admin_models__name__override_delete`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `name` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | ModelControlOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `PUT /api/v1/admin/models/{name}/override`

**Summary:** Pin a manual value instead of model output
**operationId:** `override_model_api_v1_admin_models__name__override_put`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `name` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `OverrideRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `override` | object<object> | yes |  Manual values returned instead of the model output |
| `expires_in_minutes` | integer \| null | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | ModelControlOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/admin/models/{name}/pause`

**Summary:** Pause Model
**operationId:** `pause_model_api_v1_admin_models__name__pause_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `name` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `PauseRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `reason` | string \| null | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | ModelControlOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/admin/models/{name}/resume`

**Summary:** Resume Model
**operationId:** `resume_model_api_v1_admin_models__name__resume_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `name` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | ModelControlOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/overview`

**Summary:** Admin landing cards (nodes, throughput, uptime, users)
**operationId:** `overview_api_v1_admin_overview_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | AdminOverview | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/providers`

**Summary:** Third-party API usage and rate limits
**operationId:** `providers_api_v1_admin_providers_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<ProviderOut> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/system/metrics`

**Summary:** Live CPU / RAM / process metrics
**operationId:** `system_metrics_api_v1_admin_system_metrics_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | SystemMetricsOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/system/metrics/history`

**Summary:** Sampled system metrics series
**operationId:** `metrics_history_api_v1_admin_system_metrics_history_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `range` | query | no | string | default="24h", pattern=^\d+[mhdw]$  |
| `interval` | query | no | string | default="5m", pattern=^\d+[mhd]$  |
| `role` | query | no | string | default="api", pattern=^(api|worker)$  |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<MetricPoint> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/users`

**Summary:** User & access management
**operationId:** `users_api_v1_admin_users_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `q` | query | no | string \| null |   |
| `role` | query | no | Role \| null |   |
| `active` | query | no | boolean \| null |   |
| `limit` | query | no | integer | default=50, min=1, max=500 Page size |
| `offset` | query | no | integer | default=0, min=0 Items to skip |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | Page_UserAdminOut_ | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/admin/users/{user_id}`

**Summary:** User
**operationId:** `user_api_v1_admin_users__user_id__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `user_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | UserAdminOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `PATCH /api/v1/admin/users/{user_id}`

**Summary:** Change role, activation or name
**operationId:** `update_user_api_v1_admin_users__user_id__patch`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `user_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `UserAdminUpdate`

| Field | Type | Required | Notes |
|---|---|---|---|
| `role` | Role \| null | no |   |
| `is_active` | boolean \| null | no |   |
| `full_name` | string \| null | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | UserAdminOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/admin/users/{user_id}/reset-mfa`

**Summary:** Reset Mfa
**operationId:** `reset_mfa_api_v1_admin_users__user_id__reset_mfa_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `user_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | UserAdminOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/admin/users/{user_id}/revoke-sessions`

**Summary:** Revoke Sessions
**operationId:** `revoke_sessions_api_v1_admin_users__user_id__revoke_sessions_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `user_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | object<integer> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

## auth

### `GET /api/v1/auth/api-keys`

**Summary:** List my API keys
**operationId:** `list_api_keys_api_v1_auth_api_keys_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<ApiKeyPublic> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/auth/api-keys`

**Summary:** Create an API key
**operationId:** `create_api_key_api_v1_auth_api_keys_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `ApiKeyCreateRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `name` | string | yes | minLen=1, maxLen=80  |
| `scopes` | array<string> | no |   |
| `expires_in_days` | integer \| null | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 201 | ApiKeyCreatedResponse | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `DELETE /api/v1/auth/api-keys/{key_id}`

**Summary:** Revoke an API key
**operationId:** `revoke_api_key_api_v1_auth_api_keys__key_id__delete`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `key_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 204 | — | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/auth/audit`

**Summary:** My audit trail
**operationId:** `my_audit_api_v1_auth_audit_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `limit` | query | no | integer | default=50, min=1, max=500 Page size |
| `offset` | query | no | integer | default=0, min=0 Items to skip |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | Page_AuditLogPublic_ | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/auth/kyc/status`

**Summary:** Current user KYC status and latest submission
**operationId:** `kyc_status_api_v1_auth_kyc_status_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | KycStatusResponse | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/auth/kyc/submit`

**Summary:** Submit identity verification documents for admin review
**operationId:** `kyc_submit_api_v1_auth_kyc_submit_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `KycSubmitRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `legal_full_name` | string | yes | minLen=2, maxLen=150  |
| `date_of_birth` | string | yes | minLen=8, maxLen=20 YYYY-MM-DD |
| `nationality` | string | yes | minLen=2, maxLen=80  |
| `country_of_residence` | string | yes | minLen=2, maxLen=80  |
| `address_line` | string | yes | minLen=4, maxLen=250  |
| `city` | string | yes | minLen=2, maxLen=100  |
| `postal_code` | string | yes | minLen=2, maxLen=32  |
| `id_type` | enum("passport", "national_id", "drivers_license") | yes |   |
| `id_number` | string | yes | minLen=4, maxLen=64  |
| `id_front_data` | string | yes | minLen=20, maxLen=4200000  |
| `id_back_data` | string \| null | no |   |
| `selfie_data` | string | yes | minLen=20, maxLen=4200000  |
| `source_of_funds` | string | yes | minLen=2, maxLen=120  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 201 | KycSubmissionPublic | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/auth/login`

**Summary:** Log in; returns tokens or an MFA challenge
**operationId:** `login_api_v1_auth_login_post`

**Request body:** `LoginRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `email` | string (email) | yes |   |
| `password` | string | yes |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | AuthResponse | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/auth/logout`

**Summary:** Revoke the current or all sessions
**operationId:** `logout_api_v1_auth_logout_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `LogoutRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `refresh_token` | string \| null | no |   |
| `all_devices` | boolean | no | default=false  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 204 | — | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `DELETE /api/v1/auth/me`

**Summary:** Delete user account and revoke all sessions
**operationId:** `delete_me_api_v1_auth_me_delete`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `DeleteAccountRequest \| null`

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 204 | — | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/auth/me`

**Summary:** Current user profile
**operationId:** `me_api_v1_auth_me_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | UserPublic | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `PATCH /api/v1/auth/me`

**Summary:** Update profile and preferences
**operationId:** `update_me_api_v1_auth_me_patch`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `UserUpdateRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `full_name` | string \| null | no |   |
| `avatar_url` | string \| null | no |   |
| `preferences` | UserPreferences \| null | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | UserPublic | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/auth/mfa/disable`

**Summary:** Disable MFA
**operationId:** `mfa_disable_api_v1_auth_mfa_disable_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `MFADisableRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `code` | string \| null | no |   |
| `password` | string \| null | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 204 | — | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/auth/mfa/enable`

**Summary:** Confirm enrolment with a code
**operationId:** `mfa_enable_api_v1_auth_mfa_enable_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `MFACodeRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `code` | string | yes | minLen=6, maxLen=16  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | RecoveryCodesResponse | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/auth/mfa/recovery-codes`

**Summary:** Regenerate recovery codes
**operationId:** `mfa_recovery_codes_api_v1_auth_mfa_recovery_codes_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `MFACodeRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `code` | string | yes | minLen=6, maxLen=16  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | RecoveryCodesResponse | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/auth/mfa/setup`

**Summary:** Start TOTP enrolment (Google Authenticator)
**operationId:** `mfa_setup_api_v1_auth_mfa_setup_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | MFASetupResponse | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/auth/mfa/verify`

**Summary:** Complete an MFA challenge with a TOTP or recovery code
**operationId:** `mfa_verify_api_v1_auth_mfa_verify_post`

**Request body:** `MFAVerifyRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `mfa_token` | string | yes |   |
| `code` | string | yes | minLen=6, maxLen=16 TOTP code or a recovery code |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | AuthResponse | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/auth/oauth/{provider}/callback`

**Summary:** OAuth 2.0 callback (code exchange)
**operationId:** `oauth_callback_api_v1_auth_oauth__provider__callback_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `provider` | path | yes | string |   |
| `code` | query | yes | string |   |
| `state` | query | yes | string |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | object | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/auth/oauth/{provider}/start`

**Summary:** Begin OAuth 2.0 login
**operationId:** `oauth_start_api_v1_auth_oauth__provider__start_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `provider` | path | yes | string |   |
| `mode` | query | no | string | default="redirect", pattern=^(redirect|json)$ How the callback returns tokens |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | OAuthStartResponse | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/auth/oauth/providers`

**Summary:** OAuth providers configured on this server
**operationId:** `oauth_providers_api_v1_auth_oauth_providers_get`

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<string> | Successful Response |

### `PUT /api/v1/auth/password`

**Summary:** Change password (revokes other sessions)
**operationId:** `change_password_api_v1_auth_password_put`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `PasswordChangeRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `current_password` | string \| null | no |  Omit for OAuth-only accounts without a password |
| `new_password` | string | yes | minLen=8, maxLen=128  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 204 | — | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/auth/password/forgot`

**Summary:** Request a password recovery link
**operationId:** `forgot_password_api_v1_auth_password_forgot_post`

**Request body:** `ForgotPasswordRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `email` | string (email) | yes |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | PasswordRecoveryOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/auth/password/reset`

**Summary:** Reset password using single-use expiring token (revokes all prior sessions)
**operationId:** `reset_password_api_v1_auth_password_reset_post`

**Request body:** `PasswordResetRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `token` | string | yes | minLen=10  |
| `new_password` | string | yes | minLen=8, maxLen=128  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 204 | — | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/auth/refresh`

**Summary:** Rotate a refresh token
**operationId:** `refresh_api_v1_auth_refresh_post`

**Request body:** `RefreshRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `refresh_token` | string | yes |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | TokenPair | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/auth/register`

**Summary:** Create an account with email and password
**operationId:** `register_api_v1_auth_register_post`

**Request body:** `RegisterRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `email` | string (email) | yes |   |
| `password` | string | yes | minLen=8, maxLen=128  |
| `full_name` | string \| null | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 201 | AuthResponse | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/auth/sessions`

**Summary:** Active sessions (refresh tokens)
**operationId:** `sessions_api_v1_auth_sessions_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<SessionPublic> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `DELETE /api/v1/auth/sessions/{session_id}`

**Summary:** Revoke one session
**operationId:** `revoke_session_api_v1_auth_sessions__session_id__delete`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `session_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 204 | — | Successful Response |
| 422 | HTTPValidationError | Validation Error |

## fraud

### `GET /api/v1/fraud/alerts`

**Summary:** List fraud & threat alerts
**operationId:** `list_alerts_api_v1_fraud_alerts_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `type` | query | no | AlertType \| null |   |
| `severity` | query | no | AlertSeverity \| null |   |
| `acknowledged` | query | no | boolean \| null |   |
| `limit` | query | no | integer | default=50, min=1, max=500 Page size |
| `offset` | query | no | integer | default=0, min=0 Items to skip |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | Page_FraudAlertOut_ | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/fraud/alerts/{alert_id}/acknowledge`

**Summary:** Acknowledge a fraud alert
**operationId:** `acknowledge_alert_api_v1_fraud_alerts__alert_id__acknowledge_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `alert_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `FraudAlertAck \| null`

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | FraudAlertOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/fraud/blacklist`

**Summary:** List AML blacklisted addresses
**operationId:** `list_blacklist_api_v1_fraud_blacklist_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `status` | query | no | BlacklistStatus \| null |   |
| `limit` | query | no | integer | default=100, min=1, max=500  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<BlacklistOut> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/fraud/blacklist`

**Summary:** Add address to AML blacklist (admin)
**operationId:** `add_blacklist_api_v1_fraud_blacklist_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `BlacklistIn`

| Field | Type | Required | Notes |
|---|---|---|---|
| `address` | string | yes |   |
| `chain` | string | no | default="eth"  |
| `risk_score` | integer | no | default=80, min=0, max=100  |
| `reason` | string | yes |   |
| `status` | BlacklistStatus | no | default="blocked"  |
| `source` | BlacklistSource | no | default="manual"  |
| `notes` | string \| null | no |   |
| `tags` | array<string> | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 201 | BlacklistOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/fraud/blacklist/check/{address}`

**Summary:** Check if an address is blacklisted
**operationId:** `check_blacklist_api_v1_fraud_blacklist_check__address__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `address` | path | yes | string |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | BlacklistOut \| null | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/fraud/project-scores/{chain}/{address}`

**Summary:** Get or calculate Transparency & Liquidity Score
**operationId:** `get_project_score_api_v1_fraud_project_scores__chain___address__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `chain` | path | yes | string |   |
| `address` | path | yes | string |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | ProjectScoreOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/fraud/scan`

**Summary:** Scan smart contract for security vulnerabilities
**operationId:** `scan_contract_api_v1_fraud_scan_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `ScanIn`

| Field | Type | Required | Notes |
|---|---|---|---|
| `chain` | string | no | default="eth"  |
| `address` | string \| null | no |   |
| `source_code` | string \| null | no |   |
| `contract_name` | string \| null | no |   |
| `compiler_version` | string \| null | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 201 | ScanOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/fraud/scans/{scan_id}`

**Summary:** Retrieve scan results by scan ID
**operationId:** `get_scan_api_v1_fraud_scans__scan_id__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `scan_id` | path | yes | string |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | ScanOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/fraud/scans/address/{chain}/{address}`

**Summary:** Get latest scan for a contract address
**operationId:** `get_scan_by_address_api_v1_fraud_scans_address__chain___address__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `chain` | path | yes | string |   |
| `address` | path | yes | string |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | ScanOut \| null | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/fraud/stats`

**Summary:** Fraud & risk summary statistics
**operationId:** `stats_api_v1_fraud_stats_get`

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | FraudStatsOut | Successful Response |

### `GET /api/v1/fraud/watched-pairs`

**Summary:** List monitored DEX pairs
**operationId:** `list_watched_pairs_api_v1_fraud_watched_pairs_get`

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<WatchedPairOut> | Successful Response |

### `POST /api/v1/fraud/watched-pairs`

**Summary:** Add DEX pair to fraud monitoring
**operationId:** `add_watched_pair_api_v1_fraud_watched_pairs_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `WatchedPairIn`

| Field | Type | Required | Notes |
|---|---|---|---|
| `chain` | string | yes |   |
| `pair_address` | string | yes |   |
| `token_address` | string \| null | no |   |
| `base_symbol` | string \| null | no |   |
| `quote_symbol` | string \| null | no |   |
| `dex` | string \| null | no |   |
| `label` | string \| null | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 201 | WatchedPairOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

## health

### `GET /api/v1/health`

**Summary:** Basic health probe
**operationId:** `health_check_api_v1_health_get`

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | HealthResponse | Successful Response |

### `GET /api/v1/health/detailed`

**Summary:** Detailed system & operational health
**operationId:** `detailed_health_api_v1_health_detailed_get`

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | DetailedHealthResponse | Successful Response |

### `GET /api/v1/health/ready`

**Summary:** Kubernetes / Docker readiness probe
**operationId:** `readiness_probe_api_v1_health_ready_get`

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | HealthResponse | Successful Response |

### `GET /health`

**Summary:** Basic health probe
**operationId:** `health_check_health_get`

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | HealthResponse | Successful Response |

### `GET /health/detailed`

**Summary:** Detailed system & operational health
**operationId:** `detailed_health_health_detailed_get`

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | DetailedHealthResponse | Successful Response |

### `GET /health/ready`

**Summary:** Kubernetes / Docker readiness probe
**operationId:** `readiness_probe_health_ready_get`

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | HealthResponse | Successful Response |

## market

### `GET /api/v1/market/assets`

**Summary:** Markets table (Hot / Gainers / Losers / Volume / New)
**operationId:** `list_assets_api_v1_market_assets_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `tab` | query | no | string | default="hot", pattern=^(hot|gainers|losers|volume|new|market_cap)$  |
| `limit` | query | no | integer | default=50, min=1, max=200  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<AssetRow> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/market/assets`

**Summary:** Track a new asset (admin)
**operationId:** `add_asset_api_v1_market_assets_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `AddAssetRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `symbol` | string | yes | minLen=1, maxLen=12, pattern=^[A-Za-z0-9]+$  |
| `name` | string \| null | no |   |
| `coingecko_id` | string \| null | no |   |
| `contracts` | object<string> | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 201 | Asset | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `DELETE /api/v1/market/assets/{symbol}`

**Summary:** Stop tracking an asset (admin)
**operationId:** `remove_asset_api_v1_market_assets__symbol__delete`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 204 | — | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/market/assets/{symbol}`

**Summary:** Asset profile with latest stats
**operationId:** `asset_detail_api_v1_market_assets__symbol__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | path | yes | string |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | AssetDetail | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/market/assets/{symbol}/candles`

**Summary:** OHLCV candles
**operationId:** `candles_api_v1_market_assets__symbol__candles_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | path | yes | string |   |
| `interval` | query | no | string | default="1h", pattern=^(1m|5m|15m|1h|4h|1d)$  |
| `limit` | query | no | integer | default=500, min=1, max=1500  |
| `start` | query | no | string (date-time) \| null |  Inclusive lower bound on open time |
| `end` | query | no | string (date-time) \| null |  Inclusive upper bound on open time |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | CandleSeries | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/market/assets/{symbol}/depth`

**Summary:** Public market order book depth
**operationId:** `depth_api_v1_market_assets__symbol__depth_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | path | yes | string |   |
| `limit` | query | no | integer | default=20, min=5, max=100  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | MarketDepthOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/market/assets/{symbol}/indicators`

**Summary:** Technical analysis indicators for an asset
**operationId:** `indicators_api_v1_market_assets__symbol__indicators_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | path | yes | string |   |
| `interval` | query | no | string | default="1h", pattern=^(1m|5m|15m|1h|4h|1d)$  |
| `limit` | query | no | integer | default=100, min=20, max=500  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | TechnicalIndicatorsOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/market/assets/{symbol}/ticker`

**Summary:** Latest price and 24h statistics
**operationId:** `ticker_api_v1_market_assets__symbol__ticker_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | path | yes | string |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | Ticker | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/market/ingestion`

**Summary:** Data Ingestion Hub status (admin)
**operationId:** `ingestion_api_v1_market_ingestion_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | IngestionOverview | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/market/ingestion/logs`

**Summary:** Recent live ingestion log lines (admin)
**operationId:** `ingestion_logs_api_v1_market_ingestion_logs_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `limit` | query | no | integer | default=100, min=1, max=500  |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<LogLine> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/market/ingestion/sources/{name}`

**Summary:** Enable or disable a source (admin)
**operationId:** `toggle_source_api_v1_market_ingestion_sources__name__post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `name` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `ToggleRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `enabled` | boolean | yes |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | IngestionSourceOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/market/news`

**Summary:** Aggregated news with sentiment analysis
**operationId:** `news_api_v1_market_news_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | query | no | string \| null |   |
| `q` | query | no | string \| null |  Full-text search |
| `source` | query | no | string \| null |   |
| `analyzed_only` | query | no | boolean | default=false  |
| `geopolitical_only` | query | no | boolean | default=false  |
| `limit` | query | no | integer | default=50, min=1, max=500 Page size |
| `offset` | query | no | integer | default=0, min=0 Items to skip |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | Page_NewsOut_ | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/market/news/{article_id}`

**Summary:** Article
**operationId:** `article_api_v1_market_news__article_id__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `article_id` | path | yes | string |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | NewsOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/market/overview`

**Summary:** Dashboard header: market pulse + top assets
**operationId:** `overview_api_v1_market_overview_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `limit` | query | no | integer | default=10, min=1, max=50  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | MarketOverview | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/market/social`

**Summary:** Deduplicated social signals
**operationId:** `social_api_v1_market_social_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | query | no | string \| null |   |
| `platform` | query | no | string \| null |   |
| `community` | query | no | string \| null |   |
| `limit` | query | no | integer | default=50, min=1, max=500 Page size |
| `offset` | query | no | integer | default=0, min=0 Items to skip |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | Page_SocialOut_ | Successful Response |
| 422 | HTTPValidationError | Validation Error |

## notifications

### `GET /api/v1/notifications`

**Summary:** My notifications
**operationId:** `list_notifications_api_v1_notifications_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `unread_only` | query | no | boolean | default=false  |
| `limit` | query | no | integer | default=50, min=1, max=500 Page size |
| `offset` | query | no | integer | default=0, min=0 Items to skip |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | Page_NotificationPublic_ | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `DELETE /api/v1/notifications/{notification_id}`

**Summary:** Delete Notification
**operationId:** `delete_notification_api_v1_notifications__notification_id__delete`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `notification_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 204 | — | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/notifications/{notification_id}/read`

**Summary:** Mark Read
**operationId:** `mark_read_api_v1_notifications__notification_id__read_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `notification_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | NotificationPublic | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/notifications/devices`

**Summary:** Registered push devices
**operationId:** `list_devices_api_v1_notifications_devices_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<DevicePublic> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/notifications/devices`

**Summary:** Register an FCM device token
**operationId:** `register_device_api_v1_notifications_devices_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `DeviceRegisterRequest`

| Field | Type | Required | Notes |
|---|---|---|---|
| `token` | string | yes | minLen=10, maxLen=4096  |
| `platform` | string | no | default="android", pattern=^(android|ios|web)$  |
| `app_version` | string \| null | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 201 | DevicePublic | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `DELETE /api/v1/notifications/devices/{token}`

**Summary:** Remove Device
**operationId:** `remove_device_api_v1_notifications_devices__token__delete`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `token` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 204 | — | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/notifications/read-all`

**Summary:** Mark every notification as read
**operationId:** `read_all_api_v1_notifications_read_all_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | UnreadCount | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/notifications/unread-count`

**Summary:** Unread Count
**operationId:** `unread_count_api_v1_notifications_unread_count_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | UnreadCount | Successful Response |
| 422 | HTTPValidationError | Validation Error |

## onchain

### `GET /api/v1/onchain/clusters`

**Summary:** List top smart-money wallets and whale clusters
**operationId:** `top_smart_money_api_v1_onchain_clusters_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `limit` | query | no | integer | default=50, min=1, max=100  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<Wallet> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/onchain/investigate`

**Summary:** Investigate transaction or wallet address relationships
**operationId:** `investigate_api_v1_onchain_investigate_post`

**Request body:** `InvestigationIn`

| Field | Type | Required | Notes |
|---|---|---|---|
| `tx_hash` | string \| null | no |   |
| `address` | string \| null | no |   |
| `chain` | string | no | default="eth"  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | InvestigationOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/onchain/netflow/{symbol}`

**Summary:** Exchange netflow summary and trend (inflow vs outflow)
**operationId:** `get_netflow_api_v1_onchain_netflow__symbol__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | path | yes | string |   |
| `window_hours` | query | no | integer | default=24, min=1, max=168  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | NetflowOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/onchain/transfers`

**Summary:** List on-chain whale transfers
**operationId:** `list_transfers_api_v1_onchain_transfers_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | query | no | string \| null |   |
| `min_amount_usd` | query | no | number \| null |   |
| `flow` | query | no | TransferFlow \| null |   |
| `risk_level` | query | no | TransferRisk \| null |   |
| `address` | query | no | string \| null |   |
| `limit` | query | no | integer | default=50, min=1, max=500 Page size |
| `offset` | query | no | integer | default=0, min=0 Items to skip |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | Page_WhaleTransferOut_ | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/onchain/transfers/{tx_hash}`

**Summary:** Get transfers by transaction hash
**operationId:** `get_transfer_by_tx_api_v1_onchain_transfers__tx_hash__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `tx_hash` | path | yes | string |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<WhaleTransferOut> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/onchain/wallets/{address}`

**Summary:** Get wallet profile and smart money score
**operationId:** `get_wallet_api_v1_onchain_wallets__address__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `address` | path | yes | string |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | WalletProfileOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/onchain/wallets/{address}/graph`

**Summary:** Generate D3 visual cluster network graph for a wallet
**operationId:** `get_wallet_graph_api_v1_onchain_wallets__address__graph_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `address` | path | yes | string |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | ClusterGraphOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/onchain/webhooks/moralis`

**Summary:** Moralis Streams webhook for live on-chain transfers
**operationId:** `moralis_webhook_api_v1_onchain_webhooks_moralis_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `x-signature` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | object<object> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

## prediction

### `GET /api/v1/predictions`

**Summary:** Cross-timeframe matrix for every tracked asset
**operationId:** `matrix_api_v1_predictions_get`

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | MatrixOut | Successful Response |

### `GET /api/v1/predictions/{symbol}`

**Summary:** Latest forecasts, path, volatility, signals and model info
**operationId:** `symbol_forecast_api_v1_predictions__symbol__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | path | yes | string |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | SymbolForecastOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/predictions/{symbol}/history`

**Summary:** Past forecasts with realised outcomes
**operationId:** `history_api_v1_predictions__symbol__history_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | path | yes | string |   |
| `horizon` | query | no | string | default="24h"  |
| `range` | query | no | string | default="7d", pattern=^\d+[hdw]$  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<HorizonOut> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/predictions/{symbol}/report`

**Summary:** Generate a confidence-scored PDF forecast report
**operationId:** `create_report_api_v1_predictions__symbol__report_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 201 | ReportOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/predictions/{symbol}/volatility`

**Summary:** Volatility estimators, 24h forecast and regime
**operationId:** `volatility_api_v1_predictions__symbol__volatility_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | path | yes | string |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | VolatilityOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/predictions/accuracy`

**Summary:** Measured directional accuracy / MAPE of evaluated forecasts
**operationId:** `accuracy_api_v1_predictions_accuracy_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | query | no | string \| null |   |
| `window_days` | query | no | integer | default=30, min=1, max=365  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | AccuracyOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/predictions/evaluate`

**Summary:** Evaluate matured forecasts against realised prices (admin)
**operationId:** `evaluate_api_v1_predictions_evaluate_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | object<integer> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/predictions/models`

**Summary:** Forecaster status and trained LSTM models (admin)
**operationId:** `models_api_v1_predictions_models_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | ModelsStatusOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/predictions/models/{symbol}/train`

**Summary:** Train the LSTM for a symbol (admin; requires TensorFlow)
**operationId:** `train_api_v1_predictions_models__symbol__train_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `TrainRequest \| null`

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | MLModelOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/predictions/refresh`

**Summary:** Run a forecast refresh now (admin)
**operationId:** `refresh_api_v1_predictions_refresh_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | query | no | string \| null |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | RefreshResult | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/predictions/reports`

**Summary:** My generated reports
**operationId:** `reports_api_v1_predictions_reports_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `limit` | query | no | integer | default=50, min=1, max=500 Page size |
| `offset` | query | no | integer | default=0, min=0 Items to skip |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | Page_ReportOut_ | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/predictions/reports/{report_id}/download`

**Summary:** Download a generated report
**operationId:** `download_report_api_v1_predictions_reports__report_id__download_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `report_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | object | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/predictions/signals`

**Summary:** Automated trade signals
**operationId:** `signals_api_v1_predictions_signals_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | query | no | string \| null |   |
| `limit` | query | no | integer | default=50, min=1, max=200  |
| `active_only` | query | no | boolean | default=false  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<SignalOut> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/predictions/weights`

**Summary:** Model signal weights (technical / whale / sentiment)
**operationId:** `weights_api_v1_predictions_weights_get`

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | WeightsOut | Successful Response |

### `PUT /api/v1/predictions/weights`

**Summary:** Update signal weights (admin; must sum to 1)
**operationId:** `update_weights_api_v1_predictions_weights_put`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `WeightsIn`

| Field | Type | Required | Notes |
|---|---|---|---|
| `technical` | number | yes | min=0, max=1  |
| `whale` | number | yes | min=0, max=1  |
| `sentiment` | number | yes | min=0, max=1  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | WeightsOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

## research

### `GET /api/v1/research/charts/{symbol}`

**Summary:** Aligned price / sentiment / whale / forecast series
**operationId:** `chart_api_v1_research_charts__symbol__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | path | yes | string |   |
| `metrics` | query | no | string | default="price,volume,sentiment" Comma separated subset of ['price', 'volume', 'sentiment', 'netflow', 'predictions', 'whale_volume'] |
| `interval` | query | no | string | default="1h", pattern=^(1m|5m|15m|1h|4h|1d)$  |
| `range` | query | no | string | default="30d", pattern=^\d+[hdw]$  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | ChartResponse | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/research/chat/quick`

**Summary:** One-shot question (creates a session)
**operationId:** `quick_ask_api_v1_research_chat_quick_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `MessageCreate`

| Field | Type | Required | Notes |
|---|---|---|---|
| `content` | string | yes | minLen=1, maxLen=4000  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | ChatReply | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/research/chat/sessions`

**Summary:** List Sessions
**operationId:** `list_sessions_api_v1_research_chat_sessions_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `include_archived` | query | no | boolean | default=false  |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<SessionOut> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/research/chat/sessions`

**Summary:** Create Session
**operationId:** `create_session_api_v1_research_chat_sessions_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `SessionCreate`

| Field | Type | Required | Notes |
|---|---|---|---|
| `title` | string \| null | no |   |
| `context` | object<object> | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 201 | SessionOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `DELETE /api/v1/research/chat/sessions/{session_id}`

**Summary:** Delete Session
**operationId:** `delete_session_api_v1_research_chat_sessions__session_id__delete`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `session_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 204 | — | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/research/chat/sessions/{session_id}`

**Summary:** Session Detail
**operationId:** `session_detail_api_v1_research_chat_sessions__session_id__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `session_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | SessionDetail | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `PATCH /api/v1/research/chat/sessions/{session_id}`

**Summary:** Update Session
**operationId:** `update_session_api_v1_research_chat_sessions__session_id__patch`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `session_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `SessionUpdate`

| Field | Type | Required | Notes |
|---|---|---|---|
| `title` | string \| null | no |   |
| `pinned` | boolean \| null | no |   |
| `archived` | boolean \| null | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | SessionOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/research/chat/sessions/{session_id}/messages`

**Summary:** Ask the research assistant (multi-turn)
**operationId:** `send_message_api_v1_research_chat_sessions__session_id__messages_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `session_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `MessageCreate`

| Field | Type | Required | Notes |
|---|---|---|---|
| `content` | string | yes | minLen=1, maxLen=4000  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | ChatReply | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/research/export/{symbol}`

**Summary:** Export research data snapshot as CSV or JSON (FR8.3, EV-12)
**operationId:** `export_research_api_v1_research_export__symbol__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | path | yes | string |   |
| `format` | query | no | string | default="csv", pattern=^(csv|json)$  |
| `interval` | query | no | string | default="1h", pattern=^(1m|5m|15m|1h|4h|1d)$  |
| `range` | query | no | string | default="7d", pattern=^\d+[hdw]$  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | object | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/research/insights`

**Summary:** Monthly / quarterly macro insights
**operationId:** `insights_api_v1_research_insights_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `period` | query | no | InsightPeriod \| null |   |
| `limit` | query | no | integer | default=6, min=1, max=24  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<InsightOut> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/research/insights/refresh`

**Summary:** Recompute insights now (admin)
**operationId:** `refresh_insights_api_v1_research_insights_refresh_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<InsightOut> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/research/library`

**Summary:** Research library sidebar: sessions, saved reports, trending, latest insight
**operationId:** `library_api_v1_research_library_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | LibraryOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/research/pulse`

**Summary:** Research Pulse: assistant load and mode
**operationId:** `pulse_api_v1_research_pulse_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | ResearchPulse | Successful Response |
| 422 | HTTPValidationError | Validation Error |

## sentiment

### `POST /api/v1/sentiment/analyze`

**Summary:** Analyze arbitrary crypto text for sentiment, NER entities, and sector impact
**operationId:** `analyze_text_api_v1_sentiment_analyze_post`

**Request body:** `TextAnalyzeIn`

| Field | Type | Required | Notes |
|---|---|---|---|
| `text` | string | yes |   |
| `symbol` | string \| null | no |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | TextAnalyzeOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/sentiment/correlation`

**Summary:** Programmatically correlate sentiment with historical price movements
**operationId:** `correlation_api_v1_sentiment_correlation_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | query | no | string | default="BTC"  |
| `days` | query | no | integer | default=30, min=7, max=180  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | CorrelationOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/sentiment/events`

**Summary:** List geopolitical and regulatory news events
**operationId:** `events_api_v1_sentiment_events_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `category` | query | no | GeoCategory \| null |   |
| `sector` | query | no | string \| null |   |
| `region` | query | no | string \| null |   |
| `limit` | query | no | integer | default=50, min=1, max=500 Page size |
| `offset` | query | no | integer | default=0, min=0 Items to skip |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | Page_GeoEventOut_ | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/sentiment/heatmap`

**Summary:** Geopolitical impact heatmap across crypto sectors and regions
**operationId:** `heatmap_api_v1_sentiment_heatmap_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `days` | query | no | integer | default=7, min=1, max=30  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | GeoHeatmapOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/sentiment/history`

**Summary:** Historical sentiment snapshots for chart series
**operationId:** `history_api_v1_sentiment_history_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | query | no | string \| null |   |
| `days` | query | no | integer | default=7, min=1, max=90  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<SentimentSnapshotOut> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/sentiment/overview`

**Summary:** Market sentiment overview & Vibe Index
**operationId:** `overview_api_v1_sentiment_overview_get`

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | SentimentOverviewOut | Successful Response |

## trading

### `GET /api/v1/trading/exchange-keys`

**Summary:** List Keys
**operationId:** `list_keys_api_v1_trading_exchange_keys_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<ExchangeKeyOut> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/trading/exchange-keys`

**Summary:** Store exchange API keys (encrypted at rest)
**operationId:** `add_key_api_v1_trading_exchange_keys_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `ExchangeKeyCreate`

| Field | Type | Required | Notes |
|---|---|---|---|
| `exchange` | string | yes | minLen=2, maxLen=32 ccxt exchange id, e.g. binance |
| `api_key` | string | yes | minLen=8, maxLen=256  |
| `secret` | string | yes | minLen=8, maxLen=512  |
| `passphrase` | string \| null | no |  Required by OKX / Coinbase legacy |
| `label` | string \| null | no |   |
| `testnet` | boolean | no | default=false  |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 201 | ExchangeKeyOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `DELETE /api/v1/trading/exchange-keys/{credential_id}`

**Summary:** Delete Key
**operationId:** `delete_key_api_v1_trading_exchange_keys__credential_id__delete`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `credential_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 204 | — | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/trading/exchange-keys/{credential_id}/deposit-address`

**Summary:** Fetch a USDT-only deposit address from the connected exchange
**operationId:** `usdt_deposit_address_api_v1_trading_exchange_keys__credential_id__deposit_address_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `credential_id` | path | yes | string |   |
| `network` | query | no | string | default="TRC20" USDT network (TRC20, ERC20, BEP20, SOL, ARBITRUM) |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | UsdtDepositAddressOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/trading/exchange-keys/{credential_id}/verify`

**Summary:** Verify Key
**operationId:** `verify_key_api_v1_trading_exchange_keys__credential_id__verify_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `credential_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | ExchangeKeyOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/trading/fills`

**Summary:** List Fills
**operationId:** `list_fills_api_v1_trading_fills_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `mode` | query | no | TradeMode \| null |   |
| `symbol` | query | no | string \| null |   |
| `limit` | query | no | integer | default=50, min=1, max=500 Page size |
| `offset` | query | no | integer | default=0, min=0 Items to skip |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | Page_FillOut_ | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/trading/mode`

**Summary:** Trading capabilities (paper always on, live behind a kill switch)
**operationId:** `mode_api_v1_trading_mode_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | TradingCapabilities | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/trading/orderbook/{symbol}`

**Summary:** Live order book (public market data)
**operationId:** `orderbook_api_v1_trading_orderbook__symbol__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `symbol` | path | yes | string |   |
| `limit` | query | no | integer | default=20, min=5, max=100  |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | OrderBookOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/trading/orders`

**Summary:** My orders, newest first
**operationId:** `list_orders_api_v1_trading_orders_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `mode` | query | no | TradeMode \| null |   |
| `status` | query | no | OrderStatus \| null |   |
| `symbol` | query | no | string \| null |   |
| `limit` | query | no | integer | default=50, min=1, max=500 Page size |
| `offset` | query | no | integer | default=0, min=0 Items to skip |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | Page_OrderOut_ | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/trading/orders`

**Summary:** Place a market, limit, stop-loss or stop-limit order
**operationId:** `create_order_api_v1_trading_orders_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Request body:** `OrderCreate`

| Field | Type | Required | Notes |
|---|---|---|---|
| `symbol` | string | yes | minLen=1, maxLen=12, pattern=^[A-Za-z0-9]+$ Base asset, e.g. BTC |
| `side` | OrderSide | yes |   |
| `type` | OrderType | no | default="market"  |
| `quantity` | number | yes |  Base-asset quantity |
| `price` | number \| null | no |  Limit price (limit / stop_limit) |
| `stop_price` | number \| null | no |  Trigger price (stop_loss / stop_limit) |
| `mode` | TradeMode | no | default="paper"  |
| `exchange` | string \| null | no |  ccxt id; defaults to the server default |
| `source` | OrderSource | no | default="manual"  |
| `client_order_id` | string \| null | no |  Optional idempotency key; a repeated id returns 409 |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 201 | OrderOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `DELETE /api/v1/trading/orders/{order_id}`

**Summary:** Cancel a working order
**operationId:** `cancel_order_api_v1_trading_orders__order_id__delete`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `order_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | OrderOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/trading/orders/{order_id}`

**Summary:** Get Order
**operationId:** `get_order_api_v1_trading_orders__order_id__get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `order_id` | path | yes | string |   |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | OrderOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `POST /api/v1/trading/paper/reset`

**Summary:** Reset the paper account to its starting balance
**operationId:** `paper_reset_api_v1_trading_paper_reset_post`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | PaperResetOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/trading/portfolio`

**Summary:** Equity, PnL and allocation
**operationId:** `portfolio_api_v1_trading_portfolio_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `mode` | query | no | TradeMode | default="paper"  |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | PortfolioOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/trading/portfolio/history`

**Summary:** Equity curve
**operationId:** `portfolio_history_api_v1_trading_portfolio_history_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `mode` | query | no | TradeMode | default="paper"  |
| `range` | query | no | string | default="7d", pattern=^\d+[mhdw]$  |
| `interval` | query | no | string | default="1h", pattern=^(1m|5m|15m|1h|4h|1d)$  |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | PortfolioHistoryOut | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/trading/positions`

**Summary:** Positions
**operationId:** `positions_api_v1_trading_positions_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `mode` | query | no | TradeMode | default="paper"  |
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | array<PositionOut> | Successful Response |
| 422 | HTTPValidationError | Validation Error |

### `GET /api/v1/trading/summary`

**Summary:** Summary
**operationId:** `summary_api_v1_trading_summary_get`

**Parameters:**

| Name | In | Required | Type | Notes |
|---|---|---|---|---|
| `X-API-Key` | header | no | string \| null |   |

**Responses:**

| Status | Schema | Description |
|---|---|---|
| 200 | TradingSummary | Successful Response |
| 422 | HTTPValidationError | Validation Error |

## Component schemas

Total: 200. Field types below; `?` marks optional.

### AccuracyBucket

| Field | Type | Req | Notes |
|---|---|---|---|
| `horizon` | string | yes |   |
| `count` | integer | yes |   |
| `hits` | integer | yes |   |
| `directional_accuracy_pct` | number | yes |   |
| `mape_pct` | number | yes |   |
| `avg_confidence` | number | yes |   |

### AccuracyOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `overall` | AccuracyBucket \| null | yes |   |
| `by_horizon` | array<AccuracyBucket> | yes |   |
| `symbol` | string \| null | yes |   |
| `window_days` | integer | yes |   |

### AddAssetRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes | minLen=1, maxLen=12, pattern=^[A-Za-z0-9]+$  |
| `name` | string \| null |  |   |
| `coingecko_id` | string \| null |  |   |
| `contracts` | object<string> |  |   |

### AdminOverview

| Field | Type | Req | Notes |
|---|---|---|---|
| `sources_connected` | integer | yes |   |
| `sources_total` | integer | yes |   |
| `events_per_minute` | number | yes |   |
| `uptime_pct_24h` | number \| null | yes |   |
| `registered_users` | integer | yes |   |
| `users_growth_30d_pct` | number \| null | yes |   |
| `active_users_24h` | integer | yes |   |
| `open_alerts_24h` | integer | yes |   |
| `generated_at` | string (date-time) | yes |   |

### AlertConfigOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `smtp_configured` | boolean | yes |   |
| `recipients` | array<string> | yes |   |
| `error_alert_threshold` | integer | yes |   |
| `error_alert_window_seconds` | integer | yes |   |
| `error_alert_cooldown_seconds` | integer | yes |   |
| `fcm_configured` | boolean | yes |   |

### AlertSeverity

**Enum:** `"info"`, `"warning"`, `"critical"`

### AlertTestOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `email_sent` | boolean | yes |   |
| `admins_notified` | integer | yes |   |

### AlertType

**Enum:** `"rug_pull"`, `"pump_and_dump"`, `"contract_vulnerability"`, `"blacklisted_wallet"`, `"suspicious_launch"`, `"liquidity_cycle"`

### AllocationSlice

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes |  Asset symbol or "CASH" |
| `pct` | number | yes |   |
| `value` | number | yes |   |

### AnalysisOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `status` | AnalysisStatus | yes |   |
| `sentiment_score` | number \| null | yes |   |
| `sentiment_label` | SentimentLabel \| null | yes |   |
| `confidence` | number \| null | yes |   |
| `entities` | array<object<object>> | yes |   |
| `topics` | array<string> | yes |   |
| `impact_sectors` | object<number> | yes |   |
| `is_geopolitical` | boolean | yes |   |
| `regions` | array<string> | yes |   |
| `summary` | string \| null | yes |   |
| `analyzed_at` | string (date-time) \| null | yes |   |

### AnalysisStatus

**Enum:** `"pending"`, `"done"`, `"failed"`, `"skipped"`

### ApiHealth

| Field | Type | Req | Notes |
|---|---|---|---|
| `uptime_seconds` | number | yes |   |
| `uptime_pct_24h` | number \| null | yes |   |
| `requests_total` | integer | yes |   |
| `error_rate` | number | yes |   |
| `latency_ms` | object<number \| null> | yes |   |
| `websocket_connections` | integer | yes |   |
| `responses_by_class` | object<integer> | yes |   |

### ApiKeyCreateRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `name` | string | yes | minLen=1, maxLen=80  |
| `scopes` | array<string> |  |   |
| `expires_in_days` | integer \| null |  |   |

### ApiKeyCreatedResponse

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `name` | string | yes |   |
| `prefix` | string | yes |   |
| `scopes` | array<string> | yes |   |
| `created_at` | string (date-time) | yes |   |
| `last_used_at` | string (date-time) \| null | yes |   |
| `expires_at` | string (date-time) \| null | yes |   |
| `revoked_at` | string (date-time) \| null | yes |   |
| `key` | string | yes |  Full API key; shown only once |

### ApiKeyPublic

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `name` | string | yes |   |
| `prefix` | string | yes |   |
| `scopes` | array<string> | yes |   |
| `created_at` | string (date-time) | yes |   |
| `last_used_at` | string (date-time) \| null | yes |   |
| `expires_at` | string (date-time) \| null | yes |   |
| `revoked_at` | string (date-time) \| null | yes |   |

### Asset

| Field | Type | Req | Notes |
|---|---|---|---|
| `_id` | string \| null |  |   |
| `created_at` | string (date-time) |  |   |
| `updated_at` | string (date-time) \| null |  |   |
| `symbol` | string | yes |   |
| `name` | string | yes |   |
| `coingecko_id` | string \| null |  |   |
| `binance_symbol` | string \| null |  |   |
| `image_url` | string \| null |  |   |
| `categories` | array<string> |  |   |
| `contracts` | object<string> |  |   |
| `decimals` | integer \| null |  |   |
| `is_tracked` | boolean |  | default=true  |
| `rank` | integer \| null |  |   |

### AssetDetail

| Field | Type | Req | Notes |
|---|---|---|---|
| `asset` | Asset | yes |   |
| `row` | AssetRow | yes |   |
| `latest_candle` | CandleOut \| null | yes |   |
| `ticker` | Ticker | yes |   |

### AssetRow

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes |   |
| `name` | string | yes |   |
| `image_url` | string \| null | yes |   |
| `rank` | integer \| null | yes |   |
| `price` | number \| null | yes |   |
| `change_1h_pct` | number \| null | yes |   |
| `change_24h_pct` | number \| null | yes |   |
| `change_7d_pct` | number \| null | yes |   |
| `market_cap` | number \| null | yes |   |
| `volume_24h` | number \| null | yes |   |
| `high_24h` | number \| null | yes |   |
| `low_24h` | number \| null | yes |   |
| `price_updated_at` | string (date-time) \| null | yes |   |
| `sentiment` | SentimentBadge | yes |   |

### AuditChainVerification

| Field | Type | Req | Notes |
|---|---|---|---|
| `valid` | boolean | yes |   |
| `checked` | integer | yes |   |
| `broken_at_seq` | integer \| null | yes |   |
| `reason` | string \| null | yes |   |

### AuditLogAdminOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `seq` | integer | yes |   |
| `actor_id` | string \| null | yes |   |
| `actor_email` | string \| null | yes |   |
| `action` | string | yes |   |
| `resource` | string | yes |   |
| `resource_id` | string \| null | yes |   |
| `outcome` | string | yes |   |
| `metadata` | object<object> | yes |   |
| `ip` | string \| null | yes |   |
| `user_agent` | string \| null | yes |   |
| `created_at` | string (date-time) | yes |   |
| `prev_hash` | string | yes |   |
| `hash` | string | yes |   |

### AuditLogPublic

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `seq` | integer | yes |   |
| `actor_id` | string \| null | yes |   |
| `actor_email` | string \| null | yes |   |
| `action` | string | yes |   |
| `resource` | string | yes |   |
| `resource_id` | string \| null | yes |   |
| `outcome` | string | yes |   |
| `metadata` | object<object> | yes |   |
| `ip` | string \| null | yes |   |
| `created_at` | string (date-time) | yes |   |
| `hash` | string | yes |   |

### AuthResponse

Login result: either tokens, or an MFA challenge to complete first.
| Field | Type | Req | Notes |
|---|---|---|---|
| `mfa_required` | boolean |  | default=false  |
| `mfa_token` | string \| null |  |  Exchange with a TOTP code at /auth/mfa/verify |
| `tokens` | TokenPair \| null |  |   |
| `user` | UserPublic \| null |  |   |

### BlacklistIn

| Field | Type | Req | Notes |
|---|---|---|---|
| `address` | string | yes |   |
| `chain` | string |  | default="eth"  |
| `risk_score` | integer |  | default=80, min=0, max=100  |
| `reason` | string | yes |   |
| `status` | BlacklistStatus |  | default="blocked"  |
| `source` | BlacklistSource |  | default="manual"  |
| `notes` | string \| null |  |   |
| `tags` | array<string> |  |   |

### BlacklistOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `address` | string | yes |   |
| `chain` | string | yes |   |
| `risk_score` | integer | yes |   |
| `reason` | string | yes |   |
| `status` | BlacklistStatus | yes |   |
| `source` | BlacklistSource | yes |   |
| `added_by` | string \| null |  |   |
| `notes` | string \| null |  |   |
| `tags` | array<string> |  |   |
| `created_at` | string (date-time) | yes |   |
| `updated_at` | string (date-time) \| null |  |   |

### BlacklistSource

**Enum:** `"manual"`, `"mitigation"`, `"import"`

### BlacklistStatus

**Enum:** `"blocked"`, `"monitoring"`, `"cleared"`

### CandleOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `t` | string (date-time) | yes |  Open time |
| `o` | number | yes |   |
| `h` | number | yes |   |
| `l` | number | yes |   |
| `c` | number | yes |   |
| `v` | number | yes |   |
| `qv` | number | yes |  Quote volume |
| `n` | integer | yes |  Trades |
| `closed` | boolean | yes |   |

### CandleSeries

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes |   |
| `interval` | string | yes |   |
| `candles` | array<CandleOut> | yes |   |
| `count` | integer | yes |   |

### ChartResponse

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes |   |
| `interval` | string | yes |   |
| `range` | string | yes |   |
| `from` | string (date-time) | yes |   |
| `to` | string (date-time) | yes |   |
| `series` | object<array<object<object>>> | yes |   |

### ChatReply

| Field | Type | Req | Notes |
|---|---|---|---|
| `session` | SessionOut | yes |   |
| `user_message` | MessageOut | yes |   |
| `assistant_message` | MessageOut | yes |   |

### ChatRole

**Enum:** `"user"`, `"assistant"`, `"tool"`

### ClusterGraphOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `nodes` | array<GraphNode> |  |   |
| `edges` | array<GraphEdge> |  |   |
| `center_address` | string \| null |  |   |
| `total_volume_usd` | number |  | default=0  |

### ConfirmationStatus

**Enum:** `"pending"`, `"confirmed"`, `"replaced"`

### CorrelationOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes |   |
| `window_days` | integer | yes |   |
| `correlation` | number | yes |   |
| `sample_count` | integer | yes |   |
| `interpretation` | string | yes |   |
| `computed_at` | string (date-time) | yes |   |

### DatabaseHealth

| Field | Type | Req | Notes |
|---|---|---|---|
| `connected` | boolean | yes |   |
| `ping_ms` | number \| null | yes |   |
| `version` | string \| null | yes |   |
| `stats` | object<object> \| null | yes |   |

### DatasetCollectionInfo

| Field | Type | Req | Notes |
|---|---|---|---|
| `name` | string | yes |   |
| `count` | integer | yes |   |
| `is_timeseries` | boolean |  | default=false  |
| `sample_fields` | array<string> |  |   |

### DatasetPageOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `collection` | string | yes |   |
| `items` | array<object<object>> | yes |   |
| `total` | integer | yes |   |
| `page` | integer | yes |   |
| `page_size` | integer | yes |   |
| `pages` | integer | yes |   |
| `fields` | array<string> |  |   |

### DeleteAccountRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `password` | string \| null |  |   |
| `confirm` | boolean |  | default=true  |

### DetailedHealthResponse

| Field | Type | Req | Notes |
|---|---|---|---|
| `status` | string | yes |   |
| `app` | string | yes |   |
| `version` | string | yes |   |
| `environment` | string | yes |   |
| `uptime_seconds` | number | yes |   |
| `database` | object<object> | yes |   |
| `system` | object<object> | yes |   |
| `collections_count` | integer \| null |  |   |

### DevicePublic

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `platform` | string | yes |   |
| `app_version` | string \| null | yes |   |
| `token_preview` | string | yes |   |
| `created_at` | string (date-time) | yes |   |
| `last_seen_at` | string (date-time) \| null | yes |   |

### DeviceRegisterRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `token` | string | yes | minLen=10, maxLen=4096  |
| `platform` | string |  | default="android", pattern=^(android|ios|web)$  |
| `app_version` | string \| null |  |   |

### Direction

**Enum:** `"up"`, `"down"`, `"flat"`

### Entity

| Field | Type | Req | Notes |
|---|---|---|---|
| `text` | string | yes |   |
| `type` | string | yes |   |
| `symbol` | string \| null |  |   |

### EntityType

**Enum:** `"exchange"`, `"whale"`, `"smart_money"`, `"fund"`, `"contract"`, `"individual"`, `"unknown"`

### ExchangeKeyCreate

| Field | Type | Req | Notes |
|---|---|---|---|
| `exchange` | string | yes | minLen=2, maxLen=32 ccxt exchange id, e.g. binance |
| `api_key` | string | yes | minLen=8, maxLen=256  |
| `secret` | string | yes | minLen=8, maxLen=512  |
| `passphrase` | string \| null |  |  Required by OKX / Coinbase legacy |
| `label` | string \| null |  |   |
| `testnet` | boolean |  | default=false  |

### ExchangeKeyOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `exchange` | string | yes |   |
| `label` | string | yes |   |
| `key_preview` | string | yes |   |
| `testnet` | boolean | yes |   |
| `permissions` | array<string> | yes |   |
| `is_valid` | boolean \| null | yes |   |
| `last_verified_at` | string (date-time) \| null | yes |   |
| `last_error` | string \| null | yes |   |
| `created_at` | string (date-time) | yes |   |
| `updated_at` | string (date-time) \| null | yes |   |

### FillOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `order_id` | string | yes |   |
| `mode` | TradeMode | yes |   |
| `symbol` | string | yes |   |
| `side` | OrderSide | yes |   |
| `quantity` | number | yes |   |
| `price` | number | yes |   |
| `notional` | number | yes |   |
| `fee` | number | yes |   |
| `fee_asset` | string | yes |   |
| `realized_pnl` | number | yes |   |
| `created_at` | string (date-time) | yes |   |

### Finding

One scanner detection. ``swc`` is set for SWC-registry weaknesses, ``None`` for custom indicators.
| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `swc` | string \| null |  |   |
| `title` | string | yes |   |
| `severity` | FindingSeverity | yes |   |
| `category` | string |  | default="vulnerability"  |
| `description` | string | yes |   |
| `recommendation` | string | yes |   |
| `lines` | array<integer> |  |   |
| `snippet` | string \| null |  |   |
| `function` | string \| null |  |   |
| `contract` | string \| null |  |   |

### FindingSeverity

**Enum:** `"critical"`, `"high"`, `"medium"`, `"low"`, `"info"`

### ForgotPasswordRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `email` | string (email) | yes |   |

### FraudAlertAck

| Field | Type | Req | Notes |
|---|---|---|---|
| `note` | string \| null |  |   |

### FraudAlertOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `type` | AlertType | yes |   |
| `severity` | AlertSeverity | yes |   |
| `token_address` | string \| null |  |   |
| `pair_address` | string \| null |  |   |
| `chain` | string |  | default="ethereum"  |
| `symbol` | string \| null |  |   |
| `title` | string | yes |   |
| `body` | string | yes |   |
| `evidence` | object<object> |  |   |
| `fingerprint` | string | yes |   |
| `risk_score` | integer |  | default=0  |
| `acknowledged_at` | string (date-time) \| null |  |   |
| `acknowledged_by` | string \| null |  |   |
| `mitigation` | object<object> \| null |  |   |
| `created_at` | string (date-time) | yes |   |

### FraudStatsOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `total_scans` | integer | yes |   |
| `recent_scans_24h` | integer | yes |   |
| `alerts_by_severity` | object<integer> | yes |   |
| `monitored_pairs` | integer | yes |   |
| `blacklisted_addresses` | integer | yes |   |
| `average_project_score` | number \| null |  |   |

### GeoCategory

**Enum:** `"regulation"`, `"security"`, `"macro"`, `"legal"`, `"geopolitical"`, `"general"`

### GeoEventOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `title` | string | yes |   |
| `category` | GeoCategory | yes |   |
| `impacted_sectors` | array<string> |  |   |
| `sentiment_score` | number | yes |   |
| `sentiment_label` | SentimentLabel | yes |   |
| `summary` | string | yes |   |
| `regions` | array<string> |  |   |
| `region` | string \| null |  |   |
| `fingerprint` | string |  | default=""  |
| `source_url` | string \| null |  |   |
| `source_name` | string \| null |  |   |
| `published_at` | string (date-time) | yes |   |
| `observed_associations` | array<object<object>> |  |   |

### GeoHeatmapOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `sectors` | array<SectorHeatmapItem> |  |   |
| `regions` | object<number> |  |   |
| `categories` | object<integer> |  |   |
| `total_events` | integer |  | default=0  |
| `updated_at` | string (date-time) | yes |   |

### GraphEdge

| Field | Type | Req | Notes |
|---|---|---|---|
| `source` | string | yes |   |
| `target` | string | yes |   |
| `amount` | number | yes |   |
| `amount_usd` | number \| null |  |   |
| `symbol` | string | yes |   |
| `tx_hash` | string | yes |   |
| `block_time` | string (date-time) | yes |   |

### GraphNode

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `label` | string \| null |  |   |
| `entity_type` | EntityType |  | default="unknown"  |
| `balance_usd` | number \| null |  |   |
| `smart_money_score` | integer \| null |  |   |
| `risk_level` | TransferRisk |  | default="low"  |

### HTTPValidationError

| Field | Type | Req | Notes |
|---|---|---|---|
| `detail` | array<ValidationError> |  |   |

### HealthDashboard

| Field | Type | Req | Notes |
|---|---|---|---|
| `status` | string | yes |   |
| `api` | ApiHealth | yes |   |
| `database` | DatabaseHealth | yes |   |
| `worker_online` | boolean | yes |   |
| `ingestion` | object<object> | yes |   |
| `jobs` | object<object> | yes |   |
| `models` | object<object> | yes |   |
| `providers` | array<ProviderOut> | yes |   |
| `data_volume` | object<integer> | yes |   |
| `generated_at` | string (date-time) | yes |   |

### HealthResponse

| Field | Type | Req | Notes |
|---|---|---|---|
| `status` | string | yes |   |
| `app` | string | yes |   |
| `version` | string | yes |   |
| `environment` | string | yes |   |
| `uptime_seconds` | number | yes |   |
| `database` | object<object> | yes |   |

### HorizonOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `horizon` | string | yes |   |
| `steps` | integer | yes |   |
| `price` | number | yes |   |
| `target_price` | number | yes |   |
| `lower` | number | yes |   |
| `upper` | number | yes |   |
| `change_pct` | number | yes |   |
| `direction` | Direction | yes |   |
| `confidence` | number | yes |   |
| `risk_reward` | number \| null | yes |   |
| `stop_distance` | number \| null | yes |   |
| `target_time` | string (date-time) | yes |   |
| `model` | string | yes |   |
| `technical_target` | number \| null | yes |   |
| `adjustment_pct` | number \| null | yes |   |
| `factors` | object<number> | yes |   |
| `created_at` | string (date-time) | yes |   |
| `evaluated` | boolean | yes |   |
| `realized_price` | number \| null | yes |   |
| `abs_error_pct` | number \| null | yes |   |
| `direction_hit` | boolean \| null | yes |   |

### IndicatorValues

| Field | Type | Req | Notes |
|---|---|---|---|
| `close` | number | yes |   |
| `sma_20` | number \| null |  |   |
| `sma_50` | number \| null |  |   |
| `sma_200` | number \| null |  |   |
| `ema_12` | number \| null |  |   |
| `ema_26` | number \| null |  |   |
| `ema_50` | number \| null |  |   |
| `rsi_14` | number \| null |  |   |
| `macd_line` | number \| null |  |   |
| `macd_signal` | number \| null |  |   |
| `macd_hist` | number \| null |  |   |
| `bollinger_upper` | number \| null |  |   |
| `bollinger_middle` | number \| null |  |   |
| `bollinger_lower` | number \| null |  |   |
| `bollinger_pct_b` | number \| null |  |   |
| `atr_14` | number \| null |  |   |
| `volatility_24h_pct` | number \| null |  |   |

### IngestionOverview

| Field | Type | Req | Notes |
|---|---|---|---|
| `sources` | array<IngestionSourceOut> | yes |   |
| `events_per_minute` | number | yes |   |
| `avg_latency_ms` | number \| null | yes |   |
| `worker_online` | boolean | yes |   |
| `ticks_last_hour` | integer | yes |   |
| `generated_at` | string (date-time) | yes |   |

### IngestionSourceOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `name` | string | yes |   |
| `label` | string | yes |   |
| `kind` | string | yes |   |
| `engine` | string | yes |   |
| `description` | string | yes |   |
| `status` | SourceStatus | yes |   |
| `enabled` | boolean | yes |   |
| `started_at` | string (date-time) \| null | yes |   |
| `heartbeat_at` | string (date-time) \| null | yes |   |
| `last_event_at` | string (date-time) \| null | yes |   |
| `last_error` | string \| null | yes |   |
| `last_error_at` | string (date-time) \| null | yes |   |
| `events_total` | integer | yes |   |
| `events_per_minute` | number | yes |   |
| `latency_ms` | number \| null | yes |   |
| `uptime_pct` | number \| null | yes |   |
| `error_count` | integer | yes |   |
| `restarts` | integer | yes |   |
| `stale` | boolean | yes |  No heartbeat from the worker for over a minute |

### InsightOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `period` | InsightPeriod | yes |   |
| `period_start` | string (date-time) | yes |   |
| `period_end` | string (date-time) | yes |   |
| `title` | string | yes |   |
| `summary` | string | yes |   |
| `highlights` | array<string> | yes |   |
| `metrics` | object<object> | yes |   |
| `performers` | object<object> | yes |   |
| `generated_by` | string | yes |   |
| `in_progress` | boolean | yes |   |
| `updated_at` | string (date-time) \| null | yes |   |

### InsightPeriod

**Enum:** `"monthly"`, `"quarterly"`

### InvestigationIn

| Field | Type | Req | Notes |
|---|---|---|---|
| `tx_hash` | string \| null |  |   |
| `address` | string \| null |  |   |
| `chain` | string |  | default="eth"  |

### InvestigationOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `query` | string | yes |   |
| `entity_type` | string | yes |   |
| `details` | object<object> | yes |   |
| `graph` | ClusterGraphOut | yes |   |
| `risk_assessment` | object<object> | yes |   |
| `provenance` | object<object> | yes |   |

### JobOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `name` | string | yes |   |
| `module` | string \| null |  |   |
| `description` | string \| null |  |   |
| `interval_seconds` | number \| null |  |   |
| `enabled` | boolean |  | default=true  |
| `paused` | boolean |  | default=false  |
| `running` | boolean |  | default=false  |
| `last_run_at` | string (date-time) \| null |  |   |
| `last_success_at` | string (date-time) \| null |  |   |
| `last_error` | string \| null |  |   |
| `last_error_at` | string (date-time) \| null |  |   |
| `last_duration_ms` | number \| null |  |   |
| `next_run_at` | string (date-time) \| null |  |   |
| `run_count` | integer |  | default=0  |
| `error_count` | integer |  | default=0  |
| `consecutive_errors` | integer |  | default=0  |
| `last_result` | object |  |   |
| `host` | string \| null |  |   |
| `run_requested_at` | string (date-time) \| null |  |   |
| `updated_at` | string (date-time) \| null |  |   |

### KycReviewRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `decision` | enum("approved", "rejected") | yes |   |
| `review_notes` | string \| null |  |   |
| `rejection_reason` | string \| null |  |   |

### KycStatus

**Enum:** `"not_submitted"`, `"pending"`, `"approved"`, `"rejected"`

### KycStatusResponse

| Field | Type | Req | Notes |
|---|---|---|---|
| `kyc_status` | KycStatus | yes |   |
| `kyc_verified_at` | string (date-time) \| null | yes |   |
| `latest_submission` | KycSubmissionPublic \| null |  |   |

### KycSubmissionAdminOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `user_id` | string | yes |   |
| `user_email` | string | yes |   |
| `status` | KycStatus | yes |   |
| `legal_full_name` | string | yes |   |
| `date_of_birth` | string | yes |   |
| `nationality` | string | yes |   |
| `country_of_residence` | string | yes |   |
| `address_line` | string | yes |   |
| `city` | string | yes |   |
| `postal_code` | string | yes |   |
| `id_type` | string | yes |   |
| `id_number` | string | yes |   |
| `id_front_data` | string \| null |  |   |
| `id_back_data` | string \| null |  |   |
| `selfie_data` | string \| null |  |   |
| `source_of_funds` | string | yes |   |
| `submitted_at` | string (date-time) | yes |   |
| `reviewed_at` | string (date-time) \| null |  |   |
| `reviewed_by` | string \| null |  |   |
| `reviewer_email` | string \| null |  |   |
| `review_notes` | string \| null |  |   |
| `rejection_reason` | string \| null |  |   |

### KycSubmissionPublic

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `status` | KycStatus | yes |   |
| `legal_full_name` | string | yes |   |
| `date_of_birth` | string | yes |   |
| `nationality` | string | yes |   |
| `country_of_residence` | string | yes |   |
| `address_line` | string | yes |   |
| `city` | string | yes |   |
| `postal_code` | string | yes |   |
| `id_type` | string | yes |   |
| `id_number` | string | yes |   |
| `source_of_funds` | string | yes |   |
| `submitted_at` | string (date-time) | yes |   |
| `reviewed_at` | string (date-time) \| null | yes |   |
| `review_notes` | string \| null | yes |   |
| `rejection_reason` | string \| null | yes |   |

### KycSubmitRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `legal_full_name` | string | yes | minLen=2, maxLen=150  |
| `date_of_birth` | string | yes | minLen=8, maxLen=20 YYYY-MM-DD |
| `nationality` | string | yes | minLen=2, maxLen=80  |
| `country_of_residence` | string | yes | minLen=2, maxLen=80  |
| `address_line` | string | yes | minLen=4, maxLen=250  |
| `city` | string | yes | minLen=2, maxLen=100  |
| `postal_code` | string | yes | minLen=2, maxLen=32  |
| `id_type` | enum("passport", "national_id", "drivers_license") | yes |   |
| `id_number` | string | yes | minLen=4, maxLen=64  |
| `id_front_data` | string | yes | minLen=20, maxLen=4200000  |
| `id_back_data` | string \| null |  |   |
| `selfie_data` | string | yes | minLen=20, maxLen=4200000  |
| `source_of_funds` | string | yes | minLen=2, maxLen=120  |

### LibraryOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `sessions` | array<SessionOut> | yes |   |
| `saved_reports` | array<SavedReportOut> | yes |   |
| `trending_topics` | array<object<object>> | yes |   |
| `latest_insight` | InsightOut \| null | yes |   |
| `assistant_mode` | string | yes |   |

### LiveFeedItem

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `platform` | string | yes |   |
| `source_name` | string | yes |   |
| `title` | string | yes |   |
| `summary` | string \| null |  |   |
| `url` | string \| null |  |   |
| `author` | string \| null |  |   |
| `symbols` | array<string> |  |   |
| `sentiment_label` | string \| null |  |   |
| `sentiment_score` | number \| null |  |   |
| `published_at` | string (date-time) | yes |   |
| `community` | string \| null |  |   |
| `score` | integer \| null |  |   |
| `comments` | integer \| null |  |   |

### LiveFeedResponse

| Field | Type | Req | Notes |
|---|---|---|---|
| `items` | array<LiveFeedItem> | yes |   |
| `platform_counts_24h` | object<integer> | yes |   |
| `sources` | array<object<object>> | yes |   |
| `generated_at` | string (date-time) | yes |   |

### LogLine

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `ts` | string (date-time) | yes |   |
| `source` | string | yes |   |
| `level` | string | yes |   |
| `message` | string | yes |   |

### LogRecordOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `timestamp` | string | yes |   |
| `level` | string | yes |   |
| `logger` | string | yes |   |
| `event` | string | yes |   |
| `request_id` | string \| null |  |   |
| `source` | string \| null |  |   |
| `job` | string \| null |  |   |

### LoginRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `email` | string (email) | yes |   |
| `password` | string | yes |   |

### LogoutRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `refresh_token` | string \| null |  |   |
| `all_devices` | boolean |  | default=false  |

### MFACodeRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `code` | string | yes | minLen=6, maxLen=16  |

### MFADisableRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `code` | string \| null |  |   |
| `password` | string \| null |  |   |

### MFASetupResponse

| Field | Type | Req | Notes |
|---|---|---|---|
| `secret` | string | yes |   |
| `otpauth_uri` | string | yes |   |
| `issuer` | string | yes |   |

### MFAVerifyRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `mfa_token` | string | yes |   |
| `code` | string | yes | minLen=6, maxLen=16 TOTP code or a recovery code |

### MLModelOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `name` | string | yes |   |
| `symbol` | string | yes |   |
| `interval` | string | yes |   |
| `version` | integer | yes |   |
| `framework` | string | yes |   |
| `trained_at` | string (date-time) | yes |   |
| `samples` | integer | yes |   |
| `epochs` | integer | yes |   |
| `lookback` | integer | yes |   |
| `metrics` | object<number> | yes |   |
| `active` | boolean | yes |   |

### MarketDepthLevel

| Field | Type | Req | Notes |
|---|---|---|---|
| `price` | number | yes |   |
| `amount` | number | yes |   |

### MarketDepthOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes |   |
| `pair` | string | yes |   |
| `bids` | array<MarketDepthLevel> | yes |   |
| `asks` | array<MarketDepthLevel> | yes |   |
| `best_bid` | number \| null |  |   |
| `best_ask` | number \| null |  |   |
| `mid` | number \| null |  |   |
| `spread` | number \| null |  |   |
| `spread_pct` | number \| null |  |   |
| `source` | string |  | default="live" 'live' or 'synthetic' |
| `updated_at` | string (date-time) | yes |   |

### MarketOverview

| Field | Type | Req | Notes |
|---|---|---|---|
| `pulse` | MarketPulse | yes |   |
| `assets` | array<AssetRow> | yes |   |
| `global_sentiment` | SentimentBadge | yes |   |
| `ingestion_active` | boolean | yes |   |
| `generated_at` | string (date-time) | yes |   |

### MarketPulse

| Field | Type | Req | Notes |
|---|---|---|---|
| `fear_greed_value` | integer \| null | yes |   |
| `fear_greed_label` | string \| null | yes |   |
| `total_market_cap_usd` | number \| null | yes |   |
| `total_volume_24h_usd` | number \| null | yes |   |
| `btc_dominance_pct` | number \| null | yes |   |
| `eth_dominance_pct` | number \| null | yes |   |
| `market_cap_change_24h_pct` | number \| null | yes |   |
| `active_cryptocurrencies` | integer \| null | yes |   |
| `updated_at` | string (date-time) \| null | yes |   |

### MatrixOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `rows` | array<MatrixRow> | yes |   |
| `horizons` | array<string> | yes |   |
| `aggregate_accuracy_pct` | number \| null | yes |   |
| `generated_at` | string (date-time) | yes |   |

### MatrixRow

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes |   |
| `pair` | string | yes |   |
| `price` | number \| null | yes |   |
| `horizons` | array<HorizonOut> | yes |   |
| `updated_at` | string (date-time) \| null | yes |   |

### MessageCreate

| Field | Type | Req | Notes |
|---|---|---|---|
| `content` | string | yes | minLen=1, maxLen=4000  |

### MessageOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `role` | ChatRole | yes |   |
| `content` | string | yes |   |
| `tool_calls` | array<object<object>> | yes |   |
| `data` | object<object> | yes |   |
| `model` | string \| null | yes |   |
| `tokens` | integer \| null | yes |   |
| `latency_ms` | number \| null | yes |   |
| `created_at` | string (date-time) | yes |   |

### MetricPoint

| Field | Type | Req | Notes |
|---|---|---|---|
| `ts` | string (date-time) | yes |   |
| `cpu_percent` | number \| null | yes |   |
| `memory_percent` | number \| null | yes |   |
| `process_rss_bytes` | number \| null | yes |   |
| `event_loop_lag_ms` | number \| null | yes |   |
| `latency_p95_ms` | number \| null | yes |   |
| `requests_total` | number \| null | yes |   |
| `error_5xx` | number \| null | yes |   |

### ModelControlOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `name` | string | yes |   |
| `module` | string | yes |   |
| `description` | string | yes |   |
| `paused` | boolean | yes |   |
| `paused_by` | string \| null | yes |   |
| `paused_at` | string (date-time) \| null | yes |   |
| `pause_reason` | string \| null | yes |   |
| `override` | object<object> \| null | yes |   |
| `override_active` | boolean | yes |   |
| `override_by` | string \| null | yes |   |
| `override_expires_at` | string (date-time) \| null | yes |   |
| `last_run_at` | string (date-time) \| null | yes |   |
| `last_run_status` | string \| null | yes |   |
| `runs` | integer | yes |   |

### ModelInfo

| Field | Type | Req | Notes |
|---|---|---|---|
| `forecaster` | string | yes |   |
| `lstm_available` | boolean | yes |   |
| `lstm_enabled` | boolean | yes |   |
| `lstm_trained` | boolean | yes |   |
| `lstm_metrics` | object<number> \| null | yes |   |
| `trained_at` | string (date-time) \| null | yes |   |

### ModelsStatusOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `tensorflow_available` | boolean | yes |   |
| `lstm_enabled` | boolean | yes |   |
| `forecaster_in_use` | string | yes |   |
| `lookback` | integer | yes |   |
| `horizons` | array<string> | yes |   |
| `models` | array<MLModelOut> | yes |   |
| `paused` | object<boolean> | yes |   |

### NetflowOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes |   |
| `window_hours` | integer | yes |   |
| `inflow_usd` | number | yes |   |
| `outflow_usd` | number | yes |   |
| `netflow_usd` | number | yes |   |
| `trend` | string | yes |   |
| `updated_at` | string (date-time) | yes |   |

### NewsOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `title` | string | yes |   |
| `url` | string | yes |   |
| `summary` | string \| null | yes |   |
| `source_name` | string | yes |   |
| `author` | string \| null | yes |   |
| `image_url` | string \| null | yes |   |
| `published_at` | string (date-time) | yes |   |
| `origin` | string | yes |   |
| `symbols` | array<string> | yes |   |
| `analysis` | AnalysisOut | yes |   |

### NotificationPreferences

| Field | Type | Req | Notes |
|---|---|---|---|
| `push_enabled` | boolean |  | default=true  |
| `whale_alerts` | boolean |  | default=true  |
| `fraud_alerts` | boolean |  | default=true  |
| `trade_signals` | boolean |  | default=true  |
| `order_updates` | boolean |  | default=true  |
| `email_alerts` | boolean |  | default=false  |
| `min_whale_usd` | number |  | default=10000000  |

### NotificationPublic

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `type` | NotificationType | yes |   |
| `title` | string | yes |   |
| `body` | string | yes |   |
| `severity` | Severity | yes |   |
| `data` | object<object> | yes |   |
| `read_at` | string (date-time) \| null | yes |   |
| `created_at` | string (date-time) | yes |   |

### NotificationType

**Enum:** `"whale_alert"`, `"fraud_alert"`, `"trade_signal"`, `"order_update"`, `"price_alert"`, `"system"`, `"report_ready"`

### OAuthStartResponse

| Field | Type | Req | Notes |
|---|---|---|---|
| `provider` | string | yes |   |
| `authorization_url` | string | yes |   |
| `state` | string | yes |   |

### OrderBookOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes |   |
| `pair` | string | yes |   |
| `bids` | array<array<number>> | yes |  [[price, quantity], ...] best first |
| `asks` | array<array<number>> | yes |   |
| `best_bid` | number \| null | yes |   |
| `best_ask` | number \| null | yes |   |
| `mid` | number \| null | yes |   |
| `spread` | number \| null | yes |   |
| `spread_pct` | number \| null | yes |   |
| `last_update_id` | integer \| null | yes |   |
| `fetched_at` | string (date-time) | yes |   |

### OrderCreate

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes | minLen=1, maxLen=12, pattern=^[A-Za-z0-9]+$ Base asset, e.g. BTC |
| `side` | OrderSide | yes |   |
| `type` | OrderType |  | default="market"  |
| `quantity` | number | yes |  Base-asset quantity |
| `price` | number \| null |  |  Limit price (limit / stop_limit) |
| `stop_price` | number \| null |  |  Trigger price (stop_loss / stop_limit) |
| `mode` | TradeMode |  | default="paper"  |
| `exchange` | string \| null |  |  ccxt id; defaults to the server default |
| `source` | OrderSource |  | default="manual"  |
| `client_order_id` | string \| null |  |  Optional idempotency key; a repeated id returns 409 |

### OrderOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `mode` | TradeMode | yes |   |
| `exchange` | string | yes |   |
| `symbol` | string | yes |   |
| `pair` | string | yes |   |
| `side` | OrderSide | yes |   |
| `type` | OrderType | yes |   |
| `quantity` | number | yes |   |
| `price` | number \| null | yes |   |
| `stop_price` | number \| null | yes |   |
| `status` | OrderStatus | yes |   |
| `filled_quantity` | number | yes |   |
| `remaining_quantity` | number | yes |   |
| `avg_fill_price` | number \| null | yes |   |
| `fee` | number | yes |   |
| `fee_asset` | string | yes |   |
| `client_order_id` | string | yes |   |
| `exchange_order_id` | string \| null | yes |   |
| `reason` | string \| null | yes |   |
| `source` | OrderSource | yes |   |
| `created_at` | string (date-time) | yes |   |
| `updated_at` | string (date-time) \| null | yes |   |
| `triggered_at` | string (date-time) \| null | yes |   |
| `filled_at` | string (date-time) \| null | yes |   |

### OrderSide

**Enum:** `"buy"`, `"sell"`

### OrderSource

**Enum:** `"manual"`, `"signal"`, `"api"`

### OrderStatus

**Enum:** `"new"`, `"open"`, `"triggered"`, `"partially_filled"`, `"filled"`, `"canceled"`, `"rejected"`, `"failed"`

### OrderType

**Enum:** `"market"`, `"limit"`, `"stop_loss"`, `"stop_limit"`

### OverrideRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `override` | object<object> | yes |  Manual values returned instead of the model output |
| `expires_in_minutes` | integer \| null |  |   |

### Page_AuditLogAdminOut_

| Field | Type | Req | Notes |
|---|---|---|---|
| `items` | array<AuditLogAdminOut> | yes |   |
| `total` | integer | yes |   |
| `limit` | integer | yes |   |
| `offset` | integer | yes |   |

### Page_AuditLogPublic_

| Field | Type | Req | Notes |
|---|---|---|---|
| `items` | array<AuditLogPublic> | yes |   |
| `total` | integer | yes |   |
| `limit` | integer | yes |   |
| `offset` | integer | yes |   |

### Page_FillOut_

| Field | Type | Req | Notes |
|---|---|---|---|
| `items` | array<FillOut> | yes |   |
| `total` | integer | yes |   |
| `limit` | integer | yes |   |
| `offset` | integer | yes |   |

### Page_FraudAlertOut_

| Field | Type | Req | Notes |
|---|---|---|---|
| `items` | array<FraudAlertOut> | yes |   |
| `total` | integer | yes |   |
| `limit` | integer | yes |   |
| `offset` | integer | yes |   |

### Page_GeoEventOut_

| Field | Type | Req | Notes |
|---|---|---|---|
| `items` | array<GeoEventOut> | yes |   |
| `total` | integer | yes |   |
| `limit` | integer | yes |   |
| `offset` | integer | yes |   |

### Page_KycSubmissionAdminOut_

| Field | Type | Req | Notes |
|---|---|---|---|
| `items` | array<KycSubmissionAdminOut> | yes |   |
| `total` | integer | yes |   |
| `limit` | integer | yes |   |
| `offset` | integer | yes |   |

### Page_NewsOut_

| Field | Type | Req | Notes |
|---|---|---|---|
| `items` | array<NewsOut> | yes |   |
| `total` | integer | yes |   |
| `limit` | integer | yes |   |
| `offset` | integer | yes |   |

### Page_NotificationPublic_

| Field | Type | Req | Notes |
|---|---|---|---|
| `items` | array<NotificationPublic> | yes |   |
| `total` | integer | yes |   |
| `limit` | integer | yes |   |
| `offset` | integer | yes |   |

### Page_OrderOut_

| Field | Type | Req | Notes |
|---|---|---|---|
| `items` | array<OrderOut> | yes |   |
| `total` | integer | yes |   |
| `limit` | integer | yes |   |
| `offset` | integer | yes |   |

### Page_ReportOut_

| Field | Type | Req | Notes |
|---|---|---|---|
| `items` | array<ReportOut> | yes |   |
| `total` | integer | yes |   |
| `limit` | integer | yes |   |
| `offset` | integer | yes |   |

### Page_SocialOut_

| Field | Type | Req | Notes |
|---|---|---|---|
| `items` | array<SocialOut> | yes |   |
| `total` | integer | yes |   |
| `limit` | integer | yes |   |
| `offset` | integer | yes |   |

### Page_UserAdminOut_

| Field | Type | Req | Notes |
|---|---|---|---|
| `items` | array<UserAdminOut> | yes |   |
| `total` | integer | yes |   |
| `limit` | integer | yes |   |
| `offset` | integer | yes |   |

### Page_WhaleTransferOut_

| Field | Type | Req | Notes |
|---|---|---|---|
| `items` | array<WhaleTransferOut> | yes |   |
| `total` | integer | yes |   |
| `limit` | integer | yes |   |
| `offset` | integer | yes |   |

### PaperAccountOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `quote_asset` | string | yes |   |
| `cash_balance` | number | yes |   |
| `starting_balance` | number | yes |   |
| `realized_pnl` | number | yes |   |
| `fees_paid` | number | yes |   |
| `equity_high_water` | number | yes |   |
| `created_at` | string (date-time) | yes |   |
| `reset_at` | string (date-time) \| null | yes |   |

### PaperResetOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `account` | PaperAccountOut | yes |   |
| `canceled_orders` | integer | yes |   |
| `closed_positions` | integer | yes |   |
| `portfolio` | PortfolioOut | yes |   |

### PasswordChangeRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `current_password` | string \| null |  |  Omit for OAuth-only accounts without a password |
| `new_password` | string | yes | minLen=8, maxLen=128  |

### PasswordRecoveryOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `message` | string | yes |   |
| `recovery_token` | string \| null |  |  Included in development/test mode |

### PasswordResetRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `token` | string | yes | minLen=10  |
| `new_password` | string | yes | minLen=8, maxLen=128  |

### PathPoint

| Field | Type | Req | Notes |
|---|---|---|---|
| `t` | string (date-time) | yes |   |
| `point` | number | yes |   |
| `lower` | number | yes |   |
| `upper` | number | yes |   |

### PauseRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `reason` | string \| null |  |   |

### PortfolioHistoryOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `mode` | TradeMode | yes |   |
| `range` | string | yes |   |
| `interval` | string | yes |   |
| `points` | array<PortfolioPoint> | yes |   |
| `count` | integer | yes |   |

### PortfolioOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `mode` | TradeMode | yes |   |
| `quote_asset` | string | yes |   |
| `cash` | number | yes |   |
| `positions_value` | number | yes |   |
| `equity` | number | yes |   |
| `unrealized_pnl` | number | yes |   |
| `unrealized_pnl_pct` | number \| null | yes |   |
| `realized_pnl` | number | yes |   |
| `fees_paid` | number | yes |   |
| `starting_balance` | number \| null | yes |   |
| `total_return_pct` | number \| null | yes |   |
| `day_change_pct` | number \| null | yes |  Equity change versus the snapshot taken ~24h ago |
| `equity_high_water` | number \| null | yes |   |
| `drawdown_pct` | number \| null | yes |  Distance below the equity high-water mark |
| `positions` | array<PortfolioPosition> | yes |   |
| `allocation` | array<AllocationSlice> | yes |   |
| `note` | string \| null |  |   |
| `updated_at` | string (date-time) | yes |   |

### PortfolioPoint

| Field | Type | Req | Notes |
|---|---|---|---|
| `ts` | string (date-time) | yes |   |
| `equity` | number | yes |   |
| `cash` | number | yes |   |
| `positions_value` | number | yes |   |
| `unrealized_pnl` | number | yes |   |
| `realized_pnl` | number | yes |   |
| `high` | number | yes |   |
| `low` | number | yes |   |
| `samples` | integer | yes |   |

### PortfolioPosition

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes |   |
| `quantity` | number | yes |   |
| `avg_entry_price` | number | yes |   |
| `current_price` | number \| null | yes |   |
| `market_value` | number | yes |   |
| `unrealized_pnl` | number | yes |   |
| `unrealized_pnl_pct` | number \| null | yes |   |
| `realized_pnl` | number | yes |   |
| `allocation_pct` | number | yes |   |

### PositionOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `mode` | TradeMode | yes |   |
| `symbol` | string | yes |   |
| `quantity` | number | yes |   |
| `avg_entry_price` | number | yes |   |
| `cost_basis` | number | yes |   |
| `realized_pnl` | number | yes |   |
| `current_price` | number \| null | yes |   |
| `market_value` | number \| null | yes |   |
| `unrealized_pnl` | number \| null | yes |   |
| `unrealized_pnl_pct` | number \| null | yes |   |
| `updated_at` | string (date-time) \| null | yes |   |

### ProjectScoreOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `chain` | string | yes |   |
| `address` | string | yes |   |
| `symbol` | string \| null |  |   |
| `score` | integer | yes |   |
| `label` | ScoreLabel | yes |   |
| `components` | array<ScoreComponent> |  |   |
| `inputs` | object<object> |  |   |
| `computed_at` | string (date-time) | yes |   |

### ProviderOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `name` | string | yes |   |
| `calls` | integer | yes |   |
| `errors` | integer | yes |   |
| `error_rate` | number | yes |   |
| `avg_latency_ms` | number \| null | yes |   |
| `last_latency_ms` | number \| null | yes |   |
| `last_call_at` | string (date-time) \| null | yes |   |
| `last_error` | string \| null | yes |   |
| `last_error_at` | string (date-time) \| null | yes |   |
| `rate_limit_remaining` | integer \| null | yes |   |
| `rate_limit_reset_at` | string (date-time) \| null | yes |   |

### RecoveryCodesResponse

| Field | Type | Req | Notes |
|---|---|---|---|
| `recovery_codes` | array<string> | yes |   |
| `message` | string |  | default="Store these codes safely; they are shown only once."  |

### RefreshRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `refresh_token` | string | yes |   |

### RefreshResult

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbols` | array<string> | yes |   |
| `skipped` | object<string> | yes |   |
| `predictions` | integer | yes |   |
| `signals` | integer | yes |   |
| `duration_ms` | number | yes |   |

### RegisterRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `email` | string (email) | yes |   |
| `password` | string | yes | minLen=8, maxLen=128  |
| `full_name` | string \| null |  |   |

### ReportOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `type` | string | yes |   |
| `title` | string | yes |   |
| `symbol` | string \| null | yes |   |
| `status` | string | yes |   |
| `format` | string | yes |   |
| `size_bytes` | integer \| null | yes |   |
| `params` | object<object> | yes |   |
| `error` | string \| null | yes |   |
| `created_at` | string (date-time) | yes |   |
| `completed_at` | string (date-time) \| null | yes |   |
| `download_url` | string | yes |   |

### ResearchPulse

| Field | Type | Req | Notes |
|---|---|---|---|
| `assistant_mode` | string | yes |   |
| `messages_last_hour` | integer | yes |   |
| `active_sessions_24h` | integer | yes |   |
| `tool_calls_last_hour` | integer | yes |   |
| `avg_latency_ms` | number \| null | yes |   |
| `llm_tokens_total` | integer | yes |   |
| `generated_at` | string (date-time) | yes |   |

### RiskLabel

**Enum:** `"safe"`, `"low"`, `"medium"`, `"high"`, `"critical"`

### Role

**Enum:** `"admin"`, `"user"`

### SavedReportOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `title` | string | yes |   |
| `type` | string | yes |   |
| `symbol` | string \| null | yes |   |
| `status` | string | yes |   |
| `format` | string | yes |   |
| `created_at` | string (date-time) | yes |   |
| `size_bytes` | integer \| null | yes |   |

### ScanIn

| Field | Type | Req | Notes |
|---|---|---|---|
| `chain` | string |  | default="eth"  |
| `address` | string \| null |  |   |
| `source_code` | string \| null |  |   |
| `contract_name` | string \| null |  |   |
| `compiler_version` | string \| null |  |   |

### ScanOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `user_id` | string | yes |   |
| `chain` | string | yes |   |
| `address` | string \| null |  |   |
| `contract_name` | string \| null |  |   |
| `verified` | boolean |  | default=false  |
| `compiler_version` | string \| null |  |   |
| `is_proxy` | boolean |  | default=false  |
| `implementation` | string \| null |  |   |
| `source_hash` | string \| null |  |   |
| `kind` | string |  | default="source"  |
| `findings` | array<Finding> |  |   |
| `risk_score` | integer | yes |   |
| `risk_label` | RiskLabel | yes |   |
| `stats` | object<object> |  |   |
| `metadata` | object<object> |  |   |
| `liquidity_context` | object<object> |  |   |
| `project_score_id` | string \| null |  |   |
| `duration_ms` | number |  | default=0  |
| `created_at` | string (date-time) | yes |   |

### ScoreComponent

| Field | Type | Req | Notes |
|---|---|---|---|
| `name` | string | yes |   |
| `score` | number | yes |   |
| `max` | number | yes |   |
| `detail` | string | yes |   |

### ScoreLabel

**Enum:** `"excellent"`, `"good"`, `"fair"`, `"poor"`, `"dangerous"`

### SectorHeatmapItem

| Field | Type | Req | Notes |
|---|---|---|---|
| `sector` | string | yes |   |
| `average_sentiment` | number | yes |   |
| `event_count` | integer | yes |   |
| `status` | string | yes |   |

### SentimentBadge

| Field | Type | Req | Notes |
|---|---|---|---|
| `index` | number \| null |  |  0 (extreme fear) .. 100 (extreme greed) |
| `label` | SentimentLabel \| null |  |   |
| `score` | number \| null |  |   |
| `as_of` | string (date-time) \| null |  |   |

### SentimentLabel

**Enum:** `"very_bearish"`, `"bearish"`, `"neutral"`, `"bullish"`, `"very_bullish"`

### SentimentOverviewOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `vibe_index` | integer | yes |   |
| `score` | number | yes |   |
| `label` | SentimentLabel | yes |   |
| `fear_greed_index` | integer \| null |  |   |
| `fear_greed_label` | string \| null |  |   |
| `change_24h` | number |  | default=0  |
| `sample_size` | integer |  | default=0  |
| `asset_sentiment` | object<integer> |  |   |
| `top_bullish` | array<string> |  |   |
| `top_bearish` | array<string> |  |   |
| `updated_at` | string (date-time) | yes |   |

### SentimentSnapshotOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `ts` | string (date-time) | yes |   |
| `scope` | string |  | default="global"  |
| `symbol` | string \| null |  |   |
| `score` | number | yes |   |
| `index` | integer | yes |   |
| `label` | SentimentLabel | yes |   |
| `sample_size` | integer |  | default=0  |
| `breakdown` | object<number> |  |   |

### SessionCreate

| Field | Type | Req | Notes |
|---|---|---|---|
| `title` | string \| null |  |   |
| `context` | object<object> |  |   |

### SessionDetail

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `title` | string | yes |   |
| `model` | string | yes |   |
| `message_count` | integer | yes |   |
| `last_message_at` | string (date-time) \| null | yes |   |
| `pinned` | boolean | yes |   |
| `archived` | boolean | yes |   |
| `context` | object<object> | yes |   |
| `created_at` | string (date-time) | yes |   |
| `messages` | array<MessageOut> | yes |   |

### SessionOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `title` | string | yes |   |
| `model` | string | yes |   |
| `message_count` | integer | yes |   |
| `last_message_at` | string (date-time) \| null | yes |   |
| `pinned` | boolean | yes |   |
| `archived` | boolean | yes |   |
| `context` | object<object> | yes |   |
| `created_at` | string (date-time) | yes |   |

### SessionPublic

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `created_at` | string (date-time) | yes |   |
| `expires_at` | string (date-time) | yes |   |
| `user_agent` | string \| null | yes |   |
| `ip` | string \| null | yes |   |
| `current` | boolean |  | default=false  |

### SessionUpdate

| Field | Type | Req | Notes |
|---|---|---|---|
| `title` | string \| null |  |   |
| `pinned` | boolean \| null |  |   |
| `archived` | boolean \| null |  |   |

### Severity

**Enum:** `"info"`, `"warning"`, `"critical"`

### SignalAction

**Enum:** `"BUY"`, `"SELL"`, `"STRONG_BUY"`, `"STRONG_SELL"`

### SignalOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `symbol` | string | yes |   |
| `horizon` | string | yes |   |
| `action` | SignalAction | yes |   |
| `direction` | Direction | yes |   |
| `strength` | number | yes |   |
| `confidence` | number | yes |   |
| `entry_price` | number | yes |   |
| `target_price` | number | yes |   |
| `stop_loss` | number | yes |   |
| `expected_move_pct` | number | yes |   |
| `sigma_pct` | number | yes |   |
| `rationale` | string | yes |   |
| `expires_at` | string (date-time) | yes |   |
| `active` | boolean | yes |   |
| `model` | string \| null | yes |   |
| `created_at` | string (date-time) | yes |   |

### SocialOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `platform` | string | yes |   |
| `title` | string | yes |   |
| `text` | string | yes |   |
| `url` | string | yes |   |
| `author` | string \| null | yes |   |
| `community` | string \| null | yes |   |
| `posted_at` | string (date-time) | yes |   |
| `score` | integer | yes |   |
| `comments` | integer | yes |   |
| `symbols` | array<string> | yes |   |
| `analysis` | AnalysisOut | yes |   |

### SourceStatus

**Enum:** `"connected"`, `"active"`, `"degraded"`, `"error"`, `"stopped"`, `"disabled"`

### SymbolForecastOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes |   |
| `pair` | string | yes |   |
| `price` | number \| null | yes |   |
| `horizons` | array<HorizonOut> | yes |   |
| `path` | array<PathPoint> | yes |   |
| `weights` | object<number> | yes |   |
| `volatility` | VolatilityOut \| null | yes |   |
| `signals` | array<SignalOut> | yes |   |
| `model` | ModelInfo | yes |   |
| `accuracy` | AccuracyOut | yes |   |
| `feature_snapshot` | object<number \| null> | yes |   |
| `generated_at` | string (date-time) | yes |   |

### SystemMetricsOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `host` | string | yes |   |
| `pid` | integer | yes |   |
| `cpu_percent` | number | yes |   |
| `cpu_count` | integer | yes |   |
| `load_avg` | array<number> \| null | yes |   |
| `memory` | object<object> | yes |   |
| `disk` | object<object> | yes |   |
| `process` | object<object> | yes |   |
| `event_loop_lag_ms` | number \| null | yes |   |
| `python` | string | yes |   |
| `platform` | string | yes |   |
| `sampled_at` | string (date-time) | yes |   |

### TechnicalIndicatorsOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes |   |
| `interval` | string | yes |   |
| `candle_count` | integer | yes |   |
| `indicators` | IndicatorValues | yes |   |
| `signal_summary` | string | yes |  'bullish', 'bearish', or 'neutral' |
| `reasons` | array<string> |  |   |
| `as_of` | string (date-time) | yes |   |

### TextAnalyzeIn

| Field | Type | Req | Notes |
|---|---|---|---|
| `text` | string | yes |   |
| `symbol` | string \| null |  |   |

### TextAnalyzeOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `sentiment_score` | number | yes |   |
| `sentiment_label` | SentimentLabel | yes |   |
| `confidence` | number | yes |   |
| `entities` | array<Entity> |  |   |
| `topics` | array<string> |  |   |
| `impact_sectors` | object<number> |  |   |
| `is_geopolitical` | boolean |  | default=false  |
| `regions` | array<string> |  |   |
| `region` | string \| null |  |   |
| `fingerprint` | string |  | default=""  |
| `summary` | string \| null |  |   |
| `model` | string | yes |   |

### Ticker

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes |   |
| `price` | number \| null | yes |   |
| `change_24h_pct` | number \| null | yes |   |
| `volume_24h` | number \| null | yes |   |
| `high_24h` | number \| null | yes |   |
| `low_24h` | number \| null | yes |   |
| `source` | string \| null | yes |   |
| `updated_at` | string (date-time) \| null | yes |   |

### ToggleRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `enabled` | boolean | yes |   |

### TokenPair

| Field | Type | Req | Notes |
|---|---|---|---|
| `access_token` | string | yes |   |
| `refresh_token` | string | yes |   |
| `token_type` | string |  | default="bearer"  |
| `expires_in` | integer | yes |  Access token lifetime in seconds |

### TradeMode

**Enum:** `"paper"`, `"live"`

### TradingCapabilities

| Field | Type | Req | Notes |
|---|---|---|---|
| `paper` | boolean |  | default=true  |
| `live_enabled` | boolean | yes |   |
| `kyc_required_for_live` | boolean |  | default=true  |
| `supported_exchanges` | array<string> | yes |   |
| `default_exchange` | string | yes |   |
| `quote_asset` | string | yes |   |
| `paper_starting_balance` | number | yes |   |
| `paper_fee_rate` | number | yes |   |
| `paper_slippage_bps` | number | yes |   |
| `order_types` | array<OrderType> | yes |   |

### TradingSummary

| Field | Type | Req | Notes |
|---|---|---|---|
| `open_orders` | integer | yes |   |
| `filled_today` | integer | yes |   |
| `paper_equity` | number | yes |   |
| `paper_total_return_pct` | number \| null | yes |   |
| `paper_positions` | integer | yes |   |
| `exchange_keys` | integer | yes |   |
| `live_enabled` | boolean | yes |   |
| `generated_at` | string (date-time) | yes |   |

### TrainRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `epochs` | integer |  | default=20, min=1, max=200  |
| `interval` | string |  | default="1h", pattern=^(1h)$  |

### TransferFlow

**Enum:** `"exchange_inflow"`, `"exchange_outflow"`, `"exchange_internal"`, `"wallet_to_wallet"`

### TransferRisk

**Enum:** `"low"`, `"medium"`, `"suspicious"`

### UnreadCount

| Field | Type | Req | Notes |
|---|---|---|---|
| `unread` | integer | yes |   |

### UsdtDepositAddressOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `coin` | string |  | default="USDT"  |
| `network` | string | yes |   |
| `address` | string | yes |   |
| `tag` | string \| null |  |   |
| `exchange` | string | yes |   |

### UserAdminOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `email` | string | yes |   |
| `full_name` | string \| null | yes |   |
| `role` | Role | yes |   |
| `is_active` | boolean | yes |   |
| `is_verified` | boolean | yes |   |
| `kyc_status` | KycStatus |  | default="not_submitted"  |
| `kyc_verified_at` | string (date-time) \| null |  |   |
| `mfa_enabled` | boolean | yes |   |
| `oauth_providers` | array<string> | yes |   |
| `api_keys` | integer | yes |   |
| `login_count` | integer | yes |   |
| `last_login_at` | string (date-time) \| null | yes |   |
| `created_at` | string (date-time) | yes |   |
| `locked_until` | string (date-time) \| null | yes |   |

### UserAdminUpdate

| Field | Type | Req | Notes |
|---|---|---|---|
| `role` | Role \| null |  |   |
| `is_active` | boolean \| null |  |   |
| `full_name` | string \| null |  |   |

### UserPreferences

| Field | Type | Req | Notes |
|---|---|---|---|
| `timezone` | string |  | default="UTC"  |
| `default_exchange` | string |  | default="binance"  |
| `favorite_symbols` | array<string> |  |   |
| `notifications` | NotificationPreferences |  |   |

### UserPublic

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `email` | string | yes |   |
| `full_name` | string \| null | yes |   |
| `avatar_url` | string \| null | yes |   |
| `role` | Role | yes |   |
| `is_active` | boolean | yes |   |
| `is_verified` | boolean | yes |   |
| `kyc_status` | KycStatus |  | default="not_submitted"  |
| `kyc_verified_at` | string (date-time) \| null |  |   |
| `mfa_enabled` | boolean | yes |   |
| `oauth_providers` | array<string> | yes |   |
| `preferences` | UserPreferences | yes |   |
| `created_at` | string (date-time) | yes |   |
| `last_login_at` | string (date-time) \| null | yes |   |

### UserUpdateRequest

| Field | Type | Req | Notes |
|---|---|---|---|
| `full_name` | string \| null |  |   |
| `avatar_url` | string \| null |  |   |
| `preferences` | UserPreferences \| null |  |   |

### ValidationError

| Field | Type | Req | Notes |
|---|---|---|---|
| `loc` | array<string \| integer> | yes |   |
| `msg` | string | yes |   |
| `type` | string | yes |   |
| `input` | object |  |   |
| `ctx` | object |  |   |

### VolRegime

**Enum:** `"low"`, `"normal"`, `"high"`, `"extreme"`

### VolatilityOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `symbol` | string | yes |   |
| `realized_24h_pct` | number \| null | yes |   |
| `realized_7d_pct` | number \| null | yes |   |
| `parkinson_24h_pct` | number \| null | yes |   |
| `ewma_pct` | number \| null | yes |   |
| `garch_pct` | number \| null | yes |   |
| `forecast_24h_annualised_pct` | number \| null | yes |   |
| `forecast_24h_horizon_pct` | number \| null | yes |   |
| `regime` | VolRegime | yes |   |
| `percentile` | number \| null | yes |   |
| `observations` | integer | yes |   |
| `history` | array<object<object>> | yes |   |
| `params` | object<number> | yes |   |
| `created_at` | string (date-time) | yes |   |

### Wallet

Tracked wallet or smart money entity profile.
| Field | Type | Req | Notes |
|---|---|---|---|
| `_id` | string \| null |  |   |
| `created_at` | string (date-time) |  |   |
| `updated_at` | string (date-time) \| null |  |   |
| `address` | string | yes |   |
| `chain` | string |  | default="eth"  |
| `label` | string \| null |  |   |
| `entity_type` | EntityType |  | default="unknown"  |
| `balance_usd` | number \| null |  |   |
| `smart_money_score` | integer |  | default=50, min=0, max=100  |
| `win_rate` | number \| null |  |   |
| `total_profit_usd` | number \| null |  |   |
| `total_volume_usd` | number \| null |  |   |
| `transaction_count` | integer |  | default=0  |
| `first_seen_at` | string (date-time) \| null |  |   |
| `last_seen_at` | string (date-time) \| null |  |   |
| `tags` | array<string> |  |   |
| `is_tracked` | boolean |  | default=true  |
| `is_exchange` | boolean |  | default=false  |

### WalletProfileOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `address` | string | yes |   |
| `chain` | string | yes |   |
| `label` | string \| null |  |   |
| `entity_type` | EntityType | yes |   |
| `balance_usd` | number \| null |  |   |
| `smart_money_score` | integer | yes |   |
| `win_rate` | number \| null |  |   |
| `total_profit_usd` | number \| null |  |   |
| `total_volume_usd` | number \| null |  |   |
| `transaction_count` | integer | yes |   |
| `first_seen_at` | string (date-time) \| null |  |   |
| `last_seen_at` | string (date-time) \| null |  |   |
| `tags` | array<string> |  |   |
| `is_tracked` | boolean | yes |   |
| `is_exchange` | boolean | yes |   |
| `recent_transfers` | array<WhaleTransferOut> |  |   |

### WatchedPairIn

| Field | Type | Req | Notes |
|---|---|---|---|
| `chain` | string | yes |   |
| `pair_address` | string | yes |   |
| `token_address` | string \| null |  |   |
| `base_symbol` | string \| null |  |   |
| `quote_symbol` | string \| null |  |   |
| `dex` | string \| null |  |   |
| `label` | string \| null |  |   |

### WatchedPairOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `chain` | string | yes |   |
| `pair_address` | string | yes |   |
| `token_address` | string \| null |  |   |
| `base_symbol` | string \| null |  |   |
| `quote_symbol` | string \| null |  |   |
| `dex` | string \| null |  |   |
| `label` | string \| null |  |   |
| `added_by` | string \| null |  |   |
| `auto_added` | boolean |  | default=false  |
| `active` | boolean |  | default=true  |
| `last_checked_at` | string (date-time) \| null |  |   |
| `last_liquidity_usd` | number \| null |  |   |
| `last_price_usd` | number \| null |  |   |
| `pair_created_at` | string (date-time) \| null |  |   |
| `created_at` | string (date-time) | yes |   |

### WeightsIn

| Field | Type | Req | Notes |
|---|---|---|---|
| `technical` | number | yes | min=0, max=1  |
| `whale` | number | yes | min=0, max=1  |
| `sentiment` | number | yes | min=0, max=1  |

### WeightsOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `technical` | number | yes | min=0, max=1  |
| `whale` | number | yes | min=0, max=1  |
| `sentiment` | number | yes | min=0, max=1  |
| `updated_at` | string (date-time) \| null |  |   |
| `updated_by` | string \| null |  |   |

### WhaleTransferOut

| Field | Type | Req | Notes |
|---|---|---|---|
| `id` | string | yes |   |
| `tx_hash` | string | yes |   |
| `log_index` | integer |  | default=0  |
| `chain` | string | yes |   |
| `block_number` | integer | yes |   |
| `block_time` | string (date-time) | yes |   |
| `symbol` | string | yes |   |
| `token_address` | string \| null |  |   |
| `amount` | number | yes |   |
| `amount_usd` | number \| null |  |   |
| `price_source` | string \| null |  |   |
| `price_timestamp` | string (date-time) \| null |  |   |
| `from_address` | string | yes |   |
| `to_address` | string | yes |   |
| `from_label` | string \| null |  |   |
| `to_label` | string \| null |  |   |
| `flow` | TransferFlow | yes |   |
| `risk_level` | TransferRisk | yes |   |
| `confirmation_status` | ConfirmationStatus | yes |   |
| `gas_fee_eth` | number \| null |  |   |
| `created_at` | string (date-time) | yes |   |

