# Progress

## Charts parity with the website (2026-12-12)

**Status: done** (with one upstream workaround noted below).

### Packages

| Package | Version | License | Role |
|---|---|---|---|
| `swm_chart` | 0.20.0 | Apache-2.0 | Candlestick + volume + indicator overlays (Dart port of TradingView Lightweight Charts) |
| `fl_chart` | 1.3.2 | MIT | Line/area charts (forecast, research, sentiment, equity) |

`drafter_finance` was evaluated as the fallback and rejected: it renders static
candlesticks with indicators but has no pan/pinch zoom, no series API (line
dashed / histogram on its own scale), no controller that reports the crosshair
candle, and no incremental last-bar update.

### Charts migrated

| Screen | Old widget | New widget |
|---|---|---|
| Markets (asset detail) | `CandleChartWidget` | `CandleChart` (`swm_chart`) |
| Trade | `CandleChartWidget` | `CandleChart` (`swm_chart`) |
| Trade equity | `MultiLineChart` | `AppLineChart` (`fl_chart`, right axis) |
| Forecasts trajectory | `MultiLineChart` | `AppLineChart` + band + cutoff |
| Research multi-metric | `MultiLineChart` | `AppLineChart` (price left / sentiment right) |
| Sentiment history | `MultiLineChart` | `AppLineChart` (0–100) |
| Home hero | `SparklineChart` | `Sparkline` (`CustomPainter`) |
| On-chain cluster | `_ClusterPainter` | `ClusterGraph` (`CustomPainter`, tap tooltip) |

### Verification

- `flutter analyze`: 0 issues.
- `flutter test`: 107/107 (includes `indicators_test.dart`, chart widget tests
  for OHLC read-out, default indicator chips, crosshair drag, forecast band and
  cutoff, light/dark rendering, and 14 chart goldens).
- `flutter build apk --debug`: built.
- Goldens saved under `docs/screenshots/charts/` (light and dark). The connected
  Android device ran out of session before screenshots could be captured from
  it, so the golden renders are the available visual evidence.

## Found, not fixed

- `swm_chart` 0.20.0–0.22.0 creates its kinetic `Ticker` lazily inside
  `dispose()`, which asserts because the element is already deactivated. The
  package is vendored at `third_party/swm_chart` with a local one-line
  workaround (`Ticker? _kineticTickerOrNull`); the upstream bug itself is not
  fixed here.
- The website requests `GET /research/charts/{symbol}?metrics=price,sentiment,whale`
  but the backend rejects `whale` (supported: `whale_volume`). The app requests
  `whale_volume`; the website/backend disagreement is recorded in
  `docs/BACKEND_CHANGES_NEEDED.md`.
- The pre-existing `CandleChartWidget`/`MultiLineChart`/`SparklineChart` code in
  `lib/core/widgets/charts.dart` is now unused by the screens. It was left in
  place because the charts prompt's scope lock forbids unrelated cleanup.
