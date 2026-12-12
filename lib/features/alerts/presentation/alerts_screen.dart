import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/errors/failure.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';

class AlertsScreen extends ConsumerStatefulWidget {
  const AlertsScreen({super.key});

  @override
  ConsumerState<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends ConsumerState<AlertsScreen> {
  List<NotificationOut> _items = [];
  bool _unreadOnly = false;
  bool _loading = true;
  Failure? _error;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await _gateway.getNotifications(
      limit: 50,
      unreadOnly: _unreadOnly,
    );
    if (!mounted) return;
    setState(() {
      _items = result.valueOrNull?.items ?? [];
      _error = result.errorOrNull;
      _loading = false;
    });
    ref.invalidate(unreadNotificationsProvider);
  }

  Future<void> _markRead(NotificationOut item) async {
    if (item.isRead) return;
    await _gateway.markNotificationRead(item.id);
    await _load();
  }

  Future<void> _markAll() async {
    await _gateway.markAllNotificationsRead();
    await _load();
  }

  Future<void> _open(NotificationOut item) async {
    await _markRead(item);
    if (!mounted) return;
    final c = context.colors;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.title,
                      style: AppText.cardTitle.copyWith(color: c.textPrimary),
                    ),
                  ),
                  AppBadge(item.type),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                item.body,
                style: AppText.body.copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: 8),
              Text(
                formatUtcDate(item.createdAt),
                style: AppText.mono.copyWith(color: c.textMuted, fontSize: 10),
              ),
              const SizedBox(height: 14),
              _DestinationButton(data: item.data),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final unread = _items.where((n) => !n.isRead).length;
    return AppScaffold(
      title: 'Alerts',
      subtitle: 'Inbox and notification history',
      titleLeading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: Icon(Icons.arrow_back, color: c.textPrimary),
      ),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 4,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              MiniPill(
                label: 'All',
                selected: !_unreadOnly,
                onTap: () {
                  setState(() => _unreadOnly = false);
                  _load();
                },
              ),
              MiniPill(
                label: 'Unread',
                selected: _unreadOnly,
                onTap: () {
                  setState(() => _unreadOnly = true);
                  _load();
                },
              ),
              if (unread > 0)
                SecondaryButton(
                  label: 'Mark all read',
                  compact: true,
                  onPressed: _markAll,
                ),
            ],
          ),
          const SizedBox(height: 10),
          AppCard(
            title: 'In-App Alerts & Notifications',
            subtitle: 'Retained even if external push delivery fails',
            child: _loading
                ? const DataStateView(
                    state: DataStateKind.loading,
                    title: 'Loading notifications...',
                  )
                : _error != null
                ? DataStateView(
                    state: _error is NetworkFailure
                        ? DataStateKind.disconnected
                        : DataStateKind.failed,
                    message: _error!.message,
                    onRetry: _load,
                  )
                : _items.isEmpty
                ? DataStateView(
                    state: DataStateKind.empty,
                    title: _unreadOnly
                        ? 'No unread notifications'
                        : 'No notifications',
                  )
                : Column(
                    children: [
                      for (final item in _items) ...[
                        InfoRow(
                          title: item.title,
                          subtitle:
                              '${item.body} · ${formatUtcDate(item.createdAt)}',
                          trailing: item.isRead
                              ? const AppBadge('Read')
                              : const AppBadge(
                                  'Unread',
                                  tone: AppBadgeTone.info,
                                ),
                          onTap: () => _open(item),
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

class _DestinationButton extends StatelessWidget {
  const _DestinationButton({required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final symbol = data['symbol']?.toString();
    final type = data['type']?.toString() ?? '';
    String? destination;
    String? label;
    if (type.contains('order') || data['orderId'] != null) {
      destination = AppRoutes.trade;
      label = 'Open paper trading';
    } else if (type.contains('signal') || type.contains('forecast')) {
      destination = AppRoutes.forecasts;
      label = 'Open forecasts';
    } else if (type.contains('risk') || type.contains('fraud')) {
      destination = AppRoutes.risk;
      label = 'Open risk analysis';
    } else if (type.contains('whale') || type.contains('onchain')) {
      destination = AppRoutes.onchain;
      label = 'Open on-chain intelligence';
    } else if (symbol != null) {
      destination = AppRoutes.markets;
      label = 'Open markets';
    }
    if (destination == null) return const SizedBox.shrink();
    return PrimaryButton(
      label: label!,
      onPressed: () {
        Navigator.of(context).pop();
        context.push(destination!);
      },
    );
  }
}
