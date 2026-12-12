import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/charts/cluster_graph.dart';
import '../../../core/widgets/widgets.dart';

class OnchainScreen extends ConsumerStatefulWidget {
  const OnchainScreen({super.key});

  @override
  ConsumerState<OnchainScreen> createState() => _OnchainScreenState();
}

class _OnchainScreenState extends ConsumerState<OnchainScreen> {
  final _query = TextEditingController();
  final _minUsd = TextEditingController(text: '100000');

  String _symbolFilter = '';
  int _offset = 0;
  int _total = 0;
  List<WhaleTransferOut> _transfers = [];
  List<WalletProfileOut> _clusters = [];
  WalletProfileOut? _wallet;
  ClusterGraphOut? _graph;
  List<WhaleTransferOut> _selectedTxs = [];
  NetflowOut? _netflow;
  String? _validationError;
  bool _loading = true;
  Failure? _error;
  WsStatus _wsStatus = WsStatus.connecting;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _load();
    _gateway.onchainStatusStream.listen((status) {
      if (mounted) setState(() => _wsStatus = status);
    });
  }

  @override
  void dispose() {
    _query.dispose();
    _minUsd.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final gateway = _gateway;
    final page = await gateway.getOnchainTransfers(
      symbol: _symbolFilter.isEmpty ? null : _symbolFilter,
      minUsd: int.tryParse(_minUsd.text) ?? 0,
      limit: 20,
      offset: _offset,
    );
    final netflow = await gateway.getNetflow('ETH');
    final clusters = await gateway.getClusters(limit: 10);

    if (!mounted) return;
    setState(() {
      _transfers = page.valueOrNull?.items ?? [];
      _total = page.valueOrNull?.total ?? 0;
      _netflow = netflow.valueOrNull;
      _clusters = clusters.valueOrNull ?? [];
      _loading = false;
      _error = page.errorOrNull;
    });
  }

  Future<void> _investigateAddress(String address) async {
    setState(() {
      _query.text = address;
      _validationError = null;
    });
    final gateway = _gateway;
    final profile = await gateway.getWalletProfile(address);
    final graph = await gateway.getWalletGraph(address);
    if (!mounted) return;
    if (graph case Err(:final error)) {
      setState(() => _validationError = error.message);
      return;
    }
    setState(() {
      _wallet = profile.valueOrNull;
      _graph = graph.valueOrNull;
      _selectedTxs = [];
    });
  }

  Future<void> _lookup() async {
    final trimmed = _query.text.trim();
    setState(() => _validationError = null);
    if (trimmed.isEmpty) return;
    if (isValidEthAddress(trimmed)) {
      await _investigateAddress(trimmed);
      return;
    }
    if (isValidEthTxHash(trimmed)) {
      final txs = await _gateway.getTransferByHash(trimmed);
      if (!mounted) return;
      switch (txs) {
        case Success(:final value):
          setState(() {
            _selectedTxs = value;
            _graph = null;
            _wallet = null;
          });
        case Err(:final error):
          setState(() => _validationError = error.message);
      }
      return;
    }
    setState(() {
      _validationError =
          'Enter a valid Ethereum 0x address (42 chars) or 0x transaction '
          'hash (66 chars).';
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppScaffold(
      title: 'On-Chain Intelligence',
      subtitle: 'Whale flows, wallet profiles and observed clusters',
      titleLeading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: Icon(Icons.arrow_back, color: c.textPrimary),
      ),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            title: 'Ethereum Address & Transaction Lookup',
            subtitle:
                'Graph edges represent observed transfers; unverified '
                'ownership remains Unknown identity',
            action: StatusPill(
              status: switch (_wsStatus) {
                WsStatus.live => StatusKind.live,
                WsStatus.connecting => StatusKind.connecting,
                WsStatus.degraded => StatusKind.degraded,
                WsStatus.disconnected => StatusKind.disconnected,
              },
              label: 'On-chain WS',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  hint: '0x wallet address or 0x transaction hash…',
                  controller: _query,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _symbolFilter.isEmpty
                            ? 'all'
                            : _symbolFilter,
                        decoration: const InputDecoration(
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'all',
                            child: Text('All Assets'),
                          ),
                          DropdownMenuItem(value: 'ETH', child: Text('ETH')),
                          DropdownMenuItem(value: 'BTC', child: Text('BTC')),
                          DropdownMenuItem(value: 'USDT', child: Text('USDT')),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _symbolFilter = value == 'all' ? '' : (value ?? '');
                            _offset = 0;
                          });
                          _load();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 110,
                      child: AppTextField(
                        hint: 'Min USD',
                        controller: _minUsd,
                        keyboardType: TextInputType.number,
                        onSubmitted: (_) {
                          setState(() => _offset = 0);
                          _load();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                PrimaryButton(label: 'Investigate', onPressed: _lookup),
                if (_validationError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _validationError!,
                    style: AppText.captionSmall.copyWith(color: c.negative),
                  ),
                ],
              ],
            ),
          ),
          if (_netflow != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: MetricTile(
                    label: 'ETH Inflow',
                    value: formatCurrency(_netflow!.inflowUsd),
                    subtitle: '${_netflow!.windowHours}h window',
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: MetricTile(
                    label: 'ETH Outflow',
                    value: formatCurrency(_netflow!.outflowUsd),
                    subtitle: '${_netflow!.windowHours}h window',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: MetricTile(
                    label: 'Netflow',
                    value: formatCurrency(_netflow!.netflowUsd),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: MetricTile(
                    label: 'Flow Trend',
                    value: _netflow!.trend,
                  ),
                ),
              ],
            ),
          ],
          if (_wallet != null) ...[
            const SizedBox(height: 12),
            AppCard(
              title: 'Wallet Profile: ${_wallet!.label ?? 'Unknown identity'}',
              subtitle: '${_wallet!.address} · ${_wallet!.entityType}',
              child: Row(
                children: [
                  Expanded(
                    child: MetricTile(
                      label: 'Smart Money',
                      value: '${_wallet!.smartMoneyScore}/100',
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: MetricTile(
                      label: 'Balance',
                      value: formatCurrency(_wallet!.balanceUsd),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: MetricTile(
                    label: 'Total Volume',
                    value: formatCurrency(_wallet!.totalVolumeUsd),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: MetricTile(
                    label: 'Transactions',
                    value: '${_wallet!.transactionCount}',
                  ),
                ),
              ],
            ),
          ],
          if (_selectedTxs.isNotEmpty) ...[
            const SizedBox(height: 12),
            AppCard(
              title:
                  'Transaction ${shortenHash(_selectedTxs.first.txHash, head: 10, tail: 8)}',
              subtitle: 'Transfer details',
              child: Column(
                children: [
                  for (final tx in _selectedTxs) ...[
                    KeyValueRow(
                      label: 'Asset',
                      value:
                          '${formatNumber(tx.amount, decimals: 4)} ${tx.symbol} '
                          '(${formatCurrency(tx.amountUsd)})',
                    ),
                    KeyValueRow(
                      label: 'From',
                      value:
                          '${tx.fromLabel ?? 'Unknown identity'} '
                          '(${shortenHash(tx.fromAddress)})',
                    ),
                    KeyValueRow(
                      label: 'To',
                      value:
                          '${tx.toLabel ?? 'Unknown identity'} '
                          '(${shortenHash(tx.toAddress)})',
                    ),
                    KeyValueRow(
                      label: 'Confirmation',
                      value: tx.confirmationStatus,
                    ),
                    const RowDivider(),
                  ],
                ],
              ),
            ),
          ],
          if (_graph != null) ...[
            const SizedBox(height: 12),
            AppCard(
              title:
                  'Observed Transfer Cluster: '
                  '${shortenHash(_graph!.centerAddress ?? _query.text, head: 8, tail: 6)}',
              subtitle: 'Observed transfer graph and table view',
              child: _graph!.edges.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No observed transfer edges for this address',
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ClusterGraph(graph: _graph!),
                        const SizedBox(height: 10),
                        const TableHeader(
                          cells: ['Source', 'Target', 'Symbol', 'Amount'],
                          flex: [3, 3, 2, 3],
                        ),
                        for (final edge in _graph!.edges) ...[
                          TableRowView(
                            cells: [
                              shortenHash(edge.source),
                              shortenHash(edge.target),
                              edge.symbol ?? 'ETH',
                              formatCurrency(edge.amountUsd),
                            ],
                          ),
                          const RowDivider(),
                        ],
                      ],
                    ),
            ),
          ],
          const SizedBox(height: 12),
          AppCard(
            title: 'Recent Large & Whale Transfers',
            subtitle:
                'Threshold-based filter; does not imply ownership or intent',
            action: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SecondaryButton(
                  label: 'Prev',
                  compact: true,
                  onPressed: _offset == 0
                      ? null
                      : () {
                          setState(() => _offset = max(0, _offset - 20));
                          _load();
                        },
                ),
                const SizedBox(width: 4),
                SecondaryButton(
                  label: 'Next',
                  compact: true,
                  onPressed: _offset + 20 >= _total
                      ? null
                      : () {
                          setState(() => _offset += 20);
                          _load();
                        },
                ),
              ],
            ),
            child: _loading
                ? const DataStateView(
                    state: DataStateKind.loading,
                    title: 'Loading on-chain transfers…',
                  )
                : _error != null
                ? DataStateView(
                    state: _error is NetworkFailure
                        ? DataStateKind.disconnected
                        : DataStateKind.failed,
                    message: _error!.message,
                    onRetry: _load,
                  )
                : _transfers.isEmpty
                ? const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No transfers match the current threshold',
                  )
                : Column(
                    children: [
                      for (final tx in _transfers) ...[
                        InkWell(
                          onTap: () => _investigateAddress(tx.fromAddress),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${formatNumber(tx.amount, decimals: 2)} ${tx.symbol}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppText.body.copyWith(
                                          color: c.textPrimary,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    AppBadge(
                                      tx.confirmationStatus,
                                      tone: tx.confirmationStatus == 'confirmed'
                                          ? AppBadgeTone.success
                                          : AppBadgeTone.info,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${formatCurrency(tx.amountUsd)} · '
                                  '${tx.fromLabel ?? 'Unknown identity'} → '
                                  '${tx.toLabel ?? 'Unknown identity'}',
                                  style: AppText.captionSmall.copyWith(
                                    color: c.textSecondary,
                                  ),
                                ),
                                Text(
                                  '${formatUtcDate(tx.blockTime)} · '
                                  '${shortenHash(tx.txHash)}',
                                  style: AppText.mono.copyWith(
                                    color: c.textMuted,
                                    fontSize: 9,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const RowDivider(),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          AppCard(
            title: 'Smart-Money Wallets',
            subtitle: 'Tap to inspect the transfer cluster',
            child: _clusters.isEmpty
                ? const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No tracked wallet clusters',
                  )
                : Column(
                    children: [
                      for (final wallet in _clusters) ...[
                        InfoRow(
                          title: wallet.label ?? 'Unknown identity',
                          subtitle: shortenHash(wallet.address),
                          trailing: AppBadge(
                            'Score ${wallet.smartMoneyScore}',
                            tone: AppBadgeTone.success,
                          ),
                          onTap: () => _investigateAddress(wallet.address),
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
