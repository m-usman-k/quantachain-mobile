# QuantaChain Mobile

Flutter client of QuantaChain (AI crypto analytics and paper trading), a COMSATS University Islamabad final year project. This app is a mobile port of the QuantaChain website (`reference/quantachain-web/`, Next.js): same features, same FastAPI backend, same dark theme.

## Run

```bash
flutter pub get
flutter analyze
flutter test

# Against the FastAPI backend (deployed backend is the default):
flutter run

# Local backend instead (Android emulator → PC host):
flutter run \
  --dart-define=API_BASE_URL=http://10.0.2.2:8000 \
  --dart-define=WS_BASE_URL=ws://10.0.2.2:8000

# Physical phone on the same Wi-Fi: pass the PC's LAN IP instead.
flutter run \
  --dart-define=API_BASE_URL=http://192.168.1.20:8000 \
  --dart-define=WS_BASE_URL=ws://192.168.1.20:8000

# Mock backend for demos/UI tests:
flutter run --dart-define=USE_MOCK=true

flutter build apk --release      # Android APK (com.quantachain.mobile)
```

## Test

```bash
flutter test                          # unit, widget and golden tests (test/)
flutter test integration_test -d <id>  # end-to-end tests on a device (integration_test/)
```

See `integration_test/README.md` for details.

Platforms: Android (minSdk 23, applicationId `com.quantachain.mobile`) and iOS 15+ (deferred). Portrait only. Release APK signing optionally reads `android/key.properties` and falls back to debug signing when absent.

## Configuration (`--dart-define`)

| Key | Default | Purpose |
|---|---|---|
| `API_BASE_URL` | `https://16.16.208.80.nip.io` | FastAPI host (the app appends `/api/v1`) |
| `WS_BASE_URL` | `wss://16.16.208.80.nip.io` | WebSocket host |
| `USE_MOCK` | `false` | Use the deterministic mock gateway |
| `STALE_MARKET_SECONDS` | `10` | Market feed considered stale after this |
| `STALE_QUOTE_SECONDS` | `5` | Paper orders blocked when the quote is older |
| `APP_MIN_VERSION` | `0.1.0` | Minimum supported version reported by the backend |
| `ENABLE_REMOTE_PUSH` | `false` | Reserved; background push needs backend support |

All network code (backend REST/WS, Binance public market data) lives in `lib/core/backend/backend_gateway.dart`.

## Mock mode

`--dart-define=USE_MOCK=true` swaps in `MockBackendGateway` with deterministic demo data (markets, portfolio, orders, research chat, notifications, fraud alerts). No external service is required; Binance stream methods emit canned data.

## Project docs

- `reference/quantachain-web/`: read-only clone of the website (gitignored)
- `docs/WEB_PARITY_MAP.md`: website feature → Flutter screen mapping and verification status
- `docs/BACKEND_CONTRACT.md`: endpoints the app uses
- `docs/BACKEND_API_REFERENCE.md`: full live FastAPI reference (generated)
- `docs/BACKEND_CHANGES_NEEDED.md`: mobile OAuth redirect, push, metric naming, WS docs
- `docs/DEV_LOG.md`: append-only work log
- `CHANGELOG.md`: release notes

## Rules

- All external communication lives in `lib/core/backend/backend_gateway.dart`.
- Money and quantities use `Decimal`, never `double`.
- Colours come from `context.colors` (`lib/core/theme/`); no raw hex in widgets.
- Paper trading is simulated: never present predictions or signals as advice, and never auto-resubmit an order with an unknown status.
