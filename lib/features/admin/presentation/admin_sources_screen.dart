import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import 'admin_shell.dart';

class AdminSourcesScreen extends ConsumerStatefulWidget {
  const AdminSourcesScreen({super.key});

  @override
  ConsumerState<AdminSourcesScreen> createState() => _AdminSourcesScreenState();
}

class _AdminSourcesScreenState extends ConsumerState<AdminSourcesScreen> {
  IngestionOverview? _ingestion;
  List<AdminJobOut> _jobs = [];
  LiveFeedResponse? _feeds;
  bool _liveMode = true;
  bool _loading = true;
  Timer? _timer;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_liveMode) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    final gateway = _gateway;
    final ingestion = await gateway.getIngestion();
    final jobs = await gateway.getJobs();
    final feeds = await gateway.getLiveFeeds(limit: 50);
    if (!mounted) return;
    setState(() {
      _ingestion = ingestion.valueOrNull;
      _jobs = jobs.valueOrNull ?? [];
      _feeds = feeds.valueOrNull;
      _loading = false;
    });
  }

  Future<void> _toggle(IngestionSourceOut source) async {
    await _gateway.toggleIngestionSource(source.name, !source.enabled);
    await _load(silent: true);
  }

  Future<void> _jobAction(AdminJobOut job, String action) async {
    final result = switch (action) {
      'pause' => await _gateway.pauseJob(job.name),
      'resume' => await _gateway.resumeJob(job.name),
      _ => await _gateway.runJob(job.name),
    };
    if (!mounted) return;
    if (result case Err(:final error)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
    await _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sources = _ingestion?.sources ?? const <IngestionSourceOut>[];
    return AdminShell(
      title: 'Sources & Jobs',
      subtitle: 'Ingestion source health and background workers',
      current: 'sources',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            title: 'Ingestion Sources',
            subtitle: _ingestion == null
                ? 'Source-specific freshness, failures, and event counts'
                : 'Worker online: '
                      '${_ingestion!.workerOnline ? 'Yes' : 'No'} · '
                      'Events/min: '
                      '${_ingestion!.eventsPerMinute.toStringAsFixed(1)}',
            action: SecondaryButton(
              label: _liveMode ? 'Live · 3s' : 'Paused',
              compact: true,
              icon: _liveMode ? Icons.pause : Icons.play_arrow,
              onPressed: () => setState(() => _liveMode = !_liveMode),
            ),
            child: _loading
                ? const DataStateView(
                    state: DataStateKind.loading,
                    title: 'Loading sources…',
                  )
                : sources.isEmpty
                ? const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No ingestion sources registered',
                  )
                : Column(
                    children: [
                      for (final source in sources) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      source.label.isEmpty
                                          ? source.name
                                          : source.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.body.copyWith(
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  StatusPill(
                                    status:
                                        !source.stale &&
                                            (source.status == 'connected' ||
                                                source.status == 'live')
                                        ? StatusKind.live
                                        : StatusKind.degraded,
                                    label: source.stale
                                        ? '${source.status} (stale)'
                                        : source.status,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${source.kind} · ${source.engine} · '
                                '${source.eventsTotal} events / '
                                '${source.errorCount} errors',
                                style: AppText.captionSmall.copyWith(
                                  color: c.textSecondary,
                                ),
                              ),
                              Text(
                                'Last event: ${formatUtcDate(source.lastEventAt)}',
                                style: AppText.mono.copyWith(
                                  color: c.textMuted,
                                  fontSize: 9,
                                ),
                              ),
                              const SizedBox(height: 5),
                              SecondaryButton(
                                label: source.enabled ? 'Disable' : 'Enable',
                                compact: true,
                                onPressed: () => _toggle(source),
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
            title: 'Background Job Scheduler',
            subtitle: 'Pause, resume, or trigger immediate worker execution',
            child: _jobs.isEmpty
                ? const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No scheduled jobs found',
                  )
                : Column(
                    children: [
                      for (final job in _jobs) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      job.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.body.copyWith(
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  AppBadge(
                                    job.paused ? 'Paused' : 'Active',
                                    tone: job.paused
                                        ? AppBadgeTone.warning
                                        : AppBadgeTone.success,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${job.module ?? '-'} · every '
                                '${job.intervalSeconds ?? '-'}s · '
                                'runs ${job.runCount} · errors ${job.errorCount}',
                                style: AppText.captionSmall.copyWith(
                                  color: c.textMuted,
                                ),
                              ),
                              Text(
                                'Last run: ${formatUtcDate(job.lastRunAt)}',
                                style: AppText.mono.copyWith(
                                  color: c.textMuted,
                                  fontSize: 9,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  SecondaryButton(
                                    label: job.paused ? 'Resume' : 'Pause',
                                    compact: true,
                                    onPressed: () => _jobAction(
                                      job,
                                      job.paused ? 'resume' : 'pause',
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  PrimaryButton(
                                    label: 'Run Now',
                                    compact: true,
                                    onPressed: () => _jobAction(job, 'run'),
                                  ),
                                ],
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
            title: 'Live Intelligence Feeds',
            subtitle: _feeds == null
                ? 'RSS · NewsAPI · Reddit · X · Bluesky'
                : '${_feeds!.items.length} items · '
                      '${_feeds!.platformCounts24h.entries.map((e) => '${e.key} ${e.value}').join(' · ')}',
            child: _feeds == null || _feeds!.items.isEmpty
                ? const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No live feed items',
                  )
                : Column(
                    children: [
                      for (final item in _feeds!.items.take(20)) ...[
                        InfoRow(
                          title: item.title,
                          subtitle:
                              '${item.platform} · ${item.sourceName} · '
                              '${formatUtcDate(item.publishedAt)}',
                          trailing: item.sentimentLabel == null
                              ? AppBadge(item.platform)
                              : AppBadge(
                                  item.sentimentLabel!,
                                  tone: toneForSeverity(item.sentimentLabel!),
                                ),
                        ),
                        const RowDivider(),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
