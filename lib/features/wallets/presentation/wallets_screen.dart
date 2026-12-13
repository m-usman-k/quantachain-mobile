import 'dart:math';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/errors/failure.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/presentation/auth_controller.dart';

class WalletsScreen extends ConsumerStatefulWidget {
  const WalletsScreen({super.key});

  @override
  ConsumerState<WalletsScreen> createState() => _WalletsScreenState();
}

class _WalletsScreenState extends ConsumerState<WalletsScreen> {
  final _amountCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();

  String _tab = 'balances';
  String _selectedChain = 'tron';
  String _selectedAsset = 'USDT';

  WalletSummary? _summary;
  List<WalletOut> _wallets = [];
  List<WalletNetwork> _networks = [];
  DepositAddressOut? _depositAddress;
  List<WalletTransactionOut> _transactions = [];
  List<WithdrawalOut> _withdrawals = [];

  bool _loading = true;
  bool _submitting = false;
  Failure? _error;
  String? _feedback;
  bool _feedbackError = false;
  String? _pendingClientWithdrawalId;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final gw = _gateway;
    final summary = await gw.getWalletSummary();
    final wallets = await gw.getWallets();
    final networks = await gw.getWalletNetworks();
    final txs = await gw.getWalletTransactions(limit: 25);
    final wds = await gw.getWithdrawals(limit: 25);

    final netList = networks.valueOrNull ?? [];
    final activeChain =
        netList.any((n) => n.key == _selectedChain) || netList.isEmpty
        ? _selectedChain
        : netList.first.key;
    final dep = await gw.getDepositAddress(activeChain);

    if (!mounted) return;
    setState(() {
      _summary = summary.valueOrNull ?? _summary;
      _wallets = wallets.valueOrNull ?? _wallets;
      _networks = netList;
      _selectedChain = activeChain;
      _depositAddress = dep.valueOrNull ?? _depositAddress;
      _transactions = txs.valueOrNull?.items ?? _transactions;
      _withdrawals = wds.valueOrNull?.items ?? _withdrawals;
      if (!silent) {
        _loading = false;
        _error = wallets.errorOrNull ?? summary.errorOrNull;
      }
    });
  }

  Future<void> _selectChain(String chain) async {
    setState(() => _selectedChain = chain);
    final dep = await _gateway.getDepositAddress(chain);
    if (!mounted) return;
    if (dep case Success(:final value)) {
      setState(() => _depositAddress = value);
    }
  }

  String _nextClientWithdrawalId() {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final rnd = Random().nextInt(999999).toString().padLeft(6, '0');
    return 'qc_wd_${ts}_$rnd';
  }

  Future<void> _submitWithdrawal() async {
    final user = ref.read(authControllerProvider).user;
    if (user == null || !user.isKycApproved) {
      setState(() {
        _feedback =
            'Identity verification (KYC) must be approved before withdrawing.';
        _feedbackError = true;
      });
      return;
    }

    final amount = Decimal.tryParse(_amountCtrl.text.trim());
    final toAddress = _addressCtrl.text.trim();
    if (amount == null || amount <= Decimal.zero) {
      setState(() {
        _feedback = 'Enter a valid withdrawal amount greater than zero.';
        _feedbackError = true;
      });
      return;
    }
    if (toAddress.length < 8) {
      setState(() {
        _feedback = 'Enter a valid destination wallet address.';
        _feedbackError = true;
      });
      return;
    }

    final clientId = _pendingClientWithdrawalId ?? _nextClientWithdrawalId();
    setState(() {
      _submitting = true;
      _feedback = null;
      _pendingClientWithdrawalId = clientId;
    });

    final result = await _gateway.requestWithdrawal(
      chain: _selectedChain,
      asset: _selectedAsset,
      amount: amount,
      toAddress: toAddress,
      clientWithdrawalId: clientId,
    );
    if (!mounted) return;

    switch (result) {
      case Success(:final value):
        _amountCtrl.clear();
        _addressCtrl.clear();
        setState(() {
          _submitting = false;
          _pendingClientWithdrawalId = null;
          _feedback =
              'Withdrawal ${value.id} submitted (${value.amount} ${value.asset}).';
          _feedbackError = false;
        });
        await _load(silent: true);
      case Err(:final error):
        setState(() {
          _submitting = false;
          _feedback = error.message;
          _feedbackError = true;
        });
    }
  }

  Future<void> _cancelWithdrawal(WithdrawalOut item) async {
    final confirmed = await showConfirmSheet(
      context,
      title: 'Cancel withdrawal?',
      description:
          'Cancel pending withdrawal of ${item.amount} ${item.asset} on ${item.chain}?',
      confirmLabel: 'Cancel Withdrawal',
      danger: true,
    );
    if (confirmed != true || !mounted) return;
    final res = await _gateway.cancelWithdrawal(item.id);
    if (!mounted) return;
    setState(() {
      _feedback = res.isSuccess
          ? 'Withdrawal ${item.id} cancelled.'
          : (res.errorOrNull?.message ?? 'Unable to cancel withdrawal.');
      _feedbackError = !res.isSuccess;
    });
    await _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final auth = ref.watch(authControllerProvider);
    final kycApproved = auth.user?.isKycApproved ?? false;

    return AppScaffold(
      title: 'Wallets',
      subtitle: 'Multi-chain balances, USDT deposits & withdrawals',
      titleLeading: IconButton(
        tooltip: 'Back',
        onPressed: () =>
            context.canPop() ? context.pop() : context.go(AppRoutes.more),
        icon: Icon(Icons.arrow_back, color: c.textPrimary),
      ),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_summary != null) ...[
            Row(
              children: [
                Expanded(
                  child: AppCard(
                    padding: 12,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Assets', style: AppText.captionSmall.copyWith(color: c.textMuted)),
                        const SizedBox(height: 2),
                        Text(
                          '${_summary!.totalAssets}',
                          style: AppText.cardTitle.copyWith(color: c.textPrimary),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppCard(
                    padding: 12,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Networks', style: AppText.captionSmall.copyWith(color: c.textMuted)),
                        const SizedBox(height: 2),
                        Text(
                          '${_summary!.networks}',
                          style: AppText.cardTitle.copyWith(color: c.textPrimary),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppCard(
                    padding: 12,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Pending', style: AppText.captionSmall.copyWith(color: c.textMuted)),
                        const SizedBox(height: 2),
                        Text(
                          '${_summary!.pendingWithdrawals}',
                          style: AppText.cardTitle.copyWith(color: c.accentText),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (id, label) in const [
                ('balances', 'Balances'),
                ('deposit', 'Deposit'),
                ('withdraw', 'Withdraw'),
                ('transactions', 'Transactions'),
              ])
                MiniPill(
                  label: label,
                  selected: _tab == id,
                  onTap: () => setState(() => _tab = id),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_feedback != null) ...[
            AppCard(
              padding: 12,
              child: Text(
                _feedback!,
                style: AppText.caption.copyWith(
                  color: _feedbackError ? c.negative : c.positive,
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (_loading)
            const DataStateView(
              state: DataStateKind.loading,
              title: 'Loading wallets…',
            )
          else if (_error != null && _wallets.isEmpty)
            DataStateView(
              state: DataStateKind.failed,
              title: 'Unable to load wallets',
              message: _error!.message,
              onRetry: _load,
            )
          else if (_tab == 'balances')
            AppCard(
              title: 'Wallet Balances',
              subtitle: 'Available and locked balances by chain',
              child: _wallets.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No wallet balances yet',
                    )
                  : Column(
                      children: [
                        for (final w in _wallets) ...[
                          InfoRow(
                            title: '${w.asset} · ${w.chainName}',
                            subtitle:
                                'Avail ${w.available} · Locked ${w.locked}'
                                '${w.address != null ? '\n${w.address}' : ''}',
                            trailing: Text(
                              '${w.total} ${w.asset}',
                              style: AppText.mono.copyWith(
                                color: c.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const RowDivider(),
                        ],
                      ],
                    ),
            )
          else if (_tab == 'deposit')
            AppCard(
              title: 'USDT Deposit Address',
              subtitle: 'Select a network to view your deposit address',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final net in _networks)
                        MiniPill(
                          label: net.name,
                          selected: _selectedChain == net.key,
                          onTap: () => _selectChain(net.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_depositAddress != null) ...[
                    KeyValueRow(
                      label: 'Network',
                      value: _depositAddress!.chainName,
                    ),
                    KeyValueRow(
                      label: 'Address',
                      value: _depositAddress!.address,
                    ),
                    const SizedBox(height: 10),
                    SecondaryButton(
                      label: 'Copy Deposit Address',
                      icon: Icons.copy_outlined,
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: _depositAddress!.address),
                        );
                        setState(() {
                          _feedback = 'Deposit address copied to clipboard.';
                          _feedbackError = false;
                        });
                      },
                    ),
                  ] else
                    const DataStateView(
                      state: DataStateKind.empty,
                      title: 'Select a network',
                    ),
                ],
              ),
            )
          else if (_tab == 'withdraw') ...[
            if (!kycApproved) ...[
              AppCard(
                title: 'KYC Verification Required',
                subtitle: 'Identity verification gates on-chain withdrawals',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Your KYC status is "${auth.user?.kycStatus ?? 'not_submitted'}". '
                      'Complete identity verification in Settings before requesting a withdrawal.',
                      style: AppText.caption.copyWith(color: c.textSecondary),
                    ),
                    const SizedBox(height: 10),
                    PrimaryButton(
                      label: 'Verify Identity (KYC)',
                      onPressed: () =>
                          context.push('${AppRoutes.settings}?tab=security'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            AppCard(
              title: 'Request Withdrawal',
              subtitle: 'Idempotent withdrawal request with client_withdrawal_id',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final net in _networks)
                        MiniPill(
                          label: net.name,
                          selected: _selectedChain == net.key,
                          onTap: () => setState(() => _selectedChain = net.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    label: 'Asset',
                    initialValue: _selectedAsset,
                    onChanged: (v) =>
                        _selectedAsset = v.trim().isEmpty ? 'USDT' : v.trim().toUpperCase(),
                  ),
                  const SizedBox(height: 8),
                  AppTextField(
                    label: 'Amount',
                    controller: _amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    hint: 'e.g. 100.00',
                  ),
                  const SizedBox(height: 8),
                  AppTextField(
                    label: 'Destination Address',
                    controller: _addressCtrl,
                    hint: 'On-chain recipient address',
                  ),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    label: _submitting ? 'Submitting…' : 'Submit Withdrawal',
                    onPressed: (_submitting || !kycApproved) ? null : _submitWithdrawal,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'Recent Withdrawals',
              child: _withdrawals.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No withdrawals yet',
                    )
                  : Column(
                      children: [
                        for (final wd in _withdrawals) ...[
                          InfoRow(
                            title: '${wd.amount} ${wd.asset} (${wd.chain})',
                            subtitle:
                                'To ${wd.toAddress} · ${formatUtcDate(wd.createdAt)}',
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppBadge(
                                  wd.status,
                                  tone: wd.status == 'confirmed'
                                      ? AppBadgeTone.success
                                      : wd.status == 'rejected'
                                      ? AppBadgeTone.danger
                                      : AppBadgeTone.neutral,
                                ),
                                if (wd.status == 'pending') ...[
                                  const SizedBox(width: 6),
                                  SecondaryButton(
                                    label: 'Cancel',
                                    compact: true,
                                    onPressed: () => _cancelWithdrawal(wd),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const RowDivider(),
                        ],
                      ],
                    ),
            ),
          ] else
            AppCard(
              title: 'Wallet Transactions',
              child: _transactions.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No transactions yet',
                    )
                  : Column(
                      children: [
                        for (final tx in _transactions) ...[
                          InfoRow(
                            title: '${tx.type.toUpperCase()} · ${tx.amount} ${tx.asset}',
                            subtitle:
                                '${tx.chain} · ${tx.direction} · ${formatUtcDate(tx.createdAt)}',
                            trailing: AppBadge(tx.status),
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
