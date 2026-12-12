import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../backend/backend_gateway.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../utils/formatters.dart';

/// +/- coloured percent.
class ChangeText extends StatelessWidget {
  const ChangeText(
    this.value, {
    this.fontSize = 12,
    this.showZeroAsNeutral = true,
    super.key,
  });

  final Decimal? value;
  final int fontSize;
  final bool showZeroAsNeutral;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final positive = value != null && value! > Decimal.zero;
    final negative = value != null && value! < Decimal.zero;
    final color = positive
        ? c.accentText
        : negative
        ? c.negative
        : (showZeroAsNeutral ? c.textMuted : c.accentText);
    return Text(
      formatPercent(value),
      style: AppText.mono.copyWith(color: color, fontSize: fontSize.toDouble()),
    );
  }
}

/// Monospace price with compact decimals.
class PriceText extends StatelessWidget {
  const PriceText(this.value, {this.fontSize = 12, this.color, super.key});

  final Decimal? value;
  final int fontSize;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Text(
      formatCurrency(value),
      style: AppText.mono.copyWith(
        color: color ?? c.textPrimary,
        fontSize: fontSize.toDouble(),
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

/// Compact asset row for lists (name, price, change, volume).
class AssetRowTile extends StatelessWidget {
  const AssetRowTile({
    required this.asset,
    this.ticker,
    this.onTap,
    this.onTrade,
    this.trailing,
    super.key,
  });

  final AssetRow asset;
  final BinanceLiveTicker? ticker;
  final VoidCallback? onTap;
  final VoidCallback? onTrade;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final price = ticker?.price ?? asset.price;
    final change = ticker?.change24hPct ?? asset.change24hPct;
    final volume = ticker?.volume24h ?? asset.volume24h;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        asset.symbol,
                        style: AppText.body.copyWith(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          asset.name,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.captionSmall.copyWith(
                            color: c.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatUsdCompact(volume),
                    style: AppText.mono.copyWith(
                      color: c.textMuted,
                      fontSize: 9.5,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  PriceText(price),
                  const SizedBox(height: 2),
                  ChangeText(change, fontSize: 10),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 6), trailing!],
            if (onTrade != null) ...[
              const SizedBox(width: 6),
              GestureDetector(
                onTap: onTrade,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Trade',
                    style: AppText.kicker.copyWith(
                      color: c.accentText,
                      fontSize: 9,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Underlined divider list.
class RowDivider extends StatelessWidget {
  const RowDivider({super.key});

  @override
  Widget build(BuildContext context) =>
      Divider(color: context.colors.border, height: 1);
}
