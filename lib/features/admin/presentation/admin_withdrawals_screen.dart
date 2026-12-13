import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import 'admin_shell.dart';

class AdminWithdrawalsScreen extends ConsumerStatefulWidget {
  const AdminWithdrawalsScreen({super.key});

  @override
  ConsumerState<AdminWithdrawalsScreen> createState() =>
      _AdminWithdrawalsScreenState();
}

class _AdminWithdrawalsScreenState
    extends ConsumerState<AdminWithdrawalsScreen> {
  List<HotWalletOut> _hotWallets = [];
  List<WithdrawalOut> _withdrawals = [];
  String _statusFilter = 'pending';
  bool _loading = true;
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
    final hot = await gw.getAdminHotWallets();
    final wds = await gw.getAdminWithdrawals(status: _statusFilter, limit: 50);
    if (!mounted) return;
    setState(() {
      _hotWallets = hot.valueOrNull ?? _hotWallets;
      _withdrawals = wds.valueOrNull?.items ?? [];
      _loading = false;
    });
  }

  Future<void> _decide(WithdrawalOut wd, bool approve) async {
    final noteCtrl = TextEditingController();
    final confirmed = await showConfirmSheet(
      context,
      title: '${approve ? 'Approve' : 'Reject'} withdrawal?',
      description: '${wd.amount} ${wd.asset} to ${wd.toAddress}',
      confirmLabel: approve ? 'Approve' : 'Reject',
      danger: !approve,
      child: AppTextField(label: 'Admin note (optional)', controller: noteCtrl),
    );
    final note = noteCtrl.text.trim();
    noteCtrl.dispose();
    if (confirmed != true || !mounted) return;

    final res = await _gateway.decideWithdrawal(
      wd.id,
      approve: approve,
      note: note.isEmpty ? null : note,
    );
    if (!mounted) return;
    setState(() {
      _feedback = res.isSuccess
          ? 'Withdrawal ${wd.id} ${approve ? 'approved' : 'rejected'}.'
          : (res.errorOrNull?.message ?? 'Action failed.');
    });
    await _load(silent: true);
  }

  Future<void> _markSent(WithdrawalOut wd) async {
    final hashCtrl = TextEditingController();
    final confirmed = await showConfirmSheet(
      context,
      title: 'Mark withdrawal sent',
      description: 'Provide the broadcast transaction hash for ${wd.id}.',
      confirmLabel: 'Mark Sent',
      child: AppTextField(label: 'Transaction hash', controller: hashCtrl),
    );
    final txHash = hashCtrl.text.trim();
    hashCtrl.dispose();
    if (confirmed != true || txHash.isEmpty || !mounted) return;

    final res = await _gateway.markWithdrawalSent(wd.id, txHash);
    if (!mounted) return;
    setState(() {
      _feedback = res.isSuccess
          ? 'Withdrawal ${wd.id} marked as sent.'
          : (res.errorOrNull?.message ?? 'Failed to mark sent.');
    });
    await _load(silent: true);
  }

  Future<void> _scanDeposits() async {
    final res = await _gateway.scanDeposits();
    if (!mounted) return;
    setState(() {
      _feedback = res.isSuccess
          ? 'Deposit scan completed: ${res.valueOrNull}'
          : (res.errorOrNull?.message ?? 'Scan failed.');
    });
    await _load(silent: true);
  }

  Future<void> _runSweep() async {
    final res = await _gateway.runSweep();
    if (!mounted) return;
    setState(() {
      _feedback = res.isSuccess
          ? 'Sweep completed: ${res.valueOrNull}'
          : (res.errorOrNull?.message ?? 'Sweep failed.');
    });
    await _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AdminShell(
      title: 'Withdrawals & Hot Wallets',
      subtitle: 'Treasury monitoring, deposit scans, and withdrawal approvals',
      current: 'withdrawals',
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
            title: 'Hot Wallets',
            subtitle: 'Chain treasury balances and sweep controls',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SecondaryButton(
                      label: 'Scan Deposits',
                      compact: true,
                      onPressed: _scanDeposits,
                    ),
                    const SizedBox(width: 8),
                    PrimaryButton(
                      label: 'Run Sweep',
                      compact: true,
                      onPressed: _runSweep,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_hotWallets.isEmpty)
                  const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No hot wallets configured',
                  )
                else
                  Column(
                    children: [
                      for (final hw in _hotWallets) ...[
                        InfoRow(
                          title: '${hw.chainName} · ${hw.asset}',
                          subtitle: hw.address,
                          trailing: AppBadge(
                            '${hw.balance} ${hw.asset}',
                            tone: hw.low
                                ? AppBadgeTone.danger
                                : AppBadgeTone.success,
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
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final st in const [
                'pending',
                'approved',
                'broadcast',
                'confirmed',
                'rejected',
                'all',
              ])
                MiniPill(
                  label: st,
                  selected: _statusFilter == st,
                  onTap: () {
                    setState(() => _statusFilter = st);
                    _load();
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          AppCard(
            title: 'Withdrawal Queue',
            child: _loading
                ? const DataStateView(
                    state: DataStateKind.loading,
                    title: 'Loading withdrawals…',
                  )
                : _withdrawals.isEmpty
                ? const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No withdrawals in this queue',
                  )
                : Column(
                    children: [
                      for (final wd in _withdrawals) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${wd.amount} ${wd.asset} (${wd.chain})',
                                      style: AppText.body.copyWith(
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  AppBadge(wd.status),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'To: ${wd.toAddress}\nCreated: ${formatUtcDate(wd.createdAt)}',
                                style: AppText.captionSmall.copyWith(
                                  color: c.textMuted,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  if (wd.status == 'pending') ...[
                                    PrimaryButton(
                                      label: 'Approve',
                                      compact: true,
                                      onPressed: () => _decide(wd, true),
                                    ),
                                    const SizedBox(width: 6),
                                    SecondaryButton(
                                      label: 'Reject',
                                      compact: true,
                                      danger: true,
                                      onPressed: () => _decide(wd, false),
                                    ),
                                  ] else if (wd.status == 'approved')
                                    PrimaryButton(
                                      label: 'Mark Sent',
                                      compact: true,
                                      onPressed: () => _markSent(wd),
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
        ],
      ),
    );
  }
}
