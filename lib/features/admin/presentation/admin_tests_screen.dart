import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import 'admin_shell.dart';

class AdminTestsScreen extends ConsumerStatefulWidget {
  const AdminTestsScreen({super.key});

  @override
  ConsumerState<AdminTestsScreen> createState() => _AdminTestsScreenState();
}

class _AdminTestsScreenState extends ConsumerState<AdminTestsScreen> {
  TestCatalogOut? _catalog;
  List<TestRunSummary> _runs = [];
  TestRunDetail? _selectedRun;
  bool _loading = true;
  bool _running = false;
  String? _feedback;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    final gw = _gateway;
    final catalog = await gw.getTestsCatalog();
    final runs = await gw.getTestRuns(limit: 15);
    if (!mounted) return;
    setState(() {
      _catalog = catalog.valueOrNull ?? _catalog;
      _runs = runs.valueOrNull ?? _runs;
      _loading = false;
    });
  }

  Future<void> _run({required String scope, String? target}) async {
    setState(() {
      _running = true;
      _feedback = null;
    });
    final res = await _gateway.runAdminTests(scope: scope, target: target);
    if (!mounted) return;
    switch (res) {
      case Success(:final value):
        setState(() {
          _running = false;
          _selectedRun = value;
          _feedback =
              'Run ${value.id} ${value.status}: ${value.passed}/${value.total} passed.';
        });
        await _load(silent: true);
      case Err(:final error):
        setState(() {
          _running = false;
          _feedback = error.message;
        });
    }
  }

  Future<void> _openRun(String runId) async {
    final res = await _gateway.getTestRun(runId);
    if (!mounted) return;
    if (res case Success(:final value)) {
      setState(() => _selectedRun = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AdminShell(
      title: 'Backend Test Runner',
      subtitle: 'Execute pytest suites and inspect automated verification runs',
      current: 'tests',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_feedback != null) ...[
            AppCard(
              padding: 12,
              child: Text(
                _feedback!,
                style: AppText.caption.copyWith(color: c.textPrimary),
              ),
            ),
            const SizedBox(height: 10),
          ],
          AppCard(
            title: 'Test Catalog',
            subtitle: _catalog == null
                ? 'Pytest discovery'
                : '${_catalog!.totalTests} automated tests across ${_catalog!.modules.length} modules',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: PrimaryButton(
                    label: _running ? 'Running…' : 'Run Full Suite',
                    compact: true,
                    onPressed: _running ? null : () => _run(scope: 'full'),
                  ),
                ),
                const SizedBox(height: 10),
                if (_loading)
                  const DataStateView(
                    state: DataStateKind.loading,
                    title: 'Discovering tests…',
                  )
                else if (_catalog == null || _catalog!.modules.isEmpty)
                  const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No test modules found',
                  )
                else
                  Column(
                    children: [
                      for (final mod in _catalog!.modules) ...[
                        InfoRow(
                          title: mod.module,
                          subtitle: '${mod.count} test cases',
                          trailing: SecondaryButton(
                            label: 'Run',
                            compact: true,
                            onPressed: _running
                                ? null
                                : () => _run(scope: 'module', target: mod.module),
                          ),
                        ),
                        const RowDivider(),
                      ],
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          AppCard(
            title: 'Recent Runs',
            child: _runs.isEmpty
                ? const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No test runs recorded',
                  )
                : Column(
                    children: [
                      for (final r in _runs) ...[
                        InfoRow(
                          title: '${r.scope.toUpperCase()} ${r.target ?? ''}'.trim(),
                          subtitle:
                              '${r.passed}/${r.total} passed · ${formatUtcDate(r.triggeredAt)}',
                          trailing: AppBadge(
                            r.status,
                            tone: r.status == 'passed'
                                ? AppBadgeTone.success
                                : r.status == 'failed'
                                ? AppBadgeTone.danger
                                : AppBadgeTone.neutral,
                          ),
                          onTap: () => _openRun(r.id),
                        ),
                        const RowDivider(),
                      ],
                    ],
                  ),
          ),
          if (_selectedRun != null) ...[
            const SizedBox(height: 10),
            AppCard(
              title: 'Run Detail · ${_selectedRun!.id}',
              subtitle:
                  '${_selectedRun!.passed} passed · ${_selectedRun!.failed} failed · '
                  '${_selectedRun!.skipped} skipped',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final tc in _selectedRun!.cases.take(25)) ...[
                    InfoRow(
                      title: tc.name,
                      subtitle: '${tc.module} · ${tc.durationMs}ms',
                      trailing: AppBadge(
                        tc.status,
                        tone: tc.status == 'passed'
                            ? AppBadgeTone.success
                            : AppBadgeTone.danger,
                      ),
                    ),
                    const RowDivider(),
                  ],
                  if (_selectedRun!.rawOutput.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: c.border),
                      ),
                      child: Text(
                        _selectedRun!.rawOutput,
                        style: AppText.mono.copyWith(
                          fontSize: 10,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
