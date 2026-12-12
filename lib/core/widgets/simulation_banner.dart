import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'brand_text.dart';

/// Persistent paper-trading notice (`SimulationBanner` on the website).
class SimulationBanner extends StatelessWidget {
  const SimulationBanner({this.quoteSeconds = 5, super.key});

  final int quoteSeconds;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'SIMULATION MODE',
                  style: AppText.kicker.copyWith(
                    color: c.accentText,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Virtual spot balances and simulated execution only.',
                  style: AppText.captionSmall.copyWith(color: c.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${quoteSeconds}s quote-age check',
              style: AppText.kicker.copyWith(color: c.textMuted, fontSize: 9),
            ),
          ),
        ],
      ),
    );
  }
}

/// Analytical-output disclaimer shown on Forecasts, Sentiment, Risk and
/// Research (website `DisclaimerFooter`).
class DisclaimerFooter extends StatelessWidget {
  const DisclaimerFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(color: c.border),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              style: AppText.captionSmall.copyWith(color: c.textMuted),
              children: [
                brandTextSpan(
                  context,
                  style: AppText.captionSmall.copyWith(color: c.textMuted),
                ),
                const TextSpan(
                  text:
                      ': Cryptocurrency Research & Risk Monitoring. Market '
                      'data, forecasts, and risk indicators are analytical '
                      'outputs and not financial advice.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Admin notice for admins signing in on mobile (web console is elsewhere).
class AdminWebBanner extends StatelessWidget {
  const AdminWebBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: c.accentSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.primary),
      ),
      child: Row(
        children: [
          Icon(
            Icons.admin_panel_settings_outlined,
            size: 18,
            color: c.accentText,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Admin tools are available on the web dashboard.',
              style: AppText.caption.copyWith(color: c.accentText),
            ),
          ),
        ],
      ),
    );
  }
}
