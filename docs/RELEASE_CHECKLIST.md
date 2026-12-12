# QuantaChain Mobile — Release Checklist (`v1.0.0+10`)

Pre-release verification, Android signing, on-device performance smoke testing, and Phase 8 live UAT sign-off steps for **QuantaChain Mobile** (`com.quantachain.mobile`).

> **Current Status for `1.0.0+10`:** Host-automated hardening, unit/widget/flow tests, 66 dark/light goldens, and headless smoke tests target host release readiness. **Phase 8 live Supabase, FCM push, and physical Android device UAT remain pending** live Supabase credentials and physical hardware (see `.gsd/phases/8/HUMAN-UAT.md` and `docs/SUPABASE_SETUP.md`).

---

## 1. Automated Host Gates (Must Pass Before Tagging `v1.0.0`)

Run each check cleanly from the repository root before packaging or tagging:

### 1.1 Version & Package Parity Checks
- [ ] Confirm `pubspec.yaml` specifies `version: 1.0.0+10`.
- [ ] Confirm `BackendConfig.currentAppVersion` in `lib/core/backend/backend_gateway.dart` is `'1.0.0'` (and `kAppVersion` in `lib/core/notifications/notifications_coordinator.dart` defaults to `BackendConfig.currentAppVersion`).
- [ ] Confirm root `VERSION` remains `1.6.0` (**GSD framework version — do NOT overwrite**).
- [ ] Confirm Android `namespace` and `applicationId` in `android/app/build.gradle.kts` (and `package` in `android/app/src/main/kotlin/com/quantachain/mobile/MainActivity.kt`) are `com.quantachain.mobile`.

### 1.2 Format, Static Analysis & Full Test Suite
Run one command at a time:

```bash
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test
flutter test -d flutter-tester integration_test/app_release_smoke_test.dart
flutter build apk --release
```

What these verify:
- [ ] **`dart format`**: Zero unformatted Dart files across `lib/`, `test/`, and `integration_test/`.
- [ ] **`flutter analyze`**: Zero warnings, lint errors, or strict-type issues.
- [ ] **`flutter test`** *(without `--update-goldens`)*:
  - All unit, widget, controller, and end-to-end flow tests pass.
  - Architecture & security invariants pass:
    - `test/core/single_backend_file_test.dart` (Single-File Backend Rule)
    - `test/core/theme_tokens_rule_test.dart` (Theme Token Rule — zero raw `Color(0x...)` or `Colors.*` outside `lib/core/theme/`)
    - `test/core/redactor_test.dart` (emails, `%40`-encoded `otpauth://` URIs, JWTs, bearer/API keys, `access_token`, `refresh_token`, `otp`, `x-webhook-secret`, EVM & BTC addresses)
    - `test/features/auth/auth_unit_test.dart` (`kDebugMode` / `allowDebugRoutes: false` blocks `/debug/notifications`, `/debug/gallery`, `/debug/backend`, `/debug/sample-home`)
  - Lifecycle & performance invariants pass:
    - `test/core/lifecycle_disposal_test.dart` (zero leaked timers, stream subscriptions, or `WidgetsBindingObserver` registrations across controller disposal and repeated full-app mount/sign-out cycles)
    - `test/core/performance_budget_test.dart` (`LivePricesNotifier` 250 ms burst coalescing, per-symbol rebuild isolation on `MarketsScreen`, warm frame-build budgets)
  - All **66 dark & light goldens** in `test/goldens/goldens/` match pixel-for-pixel across `design_system_golden_test.dart`, `auth_golden_test.dart`, `core_tabs_golden_test.dart`, `trading_golden_test.dart`, `intelligence_golden_test.dart`, and `settings_golden_test.dart`.
- [ ] **Unified release smoke test**: `integration_test/app_release_smoke_test.dart` passes headlessly (`flutter test -d flutter-tester integration_test/app_release_smoke_test.dart`) covering Auth → Core Tabs → Trading timeout (`Execution status unknown`) → Intelligence → Settings (`1.0.0`) → Sign out.
- [ ] **Release APK build**: `flutter build apk --release` produces `build/app/outputs/flutter-apk/app-release.apk` cleanly for `com.quantachain.mobile`.

---

## 2. Android Keystore Release Signing (`com.quantachain.mobile`)

`android/app/build.gradle.kts` reads `android/key.properties` if present and builds with `signingConfigs.release`. If `android/key.properties` is absent, local builds fall back to `signingConfigs.debug` so CI and contributors can still compile a release APK. **Never commit keystores or `key.properties`.**

### 2.1 Generate Upload Keystore (Outside Git Repo)
**PowerShell:**
```powershell
keytool -genkey -v -keystore "$HOME\quantachain-upload-keystore.jks" -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```
**Bash:**
```bash
keytool -genkey -v -keystore ~/quantachain-upload-keystore.jks -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

### 2.2 Create `android/key.properties`
Create `android/key.properties` locally (note: `storeFile` in `android/app/build.gradle.kts` resolves relative to `android/app/`, or use an absolute path):

```properties
storePassword=<your-store-password>
keyPassword=<your-key-password>
keyAlias=upload
storeFile=/absolute/path/to/quantachain-upload-keystore.jks
```

### 2.3 Verify Ignore Rules & Signed Release Build
- [ ] Confirm `.gitignore` excludes `key.properties`, `*.jks`, `*.keystore`, `.env`, `google-services.json`, and `GoogleService-Info.plist`.
- [ ] Confirm `android/.gitignore` excludes `key.properties`, `**/*.keystore`, and `**/*.jks`.
- [ ] Run `flutter build apk --release` (or `flutter build appbundle --release` for Play Store) with `android/key.properties` present.
- [ ] Verify APK signature (if Android SDK `apksigner` is installed):
  ```bash
  apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
  ```

---

## 3. On-Device Performance & Smoke Verification (`--profile` & `--release`)

Execute on a physical Android device (`minSdk 23+`, portrait orientation) with USB debugging enabled:

### 3.1 Profile Mode 60 fps Frame-Budget Check (`<= 16.67 ms`/frame)
```bash
flutter run --profile -d <device-id>
```
Open Flutter DevTools Performance view (or toggle Performance Overlay) and verify smooth 60 fps (`<= 16.67 ms` UI + raster frame time, zero sustained jank spikes) while scrolling under live/mock price ticks:
- [ ] **Home** (`HomeScreen`): top movers, live feed summary, market overview cards.
- [ ] **Markets** (`MarketsScreen`): rapid search input (300 ms debounce) and scrolling through asset rows while ticks update.
- [ ] **Asset Details** (`AssetDetailsScreen`): interactive chart & risk/forecast summary transitions.
- [ ] **Portfolio** (`PortfolioScreen`): holdings, allocation chart, open/history order links.
- [ ] **Settings** (`SettingsScreen`): scrolling down to Diagnostics card, theme mode toggle (`Dark` / `Light` / `System`).

### 3.2 End-to-End Device Smoke & Release Guard Verification
Run the unified integration suite on device and inspect the installed release APK:
```bash
flutter test -d <device-id> integration_test/app_release_smoke_test.dart
flutter test -d <device-id> integration_test/auth_flow_test.dart
flutter test -d <device-id> integration_test/trading_flow_test.dart
adb install -r build/app/outputs/flutter-apk/app-release.apk
```
Verify manually on the installed release/profile build:
- [ ] Package ID on device is `com.quantachain.mobile` (`adb shell pm list packages com.quantachain.mobile`).
- [ ] Cold-start splash loads with matching theme (dark/light) and no color flash.
- [ ] Sign in (`demo@quantachain.app` / `Demo1234!`, MFA `123456`) → verify `DemoBadge` and `1.0.0` in Settings.
- [ ] Trade → Review Order → Order Status flow completes cleanly (and in debug build only, verify `MockScenario.orderTimeout` yields `Execution status unknown` with no auto-resubmit).
- [ ] Settings → **Share diagnostics** exports a redacted log summary (no raw JWTs, passwords, emails, or full wallet addresses).
- [ ] Settings → **Sign out** clears session state and returns cleanly to `SignInScreen`.
- [ ] **Release-only security check:** `/debug/notifications`, `/debug/gallery`, `/debug/backend`, and `/debug/sample-home` routes plus Settings debug tools/scenario switcher are hidden and unreachable (`kDebugMode == false`).

---

## 4. Phase 8 Live Supabase & Push UAT Sign-Off (Pending Live Infrastructure)

> **Important:** Live Supabase Realtime, Edge Function push dispatch, and physical Android deep-link/FCM verification are **not** yet executed in `1.0.0+10` and remain pending live project credentials and an Android device.

Complete these steps when live Supabase and physical hardware are ready:

### 4.1 Provision Supabase & FastAPI Realtime Token (`docs/SUPABASE_SETUP.md` §1–6)
- [ ] `supabase link --project-ref <project-ref>`
- [ ] `supabase db push` (applies `supabase/migrations/0001_notifications.sql` and `supabase/migrations/0002_notifications_read_at_only.sql`)
- [ ] Confirm tables `notifications`, `push_devices`, `notification_preferences` have RLS enabled and `supabase_realtime` includes `notifications`.
- [ ] `supabase functions deploy send-push` (`supabase/functions/send-push/index.ts`)
- [ ] Set `WEBHOOK_SECRET` (plus `FCM_PROJECT_ID` / `FCM_ACCESS_TOKEN` when enabling Firebase) via `supabase secrets set`.
- [ ] Configure Database Webhook on `public.notifications` (`INSERT` → `send-push` with `x-webhook-secret`).
- [ ] Configure FastAPI `POST /api/v1/auth/realtime-token` to sign HS256 JWTs using the Supabase JWT secret (`sub`, `role=authenticated`, `aud=authenticated`, `exp`).

### 4.2 Execute Physical-Device UAT (`.gsd/phases/8/HUMAN-UAT.md`)
- [ ] Run app against live backend/Supabase (`--dart-define=USE_MOCK=false`, `API_BASE_URL`, `WS_BASE_URL`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`).
- [ ] Verify cold-start & warm deep links on Android:
  ```bash
  adb shell am force-stop com.quantachain.mobile
  adb shell am start -W -a android.intent.action.VIEW -d "quantachain://alerts/alert-critical-demo"
  ```
- [ ] Verify all 5 UAT checks in `.gsd/phases/8/HUMAN-UAT.md` (Supabase setup, cold/warm deep links, live Realtime banner/inbox + offline reconnect backfill, mock-mode debug notification routing, and optional Firebase FCM setup with `android/app/google-services.json` when D-01 is activated).
- [ ] Update `.gsd/phases/8/HUMAN-UAT.md` results from `[pending]` once executed on device.

---

## 5. Manual Git Review & Tagging (`No Commit Rule`)

Before committing and tagging `v1.0.0`:
- [ ] Run `git status` and review `git diff` to verify all changes match `1.0.0+10` scope.
- [ ] Confirm **zero secrets** or local build configs are staged (`android/key.properties`, `*.jks`, `*.keystore`, `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`, `.env`).
- [ ] Confirm root `VERSION` (`1.6.0`) was not modified.
- [ ] Commit manually and create the release tag:
  ```bash
  git tag -a v1.0.0 -m "QuantaChain Mobile v1.0.0+10"
  ```
