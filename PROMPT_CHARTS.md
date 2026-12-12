# QuantaChain Mobile: Charts Prompt for OpenCode

> **How to use**
> 1. Save this file in the Flutter project as `docs/PROMPT_CHARTS.md`.
> 2. Commit or back up your current work first, so you can compare and undo: `git add -A && git commit -m "before charts"` (you run this, not the agent).
> 3. Run `opencode` in the project folder, start a new session (`/new`), use the **Build** agent, and send:
>    `Read AGENTS.md, docs/PROGRESS.md and docs/PROMPT_CHARTS.md. Do this charts task only, following it exactly.`

---

## 0. Goal

Replace or fix every chart in the app so it looks and behaves like the matching chart on the website (`reference/quantachain-web/`), using these libraries:

| Website chart | Website library | Flutter library to use |
|---|---|---|
| Candlestick chart (Markets / Asset details, Trade) | lightweight-charts (TradingView) | **`swm_chart`** (Dart port of Lightweight Charts). Fallback: **`drafter_finance`** |
| Forecast volatility / trajectory area chart | Recharts `AreaChart` | **`fl_chart`** `LineChart` |
| Research multi-metric chart (price + sentiment) | Recharts `LineChart`, 2 Y-axes | **`fl_chart`** `LineChart` |
| Sentiment history chart | Recharts `LineChart` | **`fl_chart`** `LineChart` |
| Trading equity history chart | Recharts `LineChart` | **`fl_chart`** `LineChart` |
| Home hero sparkline | hand-written SVG | **`CustomPainter`** (no package) |
| On-chain wallet cluster graph | hand-written SVG | **`CustomPainter`** (no package) |

---

## 1. SCOPE LOCK (most important rule)

**Change only what this prompt asks for. Do not change anything else.**

1. **Files you may change or create:**
   - `pubspec.yaml`: only to add `swm_chart` (or `drafter_finance`) and `fl_chart`, and to remove a chart package that no file uses any more after this task. No other dependency changes, no version bumps of other packages.
   - New files under `lib/core/widgets/charts/` (shared chart widgets and chart theme helper).
   - New file `lib/features/markets/domain/indicators.dart` (EMA, SMA, Bollinger).
   - In screen files: **only the lines that build a chart** and the lines that pass data into it. The screens are Asset details, Trade, Home, Forecasts, Research, Sentiment, Portfolio / equity history, and On-chain.
   - Tests for the charts under `test/`, golden files for the charts, and screenshots under `docs/screenshots/charts/`.
   - `docs/DEV_LOG.md`, `CHANGELOG.md`, `docs/PROGRESS.md`, `docs/WEB_PARITY_MAP.md` (chart rows only).
2. **Do not change:** theme tokens (light or dark), fonts, routing, navigation, the backend gateway, endpoints, DTOs, repositories, providers that are not chart providers, auth, the order book, settings, notifications, app icon, splash, Android or iOS config, lint rules, or any screen layout outside the chart card itself.
3. **Do not** rename, move, reformat or "clean up" code that this task does not need. Run `dart format` only on files you changed: `dart format <file> <file> ...`, not `dart format .`.
4. **Do not** fix unrelated bugs or warnings you notice. Write them under "Found, not fixed" in `docs/PROGRESS.md`.
5. If a chart needs data that the screen does not provide yet, do not change the repository or gateway. Show the existing empty state and write it under "Found, not fixed".
6. **At the start**, run `git status` and save the output in `DEV_LOG.md`. **At the end**, run `git diff --stat` and `git status`. Check every changed file against rule 1. If any file outside rule 1 changed, revert that file with `git checkout -- <file>` and say so in the report.
7. Do not `git commit` or `git push`.

---

## 2. Before writing code

1. Read these website files:
   - `src/components/charts/CandlestickChart.tsx` (candlestick, indicators, OHLC read-out, live updates, theme colours)
   - `src/app/markets/page.tsx` (interval chips 1m 5m 15m 1h 4h 1d, candle loading, gap count)
   - `src/app/trading/page.tsx` (candlestick usage, equity chart)
   - `src/app/forecasts/page.tsx`, `src/app/research/page.tsx`, `src/app/sentiment/page.tsx` (Recharts charts)
   - `src/app/page.tsx` (sparkline, `buildSparkGeometry`)
   - `src/app/onchain/page.tsx` (cluster graph SVG and table)
   - `src/lib/format.ts` (`formatCurrency`, `formatCompact`, `formatUsdCompact`)
2. Find every chart in the app now: `grep -rn "fl_chart\|CustomPainter\|candlestick\|Candle\|LineChart\|interactive_chart\|candlesticks" lib/`. List them in `DEV_LOG.md` with the screen and file.
3. Check `swm_chart` on pub.dev (or in the pub cache after `flutter pub add swm_chart`):
   - License must be permissive (MIT, BSD or Apache). Write the license in `DEV_LOG.md`.
   - It must build with the project's Flutter and Dart versions.
   - It must support: candlestick series, histogram series on its own scale (volume), line series (normal and dashed), pan, pinch zoom, crosshair, a callback or controller that reports the candle under the crosshair, updating the last bar without reloading all data, and changing colours at runtime.
   - If any of these fail, remove it and use `drafter_finance` with the same checks. If both fail, stop and tell me. Do not write your own candlestick engine without asking.

---

## 3. Shared chart theme

Create `lib/core/widgets/charts/chart_theme.dart` with a `ChartColors.of(context)` helper. **Every chart reads its colours from it. No hex colour inside any chart widget**, except the indicator line colours listed in §4.4.

| Chart colour | Source |
|---|---|
| Background | transparent (the card surface shows through) |
| Axis text | `colors.textMuted`, Azeret Mono 11 px |
| Grid lines | `colors.gridLine` (dashed 3-3 on fl_chart charts, like the web `strokeDasharray="3 3"`) |
| Axis border | `colors.border` |
| Up / positive | `colors.positive` |
| Down / negative | `colors.negative` |
| Main line | `colors.primary` |
| Second line / info | `colors.info` |
| Warning (cutoff line) | `colors.warning` |
| Tooltip background | `colors.surfaceAlt` (elevated), 1 px `colors.borderStrong`, radius 8, text 12 px |
| Crosshair | `colors.textMuted` at 60%, dashed |

The light theme uses the app's existing light tokens. Do not change any token value. **When the theme changes, every chart must update right away** (the candlestick chart keeps its loaded candles and zoom position).

---

## 4. Candlestick chart (`lib/core/widgets/charts/candle_chart.dart`)

One reusable widget, used by Asset details and Trade. Remove the old candlestick implementation from those two screens only.

### 4.1 Inputs
`candles` (history), `liveCandle` (stream from the Binance kline socket the screen already has), `interval`, `height` (Asset details 380, Trade 320).

### 4.2 Series
- Candles: up colour `positive`, down colour `negative`, no border, wicks in the same colours.
- Volume: histogram on its own price scale, bottom 18% of the chart (`scaleMargins top 0.82, bottom 0`), bar colour = up or down colour at 28% opacity.
- Load: sort by time and remove duplicate timestamps (as the web does), then fit all content.
- Live: update the last bar (same time) or append a new bar (later time) on each tick. Ignore ticks older than the last bar. Throttle to 250 ms. Do not reload the full data on a tick.

### 4.3 OHLC read-out (above the chart)
`O <open>   H <high>   L <low>   C <close>   Vol <volume>`
- Azeret Mono 11 px, tabular figures, wraps on small screens.
- Labels `textMuted`. O/H/L/C values in `positive` if close ≥ open, else `negative`. Vol value in `textPrimary`.
- Prices with `formatCurrency` rules (commas, 2 decimals, more decimals under $1). Volume with `formatCompact`.
- Shows the **candle under the crosshair** while the crosshair is visible. Otherwise shows the **latest live candle** and updates on every tick.

### 4.4 Indicator toggles (next to or under the read-out)
Pill chips: `EMA 9`, `EMA 21`, `SMA 50`, `BOLL`. **EMA 9 and EMA 21 are on by default.** Active chip: 15% tint fill, 40% tint border, coloured text. Inactive: `border` outline, `textMuted` text.

| Indicator | Colour | Style |
|---|---|---|
| EMA 9 | `#6EE7B7` | solid, 1 px |
| EMA 21 | `#F59E0B` | solid, 1 px |
| SMA 50 | `#38BDF8` | solid, 1 px |
| Bollinger (20, 2) upper and lower | dark `rgba(110,231,183,.45)`, light `rgba(5,150,105,.45)` | dashed, 1 px |

Indicator lines show no price line and no last-value label. Port `computeEma`, `computeSma` and `computeBollinger` from `CandlestickChart.tsx` into `lib/features/markets/domain/indicators.dart` (pure Dart, no Flutter imports). Recalculate on every live tick.

### 4.5 Interaction (mobile version of the web behaviour)
| Web | Mobile |
|---|---|
| Drag to scroll in time | One-finger horizontal drag scrolls, with momentum |
| Mouse wheel zoom | Pinch to zoom |
| Hover crosshair | Long-press, then drag: crosshair with price label on the right axis and time label on the bottom axis. Lift finger: crosshair hides. |
| Hover updates OHLC | Crosshair updates the OHLC read-out |
| Fit on load | Double-tap resets the zoom to fit all candles |

- Vertical drags must still scroll the page. Horizontal drags and pinch go to the chart.
- Price axis labels formatted with commas. The last time label must not be clipped at the right edge.
- Keep the package's auto-scale / log buttons only if they do not cover the volume bars.

### 4.6 States
Empty candles: the existing empty state "No candles loaded for this interval" with Retry. Candle gaps: keep the screen's existing gap badge if it has one.

---

## 5. fl_chart charts

Make one shared base widget, `lib/core/widgets/charts/app_line_chart.dart` (grid, axes, tooltip style, theme colours), and use it for all four charts.

Common rules:
- No dots on the lines. Line width 2. Curved lines (`isCurved: true`, `preventCurveOverShooting: true`) to match Recharts `type="monotone"`.
- **Tooltip on touch:** tap or drag on the chart shows a vertical indicator line and a tooltip with the time and the value(s), formatted as on the web. The tooltip hides when the finger lifts.
- No zoom or pan (the web charts have none).
- Animate data changes over 250 ms.
- Axis text Azeret Mono 11 px, `textMuted`. Show 4 to 5 labels per axis, so they never overlap on a 360 px wide screen.
- Each chart has a `Semantics` label with a spoken summary (for example "Sentiment index, last 72 hours, now 63, range 41 to 71").

### 5.1 Forecasts: volatility / trajectory chart
- X: time, label `HH:mm`. Y: price, label `$` with commas, auto range.
- **Band:** an upper line and a lower line, both invisible, with the area between them filled `info` at 14%. Use `betweenBarsData`. This replaces the web trick of masking the lower area.
- **Forecast line:** the `point` series, dashed 5-5, `info` colour, width 2.
- **Cutoff line:** a vertical dashed (4-4) `warning` line at the first point, with the label "Cutoff" in `warning`, 11 px (`extraLinesData`).
- Tooltip: time, upper, point and lower values.

### 5.2 Research: multi-metric chart (two Y-axes)
- Price line in `primary` (left axis, `$` with commas). Sentiment line in `info` (right axis).
- fl_chart has one value scale, so **map the sentiment values into the price range** for drawing, and label the right axis with the **real** sentiment values (inverse mapping in `rightTitles`). The tooltip shows the real values of both.
- X label `MM-DD HH:mm`.
- Small legend under the chart: coloured dot + "Price", coloured dot + "Sentiment".

### 5.3 Sentiment: history chart
- One line, `primary`. Y fixed **0 to 100**. X time labels as on the web page. Tooltip: time and index value.

### 5.4 Trading: equity history chart
- One line, `positive` (`accentText`). Y auto range with labels on the **right** side (like the web `orientation="right"`), `$` with commas. X label `MM-DD HH:mm`. Tooltip: time and equity.
- Empty: "No equity history yet".

---

## 6. CustomPainter charts

### 6.1 Home hero sparkline (`lib/core/widgets/charts/sparkline.dart`)
- Port `buildSparkGeometry` from `src/app/page.tsx`.
- A container with rail background, 1 px `border`, radius 16, padding 12, chart height 112.
- Line: `primary`, width 2.2, round joins and caps.
- Fill under the line: vertical gradient `primary` 28% at the top to 0% at the bottom.
- Last point: a filled circle, radius 4, `accentText`.
- Repaint only when the values change (`shouldRepaint` compares the lists).
- No data yet: the text "Loading live 15m curve…" (Azeret Mono 12, `textMuted`).
- No interaction (the web has none).

### 6.2 On-chain cluster graph (`lib/core/widgets/charts/cluster_graph.dart`)
- Port the SVG from `src/app/onchain/page.tsx`: a centre node (radius 24, `primary` at 25% fill, 2 px `primary` stroke, short address text) and up to 6 nodes on an ellipse around it (radius 14, `surface` fill, 1.5 px `info` stroke, label under the node, or "Unknown identity" if there is no label), with lines from the centre in `borderStrong`.
- Scale the 600 × 220 layout to the card width and keep the aspect ratio.
- Background `surfaceAlt`, 1 px `border`, radius 8.
- Keep the table under it, exactly as the screen has it now.
- Mobile addition: tapping a node shows a small tooltip with its full label and short address. This is the only behaviour change allowed here.
- `Semantics` label: "Observed wallet transfer graph, N connected wallets".

---

## 7. Performance

- Charts rebuild only when their data or the theme changes. Wrap each chart in a `RepaintBoundary`.
- Live ticks update the candlestick through its controller or update API, not by rebuilding the widget tree.
- Recompute indicators only for the changed tail when possible. A full recompute on 200 candles is fine.
- Stop live updates when the screen is not visible (the screen already owns the socket. Do not change how the socket is opened).

---

## 8. Tests

- `test/features/markets/indicators_test.dart`: EMA 9, EMA 21, SMA 50 and Bollinger (20, 2) against hand-calculated values for a fixed 60-candle list, including "fewer candles than the period gives an empty list".
- Widget test: the OHLC read-out shows the latest candle, and shows a given candle when the crosshair callback fires.
- Widget test: the EMA 9 / EMA 21 chips are on by default, and toggling them adds or removes the series.
- Widget test: each fl_chart chart and both painters render in light and dark without exceptions, and use colours from `AppColors`.
- Widget test: the forecast chart has a cutoff line and a band.
- Golden tests (light and dark): candlestick, forecast chart, research chart, sparkline, cluster graph.

---

## 9. Finish

1. `flutter pub get`
2. `dart format <only the files you changed>`
3. `flutter analyze` must show 0 issues
4. `flutter test` must pass
5. `flutter build apk --debug`
6. If an emulator is running: screenshots with `adb exec-out screencap -p` into `docs/screenshots/charts/`, light and dark: Asset details (normal, and while long-pressing a candle), Trade, Forecasts, Research, Sentiment, Portfolio equity, Home, On-chain cluster.
7. `git diff --stat` and `git status`, checked against the §1 scope lock. Revert anything outside it.
8. Update `DEV_LOG.md`, `CHANGELOG.md` (under `### Changed`: "Charts now match the website: ..."), `PROGRESS.md` and the chart rows of `WEB_PARITY_MAP.md`.
9. Print a report: the packages added (with versions and licenses), the packages removed, every file changed (with one line each on why), the test results, the screenshots saved, anything under "Found, not fixed", and confirmation that no file outside the scope lock changed.
