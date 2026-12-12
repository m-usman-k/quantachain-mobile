import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';

class RiskScreen extends ConsumerStatefulWidget {
  const RiskScreen({super.key});

  @override
  ConsumerState<RiskScreen> createState() => _RiskScreenState();
}

class _RiskScreenState extends ConsumerState<RiskScreen> {
  final _address = TextEditingController();
  final _sourceCode = TextEditingController();
  final _newPairAddress = TextEditingController();
  final _newPairSymbol = TextEditingController();
  final _blQuery = TextEditingController();

  String _scanMode = 'address';
  String _chain = 'eth';
  FraudStatsOut? _stats;
  ScanOut? _scanResult;
  ProjectScoreOut? _projectScore;
  List<FraudAlertOut> _alerts = [];
  List<WatchedPairOut> _watchedPairs = [];
  List<BlacklistOut> _blacklist = [];
  String? _blCheckResult;
  String? _scanError;
  bool _scanning = false;
  bool _loading = true;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _address.dispose();
    _sourceCode.dispose();
    _newPairAddress.dispose();
    _newPairSymbol.dispose();
    _blQuery.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final gateway = _gateway;
    final stats = await gateway.getFraudStats();
    final alerts = await gateway.getFraudAlerts(limit: 25);
    final pairs = await gateway.getWatchedPairs();
    final blacklist = await gateway.getBlacklist();
    if (!mounted) return;
    setState(() {
      _stats = stats.valueOrNull;
      _alerts = alerts.valueOrNull?.items ?? [];
      _watchedPairs = pairs.valueOrNull ?? [];
      _blacklist = blacklist.valueOrNull ?? [];
      _loading = false;
    });
  }

  Future<void> _scan() async {
    setState(() {
      _scanError = null;
      _scanning = true;
    });
    final gateway = _gateway;
    if (_scanMode == 'address') {
      final trimmed = _address.text.trim();
      if (!isValidEthAddress(trimmed)) {
        setState(() {
          _scanError =
              'Enter a valid 0x contract or token address (42 hex characters).';
          _scanning = false;
        });
        return;
      }
      final scan = await gateway.scanContract(chain: _chain, address: trimmed);
      final score = await gateway.getProjectScore(_chain, trimmed);
      if (!mounted) return;
      setState(() {
        _scanResult = scan.valueOrNull;
        _projectScore = score.valueOrNull;
        _scanError = scan.errorOrNull?.message;
        _scanning = false;
      });
    } else {
      if (_sourceCode.text.trim().isEmpty) {
        setState(() {
          _scanError = 'Paste Solidity source code to analyze.';
          _scanning = false;
        });
        return;
      }
      final scan = await gateway.scanContract(
        chain: _chain,
        sourceCode: _sourceCode.text.trim(),
        contractName: 'PastedContract',
      );
      if (!mounted) return;
      setState(() {
        _scanResult = scan.valueOrNull;
        _projectScore = null;
        _scanError = scan.errorOrNull?.message;
        _scanning = false;
      });
    }
  }

  Future<void> _addPair() async {
    if (!isValidEthAddress(_newPairAddress.text)) return;
    final result = await _gateway.addWatchedPair(
      chain: _chain,
      pairAddress: _newPairAddress.text.trim(),
      baseSymbol: _newPairSymbol.text.trim().isEmpty
          ? null
          : _newPairSymbol.text.trim(),
    );
    if (!mounted) return;
    if (result.isSuccess) {
      _newPairAddress.clear();
      _newPairSymbol.clear();
      await _load();
    }
  }

  Future<void> _checkBlacklist() async {
    final query = _blQuery.text.trim();
    if (!isValidEthAddress(query)) {
      setState(() => _blCheckResult = 'Enter a valid 0x address to check.');
      return;
    }
    final result = await _gateway.checkBlacklist(query);
    if (!mounted) return;
    setState(() {
      _blCheckResult = switch (result) {
        Success(:final value) =>
          value == null
              ? 'Address not present in AML blacklist.'
              : 'FLAGGED (${value.status}): ${value.reason}',
        Err() => 'Unable to check blacklist.',
      };
    });
  }

  Future<void> _acknowledge(String id) async {
    final updated = await _gateway.acknowledgeFraudAlert(id);
    if (!mounted) return;
    final value = updated.valueOrNull;
    if (value != null) {
      setState(() {
        _alerts = _alerts.map((a) => a.id == id ? value : a).toList();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppScaffold(
      title: 'Risk & Contract Analysis',
      subtitle: 'Project scores, contract scans and fraud monitoring',
      titleLeading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: Icon(Icons.arrow_back, color: c.textPrimary),
      ),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_stats != null) ...[
            Row(
              children: [
                Expanded(
                  child: MetricTile(
                    label: 'Total Scans',
                    value: '${_stats!.totalScans}',
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: MetricTile(
                    label: 'DEX Pairs',
                    value: '${_stats!.monitoredPairs}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: MetricTile(
                    label: 'Blacklisted',
                    value: '${_stats!.blacklistedAddresses}',
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: MetricTile(
                    label: 'Avg Project Score',
                    value: _stats!.averageProjectScore == null
                        ? '-'
                        : _stats!.averageProjectScore!.toStringAsFixed(1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          AppCard(
            title: 'Smart Contract & Token Risk Inspector',
            subtitle:
                'Unsupported contracts yield Not Assessed rather than an '
                'implied safe result',
            action: SegmentedTabs(
              tabs: const ['address', 'source'],
              selected: _scanMode,
              onSelected: (mode) => setState(() => _scanMode = mode),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_scanMode == 'address') ...[
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _chain,
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'eth',
                              child: Text('Ethereum'),
                            ),
                            DropdownMenuItem(
                              value: 'bsc',
                              child: Text('BNB Chain'),
                            ),
                            DropdownMenuItem(
                              value: 'polygon',
                              child: Text('Polygon'),
                            ),
                          ],
                          onChanged: (v) => setState(() => _chain = v ?? 'eth'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 3,
                        child: AppTextField(
                          hint: '0x contract address…',
                          controller: _address,
                        ),
                      ),
                    ],
                  ),
                ] else
                  AppTextField(
                    hint:
                        '// SPDX-License-Identifier: MIT\npragma solidity ^0.8.20; ...',
                    controller: _sourceCode,
                    minLines: 4,
                    maxLines: 6,
                  ),
                const SizedBox(height: 8),
                PrimaryButton(
                  label: _scanMode == 'address'
                      ? (_scanning ? 'Scanning…' : 'Inspect Contract')
                      : (_scanning ? 'Scanning…' : 'Analyze Solidity Source'),
                  isLoading: _scanning,
                  onPressed: _scan,
                ),
                if (_scanError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _scanError!,
                    style: AppText.captionSmall.copyWith(color: c.negative),
                  ),
                ],
              ],
            ),
          ),
          if (_scanResult != null || _projectScore != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: AppCard(
                    padding: 12,
                    title: 'Contract Risk',
                    subtitle: _scanResult == null
                        ? 'Static analysis'
                        : '${_scanResult!.kind} scan',
                    child: StatusPill(
                      status: _scanResult == null
                          ? StatusKind.notAssessed
                          : _scanResult!.findings.isNotEmpty
                          ? StatusKind.degraded
                          : _scanResult!.verified
                          ? StatusKind.live
                          : StatusKind.notAssessed,
                      label: _scanResult == null
                          ? 'Not Assessed'
                          : '${_scanResult!.riskLabel} '
                                '(${_scanResult!.riskScore}/100)',
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: AppCard(
                    padding: 12,
                    title: 'Transparency',
                    subtitle: 'Project score',
                    child: StatusPill(
                      status: _projectScore == null
                          ? StatusKind.notAssessed
                          : StatusKind.live,
                      label: _projectScore == null
                          ? 'Not Assessed'
                          : '${_projectScore!.label} '
                                '(${_projectScore!.score}/100)',
                    ),
                  ),
                ),
              ],
            ),
            if (_projectScore?.components.isNotEmpty == true) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final comp in _projectScore!.components.take(2))
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: MetricTile(
                          label: comp.name,
                          value: comp.max == null
                              ? comp.score.toString()
                              : '${comp.score} / ${comp.max}',
                          subtitle: comp.detail,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
          if (_scanResult != null) ...[
            const SizedBox(height: 10),
            AppCard(
              title:
                  'Static Analysis Findings '
                  '(${shortenHash(_scanResult!.address ?? 'Source')})',
              subtitle:
                  'Scanned at ${formatUtcDate(_scanResult!.createdAt)} · '
                  'Verified: ${_scanResult!.verified ? 'Yes' : 'No (bytecode/pasted)'}',
              child: _scanResult!.findings.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No supported detector findings flagged',
                      message:
                          'Absence of findings does not guarantee contract safety.',
                    )
                  : Column(
                      children: [
                        for (final f in _scanResult!.findings) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    AppBadge(
                                      f.severity,
                                      tone: toneForSeverity(f.severity),
                                    ),
                                    Text(
                                      f.title,
                                      style: AppText.body.copyWith(
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                    if (f.swc != null) AppBadge(f.swc!),
                                    if (f.function != null)
                                      Text(
                                        '${f.function}()',
                                        style: AppText.mono.copyWith(
                                          color: c.textMuted,
                                          fontSize: 10,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  f.description,
                                  style: AppText.caption.copyWith(
                                    color: c.textSecondary,
                                  ),
                                ),
                                Text(
                                  'Recommendation: ${f.recommendation}',
                                  style: AppText.captionSmall.copyWith(
                                    color: c.textMuted,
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
          ],
          const SizedBox(height: 10),
          AppCard(
            title: 'Risk & Fraud Alerts',
            subtitle: 'Deduplicated alerts with finding retention',
            child: _loading
                ? const DataStateView(
                    state: DataStateKind.loading,
                    title: 'Loading alerts…',
                  )
                : _alerts.isEmpty
                ? const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No active fraud alerts',
                  )
                : Column(
                    children: [
                      for (final alert in _alerts) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.shield_outlined,
                                    size: 14,
                                    color: c.warning,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      alert.title,
                                      style: AppText.body.copyWith(
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                  AppBadge(
                                    alert.severity,
                                    tone: toneForSeverity(alert.severity),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                alert.body,
                                style: AppText.caption.copyWith(
                                  color: c.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    formatUtcDate(alert.createdAt),
                                    style: AppText.mono.copyWith(
                                      color: c.textMuted,
                                      fontSize: 9,
                                    ),
                                  ),
                                  SecondaryButton(
                                    label: alert.acknowledged
                                        ? 'Acknowledged'
                                        : 'Acknowledge',
                                    compact: true,
                                    onPressed: alert.acknowledged
                                        ? null
                                        : () => _acknowledge(alert.id),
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
            title: 'Watched DEX Liquidity Pairs',
            subtitle: 'Monitor liquidity withdrawals & rug-pull signals',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: AppTextField(
                        hint: '0x DEX pair address',
                        controller: _newPairAddress,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 2,
                      child: AppTextField(
                        hint: 'Symbol',
                        controller: _newPairSymbol,
                      ),
                    ),
                    const SizedBox(width: 6),
                    SecondaryButton(
                      label: 'Watch',
                      compact: true,
                      onPressed: _addPair,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_watchedPairs.isEmpty)
                  const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No watched DEX pairs',
                  )
                else
                  Column(
                    children: [
                      for (final pair in _watchedPairs) ...[
                        InfoRow(
                          title:
                              '${pair.baseSymbol ?? shortenHash(pair.pairAddress)} '
                              '· ${pair.dex ?? pair.chain}',
                          subtitle:
                              'Liquidity: ${formatCurrency(pair.lastLiquidityUsd)}',
                          trailing: IconButton(
                            tooltip: 'Remove watched pair',
                            onPressed: () async {
                              await _gateway.removeWatchedPair(pair.id);
                              await _load();
                            },
                            icon: Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: c.negative,
                            ),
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
            title: 'AML Blacklist Lookup & Registry',
            subtitle: 'Flagged addresses',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        hint: 'Check 0x address…',
                        controller: _blQuery,
                      ),
                    ),
                    const SizedBox(width: 6),
                    SecondaryButton(
                      label: 'Check',
                      compact: true,
                      onPressed: _checkBlacklist,
                    ),
                  ],
                ),
                if (_blCheckResult != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: c.rail,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      _blCheckResult!,
                      style: AppText.captionSmall.copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                if (_blacklist.isEmpty)
                  const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No blacklisted addresses loaded',
                  )
                else
                  Column(
                    children: [
                      for (final item in _blacklist) ...[
                        InfoRow(
                          title: shortenHash(item.address, head: 8, tail: 6),
                          subtitle: item.reason,
                          trailing: AppBadge(
                            '${item.chain} · ${item.status}',
                            tone: item.status == 'blocked'
                                ? AppBadgeTone.danger
                                : AppBadgeTone.neutral,
                          ),
                        ),
                        const RowDivider(),
                      ],
                    ],
                  ),
              ],
            ),
          ),
          const DisclaimerFooter(),
        ],
      ),
    );
  }
}
