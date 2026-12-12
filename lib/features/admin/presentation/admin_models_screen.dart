import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import 'admin_shell.dart';

class AdminModelsScreen extends ConsumerStatefulWidget {
  const AdminModelsScreen({super.key});

  @override
  ConsumerState<AdminModelsScreen> createState() => _AdminModelsScreenState();
}

class _AdminModelsScreenState extends ConsumerState<AdminModelsScreen> {
  final _overrideJson = TextEditingController(text: '{"value": "manual"}');
  final _techWeight = TextEditingController(text: '0.5');
  final _whaleWeight = TextEditingController(text: '0.25');
  final _sentWeight = TextEditingController(text: '0.25');

  List<ModelControlOut> _models = [];
  String? _overrideTarget;
  String? _overrideError;
  String? _weightMsg;
  bool _loading = true;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _overrideJson.dispose();
    _techWeight.dispose();
    _whaleWeight.dispose();
    _sentWeight.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final gateway = _gateway;
    final models = await gateway.getModels();
    final weights = await gateway.getPredictionWeights();
    if (!mounted) return;
    setState(() {
      _models = models.valueOrNull ?? [];
      final w = weights.valueOrNull;
      if (w != null) {
        _techWeight.text = w.technical.toString();
        _whaleWeight.text = w.whale.toString();
        _sentWeight.text = w.sentiment.toString();
      }
      _loading = false;
    });
  }

  Future<void> _modelAction(ModelControlOut model, String action) async {
    final result = switch (action) {
      'pause' => await _gateway.pauseModel(model.name),
      'resume' => await _gateway.resumeModel(model.name),
      _ => await _gateway.clearOverride(model.name),
    };
    if (!mounted) return;
    if (result case Err(:final error)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
    await _load();
  }

  Future<void> _openOverride(ModelControlOut model) async {
    setState(() {
      _overrideTarget = model.name;
      _overrideError = null;
      _overrideJson.text = '{"value": "manual"}';
    });
    final confirmed = await showConfirmSheet(
      context,
      title: 'Override ${model.name}',
      description: 'Provide a JSON override object (applied for 60 minutes).',
      confirmLabel: 'Apply Override',
      child: AppTextField(
        hint: '{"value": "manual"}',
        controller: _overrideJson,
        minLines: 3,
        maxLines: 4,
      ),
    );
    if (confirmed != true || !mounted) {
      setState(() => _overrideTarget = null);
      return;
    }
    try {
      final parsed = jsonDecode(_overrideJson.text);
      if (parsed is! Map<String, dynamic>) {
        throw const FormatException('Expected a JSON object.');
      }
      final result = await _gateway.overrideModel(
        model.name,
        parsed,
        expiresInMinutes: 60,
      );
      if (!mounted) return;
      if (result case Err(:final error)) {
        setState(() => _overrideError = error.message);
      } else {
        setState(() {
          _overrideTarget = null;
          _overrideError = null;
        });
      }
      await _load();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _overrideError = 'Enter a valid JSON object for the override payload.';
      });
    }
  }

  Future<void> _saveWeights() async {
    final technical = Decimal.tryParse(_techWeight.text);
    final whale = Decimal.tryParse(_whaleWeight.text);
    final sentiment = Decimal.tryParse(_sentWeight.text);
    if (technical == null || whale == null || sentiment == null) {
      setState(() => _weightMsg = 'Enter numeric weights.');
      return;
    }
    final sum = technical + whale + sentiment;
    if ((sum - Decimal.one).abs() > Decimal.parse('0.01')) {
      setState(() => _weightMsg = 'Weights must sum to 1.0.');
      return;
    }
    final result = await _gateway.updatePredictionWeights(
      technical: technical,
      whale: whale,
      sentiment: sentiment,
    );
    if (!mounted) return;
    setState(() {
      _weightMsg = switch (result) {
        Success() => 'Forecasting signal weights updated.',
        Err(:final error) => error.message,
      };
    });
  }

  Future<void> _refreshForecasts() async {
    final result = await _gateway.refreshPredictions();
    if (!mounted) return;
    setState(() {
      _weightMsg = switch (result) {
        Success() => 'Forecast refresh triggered.',
        Err(:final error) => error.message,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AdminShell(
      title: 'Model Controls',
      subtitle: 'Pause, resume, override, or configure forecasting weights',
      current: 'models',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            title: 'Registered AI Models',
            subtitle:
                'Training never auto-deploys; overrides require admin action',
            action: SecondaryButton(
              label: 'Refresh',
              compact: true,
              onPressed: _refreshForecasts,
            ),
            child: _loading
                ? const DataStateView(
                    state: DataStateKind.loading,
                    title: 'Loading model controls…',
                  )
                : _models.isEmpty
                ? const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No model controls registered',
                  )
                : Column(
                    children: [
                      for (final model in _models) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      model.name,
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
                                    model.paused ? 'Paused' : 'Active',
                                    tone: model.paused
                                        ? AppBadgeTone.warning
                                        : AppBadgeTone.success,
                                  ),
                                  if (model.overrideActive) ...[
                                    const SizedBox(width: 4),
                                    const AppBadge(
                                      'Override',
                                      tone: AppBadgeTone.info,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${model.module} · Runs: ${model.runs} · '
                                'Last run: ${formatUtcDate(model.lastRunAt)}',
                                style: AppText.captionSmall.copyWith(
                                  color: c.textMuted,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  SecondaryButton(
                                    label: model.paused ? 'Resume' : 'Pause',
                                    compact: true,
                                    onPressed: () => _modelAction(
                                      model,
                                      model.paused ? 'resume' : 'pause',
                                    ),
                                  ),
                                  PrimaryButton(
                                    label: 'Set Override',
                                    compact: true,
                                    onPressed: () => _openOverride(model),
                                  ),
                                  if (model.overrideActive)
                                    SecondaryButton(
                                      label: 'Rollback',
                                      compact: true,
                                      danger: true,
                                      onPressed: () =>
                                          _modelAction(model, 'clear'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const RowDivider(),
                      ],
                      if (_overrideError != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          _overrideError!,
                          style: AppText.captionSmall.copyWith(
                            color: c.negative,
                          ),
                        ),
                      ],
                      if (_overrideTarget != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Override target: $_overrideTarget',
                            style: AppText.mono.copyWith(
                              color: c.textMuted,
                              fontSize: 9,
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 10),
          AppCard(
            title: 'Forecasting Signal Weights',
            subtitle: 'Must sum to 1.0 (Technical + Whale + Sentiment)',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        label: 'Technical',
                        controller: _techWeight,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: AppTextField(
                        label: 'Whale',
                        controller: _whaleWeight,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                AppTextField(
                  label: 'Sentiment',
                  controller: _sentWeight,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                const SizedBox(height: 10),
                PrimaryButton(label: 'Save Weights', onPressed: _saveWeights),
                if (_weightMsg != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _weightMsg!,
                    style: AppText.captionSmall.copyWith(color: c.accentText),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
