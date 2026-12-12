import 'package:decimal/decimal.dart';
import 'package:intl/intl.dart';

import '../backend/backend_gateway.dart';

/// Number, currency, percent and UTC date formatting copied from the
/// website's `src/lib/format.ts`.
String formatCurrency(
  Decimal? value, {
  String currency = 'USD',
  int decimals = 2,
}) {
  if (value == null) return '-';
  final fractionDigits = value.abs() < Decimal.one && value != Decimal.zero
      ? 6
      : decimals;
  final symbol = currency == 'USD' ? r'$' : '$currency ';
  final formatted = NumberFormat.currency(
    locale: 'en_US',
    symbol: symbol,
    decimalDigits: fractionDigits,
  ).format(value.toDouble());
  return formatted;
}

String formatNumber(Decimal? value, {int decimals = 2}) {
  if (value == null) return '-';
  return NumberFormat.decimalPatternDigits(
    locale: 'en_US',
    decimalDigits: decimals,
  ).format(value.toDouble());
}

String formatCompact(Decimal? value) {
  if (value == null) return '-';
  return NumberFormat.compact(locale: 'en_US').format(value.toDouble());
}

String formatUsdCompact(Decimal? value) =>
    value == null ? '-' : '\$${formatCompact(value)}';

String formatPercent(Decimal? value, {int decimals = 2}) {
  if (value == null) return '-';
  final sign = value > Decimal.zero ? '+' : '';
  return '$sign${value.toStringAsFixed(decimals)}%';
}

String formatUtcDate(DateTime? iso) {
  if (iso == null) return '-';
  final utc = iso.toUtc();
  final formatted = DateFormat('dd MMM yyyy, HH:mm:ss').format(utc);
  return '$formatted UTC';
}

String formatUtcShort(DateTime? iso) {
  if (iso == null) return '-';
  return '${DateFormat('HH:mm:ss').format(iso.toUtc())} UTC';
}

String formatUtcDateTimeShort(DateTime? iso) {
  if (iso == null) return '-';
  return '${DateFormat('dd MMM HH:mm').format(iso.toUtc())} UTC';
}

int? formatAgeSeconds(DateTime? iso, {DateTime? now}) {
  if (iso == null) return null;
  final diff = (now ?? DateTime.now().toUtc()).difference(iso.toUtc());
  return diff.inSeconds < 0 ? 0 : diff.inSeconds;
}

/// Market feed is stale after 10 s without a valid event.
bool isMarketStale(DateTime? iso, {DateTime? now}) {
  final age = formatAgeSeconds(iso, now: now);
  if (age == null) return true;
  return age > BackendConfig.staleMarketSeconds;
}

/// Paper orders are blocked when the quote is older than 5 s.
bool isQuoteStale(DateTime? iso, {DateTime? now}) {
  final age = formatAgeSeconds(iso, now: now);
  if (age == null) return true;
  return age > BackendConfig.staleQuoteSeconds;
}

bool isValidEthAddress(String value) =>
    RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(value.trim());

bool isValidEthTxHash(String value) =>
    RegExp(r'^0x[a-fA-F0-9]{64}$').hasMatch(value.trim());

String shortenHash(String? value, {int head = 6, int tail = 4}) {
  if (value == null || value.isEmpty) return '-';
  if (value.length <= head + tail + 3) return value;
  return '${value.substring(0, head)}…${value.substring(value.length - tail)}';
}

String cleanSourceName(String? name) {
  if (name == null || name.trim().isEmpty) return 'News';
  final short = name.split(RegExp(r'[:|\u2013\u2014-]')).first.trim();
  final source = short.isEmpty ? name.trim() : short;
  return source.length > 24 ? '${source.substring(0, 22).trim()}…' : source;
}
