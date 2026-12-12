import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/charts/app_line_chart.dart';
import '../../../core/widgets/widgets.dart';

class SentimentScreen extends ConsumerStatefulWidget {
  const SentimentScreen({super.key});

  @override
  ConsumerState<SentimentScreen> createState() => _SentimentScreenState();
}

class _SentimentScreenState extends ConsumerState<SentimentScreen> {
  final _textInput = TextEditingController();
  final _sourceFilter = TextEditingController();

  String _symbol = 'BTC';
  SentimentOverviewOut? _overview;
  List<SentimentSnapshotOut> _history = [];
  GeoHeatmapOut? _heatmap;
  List<GeoEventOut> _events = [];
  CorrelationOut? _correlation;
  List<NewsOut> _news = [];
  List<SocialOut> _social = [];
  TextAnalyzeOut? _textResult;
  bool _loading = true;
  Failure? _error;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _textInput.dispose();
    _sourceFilter.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final gateway = _gateway;
    final overview = await gateway.getSentimentOverview();
    final history = await gateway.getSentimentHistory(
      symbol: _symbol,
      limit: 48,
    );
    final heatmap = await gateway.getSentimentHeatmap();
    final events = await gateway.getSentimentEvents(limit: 10);
    final correlation = await gateway.getSentimentCorrelation(_symbol);
    final news = await gateway.getMarketNews(symbol: _symbol, limit: 15);
    final social = await gateway.getMarketSocial(symbol: _symbol, limit: 10);

    if (!mounted) return;
    setState(() {
      _overview = overview.valueOrNull;
      _history = history.valueOrNull ?? [];
      _heatmap = heatmap.valueOrNull;
      _events = events.valueOrNull?.items ?? [];
      _correlation = correlation.valueOrNull;
      _news = news.valueOrNull?.items ?? [];
      _social = social.valueOrNull?.items ?? [];
      _loading = false;
      _error = overview.errorOrNull;
    });
  }

  Future<void> _analyze() async {
    final text = _textInput.text.trim();
    if (text.isEmpty) return;
    final result = await _gateway.analyzeText(text, symbol: _symbol);
    if (!mounted) return;
    setState(() => _textResult = result.valueOrNull);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final filter = _sourceFilter.text.toLowerCase();
    final filteredNews = _news
        .where(
          (n) =>
              filter.isEmpty ||
              n.sourceName.toLowerCase().contains(filter) ||
              n.title.toLowerCase().contains(filter),
        )
        .toList();

    return AppScaffold(
      title: 'News & Sentiment',
      subtitle: 'Vibe index, geopolitical events and evidence',
      titleLeading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: Icon(Icons.arrow_back, color: c.textPrimary),
      ),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final s in const ['BTC', 'ETH'])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: MiniPill(
                    label: s,
                    selected: _symbol == s,
                    onTap: () {
                      setState(() => _symbol = s);
                      _load();
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Observed time-series association; not proven causal price effect',
            style: AppText.captionSmall.copyWith(color: c.textMuted),
          ),
          const SizedBox(height: 12),
          if (_loading) ...[
            const DataStateView(
              state: DataStateKind.loading,
              title: 'Loading sentiment snapshots…',
            ),
            const SizedBox(height: 12),
          ],
          if (!_loading && _error != null)
            DataStateView(
              state: _error is NetworkFailure
                  ? DataStateKind.disconnected
                  : DataStateKind.failed,
              message: _error!.message,
              onRetry: _load,
            ),
          if (!_loading && _error == null) ...[
            AppCard(
              title: 'Market Vibe Index',
              subtitle: '0 (Extreme Fear) – 100 (Extreme Greed)',
              child: _overview == null
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No News / Snapshot unavailable',
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              _overview!.vibeIndex.toString(),
                              style: AppText.heroNumber.copyWith(
                                fontSize: 30,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            AppBadge(_overview!.label, tone: AppBadgeTone.info),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Sample size: ${_overview!.sampleSize} · '
                          'Updated ${formatUtcDate(_overview!.updatedAt)}',
                          style: AppText.captionSmall.copyWith(
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'Asset Sentiment Leaders',
              subtitle: 'Top bullish & bearish assets',
              child: _overview == null
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No breakdown available',
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _LabeledValue(
                          label: 'Top Bullish',
                          value: _overview!.topBullish.isEmpty
                              ? '-'
                              : _overview!.topBullish.join(', '),
                          color: c.accentText,
                        ),
                        _LabeledValue(
                          label: 'Top Bearish',
                          value: _overview!.topBearish.isEmpty
                              ? '-'
                              : _overview!.topBearish.join(', '),
                          color: c.negative,
                        ),
                        _LabeledValue(
                          label: 'Fear & Greed',
                          value:
                              '${_overview!.fearGreedIndex ?? '-'} '
                              '(${_overview!.fearGreedLabel ?? '-'})',
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'Sentiment / Price Correlation ($_symbol)',
              subtitle: 'Pearson r (observed association)',
              child: _correlation == null
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'Insufficient paired history',
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _correlation!.correlation.toStringAsFixed(3),
                          style: AppText.heroNumber.copyWith(
                            fontSize: 28,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_correlation!.interpretation} · '
                          'Window: ${_correlation!.windowDays}d · '
                          'Samples: ${_correlation!.sampleCount}',
                          style: AppText.captionSmall.copyWith(
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'Sentiment History',
              subtitle: '$_symbol index trajectory',
              child: _history.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No sentiment history available',
                    )
                  : AppLineChart(
                      series: [
                        AppLineSeries(
                          name: 'Index',
                          points: _history
                              .map((s) => AppChartPoint(s.ts, s.index))
                              .toList(),
                          color: c.primary,
                        ),
                      ],
                      height: 190,
                      minY: 0,
                      maxY: 100,
                      semanticsLabel:
                          'Sentiment index history for $_symbol, '
                          '${_history.length} snapshots',
                    ),
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'Geopolitical & Sector Heatmap',
              subtitle: 'Sector sentiment across geopolitical events',
              child: _heatmap == null || _heatmap!.sectors.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No geopolitical cells recorded',
                    )
                  : Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final cell in _heatmap!.sectors.take(9))
                          Container(
                            width: 100,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: c.rail,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cell.sector,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.caption.copyWith(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  cell.status,
                                  style: AppText.captionSmall.copyWith(
                                    color: c.textMuted,
                                  ),
                                ),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        cell.averageSentiment.toStringAsFixed(
                                          2,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppText.mono.copyWith(
                                          color:
                                              cell.averageSentiment >=
                                                  Decimal.zero
                                              ? c.accentText
                                              : c.negative,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${cell.eventCount} evt.',
                                      style: AppText.mono.copyWith(
                                        color: c.textMuted,
                                        fontSize: 8,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'On-Demand Text Classifier',
              subtitle: 'Evaluate an asset-specific headline or paragraph',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppTextField(
                    hint: 'Paste a $_symbol news headline or paragraph…',
                    controller: _textInput,
                    onSubmitted: (_) => _analyze(),
                  ),
                  const SizedBox(height: 8),
                  PrimaryButton(label: 'Classify Text', onPressed: _analyze),
                  if (_textResult != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.rail,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AppBadge(
                            _textResult!.sentimentLabel,
                            tone: _textResult!.sentimentScore >= Decimal.zero
                                ? AppBadgeTone.success
                                : AppBadgeTone.danger,
                          ),
                          Text(
                            'Score: ${_textResult!.sentimentScore.toStringAsFixed(3)}',
                            style: AppText.mono.copyWith(
                              color: c.textPrimary,
                              fontSize: 11,
                            ),
                          ),
                          Text(
                            'Confidence: '
                            '${(_textResult!.confidence * Decimal.fromInt(100)).toStringAsFixed(1)}%',
                            style: AppText.mono.copyWith(
                              color: c.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                          Text(
                            'Model: ${_textResult!.model}',
                            style: AppText.captionSmall.copyWith(
                              color: c.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'Geopolitical & Regulatory Events',
              subtitle: 'Event categories with observed market associations',
              child: _events.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No geopolitical events recorded',
                    )
                  : Column(
                      children: [
                        for (final ev in _events) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        ev.title,
                                        style: AppText.body.copyWith(
                                          color: c.textPrimary,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    AppBadge(ev.category),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  ev.summary,
                                  style: AppText.caption.copyWith(
                                    color: c.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${ev.region ?? (ev.regions.isEmpty ? 'Global' : ev.regions.join(', '))} · '
                                  '${formatUtcDate(ev.publishedAt)}',
                                  style: AppText.mono.copyWith(
                                    color: c.textMuted,
                                    fontSize: 9,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const RowDivider(),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'Deduplicated Social Signals',
              subtitle: 'Sanitized community posts',
              child: _social.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No social signals recorded',
                    )
                  : Column(
                      children: [
                        for (final post in _social) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        post.title,
                                        style: AppText.body.copyWith(
                                          color: c.textPrimary,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    AppBadge(post.platform),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Score: ${post.score} · Comments: ${post.comments} · '
                                  '${formatUtcDate(post.postedAt)}',
                                  style: AppText.mono.copyWith(
                                    color: c.textMuted,
                                    fontSize: 9,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const RowDivider(),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'Grouped News Evidence',
              subtitle:
                  'Publication time and availability/analysis time remain distinct',
              action: SizedBox(
                width: 140,
                height: 34,
                child: TextField(
                  controller: _sourceFilter,
                  onChanged: (_) => setState(() {}),
                  style: AppText.caption.copyWith(color: c.textPrimary),
                  decoration: const InputDecoration(
                    hintText: 'Filter source…',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                  ),
                ),
              ),
              child: filteredNews.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No news articles available for this filter',
                      message:
                          'No-news coverage is distinct from neutral sentiment.',
                    )
                  : Column(
                      children: [
                        for (final item in filteredNews) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.title,
                                        style: AppText.body.copyWith(
                                          color: c.textPrimary,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    AppBadge(
                                      item.analysis.status != 'done'
                                          ? 'Uncertain / Pending'
                                          : (item.analysis.sentimentLabel ??
                                                'Neutral'),
                                      tone: item.analysis.status != 'done'
                                          ? AppBadgeTone.neutral
                                          : (item.analysis.sentimentScore ??
                                                    Decimal.zero) >
                                                Decimal.parse('0.1')
                                          ? AppBadgeTone.success
                                          : (item.analysis.sentimentScore ??
                                                    Decimal.zero) <
                                                Decimal.parse('-0.1')
                                          ? AppBadgeTone.danger
                                          : AppBadgeTone.warning,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Source: ${item.sourceName} · '
                                  'Published: ${formatUtcDate(item.publishedAt)} · '
                                  'Analyzed: ${formatUtcDate(item.analysis.analyzedAt)}',
                                  style: AppText.mono.copyWith(
                                    color: c.textMuted,
                                    fontSize: 8.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const RowDivider(),
                        ],
                      ],
                    ),
            ),
            const DisclaimerFooter(),
          ],
        ],
      ),
    );
  }
}

class _LabeledValue extends StatelessWidget {
  const _LabeledValue({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text.rich(
        TextSpan(
          text: '$label: ',
          style: AppText.caption.copyWith(color: c.textMuted),
          children: [
            TextSpan(
              text: value,
              style: TextStyle(
                color: color ?? c.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
