import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/report_share_service.dart';
import '../../../core/widgets/charts/app_line_chart.dart';
import '../../../core/widgets/widgets.dart';

class ResearchScreen extends ConsumerStatefulWidget {
  const ResearchScreen({super.key});

  @override
  ConsumerState<ResearchScreen> createState() => _ResearchScreenState();
}

class _ResearchScreenState extends ConsumerState<ResearchScreen> {
  static const _declaredIntents = [
    'Latest BTC sentiment and volatility summary',
    'Recent risk alerts for ETH',
    'Summarize recent whale netflow observations',
  ];

  final _query = TextEditingController();

  String _symbol = 'BTC';
  List<AppChartPoint> _price = [];
  List<AppChartPoint> _sentiment = [];
  List<InsightOut> _insights = [];
  List<ChatSessionOut> _sessions = [];
  String? _activeSessionId;
  List<ChatMessageOut> _messages = [];
  String? _chatError;
  String? _exportStatus;
  bool _loading = true;
  bool _asking = false;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final gateway = _gateway;
    final chart = await gateway.getResearchCharts(_symbol);
    final insights = await gateway.getResearchInsights();
    final sessions = await gateway.getChatSessions();

    final price = <AppChartPoint>[];
    final sentiment = <AppChartPoint>[];
    final chartValue = chart.valueOrNull;
    if (chartValue != null) {
      for (final p in chartValue.series['price'] ?? const []) {
        final ts = p['t'] ?? p['ts'];
        final v = p['c'] ?? p['v'] ?? p['value'];
        final time = DateTime.tryParse(ts?.toString() ?? '');
        if (time != null && v != null) {
          price.add(AppChartPoint(time.toUtc(), _toDecimal(v)));
        }
      }
      for (final s in chartValue.series['sentiment'] ?? const []) {
        final ts = s['t'] ?? s['ts'];
        final v = s['index'] ?? s['v'] ?? s['value'];
        final time = DateTime.tryParse(ts?.toString() ?? '');
        if (time != null && v != null) {
          sentiment.add(AppChartPoint(time.toUtc(), _toDecimal(v)));
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _price = price;
      _sentiment = sentiment;
      _insights = insights.valueOrNull ?? [];
      _sessions = sessions.valueOrNull ?? [];
      _loading = false;
    });
  }

  static Decimal _toDecimal(dynamic value) {
    if (value is Decimal) return value;
    return Decimal.tryParse(value.toString()) ?? Decimal.zero;
  }

  Future<void> _openSession(String id) async {
    setState(() {
      _activeSessionId = id;
      _chatError = null;
    });
    final detail = await _gateway.getChatSession(id);
    if (!mounted) return;
    setState(() => _messages = detail.valueOrNull?.messages ?? []);
  }

  Future<void> _submit(String text) async {
    if (text.trim().isEmpty) return;
    setState(() {
      _asking = true;
      _chatError = null;
    });
    final sessionId = _activeSessionId;
    final reply = sessionId == null
        ? await _gateway.quickChat(text.trim())
        : await _gateway.sendChatMessage(sessionId, text.trim());
    if (!mounted) return;
    switch (reply) {
      case Success(:final value):
        setState(() {
          _activeSessionId = value.session.id;
          _messages = [..._messages, value.userMessage, value.assistantMessage];
          _query.clear();
          _asking = false;
        });
        final sessions = await _gateway.getChatSessions();
        if (mounted) {
          setState(() => _sessions = sessions.valueOrNull ?? _sessions);
        }
      case Err(:final error):
        setState(() {
          _chatError = 'Structured fallback: ${error.message}';
          _asking = false;
        });
    }
  }

  Future<void> _export(String format) async {
    setState(
      () => _exportStatus = 'Preparing ${format.toUpperCase()} snapshot…',
    );
    final result = await _gateway.exportResearch(_symbol, format);
    if (!mounted) return;
    switch (result) {
      case Success(:final value):
        await ref
            .read(reportShareServiceProvider)
            .saveAndShare(
              bytes: value.codeUnits,
              filename: 'quantachain-${_symbol.toLowerCase()}-research.$format',
            );
        if (mounted) {
          setState(
            () => _exportStatus =
                'Exported ${format.toUpperCase()} for $_symbol.',
          );
        }
      case Err(:final error):
        setState(() => _exportStatus = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppScaffold(
      title: 'Research Portal',
      subtitle: 'Aligned metrics, assistant and macro insights',
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final s in const ['BTC', 'ETH'])
                MiniPill(
                  label: '${s}USDT',
                  selected: _symbol == s,
                  onTap: () {
                    setState(() => _symbol = s);
                    _load();
                  },
                ),
              SecondaryButton(
                label: 'CSV',
                icon: Icons.download,
                compact: true,
                onPressed: () => _export('csv'),
              ),
              SecondaryButton(
                label: 'JSON',
                icon: Icons.download,
                compact: true,
                onPressed: () => _export('json'),
              ),
            ],
          ),
          if (_exportStatus != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: c.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.border),
              ),
              child: Text(
                _exportStatus!,
                style: AppText.captionSmall.copyWith(color: c.textSecondary),
              ),
            ),
          ],
          const SizedBox(height: 10),
          AppCard(
            title: 'Aligned Multi-Metric Series ($_symbol)',
            subtitle: 'Price & Sentiment aligned by UTC timestamp',
            child: _loading
                ? const DataStateView(
                    state: DataStateKind.loading,
                    title: 'Loading aligned research metrics…',
                  )
                : _price.isEmpty && _sentiment.isEmpty
                ? DataStateView(
                    state: DataStateKind.empty,
                    title: 'No aligned multi-metric points available',
                    onRetry: _load,
                  )
                : AppLineChart(
                    series: [
                      if (_price.isNotEmpty)
                        AppLineSeries(
                          name: 'Price',
                          points: _price,
                          color: c.primary,
                        ),
                      if (_sentiment.isNotEmpty)
                        AppLineSeries(
                          name: 'Sentiment',
                          points: _sentiment,
                          color: c.info,
                          axis: AppChartAxis.right,
                        ),
                    ],
                    height: 200,
                    leftLabelFormatter: (v) => formatCurrency(v, decimals: 0),
                    semanticsLabel:
                        'Aligned price and sentiment research chart for '
                        '$_symbol',
                  ),
          ),
          const SizedBox(height: 10),
          AppCard(
            title: 'Sessions',
            action: LinkButton(
              label: 'New',
              onPressed: () {
                setState(() {
                  _activeSessionId = null;
                  _messages = [];
                });
              },
            ),
            child: _sessions.isEmpty
                ? Text(
                    'No saved sessions yet.',
                    style: AppText.captionSmall.copyWith(color: c.textMuted),
                  )
                : Column(
                    children: [
                      for (final session in _sessions) ...[
                        InfoRow(
                          title: session.title,
                          subtitle:
                              '${session.messageCount} messages · '
                              '${formatUtcDateTimeShort(session.lastMessageAt)}',
                          trailing: IconButton(
                            tooltip: 'Delete session',
                            onPressed: () async {
                              await _gateway.deleteChatSession(session.id);
                              if (_activeSessionId == session.id) {
                                setState(() {
                                  _activeSessionId = null;
                                  _messages = [];
                                });
                              }
                              await _load();
                            },
                            icon: Icon(
                              Icons.delete_outline,
                              size: 17,
                              color: c.textMuted,
                            ),
                          ),
                          onTap: () => _openSession(session.id),
                        ),
                        const RowDivider(),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 10),
          AppCard(
            title: 'Bounded Multi-Turn Research Assistant',
            subtitle: 'Resolves supported intents over authorized records',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final intent in _declaredIntents)
                      InkWell(
                        onTap: () => _submit(intent),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: c.surfaceAlt,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: c.borderStrong),
                          ),
                          child: Text(
                            intent,
                            style: AppText.captionSmall.copyWith(
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (_messages.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 300),
                    decoration: BoxDecoration(
                      color: c.rail,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.border),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        children: [
                          for (final message in _messages)
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: message.role == 'user'
                                    ? c.accentSoft
                                    : c.surface,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        message.role.toUpperCase(),
                                        style: AppText.kicker.copyWith(
                                          color: c.textMuted,
                                          fontSize: 8,
                                        ),
                                      ),
                                      if (message.model != null) ...[
                                        const SizedBox(width: 6),
                                        AppBadge(
                                          message.model!,
                                          tone: AppBadgeTone.info,
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    message.content,
                                    style: AppText.caption.copyWith(
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        hint: 'Ask a supported research question…',
                        controller: _query,
                        onSubmitted: _submit,
                      ),
                    ),
                    const SizedBox(width: 6),
                    PrimaryButton(
                      label: _asking ? 'Querying…' : 'Query',
                      isLoading: _asking,
                      onPressed: () => _submit(_query.text),
                    ),
                  ],
                ),
                if (_chatError != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: c.warningSoft,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: c.warning.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      _chatError!,
                      style: AppText.captionSmall.copyWith(color: c.warning),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          AppCard(
            title: 'Macroeconomic Insights',
            subtitle: 'Periodic aggregated research summaries',
            child: _insights.isEmpty
                ? const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No macro insights generated yet',
                  )
                : Column(
                    children: [
                      for (final insight in _insights) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      insight.title,
                                      style: AppText.body.copyWith(
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  AppBadge(insight.period),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                insight.summary,
                                style: AppText.caption.copyWith(
                                  color: c.textSecondary,
                                ),
                              ),
                              if (insight.highlights.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                for (final h in insight.highlights)
                                  Text(
                                    '• $h',
                                    style: AppText.captionSmall.copyWith(
                                      color: c.textMuted,
                                    ),
                                  ),
                              ],
                              const SizedBox(height: 3),
                              Text(
                                'Updated: '
                                '${formatUtcDate(insight.updatedAt ?? insight.periodEnd)}',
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
          const DisclaimerFooter(),
        ],
      ),
    );
  }
}
