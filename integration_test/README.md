# Integration tests

End-to-end tests that run the real Flutter app on a real device or emulator
(gestures, rendering, plugins), unlike `test/`, which runs on the host.

`app_test.dart` contains:

| Test | Backend | Needs network |
|---|---|---|
| sign in → home → all five tabs | Deterministic mock gateway | No |
| home live values + hero pair switch | Deterministic mock gateway | No |
| live backend answers public market endpoints | Deployed FastAPI backend (or `API_BASE_URL`) | Yes - opt-in |

## Run

List devices first:

```bash
flutter devices
```

Then (replace `<device>` with an id from that list, e.g. `23117RA68G`):

```bash
# Deterministic suite (mock backend)
flutter test integration_test/app_test.dart -d <device>

# Include the real-network test against the deployed backend
flutter test integration_test/app_test.dart -d <device> \
  --dart-define=LIVE_BACKEND=true

# Point the live test at a local backend instead
flutter test integration_test/app_test.dart -d <device> \
  --dart-define=LIVE_BACKEND=true \
  --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

Notes:

- The mock tests override `backendGatewayProvider` with `MockBackendGateway`,
  so results are deterministic and no server is required.
- The live test hits only public endpoints (`/market/overview`,
  `/market/assets`, Binance tickers); no credentials are needed.
- The first run builds a test APK, so it takes a few minutes; later runs reuse
  the Gradle cache.
- On MIUI/Xiaomi phones, enable "Install via USB" in Developer options and
  approve the install prompt, or the test APK install is rejected with
  `INSTALL_FAILED_USER_RESTRICTED`.
