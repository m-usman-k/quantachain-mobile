// =============================================================================
// QuantaChain backend gateway.
//
// THE ONLY file in the app that talks to anything outside it: the FastAPI
// backend (REST + WebSocket), Binance public market data (REST + WebSocket),
// and the realtime channel. Everything else goes through the interfaces below.
//
// Sections:
//   1. BackendConfig
//   2. Endpoints
//   3. DTOs
//   4. BackendGateway interface + Result
//   5. Binance public market data
//   6. HttpBackendGateway
//   7. MockBackendGateway
//   8. Riverpod providers
// =============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../errors/error_mapper.dart';
import '../errors/failure.dart';

// ===== 1. BackendConfig =====

/// Runtime configuration. Everything is a `--dart-define` with a fallback.
class BackendConfig {
  const BackendConfig._();

  /// Mock mode is for demos and UI tests only; the real backend is default.
  static const bool useMock = bool.fromEnvironment(
    'USE_MOCK',
    defaultValue: false,
  );

  /// REST host (no `/api/v1` suffix). Defaults to the deployed FastAPI backend.
  static const String restBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://16.16.208.80.nip.io',
  );

  static const String wsBaseUrl = String.fromEnvironment(
    'WS_BASE_URL',
    defaultValue: 'wss://16.16.208.80.nip.io',
  );

  static const String apiVersion = '/api/v1';

  static String get apiBaseUrl {
    final base = restBaseUrl.replaceFirst(RegExp(r'/+$'), '');
    return base.endsWith(apiVersion) ? base : '$base$apiVersion';
  }

  /// Origin of the backend without the API version (for file downloads).
  static String get backendOrigin {
    final base = restBaseUrl.replaceFirst(RegExp(r'/+$'), '');
    return base.endsWith(apiVersion)
        ? base.substring(0, base.length - apiVersion.length)
        : base;
  }

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 20);
  static const Duration orderSubmitTimeout = Duration(seconds: 15);

  /// A market feed is stale after 10 s without a valid event (§4.1).
  static const int staleMarketSeconds = int.fromEnvironment(
    'STALE_MARKET_SECONDS',
    defaultValue: 10,
  );

  /// A paper order is blocked when the quote is older than 5 s.
  static const int staleQuoteSeconds = int.fromEnvironment(
    'STALE_QUOTE_SECONDS',
    defaultValue: 5,
  );

  static const Duration staleMarketThreshold = Duration(
    seconds: staleMarketSeconds,
  );
  static const Duration staleQuoteThreshold = Duration(
    seconds: staleQuoteSeconds,
  );

  static const int maxRetries = 3;
  static const Duration retryBaseDelay = Duration(milliseconds: 500);
  static const Duration retryMaxDelay = Duration(seconds: 4);

  static const String currentAppVersion = '1.0.0';
  static const String appMinVersion = String.fromEnvironment(
    'APP_MIN_VERSION',
    defaultValue: '0.1.0',
  );

  /// The backend has no push-device endpoint yet; Supabase/FCM stay off until
  /// it does (see docs/BACKEND_CHANGES_NEEDED.md).
  static const bool enableRemotePush = bool.fromEnvironment(
    'ENABLE_REMOTE_PUSH',
    defaultValue: false,
  );

  /// Binance public market data (no API keys), copied from the website.
  static const List<String> binanceRestBases = [
    'https://data-api.binance.vision/api/v3',
    'https://api.binance.com/api/v3',
  ];
  static const List<String> binanceWsBases = [
    'wss://data-stream.binance.vision',
    'wss://stream.binance.com:9443',
  ];
}

// ===== 2. Endpoints =====

/// Every REST path used by the app, grouped by backend module.
class Endpoints {
  const Endpoints._();

  // Auth & account.
  static const String register = '/auth/register';
  static const String login = '/auth/login';
  static const String mfaVerify = '/auth/mfa/verify';
  static String oauthStart(String provider) => '/auth/oauth/$provider/start';
  static String oauthCallback(String provider) =>
      '/auth/oauth/$provider/callback';
  static const String refresh = '/auth/refresh';
  static const String logout = '/auth/logout';
  static const String passwordForgot = '/auth/password/forgot';
  static const String passwordReset = '/auth/password/reset';
  static const String passwordChange = '/auth/password';
  static const String me = '/auth/me';
  static const String mfaSetup = '/auth/mfa/setup';
  static const String mfaEnable = '/auth/mfa/enable';
  static const String mfaDisable = '/auth/mfa/disable';
  static const String mfaRecoveryCodes = '/auth/mfa/recovery-codes';
  static const String sessions = '/auth/sessions';
  static String session(String id) =>
      '/auth/sessions/${Uri.encodeComponent(id)}';
  static const String apiKeys = '/auth/api-keys';
  static String apiKey(String id) =>
      '/auth/api-keys/${Uri.encodeComponent(id)}';
  static const String audit = '/auth/audit';
  static const String kycStatus = '/auth/kyc/status';
  static const String kycSubmit = '/auth/kyc/submit';

  // Market.
  static const String marketOverview = '/market/overview';
  static const String marketAssets = '/market/assets';
  static String marketCandles(String symbol) =>
      '/market/assets/${Uri.encodeComponent(symbol)}/candles';
  static String marketIndicators(String symbol) =>
      '/market/assets/${Uri.encodeComponent(symbol)}/indicators';
  static String marketDepth(String symbol) =>
      '/market/assets/${Uri.encodeComponent(symbol)}/depth';
  static String marketAsset(String symbol) =>
      '/market/assets/${Uri.encodeComponent(symbol)}';
  static const String marketNews = '/market/news';
  static const String marketSocial = '/market/social';
  static const String marketIngestion = '/market/ingestion';
  static String marketIngestionSource(String name) =>
      '/market/ingestion/sources/${Uri.encodeComponent(name)}';

  // On-chain.
  static const String onchainTransfers = '/onchain/transfers';
  static String onchainTransfer(String txHash) =>
      '/onchain/transfers/${Uri.encodeComponent(txHash)}';
  static String wallet(String address) =>
      '/onchain/wallets/${Uri.encodeComponent(address)}';
  static String walletGraph(String address) =>
      '/onchain/wallets/${Uri.encodeComponent(address)}/graph';
  static const String clusters = '/onchain/clusters';
  static String netflow(String symbol) =>
      '/onchain/netflow/${Uri.encodeComponent(symbol)}';
  static const String wsOnchain = '/ws/onchain';

  // Sentiment.
  static const String sentimentOverview = '/sentiment/overview';
  static const String sentimentHistory = '/sentiment/history';
  static const String sentimentHeatmap = '/sentiment/heatmap';
  static const String sentimentEvents = '/sentiment/events';
  static const String sentimentCorrelation = '/sentiment/correlation';
  static const String sentimentAnalyze = '/sentiment/analyze';

  // Predictions.
  static const String predictions = '/predictions';
  static String prediction(String symbol) =>
      '/predictions/${Uri.encodeComponent(symbol)}';
  static String predictionHistory(String symbol) =>
      '/predictions/${Uri.encodeComponent(symbol)}/history';
  static String predictionVolatility(String symbol) =>
      '/predictions/${Uri.encodeComponent(symbol)}/volatility';
  static String predictionReport(String symbol) =>
      '/predictions/${Uri.encodeComponent(symbol)}/report';
  static const String predictionSignals = '/predictions/signals';
  static const String predictionAccuracy = '/predictions/accuracy';
  static const String predictionReports = '/predictions/reports';
  static const String predictionWeights = '/predictions/weights';
  static const String predictionRefresh = '/predictions/refresh';

  // Fraud & risk.
  static const String fraudStats = '/fraud/stats';
  static String projectScore(String chain, String address) =>
      '/fraud/project-scores/${Uri.encodeComponent(chain)}/${Uri.encodeComponent(address)}';
  static const String fraudAlerts = '/fraud/alerts';
  static String acknowledgeAlert(String id) =>
      '/fraud/alerts/${Uri.encodeComponent(id)}/acknowledge';
  static const String watchedPairs = '/fraud/watched-pairs';
  static String watchedPair(String id) =>
      '/fraud/watched-pairs/${Uri.encodeComponent(id)}';
  static const String blacklist = '/fraud/blacklist';
  static String blacklistCheck(String address) =>
      '/fraud/blacklist/check/${Uri.encodeComponent(address)}';
  static const String fraudScan = '/fraud/scan';

  // Research.
  static String researchCharts(String symbol) =>
      '/research/charts/${Uri.encodeComponent(symbol)}';
  static const String researchLibrary = '/research/library';
  static const String researchInsights = '/research/insights';
  static String researchExport(String symbol) =>
      '/research/export/${Uri.encodeComponent(symbol)}';
  static const String chatSessions = '/research/chat/sessions';
  static String chatSession(String id) =>
      '/research/chat/sessions/${Uri.encodeComponent(id)}';
  static String chatSessionMessages(String id) =>
      '/research/chat/sessions/${Uri.encodeComponent(id)}/messages';
  static const String chatQuick = '/research/chat/quick';

  // Trading (paper).
  static const String tradingMode = '/trading/mode';
  static const String portfolio = '/trading/portfolio';
  static const String portfolioHistory = '/trading/portfolio/history';
  static const String orders = '/trading/orders';
  static String order(String id) =>
      '/trading/orders/${Uri.encodeComponent(id)}';
  static const String fills = '/trading/fills';
  static const String paperReset = '/trading/paper/reset';

  // Notifications.
  static const String notifications = '/notifications';
  static const String notificationsUnread = '/notifications/unread-count';
  static const String notificationsReadAll = '/notifications/read-all';
  static String notificationRead(String id) =>
      '/notifications/${Uri.encodeComponent(id)}/read';

  // Admin console.
  static const String adminOverview = '/admin/overview';
  static const String adminHealth = '/admin/health';
  static const String adminSystemMetrics = '/admin/system/metrics';
  static const String adminMetricsHistory = '/admin/system/metrics/history';
  static const String adminProviders = '/admin/providers';
  static const String adminJobs = '/admin/jobs';
  static String adminJob(String name) =>
      '/admin/jobs/${Uri.encodeComponent(name)}';
  static const String adminModels = '/admin/models';
  static String adminModel(String name) =>
      '/admin/models/${Uri.encodeComponent(name)}';
  static const String adminUsers = '/admin/users';
  static String adminUser(String id) =>
      '/admin/users/${Uri.encodeComponent(id)}';
  static String adminUserRevokeSessions(String id) =>
      '/admin/users/${Uri.encodeComponent(id)}/revoke-sessions';
  static String adminUserResetMfa(String id) =>
      '/admin/users/${Uri.encodeComponent(id)}/reset-mfa';
  static const String adminAuditLogs = '/admin/audit-logs';
  static const String adminAuditVerify = '/admin/audit-logs/verify';
  static const String adminAuditExport = '/admin/audit-logs/export';
  static const String adminRecentLogs = '/admin/logs/recent';
  static const String adminAlertsTest = '/admin/alerts/test';
  static const String adminKyc = '/admin/kyc';
  static String adminKycDetail(String id) =>
      '/admin/kyc/${Uri.encodeComponent(id)}';
  static String adminKycReview(String id) =>
      '/admin/kyc/${Uri.encodeComponent(id)}/review';
  static const String adminDatasetCollections = '/admin/dataset/collections';
  static String adminDatasetCollection(String collection) =>
      '/admin/dataset/${Uri.encodeComponent(collection)}';
  static String adminDatasetExport(String collection) =>
      '/admin/dataset/${Uri.encodeComponent(collection)}/export';
  static const String adminFeedsLive = '/admin/feeds/live';
  static const String adminTestsCatalog = '/admin/tests/catalog';
  static const String adminTestsRun = '/admin/tests/run';
  static const String adminTestsRuns = '/admin/tests/runs';
  static String adminTestRun(String runId) =>
      '/admin/tests/runs/${Uri.encodeComponent(runId)}';

  // Wallets & withdrawals.
  static const String wallets = '/wallets';
  static const String walletsSummary = '/wallets/summary';
  static const String walletsNetworks = '/wallets/networks';
  static String walletAddress(String chain) =>
      '/wallets/${Uri.encodeComponent(chain)}/address';
  static const String walletsTransactions = '/wallets/transactions';
  static const String walletsWithdrawals = '/wallets/withdrawals';
  static String walletWithdrawal(String id) =>
      '/wallets/withdrawals/${Uri.encodeComponent(id)}';
  static const String adminWithdrawals = '/wallets/admin/withdrawals';
  static String adminWithdrawalDecision(String id) =>
      '/wallets/admin/withdrawals/${Uri.encodeComponent(id)}/decision';
  static String adminWithdrawalMarkSent(String id) =>
      '/wallets/admin/withdrawals/${Uri.encodeComponent(id)}/mark-sent';
  static const String adminHotWallets = '/wallets/admin/hot-wallets';
  static const String adminWalletScan = '/wallets/admin/scan';
  static const String adminWalletSweep = '/wallets/admin/sweep';
}

// ===== 3. DTOs =====

// --- JSON helpers -----------------------------------------------------------

String? _nonEmpty(String? v) => (v == null || v.isEmpty) ? null : v;

String? _str(Object? v) {
  if (v == null) return null;
  final s = v.toString();
  return s.isEmpty ? null : s;
}

String _strOr(Object? v, [String fallback = '']) => _str(v) ?? fallback;

int? _int(Object? v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return num.tryParse(v.toString())?.toInt() ??
      Decimal.tryParse(v.toString())?.toBigInt().toInt();
}

Decimal _dec(Object? v, [String fallback = '0']) {
  if (v is Decimal) return v;
  if (v is int) return Decimal.fromInt(v);
  if (v is double) return _decimalFromNum(v, fallback);
  final s = v?.toString();
  if (s == null || s.isEmpty) return Decimal.parse(fallback);
  final parsed = Decimal.tryParse(s);
  if (parsed != null) return parsed;
  final n = num.tryParse(s);
  if (n != null) return _decimalFromNum(n, fallback);
  return Decimal.parse(fallback);
}

Decimal _decimalFromNum(num v, String fallback) {
  if (v is double && !v.isFinite) return Decimal.parse(fallback);
  var s = v.toString();
  if (s.contains('e') || s.contains('E')) {
    s = v.toStringAsFixed(20);
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '');
      if (s.endsWith('.')) s = s.substring(0, s.length - 1);
    }
  }
  return Decimal.tryParse(s) ?? Decimal.parse(fallback);
}

Decimal? _decN(Object? v) => v == null ? null : _dec(v);

bool _bool(Object? v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v.toLowerCase() == 'true';
  return fallback;
}

DateTime? _dt(Object? v) {
  if (v is DateTime) return v.toUtc();
  if (v is String && v.isNotEmpty) return DateTime.tryParse(v)?.toUtc();
  return null;
}

DateTime _dtOr(Object? v) => _dt(v) ?? DateTime.now().toUtc();

List<dynamic> _arr(Object? v) => v is List ? v : const [];

List<Map<String, dynamic>> _maps(Object? v) =>
    _arr(v).whereType<Map<String, dynamic>>().toList();

Map<String, dynamic> _mapObj(Object? v) =>
    v is Map<String, dynamic> ? v : <String, dynamic>{};

Map<String, Decimal> _decimalMap(Object? v) {
  final out = <String, Decimal>{};
  if (v is Map) {
    v.forEach((k, value) => out[k.toString()] = _dec(value));
  }
  return out;
}

List<String> _strings(Object? v) => _arr(
  v,
).where((e) => e != null).map((e) => e.toString()).where((e) => e.isNotEmpty).toList();

// --- Result -----------------------------------------------------------------

/// Small result type: no exception crosses the gateway boundary.
sealed class Result<T, E> {
  const Result();

  bool get isSuccess => this is Success<T, E>;
  bool get isFailure => this is Err<T, E>;

  T? get valueOrNull =>
      this is Success<T, E> ? (this as Success<T, E>).value : null;
  E? get errorOrNull => this is Err<T, E> ? (this as Err<T, E>).error : null;
}

final class Success<T, E> extends Result<T, E> {
  const Success(this.value);
  final T value;
}

final class Err<T, E> extends Result<T, E> {
  const Err(this.error);
  final E error;
}

/// Pagination envelope: `{ items, total, limit, offset, has_more? }`.
class Page<T> {
  const Page({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
    this.hasMore,
  });

  final List<T> items;
  final int total;
  final int limit;
  final int offset;
  final bool? hasMore;

  bool get canLoadMore => hasMore ?? (offset + items.length < total);

  Page<T> withWindow(int limit, int offset) =>
      Page<T>(items: items, total: total, limit: limit, offset: offset);

  static Page<T> fromJson<T>(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parse,
  ) => Page<T>(
    items: _maps(json['items']).map(parse).toList(),
    total: _int(json['total']) ?? 0,
    limit: _int(json['limit']) ?? 0,
    offset: _int(json['offset']) ?? 0,
    hasMore: json['has_more'] == null ? null : _bool(json['has_more']),
  );

  static Page<T> fromList<T>(List<T> items) => Page<T>(
    items: items,
    total: items.length,
    limit: items.length,
    offset: 0,
  );
}

// --- Auth DTOs --------------------------------------------------------------

class NotificationPreferences {
  const NotificationPreferences({
    this.pushEnabled = true,
    this.whaleAlerts = true,
    this.fraudAlerts = true,
    this.tradeSignals = true,
    this.orderUpdates = true,
    this.emailAlerts = false,
    this.minWhaleUsd = 10000000,
  });

  final bool pushEnabled;
  final bool whaleAlerts;
  final bool fraudAlerts;
  final bool tradeSignals;
  final bool orderUpdates;
  final bool emailAlerts;
  final int minWhaleUsd;

  factory NotificationPreferences.fromJson(Map<String, dynamic> j) =>
      NotificationPreferences(
        pushEnabled: _bool(j['push_enabled'], true),
        whaleAlerts: _bool(j['whale_alerts'], true),
        fraudAlerts: _bool(j['fraud_alerts'], true),
        tradeSignals: _bool(j['trade_signals'], true),
        orderUpdates: _bool(j['order_updates'], true),
        emailAlerts: _bool(j['email_alerts']),
        minWhaleUsd: _int(j['min_whale_usd']) ?? 10000000,
      );

  Map<String, dynamic> toJson() => {
    'push_enabled': pushEnabled,
    'whale_alerts': whaleAlerts,
    'fraud_alerts': fraudAlerts,
    'trade_signals': tradeSignals,
    'order_updates': orderUpdates,
    'email_alerts': emailAlerts,
    'min_whale_usd': minWhaleUsd,
  };

  NotificationPreferences copyWith({
    bool? pushEnabled,
    bool? whaleAlerts,
    bool? fraudAlerts,
    bool? tradeSignals,
    bool? orderUpdates,
    bool? emailAlerts,
    int? minWhaleUsd,
  }) => NotificationPreferences(
    pushEnabled: pushEnabled ?? this.pushEnabled,
    whaleAlerts: whaleAlerts ?? this.whaleAlerts,
    fraudAlerts: fraudAlerts ?? this.fraudAlerts,
    tradeSignals: tradeSignals ?? this.tradeSignals,
    orderUpdates: orderUpdates ?? this.orderUpdates,
    emailAlerts: emailAlerts ?? this.emailAlerts,
    minWhaleUsd: minWhaleUsd ?? this.minWhaleUsd,
  );
}

class UserPreferences {
  const UserPreferences({
    this.timezone = 'UTC',
    this.defaultExchange = 'binance',
    this.favoriteSymbols = const ['BTC', 'ETH'],
    this.notifications = const NotificationPreferences(),
  });

  final String timezone;
  final String defaultExchange;
  final List<String> favoriteSymbols;
  final NotificationPreferences notifications;

  factory UserPreferences.fromJson(Map<String, dynamic> j) => UserPreferences(
    timezone: _strOr(j['timezone'], 'UTC'),
    defaultExchange: _strOr(j['default_exchange'], 'binance'),
    favoriteSymbols: _strings(j['favorite_symbols']).isEmpty
        ? const ['BTC', 'ETH']
        : _strings(j['favorite_symbols']),
    notifications: NotificationPreferences.fromJson(
      _mapObj(j['notifications']),
    ),
  );

  Map<String, dynamic> toJson() => {
    'timezone': timezone,
    'default_exchange': defaultExchange,
    'favorite_symbols': favoriteSymbols,
    'notifications': notifications.toJson(),
  };

  UserPreferences copyWith({
    String? timezone,
    String? defaultExchange,
    List<String>? favoriteSymbols,
    NotificationPreferences? notifications,
  }) => UserPreferences(
    timezone: timezone ?? this.timezone,
    defaultExchange: defaultExchange ?? this.defaultExchange,
    favoriteSymbols: favoriteSymbols ?? this.favoriteSymbols,
    notifications: notifications ?? this.notifications,
  );
}

class UserPublic {
  const UserPublic({
    required this.id,
    required this.email,
    this.fullName,
    this.avatarUrl,
    this.role = 'user',
    this.isActive = true,
    this.isVerified = false,
    this.kycStatus = 'not_submitted',
    this.kycVerifiedAt,
    this.mfaEnabled = false,
    this.oauthProviders = const [],
    this.preferences = const UserPreferences(),
    required this.createdAt,
    this.lastLoginAt,
  });

  final String id;
  final String email;
  final String? fullName;
  final String? avatarUrl;
  final String role;
  final bool isActive;
  final bool isVerified;
  final String kycStatus;
  final DateTime? kycVerifiedAt;
  final bool mfaEnabled;
  final List<String> oauthProviders;
  final UserPreferences preferences;
  final DateTime createdAt;
  final DateTime? lastLoginAt;

  bool get isAdmin => role == 'admin';
  bool get isKycApproved => kycStatus == 'approved';
  String get displayName => (fullName != null && fullName!.trim().isNotEmpty)
      ? fullName!.trim()
      : email.split('@').first;

  factory UserPublic.fromJson(Map<String, dynamic> j) => UserPublic(
    id: _strOr(j['id']),
    email: _strOr(j['email']),
    fullName: _str(j['full_name']),
    avatarUrl: _str(j['avatar_url']),
    role: _strOr(j['role'], 'user'),
    isActive: _bool(j['is_active'], true),
    isVerified: _bool(j['is_verified']),
    kycStatus: _strOr(j['kyc_status'], 'not_submitted'),
    kycVerifiedAt: _dt(j['kyc_verified_at']),
    mfaEnabled: _bool(j['mfa_enabled']),
    oauthProviders: _strings(j['oauth_providers']),
    preferences: UserPreferences.fromJson(_mapObj(j['preferences'])),
    createdAt: _dtOr(j['created_at']),
    lastLoginAt: _dt(j['last_login_at']),
  );
}

class TokenPair {
  const TokenPair({
    required this.accessToken,
    required this.refreshToken,
    this.tokenType = 'bearer',
    this.expiresIn = 1800,
  });

  final String accessToken;
  final String refreshToken;
  final String tokenType;
  final int expiresIn;

  DateTime get expiresAt =>
      DateTime.now().toUtc().add(Duration(seconds: expiresIn));

  factory TokenPair.fromJson(Map<String, dynamic> j) => TokenPair(
    accessToken: _strOr(j['access_token']),
    refreshToken: _strOr(j['refresh_token']),
    tokenType: _strOr(j['token_type'], 'bearer'),
    expiresIn: _int(j['expires_in']) ?? 1800,
  );

  Map<String, dynamic> toJson() => {
    'access_token': accessToken,
    'refresh_token': refreshToken,
    'token_type': tokenType,
    'expires_in': expiresIn,
  };
}

class AuthResponse {
  const AuthResponse({
    required this.mfaRequired,
    this.mfaToken,
    this.tokens,
    this.user,
  });

  final bool mfaRequired;
  final String? mfaToken;
  final TokenPair? tokens;
  final UserPublic? user;

  factory AuthResponse.fromJson(Map<String, dynamic> j) => AuthResponse(
    mfaRequired: _bool(j['mfa_required']),
    mfaToken: _str(j['mfa_token']),
    tokens: j['tokens'] is Map<String, dynamic>
        ? TokenPair.fromJson(j['tokens'] as Map<String, dynamic>)
        : null,
    user: j['user'] is Map<String, dynamic>
        ? UserPublic.fromJson(j['user'] as Map<String, dynamic>)
        : null,
  );
}

class MfaSetupResponse {
  const MfaSetupResponse({
    required this.secret,
    required this.otpauthUri,
    required this.issuer,
  });

  final String secret;
  final String otpauthUri;
  final String issuer;

  factory MfaSetupResponse.fromJson(Map<String, dynamic> j) => MfaSetupResponse(
    secret: _strOr(j['secret']),
    otpauthUri: _strOr(j['otpauth_uri']),
    issuer: _strOr(j['issuer'], 'QuantaChain'),
  );
}

class RecoveryCodesResponse {
  const RecoveryCodesResponse({
    required this.recoveryCodes,
    required this.message,
  });

  final List<String> recoveryCodes;
  final String message;

  factory RecoveryCodesResponse.fromJson(Map<String, dynamic> j) =>
      RecoveryCodesResponse(
        recoveryCodes: _strings(j['recovery_codes']),
        message: _strOr(j['message']),
      );
}

class SessionPublic {
  const SessionPublic({
    required this.id,
    required this.createdAt,
    required this.expiresAt,
    this.userAgent,
    this.ip,
    required this.current,
  });

  final String id;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String? userAgent;
  final String? ip;
  final bool current;

  factory SessionPublic.fromJson(Map<String, dynamic> j) => SessionPublic(
    id: _strOr(j['id']),
    createdAt: _dtOr(j['created_at']),
    expiresAt: _dtOr(j['expires_at']),
    userAgent: _str(j['user_agent']),
    ip: _str(j['ip']),
    current: _bool(j['current']),
  );
}

class ApiKeyPublic {
  const ApiKeyPublic({
    required this.id,
    required this.name,
    required this.prefix,
    required this.scopes,
    required this.createdAt,
    this.lastUsedAt,
    this.expiresAt,
    this.revokedAt,
    this.key,
  });

  final String id;
  final String name;
  final String prefix;
  final List<String> scopes;
  final DateTime createdAt;
  final DateTime? lastUsedAt;
  final DateTime? expiresAt;
  final DateTime? revokedAt;

  /// Only present in the creation response; shown once.
  final String? key;

  factory ApiKeyPublic.fromJson(Map<String, dynamic> j) => ApiKeyPublic(
    id: _strOr(j['id']),
    name: _strOr(j['name']),
    prefix: _strOr(j['prefix']),
    scopes: _strings(j['scopes']),
    createdAt: _dtOr(j['created_at']),
    lastUsedAt: _dt(j['last_used_at']),
    expiresAt: _dt(j['expires_at']),
    revokedAt: _dt(j['revoked_at']),
    key: _str(j['key']),
  );
}

class OAuthStartResponse {
  const OAuthStartResponse({
    required this.provider,
    required this.authorizationUrl,
    required this.state,
  });

  final String provider;
  final String authorizationUrl;
  final String state;

  factory OAuthStartResponse.fromJson(Map<String, dynamic> j) =>
      OAuthStartResponse(
        provider: _strOr(j['provider']),
        authorizationUrl: _strOr(j['authorization_url']),
        state: _strOr(j['state']),
      );
}

class AuditLogPublic {
  const AuditLogPublic({
    required this.id,
    required this.action,
    required this.resource,
    required this.outcome,
    this.ip,
    required this.createdAt,
  });

  final String id;
  final String action;
  final String resource;
  final String outcome;
  final String? ip;
  final DateTime createdAt;

  factory AuditLogPublic.fromJson(Map<String, dynamic> j) => AuditLogPublic(
    id: _strOr(j['id']),
    action: _strOr(j['action']),
    resource: _strOr(j['resource']),
    outcome: _strOr(j['outcome']),
    ip: _str(j['ip']),
    createdAt: _dtOr(j['created_at']),
  );
}

// --- Market DTOs ------------------------------------------------------------

class SentimentBadge {
  const SentimentBadge({this.index, this.label, this.score, this.asOf});

  final Decimal? index;
  final String? label;
  final Decimal? score;
  final DateTime? asOf;

  factory SentimentBadge.fromJson(Map<String, dynamic> j) => SentimentBadge(
    index: _decN(j['index']),
    label: _str(j['label']),
    score: _decN(j['score']),
    asOf: _dt(j['as_of']),
  );

  static const empty = SentimentBadge();
}

class AssetRow {
  const AssetRow({
    required this.symbol,
    required this.name,
    this.imageUrl,
    this.rank,
    this.price,
    this.change1hPct,
    this.change24hPct,
    this.change7dPct,
    this.marketCap,
    this.volume24h,
    this.high24h,
    this.low24h,
    this.priceUpdatedAt,
    this.sentiment = SentimentBadge.empty,
  });

  final String symbol;
  final String name;
  final String? imageUrl;
  final int? rank;
  final Decimal? price;
  final Decimal? change1hPct;
  final Decimal? change24hPct;
  final Decimal? change7dPct;
  final Decimal? marketCap;
  final Decimal? volume24h;
  final Decimal? high24h;
  final Decimal? low24h;
  final DateTime? priceUpdatedAt;
  final SentimentBadge sentiment;

  AssetRow copyWith({
    String? symbol,
    Decimal? price,
    Decimal? change24hPct,
    Decimal? marketCap,
    Decimal? volume24h,
    Decimal? high24h,
    Decimal? low24h,
    DateTime? priceUpdatedAt,
  }) => AssetRow(
    symbol: symbol ?? this.symbol,
    name: name,
    imageUrl: imageUrl,
    rank: rank,
    price: price ?? this.price,
    change1hPct: change1hPct,
    change24hPct: change24hPct ?? this.change24hPct,
    change7dPct: change7dPct,
    marketCap: marketCap ?? this.marketCap,
    volume24h: volume24h ?? this.volume24h,
    high24h: high24h ?? this.high24h,
    low24h: low24h ?? this.low24h,
    priceUpdatedAt: priceUpdatedAt ?? this.priceUpdatedAt,
    sentiment: sentiment,
  );

  factory AssetRow.fromJson(Map<String, dynamic> j) => AssetRow(
    symbol: _strOr(j['symbol']),
    name: _strOr(j['name'], _strOr(j['symbol'])),
    imageUrl: _str(j['image_url']),
    rank: _int(j['rank']),
    price: _decN(j['price']),
    change1hPct: _decN(j['change_1h_pct']),
    change24hPct: _decN(j['change_24h_pct']),
    change7dPct: _decN(j['change_7d_pct']),
    marketCap: _decN(j['market_cap']),
    volume24h: _decN(j['volume_24h']),
    high24h: _decN(j['high_24h']),
    low24h: _decN(j['low_24h']),
    priceUpdatedAt: _dt(j['price_updated_at']),
    sentiment: SentimentBadge.fromJson(_mapObj(j['sentiment'])),
  );
}

class MarketPulse {
  const MarketPulse({
    this.fearGreedValue,
    this.fearGreedLabel,
    this.totalMarketCapUsd,
    this.totalVolume24hUsd,
    this.btcDominancePct,
    this.ethDominancePct,
    this.marketCapChange24hPct,
    this.activeCryptocurrencies,
    this.updatedAt,
  });

  final Decimal? fearGreedValue;
  final String? fearGreedLabel;
  final Decimal? totalMarketCapUsd;
  final Decimal? totalVolume24hUsd;
  final Decimal? btcDominancePct;
  final Decimal? ethDominancePct;
  final Decimal? marketCapChange24hPct;
  final int? activeCryptocurrencies;
  final DateTime? updatedAt;

  factory MarketPulse.fromJson(Map<String, dynamic> j) => MarketPulse(
    fearGreedValue: _decN(j['fear_greed_value']),
    fearGreedLabel: _str(j['fear_greed_label']),
    totalMarketCapUsd: _decN(j['total_market_cap_usd']),
    totalVolume24hUsd: _decN(j['total_volume_24h_usd']),
    btcDominancePct: _decN(j['btc_dominance_pct']),
    ethDominancePct: _decN(j['eth_dominance_pct']),
    marketCapChange24hPct: _decN(j['market_cap_change_24h_pct']),
    activeCryptocurrencies: _int(j['active_cryptocurrencies']),
    updatedAt: _dt(j['updated_at']),
  );
}

class MarketOverview {
  const MarketOverview({
    required this.pulse,
    required this.assets,
    required this.globalSentiment,
    required this.ingestionActive,
    required this.generatedAt,
  });

  final MarketPulse pulse;
  final List<AssetRow> assets;
  final SentimentBadge globalSentiment;
  final bool ingestionActive;
  final DateTime generatedAt;

  factory MarketOverview.fromJson(Map<String, dynamic> j) => MarketOverview(
    pulse: MarketPulse.fromJson(_mapObj(j['pulse'])),
    assets: _maps(j['assets']).map(AssetRow.fromJson).toList(),
    globalSentiment: SentimentBadge.fromJson(_mapObj(j['global_sentiment'])),
    ingestionActive: _bool(j['ingestion_active']),
    generatedAt: _dtOr(j['generated_at']),
  );
}

class CandleOut {
  CandleOut({
    required this.t,
    required this.o,
    required this.h,
    required this.l,
    required this.c,
    required this.v,
    Decimal? qv,
    this.n = 0,
    this.closed = false,
  }) : qv = qv ?? Decimal.zero;

  final DateTime t;
  final Decimal o;
  final Decimal h;
  final Decimal l;
  final Decimal c;
  final Decimal v;
  final Decimal qv;
  final int n;
  final bool closed;

  factory CandleOut.fromJson(Map<String, dynamic> j) => CandleOut(
    t: _dtOr(j['t']),
    o: _dec(j['o']),
    h: _dec(j['h']),
    l: _dec(j['l']),
    c: _dec(j['c']),
    v: _dec(j['v']),
    qv: _dec(j['qv']),
    n: _int(j['n']) ?? 0,
    closed: _bool(j['closed']),
  );
}

class CandleSeries {
  const CandleSeries({
    required this.symbol,
    required this.interval,
    required this.candles,
    required this.count,
  });

  final String symbol;
  final String interval;
  final List<CandleOut> candles;
  final int count;

  factory CandleSeries.fromJson(Map<String, dynamic> j) => CandleSeries(
    symbol: _strOr(j['symbol']),
    interval: _strOr(j['interval']),
    candles: _maps(j['candles']).map(CandleOut.fromJson).toList(),
    count: _int(j['count']) ?? 0,
  );
}

class IndicatorValues {
  const IndicatorValues({
    required this.close,
    this.sma20,
    this.sma50,
    this.sma200,
    this.ema12,
    this.ema26,
    this.ema50,
    this.rsi14,
    this.macdLine,
    this.macdSignal,
    this.macdHist,
    this.bollingerUpper,
    this.bollingerMiddle,
    this.bollingerLower,
    this.bollingerPctB,
    this.atr14,
    this.volatility24hPct,
  });

  final Decimal close;
  final Decimal? sma20;
  final Decimal? sma50;
  final Decimal? sma200;
  final Decimal? ema12;
  final Decimal? ema26;
  final Decimal? ema50;
  final Decimal? rsi14;
  final Decimal? macdLine;
  final Decimal? macdSignal;
  final Decimal? macdHist;
  final Decimal? bollingerUpper;
  final Decimal? bollingerMiddle;
  final Decimal? bollingerLower;
  final Decimal? bollingerPctB;
  final Decimal? atr14;
  final Decimal? volatility24hPct;

  factory IndicatorValues.fromJson(Map<String, dynamic> j) => IndicatorValues(
    close: _dec(j['close']),
    sma20: _decN(j['sma_20']),
    sma50: _decN(j['sma_50']),
    sma200: _decN(j['sma_200']),
    ema12: _decN(j['ema_12']),
    ema26: _decN(j['ema_26']),
    ema50: _decN(j['ema_50']),
    rsi14: _decN(j['rsi_14']),
    macdLine: _decN(j['macd_line']),
    macdSignal: _decN(j['macd_signal']),
    macdHist: _decN(j['macd_hist']),
    bollingerUpper: _decN(j['bollinger_upper']),
    bollingerMiddle: _decN(j['bollinger_middle']),
    bollingerLower: _decN(j['bollinger_lower']),
    bollingerPctB: _decN(j['bollinger_pct_b']),
    atr14: _decN(j['atr_14']),
    volatility24hPct: _decN(j['volatility_24h_pct']),
  );
}

class TechnicalIndicatorsOut {
  const TechnicalIndicatorsOut({
    required this.symbol,
    required this.interval,
    required this.candleCount,
    required this.indicators,
    required this.signalSummary,
    required this.reasons,
    required this.asOf,
  });

  final String symbol;
  final String interval;
  final int candleCount;
  final IndicatorValues indicators;
  final String signalSummary;
  final List<String> reasons;
  final DateTime asOf;

  factory TechnicalIndicatorsOut.fromJson(Map<String, dynamic> j) =>
      TechnicalIndicatorsOut(
        symbol: _strOr(j['symbol']),
        interval: _strOr(j['interval']),
        candleCount: _int(j['candle_count']) ?? 0,
        indicators: IndicatorValues.fromJson(_mapObj(j['indicators'])),
        signalSummary: _strOr(j['signal_summary'], 'neutral'),
        reasons: _strings(j['reasons']),
        asOf: _dtOr(j['as_of']),
      );
}

class MarketDepthLevel {
  const MarketDepthLevel({required this.price, required this.amount});
  final Decimal price;
  final Decimal amount;

  factory MarketDepthLevel.fromJson(Map<String, dynamic> j) =>
      MarketDepthLevel(price: _dec(j['price']), amount: _dec(j['amount']));
}

class MarketDepthOut {
  const MarketDepthOut({
    required this.symbol,
    required this.pair,
    required this.bids,
    required this.asks,
    this.bestBid,
    this.bestAsk,
    this.mid,
    this.spread,
    this.spreadPct,
    required this.source,
    required this.updatedAt,
  });

  final String symbol;
  final String pair;
  final List<MarketDepthLevel> bids;
  final List<MarketDepthLevel> asks;
  final Decimal? bestBid;
  final Decimal? bestAsk;
  final Decimal? mid;
  final Decimal? spread;
  final Decimal? spreadPct;
  final String source;
  final DateTime updatedAt;

  factory MarketDepthOut.fromJson(Map<String, dynamic> j) => MarketDepthOut(
    symbol: _strOr(j['symbol']),
    pair: _strOr(j['pair']),
    bids: _maps(j['bids']).map(MarketDepthLevel.fromJson).toList(),
    asks: _maps(j['asks']).map(MarketDepthLevel.fromJson).toList(),
    bestBid: _decN(j['best_bid']),
    bestAsk: _decN(j['best_ask']),
    mid: _decN(j['mid']),
    spread: _decN(j['spread']),
    spreadPct: _decN(j['spread_pct']),
    source: _strOr(j['source'], 'Backend'),
    updatedAt: _dtOr(j['updated_at']),
  );

  /// Builds a depth snapshot from raw Binance bids/asks.
  factory MarketDepthOut.fromLevels({
    required String symbol,
    required List<List<dynamic>> bids,
    required List<List<dynamic>> asks,
    required String source,
  }) {
    MarketDepthLevel level(List<dynamic> row) => MarketDepthLevel(
      price: _dec(row.isNotEmpty ? row[0] : null),
      amount: _dec(row.length > 1 ? row[1] : null),
    );
    final bidLevels = bids.map(level).toList();
    final askLevels = asks.map(level).toList();
    final bestBid = bidLevels.isEmpty ? null : bidLevels.first.price;
    final bestAsk = askLevels.isEmpty ? null : askLevels.first.price;
    final mid = bestBid != null && bestAsk != null
        ? ((bestBid + bestAsk) / Decimal.fromInt(2)).toDecimal(
            scaleOnInfinitePrecision: 8,
          )
        : bestBid ?? bestAsk;
    final spread = bestBid != null && bestAsk != null
        ? bestAsk - bestBid
        : null;
    final spreadPct = spread != null && mid != null && mid > Decimal.zero
        ? (spread * Decimal.fromInt(100) / mid).toDecimal(
            scaleOnInfinitePrecision: 8,
          )
        : null;
    return MarketDepthOut(
      symbol: symbol.toUpperCase(),
      pair: '${symbol.toUpperCase()}USDT',
      bids: bidLevels,
      asks: askLevels,
      bestBid: bestBid,
      bestAsk: bestAsk,
      mid: mid,
      spread: spread,
      spreadPct: spreadPct,
      source: source,
      updatedAt: DateTime.now().toUtc(),
    );
  }
}

class NewsAnalysis {
  const NewsAnalysis({
    required this.status,
    this.sentimentScore,
    this.sentimentLabel,
    this.confidence,
    this.entities = const [],
    this.topics = const [],
    this.impactSectors = const {},
    this.isGeopolitical = false,
    this.regions = const [],
    this.summary,
    this.analyzedAt,
  });

  final String status;
  final Decimal? sentimentScore;
  final String? sentimentLabel;
  final Decimal? confidence;
  final List<Map<String, dynamic>> entities;
  final List<String> topics;
  final Map<String, Decimal> impactSectors;
  final bool isGeopolitical;
  final List<String> regions;
  final String? summary;
  final DateTime? analyzedAt;

  factory NewsAnalysis.fromJson(Map<String, dynamic> j) => NewsAnalysis(
    status: _strOr(j['status'], 'pending'),
    sentimentScore: _decN(j['sentiment_score']),
    sentimentLabel: _str(j['sentiment_label']),
    confidence: _decN(j['confidence']),
    entities: _maps(j['entities']),
    topics: _strings(j['topics']),
    impactSectors: _decimalMap(j['impact_sectors']),
    isGeopolitical: _bool(j['is_geopolitical']),
    regions: _strings(j['regions']),
    summary: _str(j['summary']),
    analyzedAt: _dt(j['analyzed_at']),
  );
}

class NewsOut {
  const NewsOut({
    required this.id,
    required this.title,
    required this.url,
    this.summary,
    required this.sourceName,
    this.author,
    this.imageUrl,
    required this.publishedAt,
    required this.origin,
    this.symbols = const [],
    required this.analysis,
  });

  final String id;
  final String title;
  final String url;
  final String? summary;
  final String sourceName;
  final String? author;
  final String? imageUrl;
  final DateTime publishedAt;
  final String origin;
  final List<String> symbols;
  final NewsAnalysis analysis;

  factory NewsOut.fromJson(Map<String, dynamic> j) => NewsOut(
    id: _strOr(j['id']),
    title: _strOr(j['title']),
    url: _strOr(j['url']),
    summary: _str(j['summary']),
    sourceName: _strOr(j['source_name'], 'News'),
    author: _str(j['author']),
    imageUrl: _str(j['image_url']),
    publishedAt: _dtOr(j['published_at']),
    origin: _strOr(j['origin']),
    symbols: _strings(j['symbols']),
    analysis: NewsAnalysis.fromJson(_mapObj(j['analysis'])),
  );
}

class SocialOut {
  const SocialOut({
    required this.id,
    required this.platform,
    required this.title,
    required this.text,
    required this.url,
    this.author,
    this.community,
    required this.postedAt,
    required this.score,
    required this.comments,
    this.symbols = const [],
    required this.analysis,
  });

  final String id;
  final String platform;
  final String title;
  final String text;
  final String url;
  final String? author;
  final String? community;
  final DateTime postedAt;
  final int score;
  final int comments;
  final List<String> symbols;
  final NewsAnalysis analysis;

  factory SocialOut.fromJson(Map<String, dynamic> j) => SocialOut(
    id: _strOr(j['id']),
    platform: _strOr(j['platform']),
    title: _strOr(j['title']),
    text: _strOr(j['text']),
    url: _strOr(j['url']),
    author: _str(j['author']),
    community: _str(j['community']),
    postedAt: _dtOr(j['posted_at']),
    score: _int(j['score']) ?? 0,
    comments: _int(j['comments']) ?? 0,
    symbols: _strings(j['symbols']),
    analysis: NewsAnalysis.fromJson(_mapObj(j['analysis'])),
  );
}

class BinanceLiveTicker {
  const BinanceLiveTicker({
    required this.symbol,
    required this.pair,
    required this.price,
    required this.change24hPct,
    required this.high24h,
    required this.low24h,
    required this.volume24h,
    required this.updatedAt,
  });

  final String symbol;
  final String pair;
  final Decimal price;
  final Decimal change24hPct;
  final Decimal high24h;
  final Decimal low24h;
  final Decimal volume24h;
  final DateTime updatedAt;

  BinanceLiveTicker copyWith({
    Decimal? price,
    Decimal? change24hPct,
    Decimal? high24h,
    Decimal? low24h,
    Decimal? volume24h,
    DateTime? updatedAt,
  }) => BinanceLiveTicker(
    symbol: symbol,
    pair: pair,
    price: price ?? this.price,
    change24hPct: change24hPct ?? this.change24hPct,
    high24h: high24h ?? this.high24h,
    low24h: low24h ?? this.low24h,
    volume24h: volume24h ?? this.volume24h,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

class BinanceTrade {
  const BinanceTrade({
    required this.id,
    required this.price,
    required this.qty,
    required this.quoteQty,
    required this.time,
    required this.isSell,
  });

  final int id;
  final Decimal price;
  final Decimal qty;
  final Decimal quoteQty;
  final DateTime time;
  final bool isSell;
}

// --- On-chain DTOs ----------------------------------------------------------

class WhaleTransferOut {
  const WhaleTransferOut({
    required this.id,
    required this.txHash,
    this.logIndex = 0,
    required this.chain,
    this.blockNumber,
    required this.blockTime,
    required this.symbol,
    this.tokenAddress,
    required this.amount,
    this.amountUsd,
    this.priceSource,
    this.priceTimestamp,
    required this.fromAddress,
    required this.toAddress,
    this.fromLabel,
    this.toLabel,
    required this.flow,
    required this.riskLevel,
    required this.confirmationStatus,
    this.gasFeeEth,
    required this.createdAt,
  });

  final String id;
  final String txHash;
  final int logIndex;
  final String chain;
  final int? blockNumber;
  final DateTime blockTime;
  final String symbol;
  final String? tokenAddress;
  final Decimal amount;
  final Decimal? amountUsd;
  final String? priceSource;
  final DateTime? priceTimestamp;
  final String fromAddress;
  final String toAddress;
  final String? fromLabel;
  final String? toLabel;
  final String flow;
  final String riskLevel;
  final String confirmationStatus;
  final Decimal? gasFeeEth;
  final DateTime createdAt;

  factory WhaleTransferOut.fromJson(Map<String, dynamic> j) => WhaleTransferOut(
    id: _strOr(j['id'], _strOr(j['tx_hash'])),
    txHash: _strOr(j['tx_hash']),
    logIndex: _int(j['log_index']) ?? 0,
    chain: _strOr(j['chain']),
    blockNumber: _int(j['block_number']),
    blockTime: _dtOr(j['block_time']),
    symbol: _strOr(j['symbol']),
    tokenAddress: _str(j['token_address']),
    amount: _dec(j['amount']),
    amountUsd: _decN(j['amount_usd']),
    priceSource: _str(j['price_source']),
    priceTimestamp: _dt(j['price_timestamp']),
    fromAddress: _strOr(j['from_address']),
    toAddress: _strOr(j['to_address']),
    fromLabel: _str(j['from_label']),
    toLabel: _str(j['to_label']),
    flow: _strOr(j['flow']),
    riskLevel: _strOr(j['risk_level']),
    confirmationStatus: _strOr(j['confirmation_status']),
    gasFeeEth: _decN(j['gas_fee_eth']),
    createdAt: _dtOr(j['created_at']),
  );
}

class WalletGraphNode {
  const WalletGraphNode({
    required this.id,
    this.label,
    this.entityType,
    this.smartMoneyScore,
    this.volumeUsd,
  });

  final String id;
  final String? label;
  final String? entityType;
  final Decimal? smartMoneyScore;
  final Decimal? volumeUsd;

  factory WalletGraphNode.fromJson(Map<String, dynamic> j) => WalletGraphNode(
    id: _strOr(j['id']),
    label: _str(j['label']),
    entityType: _str(j['entity_type']),
    smartMoneyScore: _decN(j['smart_money_score']),
    volumeUsd: _decN(j['volume_usd']),
  );
}

class WalletGraphEdge {
  const WalletGraphEdge({
    required this.source,
    required this.target,
    this.txHash,
    this.amountUsd,
    this.symbol,
  });

  final String source;
  final String target;
  final String? txHash;
  final Decimal? amountUsd;
  final String? symbol;

  factory WalletGraphEdge.fromJson(Map<String, dynamic> j) => WalletGraphEdge(
    source: _strOr(j['source']),
    target: _strOr(j['target']),
    txHash: _str(j['tx_hash']),
    amountUsd: _decN(j['amount_usd']),
    symbol: _str(j['symbol']),
  );
}

class ClusterGraphOut {
  const ClusterGraphOut({
    required this.nodes,
    required this.edges,
    this.centerAddress,
    required this.totalVolumeUsd,
  });

  final List<WalletGraphNode> nodes;
  final List<WalletGraphEdge> edges;
  final String? centerAddress;
  final Decimal totalVolumeUsd;

  factory ClusterGraphOut.fromJson(Map<String, dynamic> j) => ClusterGraphOut(
    nodes: _maps(j['nodes']).map(WalletGraphNode.fromJson).toList(),
    edges: _maps(j['edges']).map(WalletGraphEdge.fromJson).toList(),
    centerAddress: _str(j['center_address']),
    totalVolumeUsd: _dec(j['total_volume_usd']),
  );
}

class NetflowOut {
  const NetflowOut({
    required this.symbol,
    required this.windowHours,
    required this.inflowUsd,
    required this.outflowUsd,
    required this.netflowUsd,
    required this.trend,
    required this.updatedAt,
  });

  final String symbol;
  final int windowHours;
  final Decimal inflowUsd;
  final Decimal outflowUsd;
  final Decimal netflowUsd;
  final String trend;
  final DateTime updatedAt;

  factory NetflowOut.fromJson(Map<String, dynamic> j) => NetflowOut(
    symbol: _strOr(j['symbol']),
    windowHours: _int(j['window_hours']) ?? 0,
    inflowUsd: _dec(j['inflow_usd']),
    outflowUsd: _dec(j['outflow_usd']),
    netflowUsd: _dec(j['netflow_usd']),
    trend: _strOr(j['trend']),
    updatedAt: _dtOr(j['updated_at']),
  );
}

class WalletProfileOut {
  const WalletProfileOut({
    required this.id,
    required this.address,
    required this.chain,
    this.label,
    required this.entityType,
    this.balanceUsd,
    required this.smartMoneyScore,
    this.winRate,
    this.totalProfitUsd,
    this.totalVolumeUsd,
    required this.transactionCount,
    this.tags = const [],
    required this.isTracked,
    required this.isExchange,
  });

  final String id;
  final String address;
  final String chain;
  final String? label;
  final String entityType;
  final Decimal? balanceUsd;
  final Decimal smartMoneyScore;
  final Decimal? winRate;
  final Decimal? totalProfitUsd;
  final Decimal? totalVolumeUsd;
  final int transactionCount;
  final List<String> tags;
  final bool isTracked;
  final bool isExchange;

  factory WalletProfileOut.fromJson(Map<String, dynamic> j) => WalletProfileOut(
    id: _strOr(j['id']),
    address: _strOr(j['address']),
    chain: _strOr(j['chain']),
    label: _str(j['label']),
    entityType: _strOr(j['entity_type']),
    balanceUsd: _decN(j['balance_usd']),
    smartMoneyScore: _dec(j['smart_money_score']),
    winRate: _decN(j['win_rate']),
    totalProfitUsd: _decN(j['total_profit_usd']),
    totalVolumeUsd: _decN(j['total_volume_usd']),
    transactionCount: _int(j['transaction_count']) ?? 0,
    tags: _strings(j['tags']),
    isTracked: _bool(j['is_tracked']),
    isExchange: _bool(j['is_exchange']),
  );
}

// --- Sentiment DTOs ---------------------------------------------------------

class SentimentOverviewOut {
  const SentimentOverviewOut({
    required this.vibeIndex,
    required this.score,
    required this.label,
    this.fearGreedIndex,
    this.fearGreedLabel,
    required this.change24h,
    required this.sampleSize,
    this.assetSentiment = const {},
    this.topBullish = const [],
    this.topBearish = const [],
    required this.updatedAt,
  });

  final Decimal vibeIndex;
  final Decimal score;
  final String label;
  final Decimal? fearGreedIndex;
  final String? fearGreedLabel;
  final Decimal change24h;
  final int sampleSize;
  final Map<String, Decimal> assetSentiment;
  final List<String> topBullish;
  final List<String> topBearish;
  final DateTime updatedAt;

  factory SentimentOverviewOut.fromJson(Map<String, dynamic> j) =>
      SentimentOverviewOut(
        vibeIndex: _dec(j['vibe_index']),
        score: _dec(j['score']),
        label: _strOr(j['label'], 'neutral'),
        fearGreedIndex: _decN(j['fear_greed_index']),
        fearGreedLabel: _str(j['fear_greed_label']),
        change24h: _dec(j['change_24h']),
        sampleSize: _int(j['sample_size']) ?? 0,
        assetSentiment: _decimalMap(j['asset_sentiment']),
        topBullish: _strings(j['top_bullish']),
        topBearish: _strings(j['top_bearish']),
        updatedAt: _dtOr(j['updated_at']),
      );
}

class SentimentSnapshotOut {
  const SentimentSnapshotOut({
    required this.ts,
    required this.scope,
    this.symbol,
    required this.score,
    required this.index,
    required this.label,
    required this.sampleSize,
    this.breakdown = const {},
  });

  final DateTime ts;
  final String scope;
  final String? symbol;
  final Decimal score;
  final Decimal index;
  final String label;
  final int sampleSize;
  final Map<String, Decimal> breakdown;

  factory SentimentSnapshotOut.fromJson(Map<String, dynamic> j) =>
      SentimentSnapshotOut(
        ts: _dtOr(j['ts']),
        scope: _strOr(j['scope']),
        symbol: _str(j['symbol']),
        score: _dec(j['score']),
        index: _dec(j['index']),
        label: _strOr(j['label']),
        sampleSize: _int(j['sample_size']) ?? 0,
        breakdown: _decimalMap(j['breakdown']),
      );
}

class SectorHeatmapItem {
  SectorHeatmapItem({
    required this.sector,
    required this.averageSentiment,
    required this.eventCount,
    required this.status,
  });

  final String sector;
  final Decimal averageSentiment;
  final int eventCount;
  final String status;

  factory SectorHeatmapItem.fromJson(Map<String, dynamic> j) =>
      SectorHeatmapItem(
        sector: _strOr(j['sector']),
        averageSentiment: _dec(j['average_sentiment']),
        eventCount: _int(j['event_count']) ?? 0,
        status: _strOr(j['status']),
      );
}

class GeoHeatmapOut {
  const GeoHeatmapOut({
    required this.sectors,
    this.regions = const {},
    this.categories = const {},
    required this.totalEvents,
    required this.updatedAt,
  });

  final List<SectorHeatmapItem> sectors;
  final Map<String, Decimal> regions;
  final Map<String, Decimal> categories;
  final int totalEvents;
  final DateTime updatedAt;

  factory GeoHeatmapOut.fromJson(Map<String, dynamic> j) => GeoHeatmapOut(
    sectors: _maps(j['sectors']).map(SectorHeatmapItem.fromJson).toList(),
    regions: _decimalMap(j['regions']),
    categories: _decimalMap(j['categories']),
    totalEvents: _int(j['total_events']) ?? 0,
    updatedAt: _dtOr(j['updated_at']),
  );
}

class GeoEventOut {
  const GeoEventOut({
    required this.id,
    required this.title,
    required this.category,
    this.impactedSectors = const [],
    required this.sentimentScore,
    required this.sentimentLabel,
    required this.summary,
    this.regions = const [],
    this.region,
    this.sourceUrl,
    this.sourceName,
    required this.publishedAt,
  });

  final String id;
  final String title;
  final String category;
  final List<String> impactedSectors;
  final Decimal sentimentScore;
  final String sentimentLabel;
  final String summary;
  final List<String> regions;
  final String? region;
  final String? sourceUrl;
  final String? sourceName;
  final DateTime publishedAt;

  factory GeoEventOut.fromJson(Map<String, dynamic> j) => GeoEventOut(
    id: _strOr(j['id']),
    title: _strOr(j['title']),
    category: _strOr(j['category']),
    impactedSectors: _strings(j['impacted_sectors']),
    sentimentScore: _dec(j['sentiment_score']),
    sentimentLabel: _strOr(j['sentiment_label']),
    summary: _strOr(j['summary']),
    regions: _strings(j['regions']),
    region: _str(j['region']),
    sourceUrl: _str(j['source_url']),
    sourceName: _str(j['source_name']),
    publishedAt: _dtOr(j['published_at']),
  );
}

class CorrelationOut {
  const CorrelationOut({
    required this.symbol,
    required this.windowDays,
    required this.correlation,
    required this.sampleCount,
    required this.interpretation,
    required this.computedAt,
  });

  final String symbol;
  final int windowDays;
  final Decimal correlation;
  final int sampleCount;
  final String interpretation;
  final DateTime computedAt;

  factory CorrelationOut.fromJson(Map<String, dynamic> j) => CorrelationOut(
    symbol: _strOr(j['symbol']),
    windowDays: _int(j['window_days']) ?? 0,
    correlation: _dec(j['correlation']),
    sampleCount: _int(j['sample_count']) ?? 0,
    interpretation: _strOr(j['interpretation']),
    computedAt: _dtOr(j['computed_at']),
  );
}

class TextAnalyzeOut {
  const TextAnalyzeOut({
    required this.sentimentScore,
    required this.sentimentLabel,
    required this.confidence,
    this.entities = const [],
    this.topics = const [],
    this.impactSectors = const {},
    required this.isGeopolitical,
    this.regions = const [],
    this.region,
    this.summary,
    required this.model,
  });

  final Decimal sentimentScore;
  final String sentimentLabel;
  final Decimal confidence;
  final List<Map<String, dynamic>> entities;
  final List<String> topics;
  final Map<String, Decimal> impactSectors;
  final bool isGeopolitical;
  final List<String> regions;
  final String? region;
  final String? summary;
  final String model;

  factory TextAnalyzeOut.fromJson(Map<String, dynamic> j) => TextAnalyzeOut(
    sentimentScore: _dec(j['sentiment_score']),
    sentimentLabel: _strOr(j['sentiment_label']),
    confidence: _dec(j['confidence']),
    entities: _maps(j['entities']),
    topics: _strings(j['topics']),
    impactSectors: _decimalMap(j['impact_sectors']),
    isGeopolitical: _bool(j['is_geopolitical']),
    regions: _strings(j['regions']),
    region: _str(j['region']),
    summary: _str(j['summary']),
    model: _strOr(j['model']),
  );
}

// --- Prediction DTOs --------------------------------------------------------

class HorizonOut {
  const HorizonOut({
    required this.id,
    required this.horizon,
    required this.steps,
    required this.price,
    required this.targetPrice,
    required this.lower,
    required this.upper,
    required this.changePct,
    required this.direction,
    required this.confidence,
    this.riskReward,
    this.stopDistance,
    required this.targetTime,
    required this.model,
    this.technicalTarget,
    this.adjustmentPct,
    this.factors = const {},
    required this.createdAt,
    required this.evaluated,
    this.realizedPrice,
    this.absErrorPct,
    this.directionHit,
  });

  final String id;
  final String horizon;
  final int steps;
  final Decimal price;
  final Decimal targetPrice;
  final Decimal lower;
  final Decimal upper;
  final Decimal changePct;
  final String direction;
  final Decimal confidence;
  final Decimal? riskReward;
  final Decimal? stopDistance;
  final DateTime targetTime;
  final String model;
  final Decimal? technicalTarget;
  final Decimal? adjustmentPct;
  final Map<String, Decimal> factors;
  final DateTime createdAt;
  final bool evaluated;
  final Decimal? realizedPrice;
  final Decimal? absErrorPct;
  final bool? directionHit;

  bool get isExpired => targetTime.isBefore(DateTime.now().toUtc());

  factory HorizonOut.fromJson(Map<String, dynamic> j) => HorizonOut(
    id: _strOr(j['id']),
    horizon: _strOr(j['horizon']),
    steps: _int(j['steps']) ?? 0,
    price: _dec(j['price']),
    targetPrice: _dec(j['target_price']),
    lower: _dec(j['lower']),
    upper: _dec(j['upper']),
    changePct: _dec(j['change_pct']),
    direction: _strOr(j['direction']),
    confidence: _dec(j['confidence']),
    riskReward: _decN(j['risk_reward']),
    stopDistance: _decN(j['stop_distance']),
    targetTime: _dtOr(j['target_time']),
    model: _strOr(j['model']),
    technicalTarget: _decN(j['technical_target']),
    adjustmentPct: _decN(j['adjustment_pct']),
    factors: _decimalMap(j['factors']),
    createdAt: _dtOr(j['created_at']),
    evaluated: _bool(j['evaluated']),
    realizedPrice: _decN(j['realized_price']),
    absErrorPct: _decN(j['abs_error_pct']),
    directionHit: j['direction_hit'] == null ? null : _bool(j['direction_hit']),
  );
}

class MatrixRow {
  const MatrixRow({
    required this.symbol,
    required this.pair,
    this.price,
    this.horizons = const [],
    this.updatedAt,
  });

  final String symbol;
  final String pair;
  final Decimal? price;
  final List<HorizonOut> horizons;
  final DateTime? updatedAt;

  HorizonOut? horizon(String id) {
    for (final h in horizons) {
      if (h.horizon == id) return h;
    }
    return null;
  }

  factory MatrixRow.fromJson(Map<String, dynamic> j) => MatrixRow(
    symbol: _strOr(j['symbol']),
    pair: _strOr(j['pair']),
    price: _decN(j['price']),
    horizons: _maps(j['horizons']).map(HorizonOut.fromJson).toList(),
    updatedAt: _dt(j['updated_at']),
  );
}

class MatrixOut {
  const MatrixOut({
    required this.rows,
    this.horizons = const [],
    this.aggregateAccuracyPct,
    required this.generatedAt,
  });

  final List<MatrixRow> rows;
  final List<String> horizons;
  final Decimal? aggregateAccuracyPct;
  final DateTime generatedAt;

  factory MatrixOut.fromJson(Map<String, dynamic> j) => MatrixOut(
    rows: _maps(j['rows']).map(MatrixRow.fromJson).toList(),
    horizons: _strings(j['horizons']),
    aggregateAccuracyPct: _decN(j['aggregate_accuracy_pct']),
    generatedAt: _dtOr(j['generated_at']),
  );
}

class PathPoint {
  const PathPoint({
    required this.t,
    required this.point,
    required this.lower,
    required this.upper,
  });

  final DateTime t;
  final Decimal point;
  final Decimal lower;
  final Decimal upper;

  factory PathPoint.fromJson(Map<String, dynamic> j) => PathPoint(
    t: _dtOr(j['t']),
    point: _dec(j['point']),
    lower: _dec(j['lower']),
    upper: _dec(j['upper']),
  );
}

class VolatilityHistoryPoint {
  const VolatilityHistoryPoint({required this.t, required this.v});
  final DateTime t;
  final Decimal v;

  factory VolatilityHistoryPoint.fromJson(Map<String, dynamic> j) =>
      VolatilityHistoryPoint(t: _dtOr(j['t']), v: _dec(j['v']));
}

class VolatilityOut {
  const VolatilityOut({
    required this.symbol,
    this.realized24hPct,
    this.realized7dPct,
    this.parkinson24hPct,
    this.ewmaPct,
    this.garchPct,
    this.forecast24hAnnualisedPct,
    this.forecast24hHorizonPct,
    required this.regime,
    this.percentile,
    required this.observations,
    this.history = const [],
    this.params = const {},
    required this.createdAt,
  });

  final String symbol;
  final Decimal? realized24hPct;
  final Decimal? realized7dPct;
  final Decimal? parkinson24hPct;
  final Decimal? ewmaPct;
  final Decimal? garchPct;
  final Decimal? forecast24hAnnualisedPct;
  final Decimal? forecast24hHorizonPct;
  final String regime;
  final Decimal? percentile;
  final int observations;
  final List<VolatilityHistoryPoint> history;
  final Map<String, Decimal> params;
  final DateTime createdAt;

  factory VolatilityOut.fromJson(Map<String, dynamic> j) => VolatilityOut(
    symbol: _strOr(j['symbol']),
    realized24hPct: _decN(j['realized_24h_pct']),
    realized7dPct: _decN(j['realized_7d_pct']),
    parkinson24hPct: _decN(j['parkinson_24h_pct']),
    ewmaPct: _decN(j['ewma_pct']),
    garchPct: _decN(j['garch_pct']),
    forecast24hAnnualisedPct: _decN(j['forecast_24h_annualised_pct']),
    forecast24hHorizonPct: _decN(j['forecast_24h_horizon_pct']),
    regime: _strOr(j['regime']),
    percentile: _decN(j['percentile']),
    observations: _int(j['observations']) ?? 0,
    history: _maps(j['history']).map(VolatilityHistoryPoint.fromJson).toList(),
    params: _decimalMap(j['params']),
    createdAt: _dtOr(j['created_at']),
  );
}

class SignalOut {
  const SignalOut({
    required this.id,
    required this.symbol,
    required this.horizon,
    required this.action,
    required this.direction,
    required this.strength,
    required this.confidence,
    required this.entryPrice,
    required this.targetPrice,
    required this.stopLoss,
    required this.expectedMovePct,
    required this.sigmaPct,
    required this.rationale,
    required this.expiresAt,
    required this.active,
    this.model,
    required this.createdAt,
  });

  final String id;
  final String symbol;
  final String horizon;
  final String action;
  final String direction;
  final Decimal strength;
  final Decimal confidence;
  final Decimal entryPrice;
  final Decimal targetPrice;
  final Decimal stopLoss;
  final Decimal expectedMovePct;
  final Decimal sigmaPct;
  final String rationale;
  final DateTime expiresAt;
  final bool active;
  final String? model;
  final DateTime createdAt;

  bool get isExpired => expiresAt.isBefore(DateTime.now().toUtc());

  factory SignalOut.fromJson(Map<String, dynamic> j) => SignalOut(
    id: _strOr(j['id']),
    symbol: _strOr(j['symbol']),
    horizon: _strOr(j['horizon']),
    action: _strOr(j['action']),
    direction: _strOr(j['direction']),
    strength: _dec(j['strength']),
    confidence: _dec(j['confidence']),
    entryPrice: _dec(j['entry_price']),
    targetPrice: _dec(j['target_price']),
    stopLoss: _dec(j['stop_loss']),
    expectedMovePct: _dec(j['expected_move_pct']),
    sigmaPct: _dec(j['sigma_pct']),
    rationale: _strOr(j['rationale']),
    expiresAt: _dtOr(j['expires_at']),
    active: _bool(j['active']),
    model: _str(j['model']),
    createdAt: _dtOr(j['created_at']),
  );
}

class ModelInfo {
  const ModelInfo({
    required this.forecaster,
    required this.lstmAvailable,
    required this.lstmEnabled,
    required this.lstmTrained,
    this.lstmMetrics,
    this.trainedAt,
  });

  final String forecaster;
  final bool lstmAvailable;
  final bool lstmEnabled;
  final bool lstmTrained;
  final Map<String, Decimal>? lstmMetrics;
  final DateTime? trainedAt;

  factory ModelInfo.fromJson(Map<String, dynamic> j) => ModelInfo(
    forecaster: _strOr(j['forecaster'], 'Statistical Ensemble'),
    lstmAvailable: _bool(j['lstm_available']),
    lstmEnabled: _bool(j['lstm_enabled']),
    lstmTrained: _bool(j['lstm_trained']),
    lstmMetrics: j['lstm_metrics'] == null
        ? null
        : _decimalMap(j['lstm_metrics']),
    trainedAt: _dt(j['trained_at']),
  );
}

class AccuracyBucket {
  const AccuracyBucket({
    required this.horizon,
    required this.count,
    required this.hits,
    required this.directionalAccuracyPct,
    required this.mapePct,
    required this.avgConfidence,
  });

  final String horizon;
  final int count;
  final int hits;
  final Decimal directionalAccuracyPct;
  final Decimal mapePct;
  final Decimal avgConfidence;

  factory AccuracyBucket.fromJson(Map<String, dynamic> j) => AccuracyBucket(
    horizon: _strOr(j['horizon']),
    count: _int(j['count']) ?? 0,
    hits: _int(j['hits']) ?? 0,
    directionalAccuracyPct: _dec(j['directional_accuracy_pct']),
    mapePct: _dec(j['mape_pct']),
    avgConfidence: _dec(j['avg_confidence']),
  );
}

class AccuracyOut {
  const AccuracyOut({
    this.overall,
    this.byHorizon = const [],
    this.symbol,
    required this.windowDays,
  });

  final AccuracyBucket? overall;
  final List<AccuracyBucket> byHorizon;
  final String? symbol;
  final int windowDays;

  factory AccuracyOut.fromJson(Map<String, dynamic> j) => AccuracyOut(
    overall: j['overall'] is Map<String, dynamic>
        ? AccuracyBucket.fromJson(j['overall'] as Map<String, dynamic>)
        : null,
    byHorizon: _maps(j['by_horizon']).map(AccuracyBucket.fromJson).toList(),
    symbol: _str(j['symbol']),
    windowDays: _int(j['window_days']) ?? 0,
  );
}

class SymbolForecastOut {
  const SymbolForecastOut({
    required this.symbol,
    required this.pair,
    this.price,
    this.horizons = const [],
    this.path = const [],
    this.weights = const {},
    this.volatility,
    this.signals = const [],
    required this.model,
    required this.accuracy,
    this.featureSnapshot = const {},
    required this.generatedAt,
  });

  final String symbol;
  final String pair;
  final Decimal? price;
  final List<HorizonOut> horizons;
  final List<PathPoint> path;
  final Map<String, Decimal> weights;
  final VolatilityOut? volatility;
  final List<SignalOut> signals;
  final ModelInfo model;
  final AccuracyOut accuracy;
  final Map<String, Decimal?> featureSnapshot;
  final DateTime generatedAt;

  HorizonOut? horizon(String id) {
    for (final h in horizons) {
      if (h.horizon == id) return h;
    }
    return horizons.isEmpty ? null : horizons.first;
  }

  factory SymbolForecastOut.fromJson(Map<String, dynamic> j) =>
      SymbolForecastOut(
        symbol: _strOr(j['symbol']),
        pair: _strOr(j['pair']),
        price: _decN(j['price']),
        horizons: _maps(j['horizons']).map(HorizonOut.fromJson).toList(),
        path: _maps(j['path']).map(PathPoint.fromJson).toList(),
        weights: _decimalMap(j['weights']),
        volatility: j['volatility'] is Map<String, dynamic>
            ? VolatilityOut.fromJson(j['volatility'] as Map<String, dynamic>)
            : null,
        signals: _maps(j['signals']).map(SignalOut.fromJson).toList(),
        model: ModelInfo.fromJson(_mapObj(j['model'])),
        accuracy: AccuracyOut.fromJson(_mapObj(j['accuracy'])),
        featureSnapshot: (_mapObj(
          j['feature_snapshot'],
        )).map((k, v) => MapEntry(k, _decN(v))),
        generatedAt: _dtOr(j['generated_at']),
      );
}

class ReportOut {
  const ReportOut({
    required this.id,
    required this.type,
    required this.title,
    this.symbol,
    required this.status,
    required this.format,
    this.sizeBytes,
    this.error,
    required this.createdAt,
    this.completedAt,
    required this.downloadUrl,
  });

  final String id;
  final String type;
  final String title;
  final String? symbol;
  final String status;
  final String format;
  final int? sizeBytes;
  final String? error;
  final DateTime createdAt;
  final DateTime? completedAt;
  final String downloadUrl;

  factory ReportOut.fromJson(Map<String, dynamic> j) => ReportOut(
    id: _strOr(j['id']),
    type: _strOr(j['type']),
    title: _strOr(j['title']),
    symbol: _str(j['symbol']),
    status: _strOr(j['status']),
    format: _strOr(j['format']),
    sizeBytes: _int(j['size_bytes']),
    error: _str(j['error']),
    createdAt: _dtOr(j['created_at']),
    completedAt: _dt(j['completed_at']),
    downloadUrl: _strOr(j['download_url']),
  );
}

class WeightsOut {
  WeightsOut({
    required this.technical,
    required this.whale,
    required this.sentiment,
    this.updatedAt,
    this.updatedBy,
  });

  final Decimal technical;
  final Decimal whale;
  final Decimal sentiment;
  final DateTime? updatedAt;
  final String? updatedBy;

  factory WeightsOut.fromJson(Map<String, dynamic> j) => WeightsOut(
    technical: _dec(j['technical']),
    whale: _dec(j['whale']),
    sentiment: _dec(j['sentiment']),
    updatedAt: _dt(j['updated_at']),
    updatedBy: _str(j['updated_by']),
  );
}

// --- Fraud & risk DTOs ------------------------------------------------------

class Finding {
  const Finding({
    required this.id,
    this.swc,
    required this.title,
    required this.severity,
    required this.category,
    required this.description,
    required this.recommendation,
    this.lines = const [],
    this.snippet,
    this.function,
    this.contract,
  });

  final String id;
  final String? swc;
  final String title;
  final String severity;
  final String category;
  final String description;
  final String recommendation;
  final List<int> lines;
  final String? snippet;
  final String? function;
  final String? contract;

  factory Finding.fromJson(Map<String, dynamic> j) => Finding(
    id: _strOr(j['id']),
    swc: _str(j['swc']),
    title: _strOr(j['title']),
    severity: _strOr(j['severity']),
    category: _strOr(j['category']),
    description: _strOr(j['description']),
    recommendation: _strOr(j['recommendation']),
    lines: _arr(j['lines']).map((e) => _int(e) ?? 0).toList(),
    snippet: _str(j['snippet']),
    function: _str(j['function']),
    contract: _str(j['contract']),
  );
}

class ScanOut {
  const ScanOut({
    required this.id,
    required this.userId,
    required this.chain,
    this.address,
    this.contractName,
    required this.verified,
    this.compilerVersion,
    required this.isProxy,
    this.implementation,
    required this.kind,
    this.findings = const [],
    required this.riskScore,
    required this.riskLabel,
    this.stats = const {},
    required this.durationMs,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String chain;
  final String? address;
  final String? contractName;
  final bool verified;
  final String? compilerVersion;
  final bool isProxy;
  final String? implementation;
  final String kind;
  final List<Finding> findings;
  final int riskScore;
  final String riskLabel;
  final Map<String, dynamic> stats;
  final int durationMs;
  final DateTime createdAt;

  factory ScanOut.fromJson(Map<String, dynamic> j) => ScanOut(
    id: _strOr(j['id']),
    userId: _strOr(j['user_id']),
    chain: _strOr(j['chain']),
    address: _str(j['address']),
    contractName: _str(j['contract_name']),
    verified: _bool(j['verified']),
    compilerVersion: _str(j['compiler_version']),
    isProxy: _bool(j['is_proxy']),
    implementation: _str(j['implementation']),
    kind: _strOr(j['kind']),
    findings: _maps(j['findings']).map(Finding.fromJson).toList(),
    riskScore: _int(j['risk_score']) ?? 0,
    riskLabel: _strOr(j['risk_label']),
    stats: _mapObj(j['stats']),
    durationMs: _int(j['duration_ms']) ?? 0,
    createdAt: _dtOr(j['created_at']),
  );
}

class ScoreComponent {
  ScoreComponent({
    required this.name,
    required this.score,
    this.max,
    this.weight,
    this.detail,
  });

  final String name;
  final Decimal score;
  final Decimal? max;
  final Decimal? weight;
  final String? detail;

  factory ScoreComponent.fromJson(Map<String, dynamic> j) => ScoreComponent(
    name: _strOr(j['name']),
    score: _dec(j['score']),
    max: _decN(j['max']),
    weight: _decN(j['weight']),
    detail: _str(j['detail']),
  );
}

class ProjectScoreOut {
  const ProjectScoreOut({
    required this.id,
    required this.chain,
    required this.address,
    this.symbol,
    required this.score,
    required this.label,
    this.components = const [],
    this.inputs = const {},
    required this.computedAt,
  });

  final String id;
  final String chain;
  final String address;
  final String? symbol;
  final int score;
  final String label;
  final List<ScoreComponent> components;
  final Map<String, dynamic> inputs;
  final DateTime computedAt;

  factory ProjectScoreOut.fromJson(Map<String, dynamic> j) => ProjectScoreOut(
    id: _strOr(j['id']),
    chain: _strOr(j['chain']),
    address: _strOr(j['address']),
    symbol: _str(j['symbol']),
    score: _int(j['score']) ?? 0,
    label: _strOr(j['label']),
    components: _maps(j['components']).map(ScoreComponent.fromJson).toList(),
    inputs: _mapObj(j['inputs']),
    computedAt: _dtOr(j['computed_at']),
  );
}

class FraudAlertOut {
  const FraudAlertOut({
    required this.id,
    required this.type,
    required this.severity,
    this.tokenAddress,
    this.pairAddress,
    required this.chain,
    this.symbol,
    required this.title,
    required this.body,
    this.evidence = const {},
    required this.fingerprint,
    required this.riskScore,
    this.acknowledgedAt,
    this.acknowledgedBy,
    required this.createdAt,
  });

  final String id;
  final String type;
  final String severity;
  final String? tokenAddress;
  final String? pairAddress;
  final String chain;
  final String? symbol;
  final String title;
  final String body;
  final Map<String, dynamic> evidence;
  final String fingerprint;
  final int riskScore;
  final DateTime? acknowledgedAt;
  final String? acknowledgedBy;
  final DateTime createdAt;

  bool get acknowledged => acknowledgedAt != null;

  factory FraudAlertOut.fromJson(Map<String, dynamic> j) => FraudAlertOut(
    id: _strOr(j['id']),
    type: _strOr(j['type']),
    severity: _strOr(j['severity']),
    tokenAddress: _str(j['token_address']),
    pairAddress: _str(j['pair_address']),
    chain: _strOr(j['chain']),
    symbol: _str(j['symbol']),
    title: _strOr(j['title']),
    body: _strOr(j['body']),
    evidence: _mapObj(j['evidence']),
    fingerprint: _strOr(j['fingerprint']),
    riskScore: _int(j['risk_score']) ?? 0,
    acknowledgedAt: _dt(j['acknowledged_at']),
    acknowledgedBy: _str(j['acknowledged_by']),
    createdAt: _dtOr(j['created_at']),
  );
}

class WatchedPairOut {
  const WatchedPairOut({
    required this.id,
    required this.chain,
    required this.pairAddress,
    this.tokenAddress,
    this.baseSymbol,
    this.quoteSymbol,
    this.dex,
    this.label,
    required this.active,
    this.lastCheckedAt,
    this.lastLiquidityUsd,
    this.lastPriceUsd,
    required this.createdAt,
  });

  final String id;
  final String chain;
  final String pairAddress;
  final String? tokenAddress;
  final String? baseSymbol;
  final String? quoteSymbol;
  final String? dex;
  final String? label;
  final bool active;
  final DateTime? lastCheckedAt;
  final Decimal? lastLiquidityUsd;
  final Decimal? lastPriceUsd;
  final DateTime createdAt;

  factory WatchedPairOut.fromJson(Map<String, dynamic> j) => WatchedPairOut(
    id: _strOr(j['id']),
    chain: _strOr(j['chain']),
    pairAddress: _strOr(j['pair_address']),
    tokenAddress: _str(j['token_address']),
    baseSymbol: _str(j['base_symbol']),
    quoteSymbol: _str(j['quote_symbol']),
    dex: _str(j['dex']),
    label: _str(j['label']),
    active: _bool(j['active'], true),
    lastCheckedAt: _dt(j['last_checked_at']),
    lastLiquidityUsd: _decN(j['last_liquidity_usd']),
    lastPriceUsd: _decN(j['last_price_usd']),
    createdAt: _dtOr(j['created_at']),
  );
}

class BlacklistOut {
  const BlacklistOut({
    required this.id,
    required this.address,
    required this.chain,
    required this.riskScore,
    required this.reason,
    required this.status,
    required this.source,
    this.notes,
    this.tags = const [],
    required this.createdAt,
  });

  final String id;
  final String address;
  final String chain;
  final int riskScore;
  final String reason;
  final String status;
  final String source;
  final String? notes;
  final List<String> tags;
  final DateTime createdAt;

  factory BlacklistOut.fromJson(Map<String, dynamic> j) => BlacklistOut(
    id: _strOr(j['id']),
    address: _strOr(j['address']),
    chain: _strOr(j['chain']),
    riskScore: _int(j['risk_score']) ?? 0,
    reason: _strOr(j['reason']),
    status: _strOr(j['status']),
    source: _strOr(j['source']),
    notes: _str(j['notes']),
    tags: _strings(j['tags']),
    createdAt: _dtOr(j['created_at']),
  );
}

class FraudStatsOut {
  const FraudStatsOut({
    required this.totalScans,
    required this.recentScans24h,
    this.alertsBySeverity = const {},
    required this.monitoredPairs,
    required this.blacklistedAddresses,
    this.averageProjectScore,
  });

  final int totalScans;
  final int recentScans24h;
  final Map<String, int> alertsBySeverity;
  final int monitoredPairs;
  final int blacklistedAddresses;
  final Decimal? averageProjectScore;

  factory FraudStatsOut.fromJson(Map<String, dynamic> j) => FraudStatsOut(
    totalScans: _int(j['total_scans']) ?? 0,
    recentScans24h: _int(j['recent_scans_24h']) ?? 0,
    alertsBySeverity: _mapObj(
      j['alerts_by_severity'],
    ).map((k, v) => MapEntry(k, _int(v) ?? 0)),
    monitoredPairs: _int(j['monitored_pairs']) ?? 0,
    blacklistedAddresses: _int(j['blacklisted_addresses']) ?? 0,
    averageProjectScore: _decN(j['average_project_score']),
  );
}

// --- Research DTOs ----------------------------------------------------------

class ChartResponse {
  const ChartResponse({
    required this.symbol,
    required this.interval,
    required this.range,
    required this.from,
    required this.to,
    required this.series,
  });

  final String symbol;
  final String interval;
  final String range;
  final DateTime from;
  final DateTime to;
  final Map<String, List<Map<String, dynamic>>> series;

  factory ChartResponse.fromJson(Map<String, dynamic> j) => ChartResponse(
    symbol: _strOr(j['symbol']),
    interval: _strOr(j['interval']),
    range: _strOr(j['range']),
    from: _dtOr(j['from']),
    to: _dtOr(j['to']),
    series: _mapObj(j['series']).map((k, v) => MapEntry(k, _maps(v))),
  );
}

class ChatMessageOut {
  const ChatMessageOut({
    required this.id,
    required this.role,
    required this.content,
    this.toolCalls = const [],
    this.data = const {},
    this.model,
    this.tokens,
    this.latencyMs,
    required this.createdAt,
  });

  final String id;
  final String role;
  final String content;
  final List<Map<String, dynamic>> toolCalls;
  final Map<String, dynamic> data;
  final String? model;
  final int? tokens;
  final int? latencyMs;
  final DateTime createdAt;

  factory ChatMessageOut.fromJson(Map<String, dynamic> j) => ChatMessageOut(
    id: _strOr(j['id']),
    role: _strOr(j['role']),
    content: _strOr(j['content']),
    toolCalls: _maps(j['tool_calls']),
    data: _mapObj(j['data']),
    model: _str(j['model']),
    tokens: _int(j['tokens']),
    latencyMs: _int(j['latency_ms']),
    createdAt: _dtOr(j['created_at']),
  );
}

class ChatSessionOut {
  const ChatSessionOut({
    required this.id,
    required this.title,
    required this.model,
    required this.messageCount,
    this.lastMessageAt,
    required this.pinned,
    required this.archived,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String model;
  final int messageCount;
  final DateTime? lastMessageAt;
  final bool pinned;
  final bool archived;
  final DateTime createdAt;

  factory ChatSessionOut.fromJson(Map<String, dynamic> j) => ChatSessionOut(
    id: _strOr(j['id']),
    title: _strOr(j['title'], 'Research session'),
    model: _strOr(j['model']),
    messageCount: _int(j['message_count']) ?? 0,
    lastMessageAt: _dt(j['last_message_at']),
    pinned: _bool(j['pinned']),
    archived: _bool(j['archived']),
    createdAt: _dtOr(j['created_at']),
  );
}

class ChatReply {
  const ChatReply({
    required this.session,
    required this.userMessage,
    required this.assistantMessage,
  });

  final ChatSessionOut session;
  final ChatMessageOut userMessage;
  final ChatMessageOut assistantMessage;

  factory ChatReply.fromJson(Map<String, dynamic> j) => ChatReply(
    session: ChatSessionOut.fromJson(_mapObj(j['session'])),
    userMessage: ChatMessageOut.fromJson(_mapObj(j['user_message'])),
    assistantMessage: ChatMessageOut.fromJson(_mapObj(j['assistant_message'])),
  );
}

class InsightOut {
  const InsightOut({
    required this.id,
    required this.period,
    required this.periodStart,
    required this.periodEnd,
    required this.title,
    required this.summary,
    this.highlights = const [],
    this.metrics = const {},
    this.performers = const {},
    required this.generatedBy,
    required this.inProgress,
    this.updatedAt,
  });

  final String id;
  final String period;
  final DateTime periodStart;
  final DateTime periodEnd;
  final String title;
  final String summary;
  final List<String> highlights;
  final Map<String, dynamic> metrics;
  final Map<String, dynamic> performers;
  final String generatedBy;
  final bool inProgress;
  final DateTime? updatedAt;

  factory InsightOut.fromJson(Map<String, dynamic> j) => InsightOut(
    id: _strOr(j['id']),
    period: _strOr(j['period']),
    periodStart: _dtOr(j['period_start']),
    periodEnd: _dtOr(j['period_end']),
    title: _strOr(j['title']),
    summary: _strOr(j['summary']),
    highlights: _strings(j['highlights']),
    metrics: _mapObj(j['metrics']),
    performers: _mapObj(j['performers']),
    generatedBy: _strOr(j['generated_by']),
    inProgress: _bool(j['in_progress']),
    updatedAt: _dt(j['updated_at']),
  );
}

class SessionDetailOut {
  const SessionDetailOut({required this.session, required this.messages});

  final ChatSessionOut session;
  final List<ChatMessageOut> messages;

  factory SessionDetailOut.fromJson(Map<String, dynamic> j) => SessionDetailOut(
    session: ChatSessionOut.fromJson(j),
    messages: _maps(j['messages']).map(ChatMessageOut.fromJson).toList(),
  );
}

class SavedReportOut {
  const SavedReportOut({
    required this.id,
    required this.title,
    this.symbol,
    required this.status,
    required this.format,
  });

  final String id;
  final String title;
  final String? symbol;
  final String status;
  final String format;

  factory SavedReportOut.fromJson(Map<String, dynamic> j) => SavedReportOut(
    id: _strOr(j['id']),
    title: _strOr(j['title']),
    symbol: _str(j['symbol']),
    status: _strOr(j['status']),
    format: _strOr(j['format']),
  );
}

class TrendingTopicOut {
  const TrendingTopicOut({this.topic, this.name, this.count});

  final String? topic;
  final String? name;
  final int? count;

  String get label => topic ?? name ?? 'Topic';

  factory TrendingTopicOut.fromJson(Map<String, dynamic> j) => TrendingTopicOut(
    topic: _str(j['topic']),
    name: _str(j['name']),
    count: _int(j['count']),
  );
}

class LibraryOut {
  const LibraryOut({
    required this.sessions,
    required this.savedReports,
    required this.trendingTopics,
    this.latestInsight,
    required this.assistantMode,
  });

  final List<ChatSessionOut> sessions;
  final List<SavedReportOut> savedReports;
  final List<TrendingTopicOut> trendingTopics;
  final InsightOut? latestInsight;
  final String assistantMode;

  factory LibraryOut.fromJson(Map<String, dynamic> j) => LibraryOut(
    sessions: _maps(j['sessions']).map(ChatSessionOut.fromJson).toList(),
    savedReports: _maps(
      j['saved_reports'],
    ).map(SavedReportOut.fromJson).toList(),
    trendingTopics: _maps(
      j['trending_topics'],
    ).map(TrendingTopicOut.fromJson).toList(),
    latestInsight: j['latest_insight'] is Map<String, dynamic>
        ? InsightOut.fromJson(j['latest_insight'] as Map<String, dynamic>)
        : null,
    assistantMode: _strOr(j['assistant_mode']),
  );
}

// --- Trading DTOs -----------------------------------------------------------

class OrderCreateInput {
  const OrderCreateInput({
    required this.symbol,
    required this.side,
    required this.type,
    required this.quantity,
    this.price,
    this.stopPrice,
    this.mode = 'paper',
    required this.clientOrderId,
  });

  final String symbol;
  final String side; // buy | sell
  final String type; // market | limit | stop_loss
  final Decimal quantity;
  final Decimal? price;
  final Decimal? stopPrice;
  final String mode;
  final String clientOrderId;

  Map<String, dynamic> toJson() => {
    'symbol': symbol,
    'side': side,
    'type': type,
    'quantity': quantity.toDouble(),
    if (price != null) 'price': price!.toDouble(),
    if (stopPrice != null) 'stop_price': stopPrice!.toDouble(),
    'mode': mode,
    'client_order_id': clientOrderId,
  };
}

class OrderOut {
  const OrderOut({
    required this.id,
    required this.mode,
    required this.exchange,
    required this.symbol,
    required this.pair,
    required this.side,
    required this.type,
    required this.quantity,
    this.price,
    this.stopPrice,
    required this.status,
    required this.filledQuantity,
    required this.remainingQuantity,
    this.avgFillPrice,
    required this.fee,
    required this.feeAsset,
    required this.clientOrderId,
    this.reason,
    required this.createdAt,
    this.filledAt,
  });

  final String id;
  final String mode;
  final String exchange;
  final String symbol;
  final String pair;
  final String side;
  final String type;
  final Decimal quantity;
  final Decimal? price;
  final Decimal? stopPrice;
  final String status;
  final Decimal filledQuantity;
  final Decimal remainingQuantity;
  final Decimal? avgFillPrice;
  final Decimal fee;
  final String feeAsset;
  final String clientOrderId;
  final String? reason;
  final DateTime createdAt;
  final DateTime? filledAt;

  bool get isOpen => const [
    'new',
    'open',
    'pending',
    'working',
    'triggered',
    'partially_filled',
  ].contains(status);

  factory OrderOut.fromJson(Map<String, dynamic> j) => OrderOut(
    id: _strOr(j['id']),
    mode: _strOr(j['mode']),
    exchange: _strOr(j['exchange']),
    symbol: _strOr(j['symbol']),
    pair: _strOr(j['pair']),
    side: _strOr(j['side']),
    type: _strOr(j['type']),
    quantity: _dec(j['quantity']),
    price: _decN(j['price']),
    stopPrice: _decN(j['stop_price']),
    status: _strOr(j['status']),
    filledQuantity: _dec(j['filled_quantity']),
    remainingQuantity: _dec(j['remaining_quantity']),
    avgFillPrice: _decN(j['avg_fill_price']),
    fee: _dec(j['fee']),
    feeAsset: _strOr(j['fee_asset']),
    clientOrderId: _strOr(j['client_order_id']),
    reason: _str(j['reason']),
    createdAt: _dtOr(j['created_at']),
    filledAt: _dt(j['filled_at']),
  );
}

class FillOut {
  const FillOut({
    required this.id,
    required this.orderId,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.price,
    required this.notional,
    required this.fee,
    required this.feeAsset,
    required this.realizedPnl,
    required this.createdAt,
  });

  final String id;
  final String orderId;
  final String symbol;
  final String side;
  final Decimal quantity;
  final Decimal price;
  final Decimal notional;
  final Decimal fee;
  final String feeAsset;
  final Decimal realizedPnl;
  final DateTime createdAt;

  factory FillOut.fromJson(Map<String, dynamic> j) => FillOut(
    id: _strOr(j['id']),
    orderId: _strOr(j['order_id']),
    symbol: _strOr(j['symbol']),
    side: _strOr(j['side']),
    quantity: _dec(j['quantity']),
    price: _dec(j['price']),
    notional: _dec(j['notional']),
    fee: _dec(j['fee']),
    feeAsset: _strOr(j['fee_asset']),
    realizedPnl: _dec(j['realized_pnl']),
    createdAt: _dtOr(j['created_at']),
  );
}

class PortfolioPosition {
  const PortfolioPosition({
    required this.symbol,
    required this.quantity,
    required this.avgEntryPrice,
    this.currentPrice,
    required this.marketValue,
    required this.unrealizedPnl,
    this.unrealizedPnlPct,
    required this.realizedPnl,
    required this.allocationPct,
  });

  final String symbol;
  final Decimal quantity;
  final Decimal avgEntryPrice;
  final Decimal? currentPrice;
  final Decimal marketValue;
  final Decimal unrealizedPnl;
  final Decimal? unrealizedPnlPct;
  final Decimal realizedPnl;
  final Decimal allocationPct;

  PortfolioPosition copyWith({
    Decimal? currentPrice,
    Decimal? marketValue,
    Decimal? unrealizedPnl,
    Decimal? unrealizedPnlPct,
  }) => PortfolioPosition(
    symbol: symbol,
    quantity: quantity,
    avgEntryPrice: avgEntryPrice,
    currentPrice: currentPrice ?? this.currentPrice,
    marketValue: marketValue ?? this.marketValue,
    unrealizedPnl: unrealizedPnl ?? this.unrealizedPnl,
    unrealizedPnlPct: unrealizedPnlPct ?? this.unrealizedPnlPct,
    realizedPnl: realizedPnl,
    allocationPct: allocationPct,
  );

  factory PortfolioPosition.fromJson(Map<String, dynamic> j) =>
      PortfolioPosition(
        symbol: _strOr(j['symbol']),
        quantity: _dec(j['quantity']),
        avgEntryPrice: _dec(j['avg_entry_price']),
        currentPrice: _decN(j['current_price']),
        marketValue: _dec(j['market_value']),
        unrealizedPnl: _dec(j['unrealized_pnl']),
        unrealizedPnlPct: _decN(j['unrealized_pnl_pct']),
        realizedPnl: _dec(j['realized_pnl']),
        allocationPct: _dec(j['allocation_pct']),
      );
}

class AllocationSlice {
  const AllocationSlice({
    required this.symbol,
    required this.pct,
    required this.value,
  });

  final String symbol;
  final Decimal pct;
  final Decimal value;

  factory AllocationSlice.fromJson(Map<String, dynamic> j) => AllocationSlice(
    symbol: _strOr(j['symbol']),
    pct: _dec(j['pct']),
    value: _dec(j['value']),
  );
}

class PortfolioOut {
  const PortfolioOut({
    required this.mode,
    required this.quoteAsset,
    required this.cash,
    required this.positionsValue,
    required this.equity,
    required this.unrealizedPnl,
    this.unrealizedPnlPct,
    required this.realizedPnl,
    required this.feesPaid,
    this.startingBalance,
    this.totalReturnPct,
    this.dayChangePct,
    this.equityHighWater,
    this.drawdownPct,
    this.positions = const [],
    this.allocation = const [],
    this.note,
    required this.updatedAt,
  });

  final String mode;
  final String quoteAsset;
  final Decimal cash;
  final Decimal positionsValue;
  final Decimal equity;
  final Decimal unrealizedPnl;
  final Decimal? unrealizedPnlPct;
  final Decimal realizedPnl;
  final Decimal feesPaid;
  final Decimal? startingBalance;
  final Decimal? totalReturnPct;
  final Decimal? dayChangePct;
  final Decimal? equityHighWater;
  final Decimal? drawdownPct;
  final List<PortfolioPosition> positions;
  final List<AllocationSlice> allocation;
  final String? note;
  final DateTime updatedAt;

  PortfolioOut copyWith({
    List<PortfolioPosition>? positions,
    Decimal? unrealizedPnl,
    Decimal? equity,
  }) => PortfolioOut(
    mode: mode,
    quoteAsset: quoteAsset,
    cash: cash,
    positionsValue: positionsValue,
    equity: equity ?? this.equity,
    unrealizedPnl: unrealizedPnl ?? this.unrealizedPnl,
    unrealizedPnlPct: unrealizedPnlPct,
    realizedPnl: realizedPnl,
    feesPaid: feesPaid,
    startingBalance: startingBalance,
    totalReturnPct: totalReturnPct,
    dayChangePct: dayChangePct,
    equityHighWater: equityHighWater,
    drawdownPct: drawdownPct,
    positions: positions ?? this.positions,
    allocation: allocation,
    note: note,
    updatedAt: updatedAt,
  );

  factory PortfolioOut.fromJson(Map<String, dynamic> j) => PortfolioOut(
    mode: _strOr(j['mode'], 'paper'),
    quoteAsset: _strOr(j['quote_asset'], 'USDT'),
    cash: _dec(j['cash']),
    positionsValue: _dec(j['positions_value']),
    equity: _dec(j['equity']),
    unrealizedPnl: _dec(j['unrealized_pnl']),
    unrealizedPnlPct: _decN(j['unrealized_pnl_pct']),
    realizedPnl: _dec(j['realized_pnl']),
    feesPaid: _dec(j['fees_paid']),
    startingBalance: _decN(j['starting_balance']),
    totalReturnPct: _decN(j['total_return_pct']),
    dayChangePct: _decN(j['day_change_pct']),
    equityHighWater: _decN(j['equity_high_water']),
    drawdownPct: _decN(j['drawdown_pct']),
    positions: _maps(j['positions']).map(PortfolioPosition.fromJson).toList(),
    allocation: _maps(j['allocation']).map(AllocationSlice.fromJson).toList(),
    note: _str(j['note']),
    updatedAt: _dtOr(j['updated_at']),
  );

  static final PortfolioOut empty = PortfolioOut(
    mode: 'paper',
    quoteAsset: 'USDT',
    cash: Decimal.zero,
    positionsValue: Decimal.zero,
    equity: Decimal.zero,
    unrealizedPnl: Decimal.zero,
    realizedPnl: Decimal.zero,
    feesPaid: Decimal.zero,
    updatedAt: _epoch,
  );

  static final DateTime _epoch = DateTime.utc(1970);
}

class PortfolioHistoryPoint {
  const PortfolioHistoryPoint({
    required this.ts,
    required this.equity,
    required this.cash,
    required this.positionsValue,
    required this.unrealizedPnl,
    required this.realizedPnl,
  });

  final DateTime ts;
  final Decimal equity;
  final Decimal cash;
  final Decimal positionsValue;
  final Decimal unrealizedPnl;
  final Decimal realizedPnl;

  factory PortfolioHistoryPoint.fromJson(Map<String, dynamic> j) =>
      PortfolioHistoryPoint(
        ts: _dtOr(j['ts']),
        equity: _dec(j['equity']),
        cash: _dec(j['cash']),
        positionsValue: _dec(j['positions_value']),
        unrealizedPnl: _dec(j['unrealized_pnl']),
        realizedPnl: _dec(j['realized_pnl']),
      );
}

class PaperResetOut {
  const PaperResetOut({
    required this.canceledOrders,
    required this.closedPositions,
    required this.portfolio,
  });

  final int canceledOrders;
  final int closedPositions;
  final PortfolioOut portfolio;

  factory PaperResetOut.fromJson(Map<String, dynamic> j) => PaperResetOut(
    canceledOrders: _int(j['canceled_orders']) ?? 0,
    closedPositions: _int(j['closed_positions']) ?? 0,
    portfolio: PortfolioOut.fromJson(_mapObj(j['portfolio'])),
  );
}

class TradingCapabilities {
  const TradingCapabilities({
    required this.paper,
    required this.liveEnabled,
    this.kycRequiredForLive = true,
    this.walletEnabled = false,
    this.supportedExchanges = const [],
    required this.defaultExchange,
    required this.quoteAsset,
    required this.paperStartingBalance,
    required this.paperFeeRate,
    required this.paperSlippageBps,
    this.orderTypes = const [],
  });

  final bool paper;
  final bool liveEnabled;
  final bool kycRequiredForLive;
  final bool walletEnabled;
  final List<String> supportedExchanges;
  final String defaultExchange;
  final String quoteAsset;
  final Decimal paperStartingBalance;
  final Decimal paperFeeRate;
  final int paperSlippageBps;
  final List<String> orderTypes;

  factory TradingCapabilities.fromJson(Map<String, dynamic> j) =>
      TradingCapabilities(
        paper: _bool(j['paper'], true),
        liveEnabled: _bool(j['live_enabled']),
        kycRequiredForLive: _bool(j['kyc_required_for_live'], true),
        walletEnabled: _bool(j['wallet_enabled']),
        supportedExchanges: _strings(j['supported_exchanges']),
        defaultExchange: _strOr(j['default_exchange'], 'paper'),
        quoteAsset: _strOr(j['quote_asset'], 'USDT'),
        paperStartingBalance: _dec(j['paper_starting_balance']),
        paperFeeRate: _dec(j['paper_fee_rate']),
        paperSlippageBps: _int(j['paper_slippage_bps']) ?? 0,
        orderTypes: _strings(j['order_types']),
      );
}

// --- KYC, Dataset, Feeds, Wallets & Test Runner DTOs ------------------------

typedef KycSubmitRequest = KycSubmitInput;

class KycSubmitInput {
  const KycSubmitInput({
    required this.legalFullName,
    required this.dateOfBirth,
    required this.nationality,
    required this.countryOfResidence,
    required this.addressLine,
    required this.city,
    required this.postalCode,
    required this.idType,
    required this.idNumber,
    required this.idFrontData,
    this.idBackData,
    required this.selfieData,
    required this.sourceOfFunds,
  });

  final String legalFullName;
  final String dateOfBirth;
  final String nationality;
  final String countryOfResidence;
  final String addressLine;
  final String city;
  final String postalCode;
  final String idType;
  final String idNumber;
  final String idFrontData;
  final String? idBackData;
  final String selfieData;
  final String sourceOfFunds;

  Map<String, dynamic> toJson() => {
    'legal_full_name': legalFullName,
    'date_of_birth': dateOfBirth,
    'nationality': nationality,
    'country_of_residence': countryOfResidence,
    'address_line': addressLine,
    'city': city,
    'postal_code': postalCode,
    'id_type': idType,
    'id_number': idNumber,
    'id_front_data': idFrontData,
    if (idBackData != null) 'id_back_data': idBackData,
    'selfie_data': selfieData,
    'source_of_funds': sourceOfFunds,
  };
}

class KycSubmissionPublic {
  const KycSubmissionPublic({
    required this.id,
    required this.status,
    required this.legalFullName,
    required this.dateOfBirth,
    required this.nationality,
    required this.countryOfResidence,
    required this.addressLine,
    required this.city,
    required this.postalCode,
    required this.idType,
    required this.idNumber,
    required this.sourceOfFunds,
    required this.submittedAt,
    this.reviewedAt,
    this.reviewNotes,
    this.rejectionReason,
  });

  final String id;
  final String status;
  final String legalFullName;
  final String dateOfBirth;
  final String nationality;
  final String countryOfResidence;
  final String addressLine;
  final String city;
  final String postalCode;
  final String idType;
  final String idNumber;
  final String sourceOfFunds;
  final DateTime submittedAt;
  final DateTime? reviewedAt;
  final String? reviewNotes;
  final String? rejectionReason;

  factory KycSubmissionPublic.fromJson(Map<String, dynamic> j) =>
      KycSubmissionPublic(
        id: _strOr(j['id']),
        status: _strOr(j['status'], 'pending'),
        legalFullName: _strOr(j['legal_full_name']),
        dateOfBirth: _strOr(j['date_of_birth']),
        nationality: _strOr(j['nationality']),
        countryOfResidence: _strOr(j['country_of_residence']),
        addressLine: _strOr(j['address_line']),
        city: _strOr(j['city']),
        postalCode: _strOr(j['postal_code']),
        idType: _strOr(j['id_type'], 'passport'),
        idNumber: _strOr(j['id_number']),
        sourceOfFunds: _strOr(j['source_of_funds']),
        submittedAt: _dtOr(j['submitted_at']),
        reviewedAt: _dt(j['reviewed_at']),
        reviewNotes: _str(j['review_notes']),
        rejectionReason: _str(j['rejection_reason']),
      );
}

class KycStatusResponse {
  const KycStatusResponse({
    required this.kycStatus,
    this.kycVerifiedAt,
    this.latestSubmission,
  });

  final String kycStatus;
  final DateTime? kycVerifiedAt;
  final KycSubmissionPublic? latestSubmission;

  factory KycStatusResponse.fromJson(Map<String, dynamic> j) =>
      KycStatusResponse(
        kycStatus: _strOr(j['kyc_status'], 'not_submitted'),
        kycVerifiedAt: _dt(j['kyc_verified_at']),
        latestSubmission: j['latest_submission'] is Map
            ? KycSubmissionPublic.fromJson(_mapObj(j['latest_submission']))
            : null,
      );
}

class KycSubmissionAdminOut {
  const KycSubmissionAdminOut({
    required this.id,
    required this.userId,
    required this.userEmail,
    required this.status,
    required this.legalFullName,
    required this.dateOfBirth,
    required this.nationality,
    required this.countryOfResidence,
    required this.addressLine,
    required this.city,
    required this.postalCode,
    required this.idType,
    required this.idNumber,
    this.idFrontData,
    this.idBackData,
    this.selfieData,
    required this.sourceOfFunds,
    required this.submittedAt,
    this.reviewedAt,
    this.reviewedBy,
    this.reviewerEmail,
    this.reviewNotes,
    this.rejectionReason,
  });

  final String id;
  final String userId;
  final String userEmail;
  final String status;
  final String legalFullName;
  final String dateOfBirth;
  final String nationality;
  final String countryOfResidence;
  final String addressLine;
  final String city;
  final String postalCode;
  final String idType;
  final String idNumber;
  final String? idFrontData;
  final String? idBackData;
  final String? selfieData;
  final String sourceOfFunds;
  final DateTime submittedAt;
  final DateTime? reviewedAt;
  final String? reviewedBy;
  final String? reviewerEmail;
  final String? reviewNotes;
  final String? rejectionReason;

  factory KycSubmissionAdminOut.fromJson(Map<String, dynamic> j) =>
      KycSubmissionAdminOut(
        id: _strOr(j['id']),
        userId: _strOr(j['user_id']),
        userEmail: _strOr(j['user_email']),
        status: _strOr(j['status'], 'pending'),
        legalFullName: _strOr(j['legal_full_name']),
        dateOfBirth: _strOr(j['date_of_birth']),
        nationality: _strOr(j['nationality']),
        countryOfResidence: _strOr(j['country_of_residence']),
        addressLine: _strOr(j['address_line']),
        city: _strOr(j['city']),
        postalCode: _strOr(j['postal_code']),
        idType: _strOr(j['id_type'], 'passport'),
        idNumber: _strOr(j['id_number']),
        idFrontData: _str(j['id_front_data']),
        idBackData: _str(j['id_back_data']),
        selfieData: _str(j['selfie_data']),
        sourceOfFunds: _strOr(j['source_of_funds']),
        submittedAt: _dtOr(j['submitted_at']),
        reviewedAt: _dt(j['reviewed_at']),
        reviewedBy: _str(j['reviewed_by']),
        reviewerEmail: _str(j['reviewer_email']),
        reviewNotes: _str(j['review_notes']),
        rejectionReason: _str(j['rejection_reason']),
      );
}

class DatasetCollectionInfo {
  const DatasetCollectionInfo({
    required this.name,
    required this.count,
    this.isTimeseries = false,
    this.sampleFields = const [],
  });

  final String name;
  final int count;
  final bool isTimeseries;
  final List<String> sampleFields;

  factory DatasetCollectionInfo.fromJson(Map<String, dynamic> j) =>
      DatasetCollectionInfo(
        name: _strOr(j['name']),
        count: _int(j['count']) ?? 0,
        isTimeseries: _bool(j['is_timeseries']),
        sampleFields: _strings(j['sample_fields']),
      );
}

class DatasetPageOut {
  const DatasetPageOut({
    required this.collection,
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.pages,
    this.fields = const [],
  });

  final String collection;
  final List<Map<String, dynamic>> items;
  final int total;
  final int page;
  final int pageSize;
  final int pages;
  final List<String> fields;

  factory DatasetPageOut.fromJson(Map<String, dynamic> j) => DatasetPageOut(
    collection: _strOr(j['collection']),
    items: _maps(j['items']),
    total: _int(j['total']) ?? 0,
    page: _int(j['page']) ?? 1,
    pageSize: _int(j['page_size']) ?? 25,
    pages: _int(j['pages']) ?? 1,
    fields: _strings(j['fields']),
  );
}

class LiveFeedItem {
  const LiveFeedItem({
    required this.id,
    required this.platform,
    required this.sourceName,
    required this.title,
    this.summary,
    this.url,
    this.author,
    this.symbols = const [],
    this.sentimentLabel,
    this.sentimentScore,
    required this.publishedAt,
  });

  final String id;
  final String platform;
  final String sourceName;
  final String title;
  final String? summary;
  final String? url;
  final String? author;
  final List<String> symbols;
  final String? sentimentLabel;
  final Decimal? sentimentScore;
  final DateTime publishedAt;

  factory LiveFeedItem.fromJson(Map<String, dynamic> j) => LiveFeedItem(
    id: _strOr(j['id']),
    platform: _strOr(j['platform']),
    sourceName: _strOr(j['source_name']),
    title: _strOr(j['title']),
    summary: _str(j['summary']),
    url: _str(j['url']),
    author: _str(j['author']),
    symbols: _strings(j['symbols']),
    sentimentLabel: _str(j['sentiment_label']),
    sentimentScore: _decN(j['sentiment_score']),
    publishedAt: _dtOr(j['published_at']),
  );
}

class LiveFeedResponse {
  const LiveFeedResponse({
    required this.items,
    this.platformCounts24h = const {},
    required this.generatedAt,
  });

  final List<LiveFeedItem> items;
  final Map<String, int> platformCounts24h;
  final DateTime generatedAt;

  factory LiveFeedResponse.fromJson(Map<String, dynamic> j) =>
      LiveFeedResponse(
        items: _maps(j['items']).map(LiveFeedItem.fromJson).toList(),
        platformCounts24h: _mapObj(j['platform_counts_24h']).map(
          (k, v) => MapEntry(k, _int(v) ?? 0),
        ),
        generatedAt: _dtOr(j['generated_at']),
      );
}

class WalletAsset {
  const WalletAsset({
    required this.symbol,
    this.contract,
    required this.decimals,
  });

  final String symbol;
  final String? contract;
  final int decimals;

  factory WalletAsset.fromJson(Map<String, dynamic> j) => WalletAsset(
    symbol: _strOr(j['symbol']),
    contract: _str(j['contract']),
    decimals: _int(j['decimals']) ?? 6,
  );
}

class WalletNetwork {
  const WalletNetwork({
    required this.key,
    required this.name,
    required this.kind,
    required this.nativeSymbol,
    required this.confirmations,
    required this.explorer,
    this.assets = const [],
  });

  final String key;
  final String name;
  final String kind;
  final String nativeSymbol;
  final int confirmations;
  final String explorer;
  final List<WalletAsset> assets;

  factory WalletNetwork.fromJson(Map<String, dynamic> j) => WalletNetwork(
    key: _strOr(j['key']),
    name: _strOr(j['name']),
    kind: _strOr(j['kind']),
    nativeSymbol: _strOr(j['native_symbol']),
    confirmations: _int(j['confirmations']) ?? 1,
    explorer: _strOr(j['explorer']),
    assets: _maps(j['assets']).map(WalletAsset.fromJson).toList(),
  );
}

class WalletOut {
  const WalletOut({
    required this.chain,
    required this.chainName,
    required this.asset,
    required this.available,
    required this.locked,
    required this.total,
    this.address,
  });

  final String chain;
  final String chainName;
  final String asset;
  final Decimal available;
  final Decimal locked;
  final Decimal total;
  final String? address;

  factory WalletOut.fromJson(Map<String, dynamic> j) => WalletOut(
    chain: _strOr(j['chain']),
    chainName: _strOr(j['chain_name']),
    asset: _strOr(j['asset']),
    available: _dec(j['available']),
    locked: _dec(j['locked']),
    total: _dec(j['total']),
    address: _str(j['address']),
  );
}

class DepositAddressOut {
  const DepositAddressOut({
    required this.chain,
    required this.chainName,
    required this.kind,
    required this.address,
    required this.nativeSymbol,
    required this.explorer,
    String? network,
    this.assets = const [],
  }) : _network = network;

  final String chain;
  final String chainName;
  final String kind;
  final String address;
  final String nativeSymbol;
  final String explorer;
  final String? _network;
  final List<WalletAsset> assets;

  String get network => _network ?? chain;

  factory DepositAddressOut.fromJson(Map<String, dynamic> j) =>
      DepositAddressOut(
        chain: _strOr(j['chain']),
        chainName: _strOr(j['chain_name']),
        kind: _strOr(j['kind']),
        address: _strOr(j['address']),
        nativeSymbol: _strOr(j['native_symbol']),
        explorer: _strOr(j['explorer']),
        network: _str(j['network']),
        assets: _maps(j['assets']).map(WalletAsset.fromJson).toList(),
      );
}

class WalletTransactionOut {
  const WalletTransactionOut({
    required this.id,
    required this.chain,
    required this.asset,
    required this.type,
    required this.direction,
    required this.amount,
    required this.balanceAfter,
    required this.status,
    this.txHash,
    this.fromAddress,
    this.toAddress,
    required this.confirmations,
    this.blockNumber,
    this.reference,
    this.note,
    required this.createdAt,
  });

  final String id;
  final String chain;
  final String asset;
  final String type;
  final String direction;
  final Decimal amount;
  final Decimal balanceAfter;
  final String status;
  final String? txHash;
  final String? fromAddress;
  final String? toAddress;
  final int confirmations;
  final int? blockNumber;
  final String? reference;
  final String? note;
  final DateTime createdAt;

  factory WalletTransactionOut.fromJson(Map<String, dynamic> j) =>
      WalletTransactionOut(
        id: _strOr(j['id']),
        chain: _strOr(j['chain']),
        asset: _strOr(j['asset']),
        type: _strOr(j['type']),
        direction: _strOr(j['direction']),
        amount: _dec(j['amount']),
        balanceAfter: _dec(j['balance_after']),
        status: _strOr(j['status']),
        txHash: _str(j['tx_hash']),
        fromAddress: _str(j['from_address']),
        toAddress: _str(j['to_address']),
        confirmations: _int(j['confirmations']) ?? 0,
        blockNumber: _int(j['block_number']),
        reference: _str(j['reference']),
        note: _str(j['note']),
        createdAt: _dtOr(j['created_at']),
      );
}

class WithdrawalOut {
  const WithdrawalOut({
    required this.id,
    required this.userId,
    required this.chain,
    required this.asset,
    required this.amount,
    required this.fee,
    required this.netAmount,
    required this.toAddress,
    required this.status,
    this.txHash,
    this.adminNote,
    this.error,
    required this.createdAt,
    this.decidedAt,
    this.broadcastAt,
    this.confirmedAt,
  });

  final String id;
  final String userId;
  final String chain;
  final String asset;
  final Decimal amount;
  final Decimal fee;
  final Decimal netAmount;
  final String toAddress;
  final String status;
  final String? txHash;
  final String? adminNote;
  final String? error;
  final DateTime createdAt;
  final DateTime? decidedAt;
  final DateTime? broadcastAt;
  final DateTime? confirmedAt;

  factory WithdrawalOut.fromJson(Map<String, dynamic> j) => WithdrawalOut(
    id: _strOr(j['id']),
    userId: _strOr(j['user_id']),
    chain: _strOr(j['chain']),
    asset: _strOr(j['asset']),
    amount: _dec(j['amount']),
    fee: _dec(j['fee']),
    netAmount: _dec(j['net_amount']),
    toAddress: _strOr(j['to_address']),
    status: _strOr(j['status']),
    txHash: _str(j['tx_hash']),
    adminNote: _str(j['admin_note']),
    error: _str(j['error']),
    createdAt: _dtOr(j['created_at']),
    decidedAt: _dt(j['decided_at']),
    broadcastAt: _dt(j['broadcast_at']),
    confirmedAt: _dt(j['confirmed_at']),
  );
}

class WalletSummary {
  const WalletSummary({
    required this.enabled,
    required this.totalAssets,
    required this.pendingWithdrawals,
    required this.networks,
    required this.updatedAt,
  });

  final bool enabled;
  final int totalAssets;
  final int pendingWithdrawals;
  final int networks;
  final DateTime updatedAt;

  factory WalletSummary.fromJson(Map<String, dynamic> j) => WalletSummary(
    enabled: _bool(j['enabled']),
    totalAssets: _int(j['total_assets']) ?? 0,
    pendingWithdrawals: _int(j['pending_withdrawals']) ?? 0,
    networks: _int(j['networks']) ?? 0,
    updatedAt: _dtOr(j['updated_at']),
  );
}

class HotWalletOut {
  const HotWalletOut({
    required this.chain,
    required this.chainName,
    required this.asset,
    required this.address,
    required this.balance,
    required this.minBalance,
    required this.low,
  });

  final String chain;
  final String chainName;
  final String asset;
  final String address;
  final Decimal balance;
  final Decimal minBalance;
  final bool low;

  factory HotWalletOut.fromJson(Map<String, dynamic> j) => HotWalletOut(
    chain: _strOr(j['chain']),
    chainName: _strOr(j['chain_name']),
    asset: _strOr(j['asset']),
    address: _strOr(j['address']),
    balance: _dec(j['balance']),
    minBalance: _dec(j['min_balance']),
    low: _bool(j['low']),
  );
}

class TestCaseOut {
  const TestCaseOut({
    required this.nodeid,
    required this.module,
    required this.name,
    required this.status,
    required this.durationMs,
    this.error,
  });

  final String nodeid;
  final String module;
  final String name;
  final String status;
  final Decimal durationMs;
  final String? error;

  factory TestCaseOut.fromJson(Map<String, dynamic> j) => TestCaseOut(
    nodeid: _strOr(j['nodeid']),
    module: _strOr(j['module']),
    name: _strOr(j['name']),
    status: _strOr(j['status'], 'passed'),
    durationMs: _dec(j['duration_ms']),
    error: _str(j['error']),
  );
}

class TestRunSummary {
  const TestRunSummary({
    required this.id,
    required this.scope,
    this.target,
    required this.status,
    required this.triggeredBy,
    required this.triggeredAt,
    this.startedAt,
    this.finishedAt,
    this.durationMs,
    required this.total,
    required this.passed,
    required this.failed,
    required this.skipped,
    required this.errors,
  });

  final String id;
  final String scope;
  final String? target;
  final String status;
  final String triggeredBy;
  final DateTime triggeredAt;
  final DateTime? startedAt;
  final DateTime? finishedAt;
  final int? durationMs;
  final int total;
  final int passed;
  final int failed;
  final int skipped;
  final int errors;

  factory TestRunSummary.fromJson(Map<String, dynamic> j) => TestRunSummary(
    id: _strOr(j['id']),
    scope: _strOr(j['scope'], 'full'),
    target: _str(j['target']),
    status: _strOr(j['status'], 'queued'),
    triggeredBy: _strOr(j['triggered_by']),
    triggeredAt: _dtOr(j['triggered_at']),
    startedAt: _dt(j['started_at']),
    finishedAt: _dt(j['finished_at']),
    durationMs: _int(j['duration_ms']),
    total: _int(j['total']) ?? 0,
    passed: _int(j['passed']) ?? 0,
    failed: _int(j['failed']) ?? 0,
    skipped: _int(j['skipped']) ?? 0,
    errors: _int(j['errors']) ?? 0,
  );
}

class TestRunDetail extends TestRunSummary {
  const TestRunDetail({
    required super.id,
    required super.scope,
    super.target,
    required super.status,
    required super.triggeredBy,
    required super.triggeredAt,
    super.startedAt,
    super.finishedAt,
    super.durationMs,
    required super.total,
    required super.passed,
    required super.failed,
    required super.skipped,
    required super.errors,
    this.cases = const [],
    this.rawOutput = '',
    this.errorMessage,
  });

  final List<TestCaseOut> cases;
  final String rawOutput;
  final String? errorMessage;

  factory TestRunDetail.fromJson(Map<String, dynamic> j) => TestRunDetail(
    id: _strOr(j['id']),
    scope: _strOr(j['scope'], 'full'),
    target: _str(j['target']),
    status: _strOr(j['status'], 'queued'),
    triggeredBy: _strOr(j['triggered_by']),
    triggeredAt: _dtOr(j['triggered_at']),
    startedAt: _dt(j['started_at']),
    finishedAt: _dt(j['finished_at']),
    durationMs: _int(j['duration_ms']),
    total: _int(j['total']) ?? 0,
    passed: _int(j['passed']) ?? 0,
    failed: _int(j['failed']) ?? 0,
    skipped: _int(j['skipped']) ?? 0,
    errors: _int(j['errors']) ?? 0,
    cases: _maps(j['cases']).map(TestCaseOut.fromJson).toList(),
    rawOutput: _strOr(j['raw_output']),
    errorMessage: _str(j['error_message']),
  );
}

class TestCatalogModule {
  const TestCatalogModule({
    required this.module,
    required this.count,
    this.tests = const [],
  });

  final String module;
  final int count;
  final List<String> tests;

  factory TestCatalogModule.fromJson(Map<String, dynamic> j) =>
      TestCatalogModule(
        module: _strOr(j['module']),
        count: _int(j['count']) ?? 0,
        tests: _strings(j['tests']),
      );
}

class TestFeatureMapping {
  const TestFeatureMapping({
    required this.feature,
    this.modules = const [],
    required this.covered,
    required this.testCount,
  });

  final String feature;
  final List<String> modules;
  final bool covered;
  final int testCount;

  factory TestFeatureMapping.fromJson(Map<String, dynamic> j) =>
      TestFeatureMapping(
        feature: _strOr(j['feature']),
        modules: _strings(j['modules']),
        covered: _bool(j['covered']),
        testCount: _int(j['test_count']) ?? 0,
      );
}

class TestCatalogOut {
  const TestCatalogOut({
    required this.totalTests,
    this.modules = const [],
    this.featureMapping = const [],
  });

  final int totalTests;
  final List<TestCatalogModule> modules;
  final List<TestFeatureMapping> featureMapping;

  factory TestCatalogOut.fromJson(Map<String, dynamic> j) => TestCatalogOut(
    totalTests: _int(j['total_tests']) ?? 0,
    modules: _maps(j['modules']).map(TestCatalogModule.fromJson).toList(),
    featureMapping: _maps(
      j['feature_mapping'],
    ).map(TestFeatureMapping.fromJson).toList(),
  );
}

// --- Notification DTOs ------------------------------------------------------

class NotificationOut {
  const NotificationOut({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.severity,
    this.data = const {},
    this.readAt,
    required this.createdAt,
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final String severity;
  final Map<String, dynamic> data;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isRead => readAt != null;

  NotificationOut copyWith({DateTime? readAt}) => NotificationOut(
    id: id,
    type: type,
    title: title,
    body: body,
    severity: severity,
    data: data,
    readAt: readAt ?? this.readAt,
    createdAt: createdAt,
  );

  factory NotificationOut.fromJson(Map<String, dynamic> j) => NotificationOut(
    id: _strOr(j['id']),
    type: _strOr(j['type']),
    title: _strOr(j['title']),
    body: _strOr(j['body']),
    severity: _strOr(j['severity']),
    data: _mapObj(j['data']),
    readAt: _dt(j['read_at']),
    createdAt: _dtOr(j['created_at']),
  );
}

// --- Admin DTOs -------------------------------------------------------------

class AdminOverviewOut {
  const AdminOverviewOut({
    required this.sourcesConnected,
    required this.sourcesTotal,
    required this.eventsPerMinute,
    this.uptimePct24h,
    required this.registeredUsers,
    this.usersGrowth30dPct,
    required this.activeUsers24h,
    required this.openAlerts24h,
    required this.generatedAt,
  });

  final int sourcesConnected;
  final int sourcesTotal;
  final Decimal eventsPerMinute;
  final Decimal? uptimePct24h;
  final int registeredUsers;
  final Decimal? usersGrowth30dPct;
  final int activeUsers24h;
  final int openAlerts24h;
  final DateTime generatedAt;

  factory AdminOverviewOut.fromJson(Map<String, dynamic> j) => AdminOverviewOut(
    sourcesConnected: _int(j['sources_connected']) ?? 0,
    sourcesTotal: _int(j['sources_total']) ?? 0,
    eventsPerMinute: _dec(j['events_per_minute']),
    uptimePct24h: _decN(j['uptime_pct_24h']),
    registeredUsers: _int(j['registered_users']) ?? 0,
    usersGrowth30dPct: _decN(j['users_growth_30d_pct']),
    activeUsers24h: _int(j['active_users_24h']) ?? 0,
    openAlerts24h: _int(j['open_alerts_24h']) ?? 0,
    generatedAt: _dtOr(j['generated_at']),
  );
}

class SystemMetricsOut {
  const SystemMetricsOut({
    required this.host,
    required this.pid,
    required this.cpuPercent,
    required this.cpuCount,
    this.loadAvg = const [],
    this.memory = const {},
    this.disk = const {},
    this.process = const {},
    this.eventLoopLagMs,
    required this.python,
    required this.platform,
    required this.sampledAt,
  });

  final String host;
  final int pid;
  final Decimal cpuPercent;
  final int cpuCount;
  final List<Decimal> loadAvg;
  final Map<String, dynamic> memory;
  final Map<String, dynamic> disk;
  final Map<String, dynamic> process;
  final Decimal? eventLoopLagMs;
  final String python;
  final String platform;
  final DateTime sampledAt;

  Decimal? get memoryPercent => _decN(memory['percent']);

  factory SystemMetricsOut.fromJson(Map<String, dynamic> j) => SystemMetricsOut(
    host: _strOr(j['host']),
    pid: _int(j['pid']) ?? 0,
    cpuPercent: _dec(j['cpu_percent']),
    cpuCount: _int(j['cpu_count']) ?? 0,
    loadAvg: _arr(j['load_avg']).map(_dec).toList(),
    memory: _mapObj(j['memory']),
    disk: _mapObj(j['disk']),
    process: _mapObj(j['process']),
    eventLoopLagMs: _decN(j['event_loop_lag_ms']),
    python: _strOr(j['python']),
    platform: _strOr(j['platform']),
    sampledAt: _dtOr(j['sampled_at']),
  );
}

class AdminProviderOut {
  const AdminProviderOut({
    required this.name,
    required this.calls,
    required this.errors,
    required this.errorRate,
    this.avgLatencyMs,
    this.lastLatencyMs,
    this.lastCallAt,
    this.lastError,
    this.lastErrorAt,
    this.rateLimitRemaining,
    this.rateLimitResetAt,
  });

  final String name;
  final int calls;
  final int errors;
  final Decimal errorRate;
  final Decimal? avgLatencyMs;
  final Decimal? lastLatencyMs;
  final DateTime? lastCallAt;
  final String? lastError;
  final DateTime? lastErrorAt;
  final int? rateLimitRemaining;
  final DateTime? rateLimitResetAt;

  factory AdminProviderOut.fromJson(Map<String, dynamic> j) => AdminProviderOut(
    name: _strOr(j['name']),
    calls: _int(j['calls']) ?? 0,
    errors: _int(j['errors']) ?? 0,
    errorRate: _dec(j['error_rate']),
    avgLatencyMs: _decN(j['avg_latency_ms']),
    lastLatencyMs: _decN(j['last_latency_ms']),
    lastCallAt: _dt(j['last_call_at']),
    lastError: _str(j['last_error']),
    lastErrorAt: _dt(j['last_error_at']),
    rateLimitRemaining: _int(j['rate_limit_remaining']),
    rateLimitResetAt: _dt(j['rate_limit_reset_at']),
  );
}

class AdminJobOut {
  const AdminJobOut({
    required this.name,
    this.module,
    this.description,
    this.intervalSeconds,
    required this.enabled,
    required this.paused,
    required this.running,
    this.lastRunAt,
    this.lastSuccessAt,
    this.lastError,
    required this.runCount,
    required this.errorCount,
  });

  final String name;
  final String? module;
  final String? description;
  final int? intervalSeconds;
  final bool enabled;
  final bool paused;
  final bool running;
  final DateTime? lastRunAt;
  final DateTime? lastSuccessAt;
  final String? lastError;
  final int runCount;
  final int errorCount;

  AdminJobOut copyWith({bool? paused, bool? running, int? runCount}) =>
      AdminJobOut(
        name: name,
        module: module,
        description: description,
        intervalSeconds: intervalSeconds,
        enabled: enabled,
        paused: paused ?? this.paused,
        running: running ?? this.running,
        lastRunAt: lastRunAt,
        lastSuccessAt: lastSuccessAt,
        lastError: lastError,
        runCount: runCount ?? this.runCount,
        errorCount: errorCount,
      );

  factory AdminJobOut.fromJson(Map<String, dynamic> j) => AdminJobOut(
    name: _strOr(j['name']),
    module: _str(j['module']),
    description: _str(j['description']),
    intervalSeconds: _int(j['interval_seconds']),
    enabled: _bool(j['enabled']),
    paused: _bool(j['paused']),
    running: _bool(j['running']),
    lastRunAt: _dt(j['last_run_at']),
    lastSuccessAt: _dt(j['last_success_at']),
    lastError: _str(j['last_error']),
    runCount: _int(j['run_count']) ?? 0,
    errorCount: _int(j['error_count']) ?? 0,
  );
}

class ModelControlOut {
  const ModelControlOut({
    required this.name,
    required this.module,
    required this.description,
    required this.paused,
    this.pausedBy,
    this.pausedAt,
    this.pauseReason,
    this.override,
    required this.overrideActive,
    this.overrideBy,
    this.overrideExpiresAt,
    this.lastRunAt,
    this.lastRunStatus,
    required this.runs,
  });

  final String name;
  final String module;
  final String description;
  final bool paused;
  final String? pausedBy;
  final DateTime? pausedAt;
  final String? pauseReason;
  final Map<String, dynamic>? override;
  final bool overrideActive;
  final String? overrideBy;
  final DateTime? overrideExpiresAt;
  final DateTime? lastRunAt;
  final String? lastRunStatus;
  final int runs;

  ModelControlOut copyWith({
    bool? paused,
    bool? overrideActive,
    Map<String, dynamic>? override,
  }) => ModelControlOut(
    name: name,
    module: module,
    description: description,
    paused: paused ?? this.paused,
    pausedBy: pausedBy,
    pausedAt: pausedAt,
    pauseReason: pauseReason,
    override: override ?? this.override,
    overrideActive: overrideActive ?? this.overrideActive,
    overrideBy: overrideBy,
    overrideExpiresAt: overrideExpiresAt,
    lastRunAt: lastRunAt,
    lastRunStatus: lastRunStatus,
    runs: runs,
  );

  factory ModelControlOut.fromJson(Map<String, dynamic> j) => ModelControlOut(
    name: _strOr(j['name']),
    module: _strOr(j['module']),
    description: _strOr(j['description']),
    paused: _bool(j['paused']),
    pausedBy: _str(j['paused_by']),
    pausedAt: _dt(j['paused_at']),
    pauseReason: _str(j['pause_reason']),
    override: j['override'] is Map<String, dynamic>
        ? j['override'] as Map<String, dynamic>
        : null,
    overrideActive: _bool(j['override_active']),
    overrideBy: _str(j['override_by']),
    overrideExpiresAt: _dt(j['override_expires_at']),
    lastRunAt: _dt(j['last_run_at']),
    lastRunStatus: _str(j['last_run_status']),
    runs: _int(j['runs']) ?? 0,
  );
}

class AdminUserOut {
  const AdminUserOut({
    required this.id,
    required this.email,
    this.fullName,
    required this.role,
    required this.isActive,
    required this.isVerified,
    required this.mfaEnabled,
    this.oauthProviders = const [],
    required this.apiKeys,
    required this.loginCount,
    this.lastLoginAt,
    required this.createdAt,
    this.lockedUntil,
  });

  final String id;
  final String email;
  final String? fullName;
  final String role;
  final bool isActive;
  final bool isVerified;
  final bool mfaEnabled;
  final List<String> oauthProviders;
  final int apiKeys;
  final int loginCount;
  final DateTime? lastLoginAt;
  final DateTime createdAt;
  final DateTime? lockedUntil;

  bool get isAdmin => role == 'admin';

  AdminUserOut copyWith({String? role, bool? isActive, bool? mfaEnabled}) =>
      AdminUserOut(
        id: id,
        email: email,
        fullName: fullName,
        role: role ?? this.role,
        isActive: isActive ?? this.isActive,
        isVerified: isVerified,
        mfaEnabled: mfaEnabled ?? this.mfaEnabled,
        oauthProviders: oauthProviders,
        apiKeys: apiKeys,
        loginCount: loginCount,
        lastLoginAt: lastLoginAt,
        createdAt: createdAt,
        lockedUntil: lockedUntil,
      );

  factory AdminUserOut.fromJson(Map<String, dynamic> j) => AdminUserOut(
    id: _strOr(j['id']),
    email: _strOr(j['email']),
    fullName: _str(j['full_name']),
    role: _strOr(j['role'], 'user'),
    isActive: _bool(j['is_active'], true),
    isVerified: _bool(j['is_verified']),
    mfaEnabled: _bool(j['mfa_enabled']),
    oauthProviders: _strings(j['oauth_providers']),
    apiKeys: _int(j['api_keys']) ?? 0,
    loginCount: _int(j['login_count']) ?? 0,
    lastLoginAt: _dt(j['last_login_at']),
    createdAt: _dtOr(j['created_at']),
    lockedUntil: _dt(j['locked_until']),
  );
}

class AdminAuditLogOut {
  const AdminAuditLogOut({
    required this.id,
    required this.seq,
    this.actorId,
    this.actorEmail,
    required this.action,
    required this.resource,
    this.resourceId,
    required this.outcome,
    this.metadata = const {},
    this.ip,
    required this.createdAt,
    required this.prevHash,
    required this.hash,
  });

  final String id;
  final int seq;
  final String? actorId;
  final String? actorEmail;
  final String action;
  final String resource;
  final String? resourceId;
  final String outcome;
  final Map<String, dynamic> metadata;
  final String? ip;
  final DateTime createdAt;
  final String prevHash;
  final String hash;

  factory AdminAuditLogOut.fromJson(Map<String, dynamic> j) => AdminAuditLogOut(
    id: _strOr(j['id']),
    seq: _int(j['seq']) ?? 0,
    actorId: _str(j['actor_id']),
    actorEmail: _str(j['actor_email']),
    action: _strOr(j['action']),
    resource: _strOr(j['resource']),
    resourceId: _str(j['resource_id']),
    outcome: _strOr(j['outcome']),
    metadata: _mapObj(j['metadata']),
    ip: _str(j['ip']),
    createdAt: _dtOr(j['created_at']),
    prevHash: _strOr(j['prev_hash']),
    hash: _strOr(j['hash']),
  );
}

class AlertTestOut {
  const AlertTestOut({required this.emailSent, required this.adminsNotified});

  final bool emailSent;
  final int adminsNotified;

  factory AlertTestOut.fromJson(Map<String, dynamic> j) => AlertTestOut(
    emailSent: _bool(j['email_sent']),
    adminsNotified: _int(j['admins_notified']) ?? 0,
  );
}

class AdminMetricPoint {
  const AdminMetricPoint({
    required this.ts,
    this.cpuPercent,
    this.memoryPercent,
    this.eventLoopLagMs,
    this.latencyP95Ms,
  });

  final DateTime ts;
  final Decimal? cpuPercent;
  final Decimal? memoryPercent;
  final Decimal? eventLoopLagMs;
  final Decimal? latencyP95Ms;

  factory AdminMetricPoint.fromJson(Map<String, dynamic> j) => AdminMetricPoint(
    ts: _dtOr(j['ts']),
    cpuPercent: _decN(j['cpu_percent']),
    memoryPercent: _decN(j['memory_percent']),
    eventLoopLagMs: _decN(j['event_loop_lag_ms']),
    latencyP95Ms: _decN(j['latency_p95_ms']),
  );
}

class AdminLogRecordOut {
  const AdminLogRecordOut({
    required this.timestamp,
    required this.level,
    required this.logger,
    required this.event,
    this.requestId,
    this.source,
    this.job,
  });

  final String timestamp;
  final String level;
  final String logger;
  final String event;
  final String? requestId;
  final String? source;
  final String? job;

  factory AdminLogRecordOut.fromJson(Map<String, dynamic> j) =>
      AdminLogRecordOut(
        timestamp: _strOr(j['timestamp']),
        level: _strOr(j['level']),
        logger: _strOr(j['logger']),
        event: _strOr(j['event']),
        requestId: _str(j['request_id']),
        source: _str(j['source']),
        job: _str(j['job']),
      );
}

class AuditVerifyOut {
  const AuditVerifyOut({
    required this.valid,
    required this.checked,
    this.message,
  });

  final bool valid;
  final int checked;
  final String? message;

  factory AuditVerifyOut.fromJson(Map<String, dynamic> j) => AuditVerifyOut(
    valid: _bool(j['valid']),
    checked: _int(j['checked']) ?? 0,
    message: _str(j['message']),
  );
}

class IngestionSourceOut {
  const IngestionSourceOut({
    required this.name,
    required this.label,
    required this.kind,
    required this.engine,
    required this.description,
    required this.status,
    required this.enabled,
    this.startedAt,
    this.heartbeatAt,
    this.lastEventAt,
    this.lastError,
    this.lastErrorAt,
    required this.eventsTotal,
    required this.eventsPerMinute,
    this.latencyMs,
    this.uptimePct,
    required this.errorCount,
    required this.restarts,
    required this.stale,
  });

  final String name;
  final String label;
  final String kind;
  final String engine;
  final String description;
  final String status;
  final bool enabled;
  final DateTime? startedAt;
  final DateTime? heartbeatAt;
  final DateTime? lastEventAt;
  final String? lastError;
  final DateTime? lastErrorAt;
  final int eventsTotal;
  final Decimal eventsPerMinute;
  final Decimal? latencyMs;
  final Decimal? uptimePct;
  final int errorCount;
  final int restarts;
  final bool stale;

  IngestionSourceOut copyWith({bool? enabled}) => IngestionSourceOut(
    name: name,
    label: label,
    kind: kind,
    engine: engine,
    description: description,
    status: status,
    enabled: enabled ?? this.enabled,
    startedAt: startedAt,
    heartbeatAt: heartbeatAt,
    lastEventAt: lastEventAt,
    lastError: lastError,
    lastErrorAt: lastErrorAt,
    eventsTotal: eventsTotal,
    eventsPerMinute: eventsPerMinute,
    latencyMs: latencyMs,
    uptimePct: uptimePct,
    errorCount: errorCount,
    restarts: restarts,
    stale: stale,
  );

  factory IngestionSourceOut.fromJson(Map<String, dynamic> j) =>
      IngestionSourceOut(
        name: _strOr(j['name']),
        label: _strOr(j['label'], _strOr(j['name'])),
        kind: _strOr(j['kind']),
        engine: _strOr(j['engine']),
        description: _strOr(j['description']),
        status: _strOr(j['status']),
        enabled: _bool(j['enabled'], true),
        startedAt: _dt(j['started_at']),
        heartbeatAt: _dt(j['heartbeat_at']),
        lastEventAt: _dt(j['last_event_at']),
        lastError: _str(j['last_error']),
        lastErrorAt: _dt(j['last_error_at']),
        eventsTotal: _int(j['events_total']) ?? 0,
        eventsPerMinute: _dec(j['events_per_minute']),
        latencyMs: _decN(j['latency_ms']),
        uptimePct: _decN(j['uptime_pct']),
        errorCount: _int(j['error_count']) ?? 0,
        restarts: _int(j['restarts']) ?? 0,
        stale: _bool(j['stale']),
      );
}

class IngestionOverview {
  const IngestionOverview({
    required this.sources,
    required this.eventsPerMinute,
    this.avgLatencyMs,
    required this.workerOnline,
    required this.ticksLastHour,
    required this.generatedAt,
  });

  final List<IngestionSourceOut> sources;
  final Decimal eventsPerMinute;
  final Decimal? avgLatencyMs;
  final bool workerOnline;
  final int ticksLastHour;
  final DateTime generatedAt;

  factory IngestionOverview.fromJson(Map<String, dynamic> j) =>
      IngestionOverview(
        sources: _maps(j['sources']).map(IngestionSourceOut.fromJson).toList(),
        eventsPerMinute: _dec(j['events_per_minute']),
        avgLatencyMs: _decN(j['avg_latency_ms']),
        workerOnline: _bool(j['worker_online']),
        ticksLastHour: _int(j['ticks_last_hour']) ?? 0,
        generatedAt: _dtOr(j['generated_at']),
      );
}

// ===== 4. BackendGateway interface =====

/// WebSocket link status, mirroring the website's `WsStatus`.
enum WsStatus { connecting, live, degraded, disconnected }

/// The app's entire external world.
abstract interface class BackendGateway {
  // Auth & account.
  void setTokens(TokenPair? tokens);
  void setTokenListener(void Function(TokenPair? tokens)? listener);
  TokenPair? get tokens;
  Future<Result<AuthResponse, Failure>> register({
    required String email,
    required String password,
    String? fullName,
  });
  Future<Result<AuthResponse, Failure>> login({
    required String email,
    required String password,
  });
  Future<Result<AuthResponse, Failure>> verifyMfa({
    required String mfaToken,
    required String code,
  });
  Future<Result<OAuthStartResponse, Failure>> oauthStart(String provider);
  Future<Result<AuthResponse, Failure>> oauthCallback({
    required String provider,
    required String code,
    required String state,
  });
  Future<Result<TokenPair, Failure>> refreshToken();
  Future<Result<void, Failure>> logout({bool allDevices = false});
  Future<Result<String, Failure>> forgotPassword(String email);
  Future<Result<void, Failure>> resetPassword({
    required String token,
    required String newPassword,
  });
  Future<Result<void, Failure>> changePassword({
    String? currentPassword,
    required String newPassword,
  });
  Future<Result<UserPublic, Failure>> getMe();
  Future<Result<UserPublic, Failure>> updateMe({
    String? fullName,
    UserPreferences? preferences,
  });
  Future<Result<void, Failure>> deleteAccount();
  Future<Result<MfaSetupResponse, Failure>> setupMfa();
  Future<Result<RecoveryCodesResponse, Failure>> enableMfa(String code);
  Future<Result<void, Failure>> disableMfa({String? code, String? password});
  Future<Result<RecoveryCodesResponse, Failure>> regenerateRecoveryCodes(
    String code,
  );
  Future<Result<List<SessionPublic>, Failure>> getSessions();
  Future<Result<void, Failure>> revokeSession(String id);
  Future<Result<List<ApiKeyPublic>, Failure>> getApiKeys();
  Future<Result<ApiKeyPublic, Failure>> createApiKey(
    String name, {
    List<String> scopes = const ['read'],
  });
  Future<Result<void, Failure>> revokeApiKey(String id);
  Future<Result<Page<AuditLogPublic>, Failure>> getAudit({
    int limit = 20,
    int offset = 0,
  });

  // Market.
  Future<Result<MarketOverview, Failure>> getMarketOverview({int limit = 10});
  Future<Result<List<AssetRow>, Failure>> getMarketAssets({
    String tab = 'hot',
    int limit = 50,
  });
  Future<Result<AssetRow, Failure>> getMarketAsset(String symbol);
  Future<Result<List<CandleOut>, Failure>> getMarketCandles(
    String symbol, {
    String interval = '1h',
    int limit = 120,
  });
  Future<Result<TechnicalIndicatorsOut, Failure>> getMarketIndicators(
    String symbol, {
    String interval = '1h',
  });
  Future<Result<MarketDepthOut, Failure>> getMarketDepth(
    String symbol, {
    int limit = 20,
  });
  Future<Result<Page<NewsOut>, Failure>> getMarketNews({
    String? symbol,
    int limit = 20,
    int offset = 0,
  });
  Future<Result<Page<SocialOut>, Failure>> getMarketSocial({
    String? symbol,
    int limit = 15,
    int offset = 0,
  });

  // Binance public market data.
  Future<List<CandleOut>> fetchBinanceKlines(
    String symbol,
    String interval, {
    int limit = 200,
  });
  Future<MarketDepthOut> fetchBinanceDepth(String symbol, {int limit = 20});
  Future<List<BinanceTrade>> fetchBinanceRecentTrades(
    String symbol, {
    int limit = 20,
  });
  Future<Map<String, BinanceLiveTicker>> fetchBinanceTickers24h(
    List<String> symbols,
  );
  Stream<Map<String, BinanceLiveTicker>> binanceTickerStream(
    List<String> symbols,
  );
  Stream<CandleOut> binanceKlineStream(String symbol, String interval);
  Stream<MarketDepthOut> binanceDepthStream(String symbol, {int levels = 20});
  Stream<List<BinanceTrade>> binanceTradeStream(
    String symbol, {
    int maxTrades = 20,
  });

  // On-chain.
  Future<Result<Page<WhaleTransferOut>, Failure>> getOnchainTransfers({
    String? symbol,
    int? minUsd,
    int limit = 25,
    int offset = 0,
  });
  Future<Result<List<WhaleTransferOut>, Failure>> getTransferByHash(
    String txHash,
  );
  Future<Result<WalletProfileOut, Failure>> getWalletProfile(String address);
  Future<Result<ClusterGraphOut, Failure>> getWalletGraph(String address);
  Future<Result<List<WalletProfileOut>, Failure>> getClusters({int limit = 20});
  Future<Result<NetflowOut, Failure>> getNetflow(String symbol);
  Stream<WsStatus> get onchainStatusStream;
  Stream<Map<String, dynamic>> get onchainStream;

  // Sentiment.
  Future<Result<SentimentOverviewOut, Failure>> getSentimentOverview();
  Future<Result<List<SentimentSnapshotOut>, Failure>> getSentimentHistory({
    String? symbol,
    int limit = 72,
  });
  Future<Result<GeoHeatmapOut, Failure>> getSentimentHeatmap();
  Future<Result<Page<GeoEventOut>, Failure>> getSentimentEvents({
    int limit = 20,
    int offset = 0,
  });
  Future<Result<CorrelationOut, Failure>> getSentimentCorrelation(
    String symbol,
  );
  Future<Result<TextAnalyzeOut, Failure>> analyzeText(
    String text, {
    String? symbol,
  });

  // Predictions.
  Future<Result<MatrixOut, Failure>> getPredictionMatrix();
  Future<Result<SymbolForecastOut, Failure>> getPrediction(String symbol);
  Future<Result<List<HorizonOut>, Failure>> getPredictionHistory(
    String symbol, {
    String horizon = '24h',
  });
  Future<Result<VolatilityOut, Failure>> getVolatility(String symbol);
  Future<Result<List<SignalOut>, Failure>> getSignals({
    String? symbol,
    int limit = 50,
  });
  Future<Result<AccuracyOut, Failure>> getPredictionAccuracy({String? symbol});
  Future<Result<Page<ReportOut>, Failure>> getPredictionReports({
    int limit = 20,
    int offset = 0,
  });
  Future<Result<ReportOut, Failure>> generatePredictionReport(String symbol);
  Future<Result<WeightsOut, Failure>> getPredictionWeights();

  // Fraud & risk.
  Future<Result<FraudStatsOut, Failure>> getFraudStats();
  Future<Result<ProjectScoreOut, Failure>> getProjectScore(
    String chain,
    String address,
  );
  Future<Result<Page<FraudAlertOut>, Failure>> getFraudAlerts({
    int limit = 25,
    int offset = 0,
  });
  Future<Result<FraudAlertOut, Failure>> acknowledgeFraudAlert(
    String id, {
    String? note,
  });
  Future<Result<List<WatchedPairOut>, Failure>> getWatchedPairs();
  Future<Result<WatchedPairOut, Failure>> addWatchedPair({
    required String chain,
    required String pairAddress,
    String? baseSymbol,
  });
  Future<Result<void, Failure>> removeWatchedPair(String id);
  Future<Result<List<BlacklistOut>, Failure>> getBlacklist();
  Future<Result<BlacklistOut?, Failure>> checkBlacklist(String address);
  Future<Result<ScanOut, Failure>> scanContract({
    required String chain,
    String? address,
    String? sourceCode,
    String? contractName,
  });

  // Research.
  Future<Result<ChartResponse, Failure>> getResearchCharts(
    String symbol, {
    String metrics = 'price,sentiment,whale_volume',
  });
  Future<Result<LibraryOut, Failure>> getResearchLibrary();
  Future<Result<List<InsightOut>, Failure>> getResearchInsights();
  Future<Result<String, Failure>> exportResearch(String symbol, String format);
  Future<Result<List<ChatSessionOut>, Failure>> getChatSessions();
  Future<Result<ChatSessionOut, Failure>> createChatSession({String? title});
  Future<Result<SessionDetailOut, Failure>> getChatSession(String id);
  Future<Result<ChatReply, Failure>> sendChatMessage(
    String sessionId,
    String content,
  );
  Future<Result<void, Failure>> deleteChatSession(String id);
  Future<Result<ChatReply, Failure>> quickChat(String content);

  // Trading (paper & live).
  Future<Result<TradingCapabilities, Failure>> getTradingMode();
  Future<Result<PortfolioOut, Failure>> getPortfolio({String mode = 'paper'});
  Future<Result<List<PortfolioHistoryPoint>, Failure>> getPortfolioHistory({
    String mode = 'paper',
  });
  Future<Result<Page<OrderOut>, Failure>> getOrders({
    int limit = 25,
    int offset = 0,
    String mode = 'paper',
  });
  Future<Result<Page<FillOut>, Failure>> getFills({
    int limit = 25,
    int offset = 0,
    String mode = 'paper',
  });
  Future<Result<OrderOut, Failure>> placeOrder(OrderCreateInput order);
  Future<Result<OrderOut, Failure>> cancelOrder(String orderId);
  Future<Result<PaperResetOut, Failure>> resetPaperAccount();

  // KYC & Wallets.
  Future<Result<KycStatusResponse, Failure>> getKycStatus();
  Future<Result<KycSubmissionPublic, Failure>> submitKyc(KycSubmitInput input);
  Future<Result<List<WalletOut>, Failure>> getWallets();
  Future<Result<WalletSummary, Failure>> getWalletSummary();
  Future<Result<List<WalletNetwork>, Failure>> getWalletNetworks();
  Future<Result<DepositAddressOut, Failure>> getDepositAddress(String chain);
  Future<Result<Page<WalletTransactionOut>, Failure>> getWalletTransactions({
    int limit = 25,
    int offset = 0,
    String? chain,
    String? asset,
  });
  Future<Result<WithdrawalOut, Failure>> requestWithdrawal({
    required String chain,
    required String asset,
    required Decimal amount,
    required String toAddress,
    String? clientWithdrawalId,
  });
  Future<Result<Page<WithdrawalOut>, Failure>> getWithdrawals({
    int limit = 25,
    int offset = 0,
  });
  Future<Result<WithdrawalOut, Failure>> cancelWithdrawal(String id);

  // Notifications.
  Future<Result<Page<NotificationOut>, Failure>> getNotifications({
    int limit = 25,
    int offset = 0,
    bool unreadOnly = false,
  });
  Future<Result<int, Failure>> getUnreadNotificationCount();
  Future<Result<NotificationOut, Failure>> markNotificationRead(String id);
  Future<Result<int, Failure>> markAllNotificationsRead();

  // Admin console.
  Future<Result<AdminOverviewOut, Failure>> getAdminOverview();
  Future<Result<SystemMetricsOut, Failure>> getSystemMetrics();
  Future<Result<List<AdminMetricPoint>, Failure>> getMetricsHistory({
    String range = '24h',
    String interval = '5m',
  });
  Future<Result<List<AdminProviderOut>, Failure>> getProviders();
  Future<Result<List<AdminJobOut>, Failure>> getJobs();
  Future<Result<AdminJobOut, Failure>> pauseJob(String name);
  Future<Result<AdminJobOut, Failure>> resumeJob(String name);
  Future<Result<AdminJobOut, Failure>> runJob(String name);
  Future<Result<List<ModelControlOut>, Failure>> getModels();
  Future<Result<ModelControlOut, Failure>> pauseModel(
    String name, {
    String reason = 'Admin pause',
  });
  Future<Result<ModelControlOut, Failure>> resumeModel(String name);
  Future<Result<ModelControlOut, Failure>> overrideModel(
    String name,
    Map<String, dynamic> override, {
    int? expiresInMinutes,
  });
  Future<Result<ModelControlOut, Failure>> clearOverride(String name);
  Future<Result<Page<AdminUserOut>, Failure>> getAdminUsers({
    int limit = 25,
    int offset = 0,
  });
  Future<Result<AdminUserOut, Failure>> updateUser(
    String id, {
    String? role,
    bool? isActive,
  });
  Future<Result<int, Failure>> revokeUserSessions(String id);
  Future<Result<AdminUserOut, Failure>> resetUserMfa(String id);
  Future<Result<Page<AdminAuditLogOut>, Failure>> getAuditLogs({
    int limit = 50,
    int offset = 0,
  });
  Future<Result<AuditVerifyOut, Failure>> verifyAuditChain();
  Future<Result<String, Failure>> exportAudit(String format);
  Future<Result<List<AdminLogRecordOut>, Failure>> getRecentLogs({
    int limit = 50,
  });
  Future<Result<AlertTestOut, Failure>> sendTestAlert();
  Future<Result<IngestionOverview, Failure>> getIngestion();
  Future<Result<IngestionSourceOut, Failure>> toggleIngestionSource(
    String name,
    bool enabled,
  );
  Future<Result<WeightsOut, Failure>> updatePredictionWeights({
    Decimal? technical,
    Decimal? whale,
    Decimal? sentiment,
  });
  Future<Result<void, Failure>> refreshPredictions({String? symbol});

  // Admin KYC, Dataset, Live Feeds, Withdrawals & Tests.
  Future<Result<Page<KycSubmissionAdminOut>, Failure>> getKycSubmissions({
    String? status,
    String? q,
    int limit = 25,
    int offset = 0,
  });
  Future<Result<KycSubmissionAdminOut, Failure>> getKycSubmission(String id);
  Future<Result<KycSubmissionAdminOut, Failure>> reviewKyc(
    String id, {
    required String decision,
    String? reviewNotes,
    String? rejectionReason,
  });
  Future<Result<List<DatasetCollectionInfo>, Failure>> getDatasetCollections();
  Future<Result<DatasetPageOut, Failure>> getDatasetPage(
    String collection, {
    int page = 1,
    int pageSize = 25,
    String? q,
    String? sortBy,
    String? sortDir,
  });
  Future<Result<String, Failure>> exportDataset(
    String collection, {
    String format = 'json',
  });
  Future<Result<LiveFeedResponse, Failure>> getLiveFeeds({
    String? platform,
    String? symbol,
    String? q,
    int limit = 60,
  });
  Future<Result<Page<WithdrawalOut>, Failure>> getAdminWithdrawals({
    String status = 'pending',
    int limit = 50,
    int offset = 0,
  });
  Future<Result<WithdrawalOut, Failure>> decideWithdrawal(
    String id, {
    required bool approve,
    String? note,
  });
  Future<Result<WithdrawalOut, Failure>> markWithdrawalSent(
    String id,
    String txHash,
  );
  Future<Result<List<HotWalletOut>, Failure>> getAdminHotWallets();
  Future<Result<Map<String, dynamic>, Failure>> scanDeposits();
  Future<Result<Map<String, dynamic>, Failure>> runSweep();
  Future<Result<TestCatalogOut, Failure>> getTestsCatalog({
    bool refresh = false,
  });
  Future<Result<TestRunDetail, Failure>> runAdminTests({
    required String scope,
    String? target,
  });
  Future<Result<List<TestRunSummary>, Failure>> getTestRuns({int limit = 25});
  Future<Result<TestRunDetail, Failure>> getTestRun(String runId);

  // Files.
  Future<Result<List<int>, Failure>> downloadFile(String path);

  void dispose();
}

// ===== 5. Binance public market data =====

/// Public Binance spot data (no API keys), copied from the website's
/// `src/lib/binance.ts`. Lives here because all network code is confined to
/// this file.
class BinanceMarketData {
  BinanceMarketData({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: BackendConfig.connectTimeout,
              receiveTimeout: BackendConfig.receiveTimeout,
            ),
          );

  final Dio _dio;

  static const List<String> defaultSymbols = [
    'BTC',
    'ETH',
    'BNB',
    'SOL',
    'XRP',
    'ADA',
    'DOGE',
    'AVAX',
    'LINK',
    'DOT',
    'LTC',
    'UNI',
  ];

  static const Map<String, int> canonicalSymbolRank = {
    'BTC': 1,
    'ETH': 2,
    'BNB': 3,
    'SOL': 4,
    'XRP': 5,
    'ADA': 6,
    'DOGE': 7,
    'AVAX': 8,
    'LINK': 9,
    'DOT': 10,
    'LTC': 11,
    'UNI': 12,
  };

  static const Map<String, String> names = {
    'BTC': 'Bitcoin',
    'ETH': 'Ethereum',
    'BNB': 'BNB',
    'SOL': 'Solana',
    'XRP': 'XRP',
    'ADA': 'Cardano',
    'DOGE': 'Dogecoin',
    'AVAX': 'Avalanche',
    'LINK': 'Chainlink',
    'DOT': 'Polkadot',
    'LTC': 'Litecoin',
    'UNI': 'Uniswap',
  };

  static const Set<String> stableQuotes = {
    'USDT',
    'USDC',
    'BUSD',
    'FDUSD',
    'TUSD',
    'DAI',
  };

  static String baseSymbolFromPair(String symbolOrPair) {
    final upper = symbolOrPair.trim().toUpperCase();
    if (upper.endsWith('USDT') && upper.length > 4) {
      return upper.substring(0, upper.length - 4);
    }
    if (upper.endsWith('USD') &&
        upper.length > 3 &&
        !stableQuotes.contains(upper)) {
      return upper.substring(0, upper.length - 3);
    }
    return upper;
  }

  static String toPair(String symbol) => '${baseSymbolFromPair(symbol)}USDT';

  Future<dynamic> _getJson(String pathAndQuery) async {
    Object? lastError;
    for (final base in BackendConfig.binanceRestBases) {
      try {
        final res = await _dio.get<dynamic>('$base$pathAndQuery');
        return res.data;
      } catch (e) {
        lastError = e;
      }
    }
    throw NetworkFailure(
      lastError is Failure
          ? lastError.message
          : 'Binance market data is unreachable.',
    );
  }

  Future<List<CandleOut>> fetchKlines(
    String symbol,
    String interval, {
    int limit = 200,
  }) async {
    final pair = toPair(symbol);
    final rows = await _getJson(
      '/klines?symbol=${Uri.encodeQueryComponent(pair)}'
      '&interval=${Uri.encodeQueryComponent(interval)}&limit=$limit',
    );
    final now = DateTime.now().toUtc();
    return _arr(rows).map((raw) {
      final r = _arr(raw);
      final closeTime = r.length > 6 ? _int(r[6]) : null;
      return CandleOut(
        t: DateTime.fromMillisecondsSinceEpoch(
          _int(r.isNotEmpty ? r[0] : null) ?? 0,
          isUtc: true,
        ),
        o: _dec(r.length > 1 ? r[1] : null),
        h: _dec(r.length > 2 ? r[2] : null),
        l: _dec(r.length > 3 ? r[3] : null),
        c: _dec(r.length > 4 ? r[4] : null),
        v: _dec(r.length > 5 ? r[5] : null),
        qv: _dec(r.length > 7 ? r[7] : null),
        n: _int(r.length > 8 ? r[8] : null) ?? 0,
        closed: closeTime != null && now.millisecondsSinceEpoch >= closeTime,
      );
    }).toList();
  }

  Future<MarketDepthOut> fetchDepth(String symbol, {int limit = 20}) async {
    final pair = toPair(symbol);
    final raw = await _getJson(
      '/depth?symbol=${Uri.encodeQueryComponent(pair)}&limit=$limit',
    );
    final j = _mapObj(raw);
    return MarketDepthOut.fromLevels(
      symbol: baseSymbolFromPair(symbol),
      bids: _arr(j['bids']).map(_arr).toList(),
      asks: _arr(j['asks']).map(_arr).toList(),
      source: 'Binance Direct',
    );
  }

  Future<List<BinanceTrade>> fetchRecentTrades(
    String symbol, {
    int limit = 20,
  }) async {
    final pair = toPair(symbol);
    final rows = await _getJson(
      '/trades?symbol=${Uri.encodeQueryComponent(pair)}&limit=$limit',
    );
    final trades = _maps(rows).map((r) {
      final price = _dec(r['price']);
      final qty = _dec(r['qty']);
      return BinanceTrade(
        id: _int(r['id']) ?? 0,
        price: price,
        qty: qty,
        quoteQty: _dec(r['quoteQty']),
        time: DateTime.fromMillisecondsSinceEpoch(
          _int(r['time']) ?? 0,
          isUtc: true,
        ),
        isSell: _bool(r['isBuyerMaker']),
      );
    }).toList();
    return trades.reversed.toList();
  }

  Future<Map<String, BinanceLiveTicker>> fetchTickers24h(
    List<String> symbols,
  ) async {
    final pairs = symbols
        .map(baseSymbolFromPair)
        .where((s) => s.isNotEmpty && !stableQuotes.contains(s))
        .map((s) => '${s}USDT')
        .toSet()
        .toList();
    if (pairs.isEmpty) return {};
    final items = await _getJson(
      '/ticker/24hr?symbols=${Uri.encodeQueryComponent(jsonEncode(pairs))}',
    );
    final now = DateTime.now().toUtc();
    final out = <String, BinanceLiveTicker>{};
    for (final item in _maps(items)) {
      final pair = _strOr(item['symbol']);
      final sym = baseSymbolFromPair(pair);
      out[sym] = BinanceLiveTicker(
        symbol: sym,
        pair: pair,
        price: _dec(item['lastPrice']),
        change24hPct: _dec(item['priceChangePercent']),
        high24h: _dec(item['highPrice']),
        low24h: _dec(item['lowPrice']),
        volume24h: _dec(item['quoteVolume']),
        updatedAt: now,
      );
    }
    return out;
  }

  /// A reconnecting public stream. Tries each base URL in turn and backs off
  /// 1 s → 15 s, like the website.
  Stream<Map<String, dynamic>> _stream(String path) {
    late StreamController<Map<String, dynamic>> controller;
    WebSocketChannel? channel;
    StreamSubscription<dynamic>? sub;
    Timer? timer;
    var attempt = 0;
    var baseIndex = 0;
    var closed = false;

    late void Function() connect;
    late void Function() scheduleReconnect;

    connect = () {
      if (closed) return;
      final base = BackendConfig.binanceWsBases[baseIndex];
      try {
        channel = WebSocketChannel.connect(Uri.parse('$base$path'));
      } catch (_) {
        scheduleReconnect();
        return;
      }
      sub = channel!.stream.listen(
        (raw) {
          attempt = 0;
          try {
            final decoded = jsonDecode(raw.toString());
            if (decoded is Map<String, dynamic>) controller.add(decoded);
          } catch (_) {
            // Ignore malformed frames.
          }
        },
        onError: (_) => scheduleReconnect(),
        onDone: scheduleReconnect,
        cancelOnError: true,
      );
    };

    scheduleReconnect = () {
      if (closed) return;
      sub?.cancel();
      sub = null;
      final delayMs = min(1000 * pow(2, attempt).toInt(), 15000);
      attempt += 1;
      baseIndex = (baseIndex + 1) % BackendConfig.binanceWsBases.length;
      timer?.cancel();
      timer = Timer(Duration(milliseconds: delayMs), connect);
    };

    controller = StreamController<Map<String, dynamic>>.broadcast(
      onListen: connect,
      onCancel: () async {
        closed = true;
        timer?.cancel();
        await sub?.cancel();
        await channel?.sink.close();
      },
    );
    return controller.stream;
  }

  /// Buffers rapid updates and flushes at most every [ms].
  Stream<T> _throttle<T>(Stream<T> source, int ms) {
    late StreamController<T> out;
    T? pending;
    var hasPending = false;
    Timer? timer;
    StreamSubscription<T>? sub;

    void flush() {
      timer = null;
      if (hasPending) {
        out.add(pending as T);
        hasPending = false;
      }
    }

    out = StreamController<T>.broadcast(
      onListen: () {
        sub = source.listen(
          (value) {
            pending = value;
            hasPending = true;
            timer ??= Timer(Duration(milliseconds: ms), flush);
          },
          onError: out.addError,
          onDone: out.close,
        );
      },
      onCancel: () async {
        timer?.cancel();
        await sub?.cancel();
      },
    );
    return out.stream;
  }

  Stream<Map<String, BinanceLiveTicker>> tickerStream(List<String> symbols) {
    final baseSymbols = symbols
        .map(baseSymbolFromPair)
        .where((s) => s.isNotEmpty && !stableQuotes.contains(s))
        .toSet()
        .toList();
    if (baseSymbols.isEmpty) return const Stream.empty();
    final streams = baseSymbols
        .map((s) => '${s.toLowerCase()}usdt@ticker')
        .join('/');
    final updates = <String, BinanceLiveTicker>{};
    final raw = _stream('/stream?streams=$streams');
    final buffered = _throttle(raw, 200).map((msg) {
      final data = msg['data'] is Map<String, dynamic>
          ? msg['data'] as Map<String, dynamic>
          : msg;
      final pair = _strOr(data['s']);
      if (pair.isEmpty) return <String, BinanceLiveTicker>{};
      final sym = baseSymbolFromPair(pair);
      updates[sym] = BinanceLiveTicker(
        symbol: sym,
        pair: pair,
        price: _dec(data['c']),
        change24hPct: _dec(data['P']),
        high24h: _dec(data['h']),
        low24h: _dec(data['l']),
        volume24h: _dec(data['q']),
        updatedAt: data['E'] != null
            ? DateTime.fromMillisecondsSinceEpoch(_int(data['E'])!, isUtc: true)
            : DateTime.now().toUtc(),
      );
      return Map<String, BinanceLiveTicker>.from(updates);
    });
    return buffered;
  }

  Stream<CandleOut> klineStream(String symbol, String interval) {
    final pair = toPair(symbol);
    return _stream('/ws/${pair.toLowerCase()}@kline_$interval')
        .map((msg) {
          final k = msg['k'];
          if (k is! Map<String, dynamic>) return null;
          return CandleOut(
            t: DateTime.fromMillisecondsSinceEpoch(
              _int(k['t']) ?? 0,
              isUtc: true,
            ),
            o: _dec(k['o']),
            h: _dec(k['h']),
            l: _dec(k['l']),
            c: _dec(k['c']),
            v: _dec(k['v']),
            qv: _dec(k['q']),
            n: _int(k['n']) ?? 0,
            closed: _bool(k['x']),
          );
        })
        .where((c) => c != null)
        .cast<CandleOut>();
  }

  Stream<MarketDepthOut> depthStream(String symbol, {int levels = 20}) {
    final base = baseSymbolFromPair(symbol);
    final pair = toPair(symbol);
    return _throttle(
          _stream('/ws/${pair.toLowerCase()}@depth$levels@100ms'),
          150,
        )
        .where((msg) => msg['bids'] != null && msg['asks'] != null)
        .map(
          (msg) => MarketDepthOut.fromLevels(
            symbol: base,
            bids: _arr(msg['bids']).map(_arr).toList(),
            asks: _arr(msg['asks']).map(_arr).toList(),
            source: 'Binance WS',
          ),
        );
  }

  Stream<List<BinanceTrade>> tradeStream(String symbol, {int maxTrades = 20}) {
    final pair = toPair(symbol);
    final trades = <BinanceTrade>[];
    final queue = <BinanceTrade>[];
    return _throttle(
      _stream('/ws/${pair.toLowerCase()}@aggTrade').map((msg) {
        final price = _dec(msg['p']);
        final qty = _dec(msg['q']);
        queue.add(
          BinanceTrade(
            id: _int(msg['a']) ?? 0,
            price: price,
            qty: qty,
            quoteQty: price * qty,
            time: DateTime.fromMillisecondsSinceEpoch(
              _int(msg['T']) ?? 0,
              isUtc: true,
            ),
            isSell: _bool(msg['m']),
          ),
        );
        return queue;
      }),
      120,
    ).map((incoming) {
      if (incoming.isNotEmpty) {
        trades.insertAll(0, incoming.reversed);
        queue.clear();
        if (trades.length > maxTrades) {
          trades.removeRange(maxTrades, trades.length);
        }
      }
      return List<BinanceTrade>.unmodifiable(trades);
    });
  }
}

// ===== 6. HttpBackendGateway =====

class HttpBackendGateway implements BackendGateway {
  HttpBackendGateway({Dio? dio, Dio? refreshDio, BinanceMarketData? binance})
    : _dio = dio ?? _buildDio(),
      _refreshDio = refreshDio ?? _buildPlainDio(),
      _binance = binance ?? BinanceMarketData() {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = _tokens?.accessToken;
          if (token != null && options.extra['skipAuth'] != true) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          options.headers['X-Request-Id'] = _requestId();
          handler.next(options);
        },
        onError: (error, handler) async {
          final status = error.response?.statusCode;
          final skipAuth = error.requestOptions.extra['skipAuth'] == true;
          final retried = error.requestOptions.extra['retried'] == true;
          if (status == 401 && !skipAuth && !retried) {
            final pair = await _refreshSingleFlight();
            if (pair != null) {
              final options = error.requestOptions;
              options.extra['retried'] = true;
              options.headers['Authorization'] = 'Bearer ${pair.accessToken}';
              try {
                final response = await _dio.fetch(options);
                handler.resolve(response);
                return;
              } catch (_) {
                // Fall through to the mapped failure.
              }
            } else {
              _sessionExpiredCtrl.add(null);
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio _dio;
  final Dio _refreshDio;
  final BinanceMarketData _binance;

  TokenPair? _tokens;
  void Function(TokenPair?)? _tokenListener;
  Completer<TokenPair?>? _refreshCompleter;

  final StreamController<void> _sessionExpiredCtrl =
      StreamController<void>.broadcast();

  /// Fired when a refresh fails; the auth layer should sign the user out.
  Stream<void> get sessionExpiredStream => _sessionExpiredCtrl.stream;

  static Dio _buildDio() => Dio(
    BaseOptions(
      baseUrl: BackendConfig.apiBaseUrl,
      connectTimeout: BackendConfig.connectTimeout,
      receiveTimeout: BackendConfig.receiveTimeout,
      responseType: ResponseType.json,
      headers: {'Accept': 'application/json'},
    ),
  );

  static Dio _buildPlainDio() => Dio(
    BaseOptions(
      baseUrl: BackendConfig.apiBaseUrl,
      connectTimeout: BackendConfig.connectTimeout,
      receiveTimeout: BackendConfig.receiveTimeout,
    ),
  );

  static final Random _random = Random.secure();

  static String _requestId() {
    final buffer = StringBuffer();
    for (var i = 0; i < 16; i++) {
      buffer.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  // --- Core request helpers ---

  Future<Result<T, Failure>> _guard<T>(Future<T> Function() body) async {
    try {
      return Success<T, Failure>(await body());
    } catch (e) {
      return Err<T, Failure>(_mapError(e));
    }
  }

  Failure _mapError(Object error) {
    if (error is Failure) return error;
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.transformTimeout:
        case DioExceptionType.connectionError:
          return const NetworkFailure();
        case DioExceptionType.cancel:
          return const UnexpectedFailure('Request cancelled.');
        case DioExceptionType.badCertificate:
          return const NetworkFailure('Secure connection failed.');
        case DioExceptionType.badResponse:
          final response = error.response;
          if (response == null) return const ServerFailure(0);
          return _failureFromResponse(response);
        case DioExceptionType.unknown:
          final inner = error.error;
          if (inner is Failure) return inner;
          if (inner is FormatException) return const ParseFailure();
          return const NetworkFailure();
      }
    }
    if (error is FormatException || error is TypeError) {
      return const ParseFailure();
    }
    return ErrorMapper.fromError(error);
  }

  Failure _failureFromResponse(Response<dynamic> response) {
    final status = response.statusCode ?? 0;
    final body = response.data;
    var message = '';
    var fieldErrors = <String, String>{};
    if (body is Map<String, dynamic>) {
      final err = body['error'];
      if (err is Map<String, dynamic>) {
        message = _strOr(err['message']);
        final details = err['details'];
        fieldErrors = _fieldErrors(details);
      } else if (body['detail'] != null) {
        final detail = body['detail'];
        if (detail is String) {
          message = detail;
        } else if (detail is List) {
          fieldErrors = _fieldErrors({'errors': detail});
        }
      }
    }
    final retryAfter = _int(response.headers.value('retry-after'));
    final mapped = ErrorMapper.fromStatus(
      status,
      fieldErrors: fieldErrors,
      retryAfterSeconds: retryAfter,
    );
    if (message.isEmpty) return mapped;
    return switch (mapped) {
      NetworkFailure() => NetworkFailure(message),
      ServerFailure(:final statusCode) => ServerFailure(statusCode, message),
      UnauthorizedFailure() => UnauthorizedFailure(message),
      ForbiddenFailure() => ForbiddenFailure(message),
      NotFoundFailure() => NotFoundFailure(message),
      ValidationFailure() => ValidationFailure(fieldErrors, message),
      RateLimitFailure(:final retryAfter) => RateLimitFailure(retryAfter),
      ConflictFailure() => ConflictFailure(message),
      MaintenanceFailure() => MaintenanceFailure(message),
      UpgradeRequiredFailure() => UpgradeRequiredFailure(message),
      _ => mapped,
    };
  }

  static Map<String, String> _fieldErrors(Object? details) {
    final out = <String, String>{};
    if (details is Map) {
      final errors = details['errors'];
      if (errors is List) {
        for (final item in errors) {
          if (item is Map) {
            final loc = item['loc'];
            final field = loc is List && loc.length > 1
                ? loc.last.toString()
                : (loc?.toString() ?? 'form');
            out[field] = item['msg']?.toString() ?? 'Invalid value.';
          }
        }
      } else {
        details.forEach((key, value) {
          if (value is String) out[key.toString()] = value;
        });
      }
    }
    return out;
  }

  Options _options({bool skipAuth = false}) =>
      Options(extra: {'skipAuth': skipAuth});

  Future<Result<T, Failure>> _get<T>(
    String path,
    T Function(dynamic data) parse, {
    Map<String, dynamic>? query,
    bool skipAuth = false,
  }) => _guard(() async {
    final r = await _dio.get<dynamic>(
      path,
      queryParameters: query,
      options: _options(skipAuth: skipAuth),
    );
    return parse(r.data);
  });

  Future<Result<T, Failure>> _post<T>(
    String path,
    T Function(dynamic data) parse, {
    Object? data,
    Map<String, dynamic>? query,
    bool skipAuth = false,
  }) => _guard(() async {
    final r = await _dio.post<dynamic>(
      path,
      data: data,
      queryParameters: query,
      options: _options(skipAuth: skipAuth),
    );
    return parse(r.data);
  });

  Future<Result<T, Failure>> _patch<T>(
    String path,
    T Function(dynamic data) parse, {
    Object? data,
  }) => _guard(() async {
    final r = await _dio.patch<dynamic>(path, data: data, options: _options());
    return parse(r.data);
  });

  Future<Result<T, Failure>> _put<T>(
    String path,
    T Function(dynamic data) parse, {
    Object? data,
  }) => _guard(() async {
    final r = await _dio.put<dynamic>(path, data: data, options: _options());
    return parse(r.data);
  });

  Future<Result<T, Failure>> _delete<T>(
    String path,
    T Function(dynamic data) parse,
  ) => _guard(() async {
    final r = await _dio.delete<dynamic>(path, options: _options());
    return parse(r.data);
  });

  static T _unit<T>(T value) => value;

  // --- Tokens ---

  @override
  TokenPair? get tokens => _tokens;

  @override
  void setTokens(TokenPair? tokens) {
    _tokens = tokens;
    _tokenListener?.call(tokens);
  }

  @override
  void setTokenListener(void Function(TokenPair? tokens)? listener) {
    _tokenListener = listener;
  }

  Future<TokenPair?> _refreshSingleFlight() {
    final existing = _refreshCompleter;
    if (existing != null) return existing.future;
    final completer = Completer<TokenPair?>();
    _refreshCompleter = completer;
    _doRefresh().then((pair) {
      _refreshCompleter = null;
      completer.complete(pair);
    });
    return completer.future;
  }

  Future<TokenPair?> _doRefresh() async {
    final refresh = _tokens?.refreshToken;
    if (refresh == null || refresh.isEmpty) return null;
    try {
      final r = await _refreshDio.post<dynamic>(
        Endpoints.refresh,
        data: {'refresh_token': refresh},
        options: Options(extra: {'skipAuth': true}),
      );
      final data = r.data is Map<String, dynamic>
          ? r.data as Map<String, dynamic>
          : <String, dynamic>{};
      final access = _str(data['access_token']);
      if (access == null) return null;
      final pair = TokenPair(
        accessToken: access,
        refreshToken: _str(data['refresh_token']) ?? refresh,
        tokenType: _strOr(data['token_type'], 'bearer'),
        expiresIn: _int(data['expires_in']) ?? 1800,
      );
      _tokens = pair;
      _tokenListener?.call(pair);
      return pair;
    } catch (_) {
      _tokens = null;
      _tokenListener?.call(null);
      return null;
    }
  }

  // --- Auth & account ---

  @override
  Future<Result<AuthResponse, Failure>> register({
    required String email,
    required String password,
    String? fullName,
  }) => _post(
    Endpoints.register,
    (data) => AuthResponse.fromJson(_mapObj(data)),
    data: {
      'email': email,
      'password': password,
      if (fullName != null && fullName.trim().isNotEmpty)
        'full_name': fullName.trim(),
    },
    skipAuth: true,
  );

  @override
  Future<Result<AuthResponse, Failure>> login({
    required String email,
    required String password,
  }) => _post(
    Endpoints.login,
    (data) => AuthResponse.fromJson(_mapObj(data)),
    data: {'email': email, 'password': password},
    skipAuth: true,
  );

  @override
  Future<Result<AuthResponse, Failure>> verifyMfa({
    required String mfaToken,
    required String code,
  }) => _post(
    Endpoints.mfaVerify,
    (data) => AuthResponse.fromJson(_mapObj(data)),
    data: {'mfa_token': mfaToken, 'code': code},
    skipAuth: true,
  );

  @override
  Future<Result<OAuthStartResponse, Failure>> oauthStart(String provider) =>
      _get(
        Endpoints.oauthStart(provider),
        (data) => OAuthStartResponse.fromJson(_mapObj(data)),
        skipAuth: true,
      );

  @override
  Future<Result<AuthResponse, Failure>> oauthCallback({
    required String provider,
    required String code,
    required String state,
  }) => _get(
    Endpoints.oauthCallback(provider),
    (data) => AuthResponse.fromJson(_mapObj(data)),
    query: {'code': code, 'state': state},
    skipAuth: true,
  );

  @override
  Future<Result<TokenPair, Failure>> refreshToken() => _guard(() async {
    final pair = await _refreshSingleFlight();
    if (pair == null) throw const UnauthorizedFailure();
    return pair;
  });

  @override
  Future<Result<void, Failure>> logout({bool allDevices = false}) =>
      _guard(() async {
        try {
          await _dio.post<dynamic>(
            Endpoints.logout,
            data: {
              'refresh_token': _tokens?.refreshToken,
              'all_devices': allDevices,
            },
          );
        } finally {
          setTokens(null);
        }
      });

  @override
  Future<Result<String, Failure>> forgotPassword(String email) => _post(
    Endpoints.passwordForgot,
    (data) => _strOr(
      data is Map<String, dynamic> ? data['message'] : null,
      'If the account exists, a recovery token has been issued.',
    ),
    data: {'email': email},
    skipAuth: true,
  );

  @override
  Future<Result<void, Failure>> resetPassword({
    required String token,
    required String newPassword,
  }) => _post(
    Endpoints.passwordReset,
    _unit,
    data: {'token': token, 'new_password': newPassword},
    skipAuth: true,
  );

  @override
  Future<Result<void, Failure>> changePassword({
    String? currentPassword,
    required String newPassword,
  }) => _put(
    Endpoints.passwordChange,
    _unit,
    data: {'current_password': currentPassword, 'new_password': newPassword},
  );

  @override
  Future<Result<UserPublic, Failure>> getMe() =>
      _get(Endpoints.me, (data) => UserPublic.fromJson(_mapObj(data)));

  @override
  Future<Result<UserPublic, Failure>> updateMe({
    String? fullName,
    UserPreferences? preferences,
  }) => _patch(
    Endpoints.me,
    (data) => UserPublic.fromJson(_mapObj(data)),
    data: {
      'full_name': ?fullName,
      if (preferences != null) 'preferences': preferences.toJson(),
    },
  );

  @override
  Future<Result<void, Failure>> deleteAccount() => _delete(Endpoints.me, _unit);

  @override
  Future<Result<MfaSetupResponse, Failure>> setupMfa() => _post(
    Endpoints.mfaSetup,
    (data) => MfaSetupResponse.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<RecoveryCodesResponse, Failure>> enableMfa(String code) =>
      _post(
        Endpoints.mfaEnable,
        (data) => RecoveryCodesResponse.fromJson(_mapObj(data)),
        data: {'code': code},
      );

  @override
  Future<Result<void, Failure>> disableMfa({String? code, String? password}) =>
      _post(
        Endpoints.mfaDisable,
        _unit,
        data: {'code': ?code, 'password': ?password},
      );

  @override
  Future<Result<RecoveryCodesResponse, Failure>> regenerateRecoveryCodes(
    String code,
  ) => _post(
    Endpoints.mfaRecoveryCodes,
    (data) => RecoveryCodesResponse.fromJson(_mapObj(data)),
    data: {'code': code},
  );

  @override
  Future<Result<List<SessionPublic>, Failure>> getSessions() => _get(
    Endpoints.sessions,
    (data) => _maps(data).map(SessionPublic.fromJson).toList(),
  );

  @override
  Future<Result<void, Failure>> revokeSession(String id) =>
      _delete(Endpoints.session(id), _unit);

  @override
  Future<Result<List<ApiKeyPublic>, Failure>> getApiKeys() => _get(
    Endpoints.apiKeys,
    (data) => _maps(data).map(ApiKeyPublic.fromJson).toList(),
  );

  @override
  Future<Result<ApiKeyPublic, Failure>> createApiKey(
    String name, {
    List<String> scopes = const ['read'],
  }) => _post(
    Endpoints.apiKeys,
    (data) => ApiKeyPublic.fromJson(_mapObj(data)),
    data: {'name': name, 'scopes': scopes},
  );

  @override
  Future<Result<void, Failure>> revokeApiKey(String id) =>
      _delete(Endpoints.apiKey(id), _unit);

  @override
  Future<Result<Page<AuditLogPublic>, Failure>> getAudit({
    int limit = 20,
    int offset = 0,
  }) => _get(
    Endpoints.audit,
    (data) => Page.fromJson(_mapObj(data), AuditLogPublic.fromJson),
    query: {'limit': limit, 'offset': offset},
  );

  // --- Market ---

  @override
  Future<Result<MarketOverview, Failure>> getMarketOverview({int limit = 10}) =>
      _get(
        Endpoints.marketOverview,
        (data) => MarketOverview.fromJson(_mapObj(data)),
        query: {'limit': limit},
      );

  @override
  Future<Result<List<AssetRow>, Failure>> getMarketAssets({
    String tab = 'hot',
    int limit = 50,
  }) => _get(
    Endpoints.marketAssets,
    (data) => _maps(data).map(AssetRow.fromJson).toList(),
    query: {'tab': tab, 'limit': limit},
  );

  @override
  Future<Result<AssetRow, Failure>> getMarketAsset(String symbol) =>
      _get(Endpoints.marketAsset(symbol), (data) {
        final j = _mapObj(data);
        final row = j['row'];
        return AssetRow.fromJson(row is Map<String, dynamic> ? row : j);
      });

  @override
  Future<Result<List<CandleOut>, Failure>> getMarketCandles(
    String symbol, {
    String interval = '1h',
    int limit = 120,
  }) => _get(
    Endpoints.marketCandles(symbol),
    (data) => _maps(_mapObj(data)['candles']).map(CandleOut.fromJson).toList(),
    query: {'interval': interval, 'limit': limit},
  );

  @override
  Future<Result<TechnicalIndicatorsOut, Failure>> getMarketIndicators(
    String symbol, {
    String interval = '1h',
  }) => _get(
    Endpoints.marketIndicators(symbol),
    (data) => TechnicalIndicatorsOut.fromJson(_mapObj(data)),
    query: {'interval': interval},
  );

  @override
  Future<Result<MarketDepthOut, Failure>> getMarketDepth(
    String symbol, {
    int limit = 20,
  }) => _get(
    Endpoints.marketDepth(symbol),
    (data) => MarketDepthOut.fromJson(_mapObj(data)),
    query: {'limit': limit},
  );

  @override
  Future<Result<Page<NewsOut>, Failure>> getMarketNews({
    String? symbol,
    int limit = 20,
    int offset = 0,
  }) => _get(
    Endpoints.marketNews,
    (data) => Page.fromJson(_mapObj(data), NewsOut.fromJson),
    query: {'symbol': ?_nonEmpty(symbol), 'limit': limit, 'offset': offset},
  );

  @override
  Future<Result<Page<SocialOut>, Failure>> getMarketSocial({
    String? symbol,
    int limit = 15,
    int offset = 0,
  }) => _get(
    Endpoints.marketSocial,
    (data) => Page.fromJson(_mapObj(data), SocialOut.fromJson),
    query: {
      if (symbol != null && symbol.isNotEmpty) 'symbol': symbol,
      'limit': limit,
      'offset': offset,
    },
  );

  // --- Binance public market data ---

  @override
  Future<List<CandleOut>> fetchBinanceKlines(
    String symbol,
    String interval, {
    int limit = 200,
  }) => _binance.fetchKlines(symbol, interval, limit: limit);

  @override
  Future<MarketDepthOut> fetchBinanceDepth(String symbol, {int limit = 20}) =>
      _binance.fetchDepth(symbol, limit: limit);

  @override
  Future<List<BinanceTrade>> fetchBinanceRecentTrades(
    String symbol, {
    int limit = 20,
  }) => _binance.fetchRecentTrades(symbol, limit: limit);

  @override
  Future<Map<String, BinanceLiveTicker>> fetchBinanceTickers24h(
    List<String> symbols,
  ) => _binance.fetchTickers24h(symbols);

  @override
  Stream<Map<String, BinanceLiveTicker>> binanceTickerStream(
    List<String> symbols,
  ) => _binance.tickerStream(symbols);

  @override
  Stream<CandleOut> binanceKlineStream(String symbol, String interval) =>
      _binance.klineStream(symbol, interval);

  @override
  Stream<MarketDepthOut> binanceDepthStream(String symbol, {int levels = 20}) =>
      _binance.depthStream(symbol, levels: levels);

  @override
  Stream<List<BinanceTrade>> binanceTradeStream(
    String symbol, {
    int maxTrades = 20,
  }) => _binance.tradeStream(symbol, maxTrades: maxTrades);

  // --- On-chain ---

  @override
  Future<Result<Page<WhaleTransferOut>, Failure>> getOnchainTransfers({
    String? symbol,
    int? minUsd,
    int limit = 25,
    int offset = 0,
  }) => _get(
    Endpoints.onchainTransfers,
    (data) => Page.fromJson(_mapObj(data), WhaleTransferOut.fromJson),
    query: {
      if (symbol != null && symbol.isNotEmpty) 'symbol': symbol,
      'min_usd': ?minUsd,
      'limit': limit,
      'offset': offset,
    },
  );

  @override
  Future<Result<List<WhaleTransferOut>, Failure>> getTransferByHash(
    String txHash,
  ) => _get(
    Endpoints.onchainTransfer(txHash),
    (data) => _maps(data).map(WhaleTransferOut.fromJson).toList(),
  );

  @override
  Future<Result<WalletProfileOut, Failure>> getWalletProfile(String address) =>
      _get(
        Endpoints.wallet(address),
        (data) => WalletProfileOut.fromJson(_mapObj(data)),
      );

  @override
  Future<Result<ClusterGraphOut, Failure>> getWalletGraph(String address) =>
      _get(
        Endpoints.walletGraph(address),
        (data) => ClusterGraphOut.fromJson(_mapObj(data)),
      );

  @override
  Future<Result<List<WalletProfileOut>, Failure>> getClusters({
    int limit = 20,
  }) => _get(
    Endpoints.clusters,
    (data) => _maps(data).map(WalletProfileOut.fromJson).toList(),
    query: {'limit': limit},
  );

  @override
  Future<Result<NetflowOut, Failure>> getNetflow(String symbol) => _get(
    Endpoints.netflow(symbol),
    (data) => NetflowOut.fromJson(_mapObj(data)),
  );

  // --- On-chain WebSocket ---

  StreamController<WsStatus>? _onchainStatusCtrl;
  StreamController<Map<String, dynamic>>? _onchainMsgCtrl;
  WebSocketChannel? _onchainChannel;
  StreamSubscription<dynamic>? _onchainSub;
  Timer? _onchainTimer;
  int _onchainAttempt = 0;
  bool _onchainStarted = false;

  void _ensureOnchain() {
    if (_onchainStarted) return;
    _onchainStarted = true;
    _connectOnchain();
  }

  void _connectOnchain() {
    final token = _tokens?.accessToken;
    final sep = token == null || token.isEmpty
        ? ''
        : '?token=${Uri.encodeComponent(token)}';
    final url = '${BackendConfig.wsBaseUrl}${Endpoints.wsOnchain}$sep';
    _onchainStatusCtrl?.add(WsStatus.connecting);
    try {
      _onchainChannel = WebSocketChannel.connect(Uri.parse(url));
    } catch (_) {
      _scheduleOnchainReconnect();
      return;
    }
    _onchainSub = _onchainChannel!.stream.listen(
      (raw) {
        _onchainAttempt = 0;
        _onchainStatusCtrl?.add(WsStatus.live);
        try {
          final decoded = jsonDecode(raw.toString());
          if (decoded is Map<String, dynamic>) _onchainMsgCtrl?.add(decoded);
        } catch (_) {
          // Ignore heartbeat / non-JSON frames.
        }
      },
      onError: (_) => _scheduleOnchainReconnect(),
      onDone: _scheduleOnchainReconnect,
      cancelOnError: true,
    );
  }

  void _scheduleOnchainReconnect() {
    _onchainStatusCtrl?.add(WsStatus.degraded);
    _onchainSub?.cancel();
    _onchainSub = null;
    final delayMs = min(1000 * pow(2, _onchainAttempt).toInt(), 15000);
    _onchainAttempt += 1;
    _onchainTimer?.cancel();
    _onchainTimer = Timer(Duration(milliseconds: delayMs), _connectOnchain);
  }

  @override
  Stream<WsStatus> get onchainStatusStream {
    final ctrl = _onchainStatusCtrl ??= StreamController<WsStatus>.broadcast(
      onListen: _ensureOnchain,
    );
    return ctrl.stream;
  }

  @override
  Stream<Map<String, dynamic>> get onchainStream {
    final ctrl = _onchainMsgCtrl ??=
        StreamController<Map<String, dynamic>>.broadcast(
          onListen: _ensureOnchain,
        );
    return ctrl.stream;
  }

  // --- Sentiment ---

  @override
  Future<Result<SentimentOverviewOut, Failure>> getSentimentOverview() => _get(
    Endpoints.sentimentOverview,
    (data) => SentimentOverviewOut.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<List<SentimentSnapshotOut>, Failure>> getSentimentHistory({
    String? symbol,
    int limit = 72,
  }) => _get(
    Endpoints.sentimentHistory,
    (data) => _maps(data).map(SentimentSnapshotOut.fromJson).toList(),
    query: {
      if (symbol != null && symbol.isNotEmpty) 'symbol': symbol,
      'limit': limit,
    },
  );

  @override
  Future<Result<GeoHeatmapOut, Failure>> getSentimentHeatmap() => _get(
    Endpoints.sentimentHeatmap,
    (data) => GeoHeatmapOut.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<Page<GeoEventOut>, Failure>> getSentimentEvents({
    int limit = 20,
    int offset = 0,
  }) => _get(
    Endpoints.sentimentEvents,
    (data) => Page.fromJson(_mapObj(data), GeoEventOut.fromJson),
    query: {'limit': limit, 'offset': offset},
  );

  @override
  Future<Result<CorrelationOut, Failure>> getSentimentCorrelation(
    String symbol,
  ) => _get(
    Endpoints.sentimentCorrelation,
    (data) => CorrelationOut.fromJson(_mapObj(data)),
    query: {'symbol': symbol},
  );

  @override
  Future<Result<TextAnalyzeOut, Failure>> analyzeText(
    String text, {
    String? symbol,
  }) => _post(
    Endpoints.sentimentAnalyze,
    (data) => TextAnalyzeOut.fromJson(_mapObj(data)),
    data: {'text': text, 'symbol': ?symbol},
  );

  // --- Predictions ---

  @override
  Future<Result<MatrixOut, Failure>> getPredictionMatrix() =>
      _get(Endpoints.predictions, (data) => MatrixOut.fromJson(_mapObj(data)));

  @override
  Future<Result<SymbolForecastOut, Failure>> getPrediction(String symbol) =>
      _get(
        Endpoints.prediction(symbol),
        (data) => SymbolForecastOut.fromJson(_mapObj(data)),
      );

  @override
  Future<Result<List<HorizonOut>, Failure>> getPredictionHistory(
    String symbol, {
    String horizon = '24h',
  }) => _get(
    Endpoints.predictionHistory(symbol),
    (data) => _maps(data).map(HorizonOut.fromJson).toList(),
    query: {'horizon': horizon},
  );

  @override
  Future<Result<VolatilityOut, Failure>> getVolatility(String symbol) => _get(
    Endpoints.predictionVolatility(symbol),
    (data) => VolatilityOut.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<List<SignalOut>, Failure>> getSignals({
    String? symbol,
    int limit = 50,
  }) => _get(
    Endpoints.predictionSignals,
    (data) => _maps(data).map(SignalOut.fromJson).toList(),
    query: {
      if (symbol != null && symbol.isNotEmpty) 'symbol': symbol,
      'limit': limit,
    },
  );

  @override
  Future<Result<AccuracyOut, Failure>> getPredictionAccuracy({
    String? symbol,
  }) => _get(
    Endpoints.predictionAccuracy,
    (data) => AccuracyOut.fromJson(_mapObj(data)),
    query: {if (symbol != null && symbol.isNotEmpty) 'symbol': symbol},
  );

  @override
  Future<Result<Page<ReportOut>, Failure>> getPredictionReports({
    int limit = 20,
    int offset = 0,
  }) => _get(
    Endpoints.predictionReports,
    (data) => Page.fromJson(_mapObj(data), ReportOut.fromJson),
    query: {'limit': limit, 'offset': offset},
  );

  @override
  Future<Result<ReportOut, Failure>> generatePredictionReport(String symbol) =>
      _post(
        Endpoints.predictionReport(symbol),
        (data) => ReportOut.fromJson(_mapObj(data)),
      );

  @override
  Future<Result<WeightsOut, Failure>> getPredictionWeights() => _get(
    Endpoints.predictionWeights,
    (data) => WeightsOut.fromJson(_mapObj(data)),
  );

  // --- Fraud & risk ---

  @override
  Future<Result<FraudStatsOut, Failure>> getFraudStats() => _get(
    Endpoints.fraudStats,
    (data) => FraudStatsOut.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<ProjectScoreOut, Failure>> getProjectScore(
    String chain,
    String address,
  ) => _get(
    Endpoints.projectScore(chain, address),
    (data) => ProjectScoreOut.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<Page<FraudAlertOut>, Failure>> getFraudAlerts({
    int limit = 25,
    int offset = 0,
  }) => _get(
    Endpoints.fraudAlerts,
    (data) => Page.fromJson(_mapObj(data), FraudAlertOut.fromJson),
    query: {'limit': limit, 'offset': offset},
  );

  @override
  Future<Result<FraudAlertOut, Failure>> acknowledgeFraudAlert(
    String id, {
    String? note,
  }) => _post(
    Endpoints.acknowledgeAlert(id),
    (data) => FraudAlertOut.fromJson(_mapObj(data)),
    data: {'note': note},
  );

  @override
  Future<Result<List<WatchedPairOut>, Failure>> getWatchedPairs() => _get(
    Endpoints.watchedPairs,
    (data) => _maps(data).map(WatchedPairOut.fromJson).toList(),
  );

  @override
  Future<Result<WatchedPairOut, Failure>> addWatchedPair({
    required String chain,
    required String pairAddress,
    String? baseSymbol,
  }) => _post(
    Endpoints.watchedPairs,
    (data) => WatchedPairOut.fromJson(_mapObj(data)),
    data: {
      'chain': chain,
      'pair_address': pairAddress,
      if (baseSymbol != null && baseSymbol.isNotEmpty)
        'base_symbol': baseSymbol,
    },
  );

  @override
  Future<Result<void, Failure>> removeWatchedPair(String id) =>
      _delete(Endpoints.watchedPair(id), _unit);

  @override
  Future<Result<List<BlacklistOut>, Failure>> getBlacklist() => _get(
    Endpoints.blacklist,
    (data) => _maps(data).map(BlacklistOut.fromJson).toList(),
  );

  @override
  Future<Result<BlacklistOut?, Failure>> checkBlacklist(String address) => _get(
    Endpoints.blacklistCheck(address),
    (data) => data is Map<String, dynamic> ? BlacklistOut.fromJson(data) : null,
  );

  @override
  Future<Result<ScanOut, Failure>> scanContract({
    required String chain,
    String? address,
    String? sourceCode,
    String? contractName,
  }) => _post(
    Endpoints.fraudScan,
    (data) => ScanOut.fromJson(_mapObj(data)),
    data: {
      'chain': chain,
      'address': ?address,
      'source_code': ?sourceCode,
      'contract_name': ?contractName,
    },
  );

  // --- Research ---

  @override
  Future<Result<ChartResponse, Failure>> getResearchCharts(
    String symbol, {
    String metrics = 'price,sentiment,whale_volume',
  }) => _get(
    Endpoints.researchCharts(symbol),
    (data) => ChartResponse.fromJson(_mapObj(data)),
    query: {'metrics': metrics},
  );

  @override
  Future<Result<LibraryOut, Failure>> getResearchLibrary() => _get(
    Endpoints.researchLibrary,
    (data) => LibraryOut.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<List<InsightOut>, Failure>> getResearchInsights() => _get(
    Endpoints.researchInsights,
    (data) => _maps(data).map(InsightOut.fromJson).toList(),
  );

  @override
  Future<Result<String, Failure>> exportResearch(
    String symbol,
    String format,
  ) => _get(
    Endpoints.researchExport(symbol),
    (data) => data?.toString() ?? '',
    query: {'format': format},
  );

  @override
  Future<Result<List<ChatSessionOut>, Failure>> getChatSessions() => _get(
    Endpoints.chatSessions,
    (data) => _maps(data).map(ChatSessionOut.fromJson).toList(),
  );

  @override
  Future<Result<ChatSessionOut, Failure>> createChatSession({String? title}) =>
      _post(
        Endpoints.chatSessions,
        (data) => ChatSessionOut.fromJson(_mapObj(data)),
        data: {'title': title},
      );

  @override
  Future<Result<SessionDetailOut, Failure>> getChatSession(String id) => _get(
    Endpoints.chatSession(id),
    (data) => SessionDetailOut.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<ChatReply, Failure>> sendChatMessage(
    String sessionId,
    String content,
  ) => _post(
    Endpoints.chatSessionMessages(sessionId),
    (data) => ChatReply.fromJson(_mapObj(data)),
    data: {'content': content},
  );

  @override
  Future<Result<void, Failure>> deleteChatSession(String id) =>
      _delete(Endpoints.chatSession(id), _unit);

  @override
  Future<Result<ChatReply, Failure>> quickChat(String content) => _post(
    Endpoints.chatQuick,
    (data) => ChatReply.fromJson(_mapObj(data)),
    data: {'content': content},
  );

  // --- Trading (paper & live) ---

  @override
  Future<Result<TradingCapabilities, Failure>> getTradingMode() => _get(
    Endpoints.tradingMode,
    (data) => TradingCapabilities.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<PortfolioOut, Failure>> getPortfolio({String mode = 'paper'}) =>
      _get(
        Endpoints.portfolio,
        (data) => PortfolioOut.fromJson(_mapObj(data)),
        query: {'mode': mode},
      );

  @override
  Future<Result<List<PortfolioHistoryPoint>, Failure>> getPortfolioHistory({
    String mode = 'paper',
  }) => _get(
    Endpoints.portfolioHistory,
    (data) => _maps(
      _mapObj(data)['points'],
    ).map(PortfolioHistoryPoint.fromJson).toList(),
    query: {'mode': mode},
  );

  @override
  Future<Result<Page<OrderOut>, Failure>> getOrders({
    int limit = 25,
    int offset = 0,
    String mode = 'paper',
  }) => _get(
    Endpoints.orders,
    (data) => Page.fromJson(_mapObj(data), OrderOut.fromJson),
    query: {'mode': mode, 'limit': limit, 'offset': offset},
  );

  @override
  Future<Result<Page<FillOut>, Failure>> getFills({
    int limit = 25,
    int offset = 0,
    String mode = 'paper',
  }) => _get(
    Endpoints.fills,
    (data) => Page.fromJson(_mapObj(data), FillOut.fromJson),
    query: {'mode': mode, 'limit': limit, 'offset': offset},
  );

  @override
  Future<Result<OrderOut, Failure>> placeOrder(OrderCreateInput order) =>
      _guard(() async {
        final r = await _dio.post<dynamic>(
          Endpoints.orders,
          data: order.toJson(),
          options: Options(
            extra: {'skipAuth': false},
            sendTimeout: BackendConfig.orderSubmitTimeout,
            receiveTimeout: BackendConfig.orderSubmitTimeout,
          ),
        );
        return OrderOut.fromJson(_mapObj(r.data));
      });

  @override
  Future<Result<OrderOut, Failure>> cancelOrder(String orderId) => _delete(
    Endpoints.order(orderId),
    (data) => OrderOut.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<PaperResetOut, Failure>> resetPaperAccount() => _post(
    Endpoints.paperReset,
    (data) => PaperResetOut.fromJson(_mapObj(data)),
  );

  // --- Notifications ---

  @override
  Future<Result<Page<NotificationOut>, Failure>> getNotifications({
    int limit = 25,
    int offset = 0,
    bool unreadOnly = false,
  }) => _get(
    Endpoints.notifications,
    (data) => Page.fromJson(_mapObj(data), NotificationOut.fromJson),
    query: {'limit': limit, 'offset': offset, 'unread_only': unreadOnly},
  );

  @override
  Future<Result<int, Failure>> getUnreadNotificationCount() => _get(
    Endpoints.notificationsUnread,
    (data) => _int(data is Map<String, dynamic> ? data['unread'] : null) ?? 0,
  );

  @override
  Future<Result<NotificationOut, Failure>> markNotificationRead(String id) =>
      _post(
        Endpoints.notificationRead(id),
        (data) => NotificationOut.fromJson(_mapObj(data)),
      );

  @override
  Future<Result<int, Failure>> markAllNotificationsRead() => _post(
    Endpoints.notificationsReadAll,
    (data) => _int(data is Map<String, dynamic> ? data['unread'] : null) ?? 0,
  );

  // --- Admin console ---

  @override
  Future<Result<AdminOverviewOut, Failure>> getAdminOverview() => _get(
    Endpoints.adminOverview,
    (data) => AdminOverviewOut.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<SystemMetricsOut, Failure>> getSystemMetrics() => _get(
    Endpoints.adminSystemMetrics,
    (data) => SystemMetricsOut.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<List<AdminMetricPoint>, Failure>> getMetricsHistory({
    String range = '24h',
    String interval = '5m',
  }) => _get(
    Endpoints.adminMetricsHistory,
    (data) => _maps(data).map(AdminMetricPoint.fromJson).toList(),
    query: {'range': range, 'interval': interval},
  );

  @override
  Future<Result<List<AdminProviderOut>, Failure>> getProviders() => _get(
    Endpoints.adminProviders,
    (data) => _maps(data).map(AdminProviderOut.fromJson).toList(),
  );

  @override
  Future<Result<List<AdminJobOut>, Failure>> getJobs() => _get(
    Endpoints.adminJobs,
    (data) => _maps(data).map(AdminJobOut.fromJson).toList(),
  );

  Future<Result<AdminJobOut, Failure>> _jobAction(String name, String action) =>
      _post(
        '${Endpoints.adminJob(name)}/$action',
        (data) => AdminJobOut.fromJson(_mapObj(data)),
      );

  @override
  Future<Result<AdminJobOut, Failure>> pauseJob(String name) =>
      _jobAction(name, 'pause');

  @override
  Future<Result<AdminJobOut, Failure>> resumeJob(String name) =>
      _jobAction(name, 'resume');

  @override
  Future<Result<AdminJobOut, Failure>> runJob(String name) =>
      _jobAction(name, 'run');

  @override
  Future<Result<List<ModelControlOut>, Failure>> getModels() => _get(
    Endpoints.adminModels,
    (data) => _maps(data).map(ModelControlOut.fromJson).toList(),
  );

  @override
  Future<Result<ModelControlOut, Failure>> pauseModel(
    String name, {
    String reason = 'Admin pause',
  }) => _post(
    '${Endpoints.adminModel(name)}/pause',
    (data) => ModelControlOut.fromJson(_mapObj(data)),
    data: {'reason': reason},
  );

  @override
  Future<Result<ModelControlOut, Failure>> resumeModel(String name) => _post(
    '${Endpoints.adminModel(name)}/resume',
    (data) => ModelControlOut.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<ModelControlOut, Failure>> overrideModel(
    String name,
    Map<String, dynamic> override, {
    int? expiresInMinutes,
  }) => _put(
    '${Endpoints.adminModel(name)}/override',
    (data) => ModelControlOut.fromJson(_mapObj(data)),
    data: {'override': override, 'expires_in_minutes': expiresInMinutes},
  );

  @override
  Future<Result<ModelControlOut, Failure>> clearOverride(String name) =>
      _delete(
        '${Endpoints.adminModel(name)}/override',
        (data) => ModelControlOut.fromJson(_mapObj(data)),
      );

  @override
  Future<Result<Page<AdminUserOut>, Failure>> getAdminUsers({
    int limit = 25,
    int offset = 0,
  }) => _get(
    Endpoints.adminUsers,
    (data) => Page.fromJson(_mapObj(data), AdminUserOut.fromJson),
    query: {'limit': limit, 'offset': offset},
  );

  @override
  Future<Result<AdminUserOut, Failure>> updateUser(
    String id, {
    String? role,
    bool? isActive,
  }) => _patch(
    Endpoints.adminUser(id),
    (data) => AdminUserOut.fromJson(_mapObj(data)),
    data: {'role': ?role, 'is_active': ?isActive},
  );

  @override
  Future<Result<int, Failure>> revokeUserSessions(String id) =>
      _post(Endpoints.adminUserRevokeSessions(id), (data) {
        final j = _mapObj(data);
        return _int(j['revoked'] ?? j['count']) ?? 0;
      });

  @override
  Future<Result<AdminUserOut, Failure>> resetUserMfa(String id) => _post(
    Endpoints.adminUserResetMfa(id),
    (data) => AdminUserOut.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<Page<AdminAuditLogOut>, Failure>> getAuditLogs({
    int limit = 50,
    int offset = 0,
  }) => _get(
    Endpoints.adminAuditLogs,
    (data) => Page.fromJson(_mapObj(data), AdminAuditLogOut.fromJson),
    query: {'limit': limit, 'offset': offset},
  );

  @override
  Future<Result<AuditVerifyOut, Failure>> verifyAuditChain() => _get(
    Endpoints.adminAuditVerify,
    (data) => AuditVerifyOut.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<String, Failure>> exportAudit(String format) => _get(
    Endpoints.adminAuditExport,
    (data) => data?.toString() ?? '',
    query: {'format': format},
  );

  @override
  Future<Result<List<AdminLogRecordOut>, Failure>> getRecentLogs({
    int limit = 50,
  }) => _get(
    Endpoints.adminRecentLogs,
    (data) => _maps(data).map(AdminLogRecordOut.fromJson).toList(),
    query: {'limit': limit},
  );

  @override
  Future<Result<AlertTestOut, Failure>> sendTestAlert() => _post(
    Endpoints.adminAlertsTest,
    (data) => AlertTestOut.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<IngestionOverview, Failure>> getIngestion() => _get(
    Endpoints.marketIngestion,
    (data) => IngestionOverview.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<IngestionSourceOut, Failure>> toggleIngestionSource(
    String name,
    bool enabled,
  ) => _post(
    Endpoints.marketIngestionSource(name),
    (data) => IngestionSourceOut.fromJson(_mapObj(data)),
    data: {'enabled': enabled},
  );

  @override
  Future<Result<WeightsOut, Failure>> updatePredictionWeights({
    Decimal? technical,
    Decimal? whale,
    Decimal? sentiment,
  }) => _put(
    Endpoints.predictionWeights,
    (data) => WeightsOut.fromJson(_mapObj(data)),
    data: {
      if (technical != null) 'technical': technical.toDouble(),
      if (whale != null) 'whale': whale.toDouble(),
      if (sentiment != null) 'sentiment': sentiment.toDouble(),
    },
  );

  @override
  Future<Result<void, Failure>> refreshPredictions({String? symbol}) =>
      _guard(() async {
        await _dio.post<dynamic>(
          Endpoints.predictionRefresh,
          queryParameters: {'symbol': ?symbol},
          options: _options(),
        );
      });

  // --- KYC & Wallets ---

  @override
  Future<Result<KycStatusResponse, Failure>> getKycStatus() => _get(
    Endpoints.kycStatus,
    (data) => KycStatusResponse.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<KycSubmissionPublic, Failure>> submitKyc(
    KycSubmitInput input,
  ) => _post(
    Endpoints.kycSubmit,
    (data) => KycSubmissionPublic.fromJson(_mapObj(data)),
    data: input.toJson(),
  );

  @override
  Future<Result<List<WalletOut>, Failure>> getWallets() => _get(
    Endpoints.wallets,
    (data) => _maps(data).map(WalletOut.fromJson).toList(),
  );

  @override
  Future<Result<WalletSummary, Failure>> getWalletSummary() => _get(
    Endpoints.walletsSummary,
    (data) => WalletSummary.fromJson(_mapObj(data)),
  );

  @override
  Future<Result<List<WalletNetwork>, Failure>> getWalletNetworks() => _get(
    Endpoints.walletsNetworks,
    (data) => _maps(data).map(WalletNetwork.fromJson).toList(),
  );

  @override
  Future<Result<DepositAddressOut, Failure>> getDepositAddress(String chain) =>
      _get(
        Endpoints.walletAddress(chain),
        (data) => DepositAddressOut.fromJson(_mapObj(data)),
      );

  @override
  Future<Result<Page<WalletTransactionOut>, Failure>> getWalletTransactions({
    int limit = 25,
    int offset = 0,
    String? chain,
    String? asset,
  }) => _get(
    Endpoints.walletsTransactions,
    (data) => Page.fromJson(_mapObj(data), WalletTransactionOut.fromJson),
    query: {
      'limit': limit,
      'offset': offset,
      if (chain != null) 'chain': chain,
      if (asset != null) 'asset': asset,
    },
  );

  @override
  Future<Result<WithdrawalOut, Failure>> requestWithdrawal({
    required String chain,
    required String asset,
    required Decimal amount,
    required String toAddress,
    String? clientWithdrawalId,
  }) => _post(
    Endpoints.walletsWithdrawals,
    (data) => WithdrawalOut.fromJson(_mapObj(data)),
    data: {
      'chain': chain,
      'asset': asset,
      'amount': amount.toDouble(),
      'to_address': toAddress,
      if (clientWithdrawalId != null)
        'client_withdrawal_id': clientWithdrawalId,
    },
  );

  @override
  Future<Result<Page<WithdrawalOut>, Failure>> getWithdrawals({
    int limit = 25,
    int offset = 0,
  }) => _get(
    Endpoints.walletsWithdrawals,
    (data) => Page.fromJson(_mapObj(data), WithdrawalOut.fromJson),
    query: {'limit': limit, 'offset': offset},
  );

  @override
  Future<Result<WithdrawalOut, Failure>> cancelWithdrawal(String id) =>
      _delete(
        Endpoints.walletWithdrawal(id),
        (data) => WithdrawalOut.fromJson(_mapObj(data)),
      );

  // --- Admin KYC, Dataset, Live Feeds, Withdrawals & Tests ---

  @override
  Future<Result<Page<KycSubmissionAdminOut>, Failure>> getKycSubmissions({
    String? status,
    String? q,
    int limit = 25,
    int offset = 0,
  }) => _get(
    Endpoints.adminKyc,
    (data) => Page.fromJson(_mapObj(data), KycSubmissionAdminOut.fromJson),
    query: {
      if (status != null && status != 'all') 'status': status,
      if (q != null && q.isNotEmpty) 'q': q,
      'limit': limit,
      'offset': offset,
    },
  );

  @override
  Future<Result<KycSubmissionAdminOut, Failure>> getKycSubmission(String id) =>
      _get(
        Endpoints.adminKycDetail(id),
        (data) => KycSubmissionAdminOut.fromJson(_mapObj(data)),
      );

  @override
  Future<Result<KycSubmissionAdminOut, Failure>> reviewKyc(
    String id, {
    required String decision,
    String? reviewNotes,
    String? rejectionReason,
  }) => _post(
    Endpoints.adminKycReview(id),
    (data) => KycSubmissionAdminOut.fromJson(_mapObj(data)),
    data: {
      'decision': decision,
      if (reviewNotes != null) 'review_notes': reviewNotes,
      if (rejectionReason != null) 'rejection_reason': rejectionReason,
    },
  );

  @override
  Future<Result<List<DatasetCollectionInfo>, Failure>>
  getDatasetCollections() => _get(
    Endpoints.adminDatasetCollections,
    (data) => _maps(data).map(DatasetCollectionInfo.fromJson).toList(),
  );

  @override
  Future<Result<DatasetPageOut, Failure>> getDatasetPage(
    String collection, {
    int page = 1,
    int pageSize = 25,
    String? q,
    String? sortBy,
    String? sortDir,
  }) => _get(
    Endpoints.adminDatasetCollection(collection),
    (data) => DatasetPageOut.fromJson(_mapObj(data)),
    query: {
      'page': page,
      'page_size': pageSize,
      if (q != null && q.isNotEmpty) 'q': q,
      if (sortBy != null) 'sort_by': sortBy,
      if (sortDir != null) 'sort_dir': sortDir,
    },
  );

  @override
  Future<Result<String, Failure>> exportDataset(
    String collection, {
    String format = 'json',
  }) => _guard(() async {
    final r = await _dio.get<dynamic>(
      Endpoints.adminDatasetExport(collection),
      queryParameters: {'format': format, 'limit': 1000},
      options: Options(responseType: ResponseType.plain),
    );
    return r.data?.toString() ?? '';
  });

  @override
  Future<Result<LiveFeedResponse, Failure>> getLiveFeeds({
    String? platform,
    String? symbol,
    String? q,
    int limit = 60,
  }) => _get(
    Endpoints.adminFeedsLive,
    (data) => LiveFeedResponse.fromJson(_mapObj(data)),
    query: {
      if (platform != null && platform != 'all') 'platform': platform,
      if (symbol != null && symbol.isNotEmpty) 'symbol': symbol,
      if (q != null && q.isNotEmpty) 'q': q,
      'limit': limit,
    },
  );

  @override
  Future<Result<Page<WithdrawalOut>, Failure>> getAdminWithdrawals({
    String status = 'pending',
    int limit = 50,
    int offset = 0,
  }) => _get(
    Endpoints.adminWithdrawals,
    (data) => Page.fromJson(_mapObj(data), WithdrawalOut.fromJson),
    query: {'status': status, 'limit': limit, 'offset': offset},
  );

  @override
  Future<Result<WithdrawalOut, Failure>> decideWithdrawal(
    String id, {
    required bool approve,
    String? note,
  }) => _post(
    Endpoints.adminWithdrawalDecision(id),
    (data) => WithdrawalOut.fromJson(_mapObj(data)),
    data: {'approve': approve, if (note != null && note.isNotEmpty) 'note': note},
  );

  @override
  Future<Result<WithdrawalOut, Failure>> markWithdrawalSent(
    String id,
    String txHash,
  ) => _post(
    Endpoints.adminWithdrawalMarkSent(id),
    (data) => WithdrawalOut.fromJson(_mapObj(data)),
    query: {'tx_hash': txHash},
  );

  @override
  Future<Result<List<HotWalletOut>, Failure>> getAdminHotWallets() => _get(
    Endpoints.adminHotWallets,
    (data) => _maps(data).map(HotWalletOut.fromJson).toList(),
  );

  @override
  Future<Result<Map<String, dynamic>, Failure>> scanDeposits() => _post(
    Endpoints.adminWalletScan,
    (data) => _mapObj(data),
  );

  @override
  Future<Result<Map<String, dynamic>, Failure>> runSweep() => _post(
    Endpoints.adminWalletSweep,
    (data) => _mapObj(data),
  );

  @override
  Future<Result<TestCatalogOut, Failure>> getTestsCatalog({
    bool refresh = false,
  }) => _get(
    Endpoints.adminTestsCatalog,
    (data) => TestCatalogOut.fromJson(_mapObj(data)),
    query: {'refresh': refresh},
  );

  @override
  Future<Result<TestRunDetail, Failure>> runAdminTests({
    required String scope,
    String? target,
  }) => _post(
    Endpoints.adminTestsRun,
    (data) => TestRunDetail.fromJson(_mapObj(data)),
    data: {'scope': scope, if (target != null) 'target': target},
  );

  @override
  Future<Result<List<TestRunSummary>, Failure>> getTestRuns({int limit = 25}) =>
      _get(
        Endpoints.adminTestsRuns,
        (data) => _maps(data).map(TestRunSummary.fromJson).toList(),
        query: {'limit': limit},
      );

  @override
  Future<Result<TestRunDetail, Failure>> getTestRun(String runId) => _get(
    Endpoints.adminTestRun(runId),
    (data) => TestRunDetail.fromJson(_mapObj(data)),
  );

  // --- Files ---

  @override
  Future<Result<List<int>, Failure>> downloadFile(String path) =>
      _guard(() async {
        final r = await _dio.get<List<int>>(
          path,
          options: Options(responseType: ResponseType.bytes),
        );
        return r.data ?? const <int>[];
      });

  @override
  void dispose() {
    _onchainTimer?.cancel();
    _onchainSub?.cancel();
    _onchainChannel?.sink.close();
    _onchainStatusCtrl?.close();
    _onchainMsgCtrl?.close();
    _sessionExpiredCtrl.close();
  }
}

// ===== 7. MockBackendGateway =====

/// Deterministic demo data for UI tests and offline demos.
/// Selected with `--dart-define=USE_MOCK=true`.
class MockBackendGateway implements BackendGateway {
  MockBackendGateway();

  TokenPair? _tokens;
  void Function(TokenPair?)? _tokenListener;

  static const TokenPair _demoTokens = TokenPair(
    accessToken: 'mock-access-token',
    refreshToken: 'mock-refresh-token',
  );

  static final UserPublic _demoUser = UserPublic(
    id: 'user-demo',
    email: 'researcher@quantachain.local',
    fullName: 'Demo Researcher',
    role: 'user',
    isVerified: true,
    mfaEnabled: false,
    createdAt: DateTime.utc(2026, 1, 5),
    lastLoginAt: DateTime.utc(2026, 12, 12, 8),
  );

  UserPublic _user = _demoUser;
  final List<NotificationOut> _notifications = [
    NotificationOut(
      id: 'notif-1',
      type: 'whale',
      title: 'Whale inflow detected',
      body: '1,250 BTC moved to an exchange wallet.',
      severity: 'info',
      data: const {'symbol': 'BTC'},
      createdAt: DateTime.now().toUtc().subtract(const Duration(minutes: 12)),
    ),
    NotificationOut(
      id: 'notif-2',
      type: 'critical_risk',
      title: 'Critical contract risk',
      body: 'DEMO contract flagged critical: hidden mint function.',
      severity: 'critical',
      data: const {'symbol': 'DEMO'},
      createdAt: DateTime.now().toUtc().subtract(const Duration(hours: 1)),
    ),
    NotificationOut(
      id: 'notif-3',
      type: 'order',
      title: 'Paper order filled',
      body: 'BUY 0.05 BTC @ 47,204.10 filled.',
      severity: 'info',
      data: const {'symbol': 'BTC'},
      readAt: DateTime.now().toUtc().subtract(const Duration(minutes: 30)),
      createdAt: DateTime.now().toUtc().subtract(const Duration(hours: 2)),
    ),
  ];

  final List<OrderOut> _orders = [];
  final List<FillOut> _fills = [];
  final List<ChatSessionOut> _sessions = [];
  final List<ChatMessageOut> _messages = [];
  final List<WatchedPairOut> _watchedPairs = [
    WatchedPairOut(
      id: 'pair-1',
      chain: 'eth',
      pairAddress: '0x1111111111111111111111111111111111111111',
      baseSymbol: 'ETH',
      quoteSymbol: 'USDT',
      dex: 'uniswap',
      active: true,
      lastLiquidityUsd: Decimal.parse('2450000'),
      createdAt: DateTime.utc(2026, 11, 1),
    ),
  ];
  int _orderSeq = 1000;

  final List<AdminJobOut> _adminJobs = [
    const AdminJobOut(
      name: 'market_ingestion',
      module: 'market',
      description: 'Fetch market ticks',
      intervalSeconds: 60,
      enabled: true,
      paused: false,
      running: false,
      runCount: 320,
      errorCount: 2,
    ),
    const AdminJobOut(
      name: 'whale_detector',
      module: 'onchain',
      description: 'Detect large transfers',
      intervalSeconds: 30,
      enabled: true,
      paused: false,
      running: false,
      runCount: 890,
      errorCount: 0,
    ),
    const AdminJobOut(
      name: 'fraud_monitor',
      module: 'fraud',
      description: 'Watch DEX pairs',
      intervalSeconds: 120,
      enabled: true,
      paused: false,
      running: false,
      runCount: 140,
      errorCount: 1,
    ),
  ];

  final List<ModelControlOut> _adminModels = [
    const ModelControlOut(
      name: 'volatility_forecaster',
      module: 'prediction',
      description: 'GARCH/EWMA ensemble',
      paused: false,
      overrideActive: false,
      runs: 210,
    ),
    const ModelControlOut(
      name: 'sentiment_classifier',
      module: 'sentiment',
      description: 'Local sentiment model',
      paused: false,
      overrideActive: false,
      runs: 1840,
    ),
    const ModelControlOut(
      name: 'contract_scanner',
      module: 'fraud',
      description: 'Static Solidity analysis',
      paused: false,
      overrideActive: false,
      runs: 96,
    ),
  ];

  final List<AdminUserOut> _adminUsers = [
    AdminUserOut(
      id: 'admin-demo',
      email: 'admin@quantachain.app',
      fullName: 'Demo Administrator',
      role: 'admin',
      isActive: true,
      isVerified: true,
      mfaEnabled: true,
      apiKeys: 1,
      loginCount: 42,
      lastLoginAt: DateTime.now().toUtc(),
      createdAt: DateTime.utc(2025, 12, 1),
    ),
    AdminUserOut(
      id: 'user-demo',
      email: 'researcher@quantachain.local',
      fullName: 'Demo Researcher',
      role: 'user',
      isActive: true,
      isVerified: true,
      mfaEnabled: false,
      apiKeys: 0,
      loginCount: 18,
      lastLoginAt: DateTime.now().toUtc().subtract(const Duration(days: 1)),
      createdAt: DateTime.utc(2026, 1, 5),
    ),
  ];

  late final List<IngestionSourceOut> _ingestionSources = [
    IngestionSourceOut(
      name: 'coingecko',
      label: 'CoinGecko',
      kind: 'market',
      engine: 'http',
      description: 'Market prices',
      status: 'connected',
      enabled: true,
      lastEventAt: DateTime.now().toUtc(),
      eventsTotal: 12000,
      eventsPerMinute: Decimal.parse('18.4'),
      errorCount: 0,
      restarts: 0,
      stale: false,
    ),
    IngestionSourceOut(
      name: 'news_rss',
      label: 'News RSS',
      kind: 'news',
      engine: 'rss',
      description: 'Headline aggregation',
      status: 'connected',
      enabled: true,
      lastEventAt: DateTime.now().toUtc().subtract(const Duration(minutes: 2)),
      eventsTotal: 840,
      eventsPerMinute: Decimal.parse('3.1'),
      errorCount: 2,
      restarts: 1,
      stale: false,
    ),
    IngestionSourceOut(
      name: 'etherscan',
      label: 'Etherscan',
      kind: 'onchain',
      engine: 'http',
      description: 'Whale transfers',
      status: 'degraded',
      enabled: false,
      lastEventAt: DateTime.now().toUtc().subtract(const Duration(minutes: 40)),
      eventsTotal: 320,
      eventsPerMinute: Decimal.parse('0.4'),
      errorCount: 7,
      restarts: 3,
      stale: true,
    ),
  ];

  static final List<AssetRow> _assets = [
    AssetRow(
      symbol: 'BTC',
      name: 'Bitcoin',
      rank: 1,
      price: Decimal.parse('67432.80'),
      change24hPct: Decimal.parse('2.41'),
      change7dPct: Decimal.parse('5.10'),
      marketCap: Decimal.parse('1320000000000'),
      volume24h: Decimal.parse('28500000000'),
      high24h: Decimal.parse('68100.00'),
      low24h: Decimal.parse('65800.00'),
      priceUpdatedAt: DateTime.now().toUtc(),
      sentiment: const SentimentBadge(label: 'bullish', index: null),
    ),
    AssetRow(
      symbol: 'ETH',
      name: 'Ethereum',
      rank: 2,
      price: Decimal.parse('3521.42'),
      change24hPct: Decimal.parse('1.12'),
      marketCap: Decimal.parse('423000000000'),
      volume24h: Decimal.parse('14200000000'),
      high24h: Decimal.parse('3580.00'),
      low24h: Decimal.parse('3460.00'),
      priceUpdatedAt: DateTime.now().toUtc(),
      sentiment: const SentimentBadge(label: 'neutral'),
    ),
    AssetRow(
      symbol: 'SOL',
      name: 'Solana',
      rank: 3,
      price: Decimal.parse('168.24'),
      change24hPct: Decimal.parse('-0.62'),
      marketCap: Decimal.parse('79000000000'),
      volume24h: Decimal.parse('3900000000'),
      high24h: Decimal.parse('172.00'),
      low24h: Decimal.parse('164.00'),
      priceUpdatedAt: DateTime.now().toUtc(),
      sentiment: const SentimentBadge(label: 'bearish'),
    ),
    AssetRow(
      symbol: 'LINK',
      name: 'Chainlink',
      rank: 4,
      price: Decimal.parse('18.72'),
      change24hPct: Decimal.parse('0.84'),
      marketCap: Decimal.parse('11000000000'),
      volume24h: Decimal.parse('620000000'),
      priceUpdatedAt: DateTime.now().toUtc(),
    ),
    AssetRow(
      symbol: 'USDC',
      name: 'USD Coin',
      rank: 5,
      price: Decimal.parse('1.00'),
      change24hPct: Decimal.zero,
      marketCap: Decimal.parse('43000000000'),
      volume24h: Decimal.parse('5500000000'),
      priceUpdatedAt: DateTime.now().toUtc(),
    ),
    AssetRow(
      symbol: 'DEMO',
      name: 'Demo Token',
      rank: 6,
      price: Decimal.parse('0.0421'),
      change24hPct: Decimal.parse('-12.40'),
      marketCap: Decimal.parse('4200000'),
      volume24h: Decimal.parse('310000'),
      priceUpdatedAt: DateTime.now().toUtc(),
      sentiment: const SentimentBadge(label: 'bearish'),
    ),
  ];

  static List<CandleOut> _demoCandles(
    String symbol, {
    String interval = '1h',
    int count = 120,
  }) {
    final seed = symbol.codeUnits.fold<int>(0, (a, b) => a + b);
    final base = symbol == 'ETH'
        ? 3521.42
        : symbol == 'SOL'
        ? 168.24
        : symbol == 'DEMO'
        ? 0.0421
        : 67432.80;
    final stepMs = switch (interval) {
      '1m' => 60000,
      '5m' => 300000,
      '15m' => 900000,
      '4h' => 14400000,
      '1d' => 86400000,
      _ => 3600000,
    };
    final now = DateTime.now().toUtc();
    var price = base * 0.94;
    final out = <CandleOut>[];
    for (var i = count; i > 0; i--) {
      final wave = sin((i + seed) / 7) * base * 0.012;
      final drift = (count - i) / count * base * 0.06;
      final open = price;
      final close = base * 0.94 + drift + wave;
      final high = max(open, close) * 1.004;
      final low = min(open, close) * 0.996;
      out.add(
        CandleOut(
          t: now.subtract(Duration(milliseconds: stepMs * i)),
          o: _dec(open),
          h: _dec(high),
          l: _dec(low),
          c: _dec(close),
          v: _dec(120 + (seed % 80) + (i % 30)),
          qv: _dec((120 + (seed % 80)) * close),
          n: 40 + (i % 20),
          closed: i > 1,
        ),
      );
      price = close;
    }
    return out;
  }

  static MatrixOut _matrix() => MatrixOut(
    rows: _assets
        .take(5)
        .map(
          (a) => MatrixRow(
            symbol: a.symbol,
            pair: '${a.symbol}/USDT',
            price: a.price,
            updatedAt: DateTime.now().toUtc(),
            horizons: [
              for (final h in ['1h', '4h', '24h'])
                HorizonOut(
                  id: '${a.symbol}-$h',
                  horizon: h,
                  steps: 1,
                  price: a.price ?? Decimal.zero,
                  targetPrice:
                      (a.price ?? Decimal.zero) * Decimal.parse('1.012'),
                  lower: (a.price ?? Decimal.zero) * Decimal.parse('0.99'),
                  upper: (a.price ?? Decimal.zero) * Decimal.parse('1.03'),
                  changePct: Decimal.parse('1.2'),
                  direction: 'up',
                  confidence: Decimal.parse('0.68'),
                  targetTime: DateTime.now().toUtc().add(
                    Duration(
                      hours: h == '1h'
                          ? 1
                          : h == '4h'
                          ? 4
                          : 24,
                    ),
                  ),
                  model: 'ensemble',
                  createdAt: DateTime.now().toUtc(),
                  evaluated: false,
                ),
            ],
          ),
        )
        .toList(),
    horizons: const ['1h', '4h', '24h'],
    aggregateAccuracyPct: Decimal.parse('63.4'),
    generatedAt: DateTime.now().toUtc(),
  );

  static SymbolForecastOut _forecast(String symbol) {
    final asset = _assets.firstWhere(
      (a) => a.symbol == symbol.toUpperCase(),
      orElse: () => _assets.first,
    );
    final price = asset.price ?? Decimal.parse('100');
    final h24 = HorizonOut(
      id: '$symbol-24h',
      horizon: '24h',
      steps: 24,
      price: price,
      targetPrice: price * Decimal.parse('1.021'),
      lower: price * Decimal.parse('0.972'),
      upper: price * Decimal.parse('1.074'),
      changePct: Decimal.parse('2.1'),
      direction: 'up',
      confidence: Decimal.parse('0.71'),
      targetTime: DateTime.now().toUtc().add(const Duration(hours: 24)),
      model: 'ensemble',
      createdAt: DateTime.now().toUtc(),
      evaluated: false,
    );
    return SymbolForecastOut(
      symbol: asset.symbol,
      pair: '${asset.symbol}/USDT',
      price: price,
      horizons: [h24],
      path: List.generate(
        12,
        (i) => PathPoint(
          t: DateTime.now().toUtc().add(Duration(hours: i * 2)),
          point: (price * Decimal.fromInt(100 + i) / Decimal.fromInt(100))
              .toDecimal(scaleOnInfinitePrecision: 8),
          lower: (price * Decimal.fromInt(98 + i) / Decimal.fromInt(100))
              .toDecimal(scaleOnInfinitePrecision: 8),
          upper: (price * Decimal.fromInt(102 + i) / Decimal.fromInt(100))
              .toDecimal(scaleOnInfinitePrecision: 8),
        ),
      ),
      weights: {
        'technical': Decimal.parse('0.5'),
        'whale': Decimal.parse('0.3'),
        'sentiment': Decimal.parse('0.2'),
      },
      volatility: VolatilityOut(
        symbol: asset.symbol,
        realized24hPct: Decimal.parse('2.4'),
        realized7dPct: Decimal.parse('2.8'),
        ewmaPct: Decimal.parse('2.6'),
        garchPct: Decimal.parse('2.5'),
        forecast24hAnnualisedPct: Decimal.parse('48.2'),
        forecast24hHorizonPct: Decimal.parse('2.53'),
        regime: 'normal',
        observations: 180,
        createdAt: DateTime.now().toUtc(),
      ),
      signals: [
        SignalOut(
          id: 'sig-1',
          symbol: asset.symbol,
          horizon: '24h',
          action: 'buy',
          direction: 'up',
          strength: Decimal.parse('0.62'),
          confidence: Decimal.parse('0.71'),
          entryPrice: price,
          targetPrice: price * Decimal.parse('1.02'),
          stopLoss: price * Decimal.parse('0.98'),
          expectedMovePct: Decimal.parse('2.0'),
          sigmaPct: Decimal.parse('1.4'),
          rationale: 'Momentum and positive sentiment alignment.',
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 24)),
          active: true,
          createdAt: DateTime.now().toUtc(),
        ),
      ],
      model: const ModelInfo(
        forecaster: 'Statistical Ensemble',
        lstmAvailable: false,
        lstmEnabled: false,
        lstmTrained: false,
      ),
      accuracy: AccuracyOut(
        byHorizon: [
          AccuracyBucket(
            horizon: '24h',
            count: 42,
            hits: 27,
            directionalAccuracyPct: Decimal.parse('64.3'),
            mapePct: Decimal.parse('1.84'),
            avgConfidence: Decimal.parse('0.69'),
          ),
        ],
        windowDays: 30,
      ),
      generatedAt: DateTime.now().toUtc(),
    );
  }

  Future<Result<T, Failure>> _ok<T>(T value) async =>
      Success<T, Failure>(value);

  // Auth.

  @override
  TokenPair? get tokens => _tokens;

  @override
  void setTokens(TokenPair? tokens) {
    _tokens = tokens;
    _tokenListener?.call(tokens);
  }

  @override
  void setTokenListener(void Function(TokenPair? tokens)? listener) {
    _tokenListener = listener;
  }

  AuthResponse _authResponse() =>
      AuthResponse(mfaRequired: false, tokens: _demoTokens, user: _user);

  @override
  Future<Result<AuthResponse, Failure>> register({
    required String email,
    required String password,
    String? fullName,
  }) async {
    _user = UserPublic(
      id: 'user-demo',
      email: email,
      fullName: fullName ?? 'Demo Researcher',
      role: 'user',
      isVerified: true,
      createdAt: DateTime.utc(2026, 1, 5),
    );
    return _ok(_authResponse());
  }

  @override
  Future<Result<AuthResponse, Failure>> login({
    required String email,
    required String password,
  }) async {
    // Demo convenience: an "admin" email signs in with the admin role.
    _user = email.toLowerCase().contains('admin')
        ? UserPublic(
            id: 'admin-demo',
            email: email,
            fullName: 'Demo Administrator',
            role: 'admin',
            isVerified: true,
            createdAt: DateTime.utc(2026, 1, 5),
          )
        : _demoUser;
    return _ok(_authResponse());
  }

  @override
  Future<Result<AuthResponse, Failure>> verifyMfa({
    required String mfaToken,
    required String code,
  }) async => _ok(_authResponse());

  @override
  Future<Result<OAuthStartResponse, Failure>> oauthStart(
    String provider,
  ) async => _ok(
    OAuthStartResponse(
      provider: provider,
      authorizationUrl: 'https://example.com/oauth/$provider?state=mock-state',
      state: 'mock-state',
    ),
  );

  @override
  Future<Result<AuthResponse, Failure>> oauthCallback({
    required String provider,
    required String code,
    required String state,
  }) async => _ok(_authResponse());

  @override
  Future<Result<TokenPair, Failure>> refreshToken() async => _ok(_demoTokens);

  @override
  Future<Result<void, Failure>> logout({bool allDevices = false}) async {
    setTokens(null);
    return _ok(null);
  }

  @override
  Future<Result<String, Failure>> forgotPassword(String email) async => _ok(
    'If the account exists, a single-use recovery token has been issued.',
  );

  @override
  Future<Result<void, Failure>> resetPassword({
    required String token,
    required String newPassword,
  }) async => _ok(null);

  @override
  Future<Result<void, Failure>> changePassword({
    String? currentPassword,
    required String newPassword,
  }) async => _ok(null);

  @override
  Future<Result<UserPublic, Failure>> getMe() async => _ok(_user);

  @override
  Future<Result<UserPublic, Failure>> updateMe({
    String? fullName,
    UserPreferences? preferences,
  }) async {
    _user = UserPublic(
      id: _user.id,
      email: _user.email,
      fullName: fullName ?? _user.fullName,
      role: _user.role,
      isVerified: _user.isVerified,
      mfaEnabled: _user.mfaEnabled,
      preferences: preferences ?? _user.preferences,
      createdAt: _user.createdAt,
    );
    return _ok(_user);
  }

  @override
  Future<Result<void, Failure>> deleteAccount() async => _ok(null);

  @override
  Future<Result<MfaSetupResponse, Failure>> setupMfa() async => _ok(
    const MfaSetupResponse(
      secret: 'JBSWY3DPEHPK3PXP',
      otpauthUri:
          'otpauth://totp/QuantaChain:demo?secret=JBSWY3DPEHPK3PXP&issuer=QuantaChain',
      issuer: 'QuantaChain',
    ),
  );

  @override
  Future<Result<RecoveryCodesResponse, Failure>> enableMfa(String code) async =>
      _ok(
        const RecoveryCodesResponse(
          recoveryCodes: ['AAAA-BBBB', 'CCCC-DDDD', 'EEEE-FFFF'],
          message: 'MFA enabled.',
        ),
      );

  @override
  Future<Result<void, Failure>> disableMfa({
    String? code,
    String? password,
  }) async => _ok(null);

  @override
  Future<Result<RecoveryCodesResponse, Failure>> regenerateRecoveryCodes(
    String code,
  ) async => _ok(
    const RecoveryCodesResponse(
      recoveryCodes: ['GGGG-HHHH', 'IIII-JJJJ'],
      message: 'Recovery codes regenerated.',
    ),
  );

  @override
  Future<Result<List<SessionPublic>, Failure>> getSessions() async => _ok([
    SessionPublic(
      id: 'sess-1',
      createdAt: DateTime.now().toUtc().subtract(const Duration(days: 1)),
      expiresAt: DateTime.now().toUtc().add(const Duration(days: 6)),
      userAgent: 'QuantaChain Flutter/Android',
      ip: '127.0.0.1',
      current: true,
    ),
  ]);

  @override
  Future<Result<void, Failure>> revokeSession(String id) async => _ok(null);

  @override
  Future<Result<List<ApiKeyPublic>, Failure>> getApiKeys() async => _ok([
    ApiKeyPublic(
      id: 'key-1',
      name: 'research-script',
      prefix: 'qc_live',
      scopes: const ['read'],
      createdAt: DateTime.utc(2026, 10, 1),
    ),
  ]);

  @override
  Future<Result<ApiKeyPublic, Failure>> createApiKey(
    String name, {
    List<String> scopes = const ['read'],
  }) async => _ok(
    ApiKeyPublic(
      id: 'key-new',
      name: name,
      prefix: 'qc_live',
      scopes: scopes,
      createdAt: DateTime.now().toUtc(),
      key: 'qc_live_mock_secret_shown_once',
    ),
  );

  @override
  Future<Result<void, Failure>> revokeApiKey(String id) async => _ok(null);

  @override
  Future<Result<Page<AuditLogPublic>, Failure>> getAudit({
    int limit = 20,
    int offset = 0,
  }) async => _ok(
    Page.fromList([
      AuditLogPublic(
        id: 'audit-1',
        action: 'auth.login',
        resource: 'session',
        outcome: 'success',
        ip: '127.0.0.1',
        createdAt: DateTime.now().toUtc().subtract(const Duration(hours: 3)),
      ),
    ]),
  );

  // Market.

  @override
  Future<Result<MarketOverview, Failure>> getMarketOverview({
    int limit = 10,
  }) async => _ok(
    MarketOverview(
      pulse: MarketPulse(
        fearGreedValue: Decimal.parse('62'),
        fearGreedLabel: 'Greed',
        totalMarketCapUsd: Decimal.parse('2350000000000'),
        totalVolume24hUsd: Decimal.parse('98000000000'),
        btcDominancePct: Decimal.parse('54.2'),
        ethDominancePct: Decimal.parse('18.1'),
        marketCapChange24hPct: Decimal.parse('1.8'),
        activeCryptocurrencies: 12840,
        updatedAt: DateTime.now().toUtc(),
      ),
      assets: _assets.take(limit).toList(),
      globalSentiment: const SentimentBadge(label: 'bullish', score: null),
      ingestionActive: true,
      generatedAt: DateTime.now().toUtc(),
    ),
  );

  @override
  Future<Result<List<AssetRow>, Failure>> getMarketAssets({
    String tab = 'hot',
    int limit = 50,
  }) async {
    final rows = [..._assets];
    if (tab == 'gainers') {
      rows.sort(
        (a, b) => (b.change24hPct ?? Decimal.zero).compareTo(
          a.change24hPct ?? Decimal.zero,
        ),
      );
    } else if (tab == 'losers') {
      rows.sort(
        (a, b) => (a.change24hPct ?? Decimal.zero).compareTo(
          b.change24hPct ?? Decimal.zero,
        ),
      );
    } else if (tab == 'volume') {
      rows.sort(
        (a, b) => (b.volume24h ?? Decimal.zero).compareTo(
          a.volume24h ?? Decimal.zero,
        ),
      );
    }
    return _ok(rows.take(limit).toList());
  }

  @override
  Future<Result<AssetRow, Failure>> getMarketAsset(String symbol) async {
    final upper = symbol.toUpperCase();
    final match = _assets.where((a) => a.symbol == upper).toList();
    return _ok(match.isEmpty ? _assets.first : match.first);
  }

  @override
  Future<Result<List<CandleOut>, Failure>> getMarketCandles(
    String symbol, {
    String interval = '1h',
    int limit = 120,
  }) async => _ok(_demoCandles(symbol, interval: interval, count: limit));

  @override
  Future<Result<TechnicalIndicatorsOut, Failure>> getMarketIndicators(
    String symbol, {
    String interval = '1h',
  }) async => _ok(
    TechnicalIndicatorsOut(
      symbol: symbol.toUpperCase(),
      interval: interval,
      candleCount: 120,
      indicators: IndicatorValues(
        close: Decimal.parse('67432.8'),
        sma20: Decimal.parse('66900.1'),
        sma50: Decimal.parse('65840.2'),
        sma200: Decimal.parse('61200.7'),
        ema12: Decimal.parse('67120.3'),
        ema26: Decimal.parse('66510.9'),
        ema50: Decimal.parse('65420.5'),
        rsi14: Decimal.parse('58.4'),
        macdLine: Decimal.parse('186.4'),
        macdSignal: Decimal.parse('142.1'),
        macdHist: Decimal.parse('44.3'),
        bollingerUpper: Decimal.parse('68800.2'),
        bollingerMiddle: Decimal.parse('66900.1'),
        bollingerLower: Decimal.parse('65000.0'),
        atr14: Decimal.parse('820.4'),
        volatility24hPct: Decimal.parse('2.14'),
      ),
      signalSummary: 'bullish',
      reasons: const [
        'Price above SMA(50) and EMA(26).',
        'RSI(14) neutral at 58.4.',
      ],
      asOf: DateTime.now().toUtc(),
    ),
  );

  @override
  Future<Result<MarketDepthOut, Failure>> getMarketDepth(
    String symbol, {
    int limit = 20,
  }) async => _ok(
    MarketDepthOut.fromLevels(
      symbol: symbol,
      bids: [
        ['67430.00', '0.42'],
        ['67400.00', '0.65'],
        ['67350.00', '1.10'],
      ],
      asks: [
        ['67440.00', '0.38'],
        ['67470.00', '0.59'],
        ['67520.00', '0.98'],
      ],
      source: 'Mock',
    ),
  );

  @override
  Future<Result<Page<NewsOut>, Failure>> getMarketNews({
    String? symbol,
    int limit = 20,
    int offset = 0,
  }) async => _ok(
    Page.fromList([
      NewsOut(
        id: 'news-1',
        title: 'Bitcoin ETF inflows hit a weekly record',
        url: 'https://example.com/news/1',
        summary: 'Spot ETF inflows rose for a fifth day.',
        sourceName: 'CoinDesk',
        publishedAt: DateTime.now().toUtc().subtract(const Duration(hours: 1)),
        origin: 'rss',
        symbols: const ['BTC'],
        analysis: NewsAnalysis(
          status: 'done',
          sentimentScore: Decimal.parse('0.42'),
          sentimentLabel: 'positive',
          confidence: Decimal.parse('0.78'),
          analyzedAt: DateTime.now().toUtc(),
        ),
      ),
      NewsOut(
        id: 'news-2',
        title: 'Ethereum developer call confirms next upgrade scope',
        url: 'https://example.com/news/2',
        summary: 'Core devs agreed on the next hard-fork contents.',
        sourceName: 'The Block',
        publishedAt: DateTime.now().toUtc().subtract(const Duration(hours: 3)),
        origin: 'rss',
        symbols: const ['ETH'],
        analysis: NewsAnalysis(
          status: 'done',
          sentimentScore: Decimal.parse('-0.12'),
          sentimentLabel: 'negative',
          confidence: Decimal.parse('0.61'),
          analyzedAt: DateTime.now().toUtc(),
        ),
      ),
    ]).withWindow(limit, offset),
  );

  @override
  Future<Result<Page<SocialOut>, Failure>> getMarketSocial({
    String? symbol,
    int limit = 15,
    int offset = 0,
  }) async => _ok(
    Page.fromList([
      SocialOut(
        id: 'social-1',
        platform: 'reddit',
        title: 'BTC looks strong above the range',
        text: 'Volume expansion on the 4h chart.',
        url: 'https://example.com/social/1',
        community: 'r/CryptoCurrency',
        postedAt: DateTime.now().toUtc().subtract(const Duration(hours: 2)),
        score: 214,
        comments: 38,
        symbols: const ['BTC'],
        analysis: const NewsAnalysis(status: 'done'),
      ),
    ]).withWindow(limit, offset),
  );

  // Binance.

  @override
  Future<List<CandleOut>> fetchBinanceKlines(
    String symbol,
    String interval, {
    int limit = 200,
  }) async => _demoCandles(symbol, interval: interval, count: limit);

  @override
  Future<MarketDepthOut> fetchBinanceDepth(
    String symbol, {
    int limit = 20,
  }) async => MarketDepthOut.fromLevels(
    symbol: symbol,
    bids: [
      ['67430.00', '0.42'],
      ['67400.00', '0.65'],
    ],
    asks: [
      ['67440.00', '0.38'],
      ['67470.00', '0.59'],
    ],
    source: 'Mock',
  );

  @override
  Future<List<BinanceTrade>> fetchBinanceRecentTrades(
    String symbol, {
    int limit = 20,
  }) async => List.generate(
    limit,
    (i) => BinanceTrade(
      id: i,
      price: Decimal.parse('67432.80'),
      qty: Decimal.parse('0.012'),
      quoteQty: Decimal.parse('809.19'),
      time: DateTime.now().toUtc().subtract(Duration(seconds: i * 5)),
      isSell: i.isOdd,
    ),
  );

  @override
  Future<Map<String, BinanceLiveTicker>> fetchBinanceTickers24h(
    List<String> symbols,
  ) async {
    final out = <String, BinanceLiveTicker>{};
    for (final row in _assets) {
      if (symbols.isNotEmpty &&
          !symbols
              .map(BinanceMarketData.baseSymbolFromPair)
              .contains(row.symbol)) {
        continue;
      }
      out[row.symbol] = BinanceLiveTicker(
        symbol: row.symbol,
        pair: '${row.symbol}USDT',
        price: row.price ?? Decimal.zero,
        change24hPct: row.change24hPct ?? Decimal.zero,
        high24h: row.high24h ?? Decimal.zero,
        low24h: row.low24h ?? Decimal.zero,
        volume24h: row.volume24h ?? Decimal.zero,
        updatedAt: DateTime.now().toUtc(),
      );
    }
    return out;
  }

  @override
  Stream<Map<String, BinanceLiveTicker>> binanceTickerStream(
    List<String> symbols,
  ) async* {
    yield await fetchBinanceTickers24h(symbols);
  }

  @override
  Stream<CandleOut> binanceKlineStream(String symbol, String interval) =>
      const Stream.empty();

  @override
  Stream<MarketDepthOut> binanceDepthStream(String symbol, {int levels = 20}) =>
      const Stream.empty();

  @override
  Stream<List<BinanceTrade>> binanceTradeStream(
    String symbol, {
    int maxTrades = 20,
  }) => const Stream.empty();

  // On-chain.

  @override
  Future<Result<Page<WhaleTransferOut>, Failure>> getOnchainTransfers({
    String? symbol,
    int? minUsd,
    int limit = 25,
    int offset = 0,
  }) async => _ok(
    Page.fromList([
      WhaleTransferOut(
        id: 'tx-1',
        txHash:
            '0xabc123abc123abc123abc123abc123abc123abc123abc123abc123abc123abcd',
        chain: 'ethereum',
        blockTime: DateTime.now().toUtc().subtract(const Duration(minutes: 20)),
        symbol: 'BTC',
        amount: Decimal.parse('1250'),
        amountUsd: Decimal.parse('84290000'),
        fromAddress: '0x1111111111111111111111111111111111111111',
        toAddress: '0x2222222222222222222222222222222222222222',
        fromLabel: 'Unknown identity',
        toLabel: 'Binance Hot Wallet',
        flow: 'exchange_inflow',
        riskLevel: 'medium',
        confirmationStatus: 'confirmed',
        createdAt: DateTime.now().toUtc(),
      ),
    ]).withWindow(limit, offset),
  );

  @override
  Future<Result<List<WhaleTransferOut>, Failure>> getTransferByHash(
    String txHash,
  ) async => _ok(const []);

  @override
  Future<Result<WalletProfileOut, Failure>> getWalletProfile(
    String address,
  ) async => _ok(
    WalletProfileOut(
      id: address,
      address: address,
      chain: 'ethereum',
      label: 'Smart Money 1',
      entityType: 'smart_money',
      balanceUsd: Decimal.parse('1240000'),
      smartMoneyScore: Decimal.parse('82'),
      winRate: Decimal.parse('64'),
      totalProfitUsd: Decimal.parse('420000'),
      totalVolumeUsd: Decimal.parse('8900000'),
      transactionCount: 312,
      tags: const ['whale', 'defi'],
      isTracked: true,
      isExchange: false,
    ),
  );

  @override
  Future<Result<ClusterGraphOut, Failure>> getWalletGraph(
    String address,
  ) async => _ok(
    ClusterGraphOut(
      nodes: [
        WalletGraphNode(id: address, label: 'Center'),
        const WalletGraphNode(id: '0xpeer1', label: 'Peer A'),
        const WalletGraphNode(id: '0xpeer2', label: 'Peer B'),
      ],
      edges: [
        WalletGraphEdge(
          source: address,
          target: '0xpeer1',
          amountUsd: Decimal.parse('120000'),
          symbol: 'ETH',
        ),
        WalletGraphEdge(
          source: address,
          target: '0xpeer2',
          amountUsd: Decimal.parse('45000'),
          symbol: 'USDT',
        ),
      ],
      centerAddress: address,
      totalVolumeUsd: Decimal.parse('165000'),
    ),
  );

  @override
  Future<Result<List<WalletProfileOut>, Failure>> getClusters({
    int limit = 20,
  }) async => _ok(
    List.generate(
      min(limit, 5),
      (i) => WalletProfileOut(
        id: 'cluster-$i',
        address: '0x${(i + 1).toString().padLeft(40, '0')}',
        chain: 'ethereum',
        label: [
          'Whale Alpha',
          'Smart Money',
          'Exchange Cold',
          'DeFi Fund',
          'MEV Bot',
        ][i % 5],
        entityType: ['whale', 'smart_money', 'exchange', 'fund', 'bot'][i % 5],
        smartMoneyScore: Decimal.fromInt(90 - i * 7),
        transactionCount: 120 + i * 31,
        isTracked: true,
        isExchange: i == 2,
      ),
    ),
  );

  @override
  Future<Result<NetflowOut, Failure>> getNetflow(String symbol) async => _ok(
    NetflowOut(
      symbol: symbol.toUpperCase(),
      windowHours: 24,
      inflowUsd: Decimal.parse('12400000'),
      outflowUsd: Decimal.parse('9800000'),
      netflowUsd: Decimal.parse('2600000'),
      trend: 'inflow',
      updatedAt: DateTime.now().toUtc(),
    ),
  );

  @override
  Stream<WsStatus> get onchainStatusStream =>
      Stream.value(WsStatus.disconnected);

  @override
  Stream<Map<String, dynamic>> get onchainStream => const Stream.empty();

  // Sentiment.

  @override
  Future<Result<SentimentOverviewOut, Failure>> getSentimentOverview() async =>
      _ok(
        SentimentOverviewOut(
          vibeIndex: Decimal.parse('64'),
          score: Decimal.parse('0.28'),
          label: 'Greed',
          fearGreedIndex: Decimal.parse('62'),
          fearGreedLabel: 'Greed',
          change24h: Decimal.parse('0.05'),
          sampleSize: 1840,
          assetSentiment: {
            'BTC': Decimal.parse('0.41'),
            'ETH': Decimal.parse('0.22'),
          },
          topBullish: const ['BTC', 'ETH', 'SOL'],
          topBearish: const ['DOGE', 'DEMO'],
          updatedAt: DateTime.now().toUtc(),
        ),
      );

  @override
  Future<Result<List<SentimentSnapshotOut>, Failure>> getSentimentHistory({
    String? symbol,
    int limit = 72,
  }) async => _ok(
    List.generate(
      limit,
      (i) => SentimentSnapshotOut(
        ts: DateTime.now().toUtc().subtract(Duration(hours: limit - i)),
        scope: 'market',
        symbol: symbol,
        score: Decimal.parse('0.2'),
        index: Decimal.fromInt(50 + (sin(i / 3) * 12).round()),
        label: 'neutral',
        sampleSize: 100 + i,
      ),
    ),
  );

  @override
  Future<Result<GeoHeatmapOut, Failure>> getSentimentHeatmap() async => _ok(
    GeoHeatmapOut(
      sectors: [
        SectorHeatmapItem(
          sector: 'DeFi',
          averageSentiment: Decimal.parse('0.32'),
          eventCount: 12,
          status: 'bullish',
        ),
        SectorHeatmapItem(
          sector: 'Layer 1',
          averageSentiment: Decimal.parse('0.18'),
          eventCount: 9,
          status: 'neutral',
        ),
        SectorHeatmapItem(
          sector: 'Gaming',
          averageSentiment: Decimal.parse('-0.21'),
          eventCount: 5,
          status: 'bearish',
        ),
      ],
      regions: {'US': Decimal.parse('0.2'), 'EU': Decimal.parse('0.1')},
      totalEvents: 26,
      updatedAt: DateTime.now().toUtc(),
    ),
  );

  @override
  Future<Result<Page<GeoEventOut>, Failure>> getSentimentEvents({
    int limit = 20,
    int offset = 0,
  }) async => _ok(
    Page.fromList([
      GeoEventOut(
        id: 'geo-1',
        title: 'Stablecoin regulation framework advances',
        category: 'regulation',
        impactedSectors: const ['DeFi', 'Layer 1'],
        sentimentScore: Decimal.parse('0.31'),
        sentimentLabel: 'positive',
        summary: 'A clearer regulatory framework reduces uncertainty.',
        regions: const ['US'],
        region: 'US',
        publishedAt: DateTime.now().toUtc().subtract(const Duration(hours: 5)),
      ),
    ]).withWindow(limit, offset),
  );

  @override
  Future<Result<CorrelationOut, Failure>> getSentimentCorrelation(
    String symbol,
  ) async => _ok(
    CorrelationOut(
      symbol: symbol,
      windowDays: 30,
      correlation: Decimal.parse('0.42'),
      sampleCount: 720,
      interpretation: 'Moderate positive association.',
      computedAt: DateTime.now().toUtc(),
    ),
  );

  @override
  Future<Result<TextAnalyzeOut, Failure>> analyzeText(
    String text, {
    String? symbol,
  }) async => _ok(
    TextAnalyzeOut(
      sentimentScore: Decimal.parse('0.35'),
      sentimentLabel: 'positive',
      confidence: Decimal.parse('0.72'),
      topics: const ['markets'],
      isGeopolitical: false,
      summary: 'Constructive tone.',
      model: 'local-sentiment',
    ),
  );

  // Predictions.

  @override
  Future<Result<MatrixOut, Failure>> getPredictionMatrix() async =>
      _ok(_matrix());

  @override
  Future<Result<SymbolForecastOut, Failure>> getPrediction(
    String symbol,
  ) async => _ok(_forecast(symbol));

  @override
  Future<Result<List<HorizonOut>, Failure>> getPredictionHistory(
    String symbol, {
    String horizon = '24h',
  }) async => _ok(
    _forecast(symbol).horizons
        .map(
          (h) => HorizonOut(
            id: '${h.id}-past',
            horizon: h.horizon,
            steps: h.steps,
            price: h.price,
            targetPrice: h.targetPrice,
            lower: h.lower,
            upper: h.upper,
            changePct: h.changePct,
            direction: h.direction,
            confidence: h.confidence,
            targetTime: DateTime.now().toUtc().subtract(
              const Duration(hours: 6),
            ),
            model: h.model,
            createdAt: DateTime.now().toUtc().subtract(
              const Duration(hours: 30),
            ),
            evaluated: true,
            realizedPrice: h.targetPrice,
            absErrorPct: Decimal.parse('0.8'),
            directionHit: true,
          ),
        )
        .toList(),
  );

  @override
  Future<Result<VolatilityOut, Failure>> getVolatility(String symbol) async =>
      _ok(_forecast(symbol).volatility!);

  @override
  Future<Result<List<SignalOut>, Failure>> getSignals({
    String? symbol,
    int limit = 50,
  }) async => _ok(_forecast(symbol ?? 'BTC').signals);

  @override
  Future<Result<AccuracyOut, Failure>> getPredictionAccuracy({
    String? symbol,
  }) async => _ok(_forecast(symbol ?? 'BTC').accuracy);

  @override
  Future<Result<Page<ReportOut>, Failure>> getPredictionReports({
    int limit = 20,
    int offset = 0,
  }) async => _ok(
    Page.fromList([
      ReportOut(
        id: 'rep-1',
        type: 'token_analysis',
        title: 'BTC token analysis',
        symbol: 'BTC',
        status: 'completed',
        format: 'pdf',
        sizeBytes: 182000,
        createdAt: DateTime.now().toUtc().subtract(const Duration(hours: 4)),
        downloadUrl: '/api/v1/predictions/reports/rep-1.pdf',
      ),
    ]),
  );

  @override
  Future<Result<ReportOut, Failure>> generatePredictionReport(
    String symbol,
  ) async => _ok(
    ReportOut(
      id: 'rep-2',
      type: 'token_analysis',
      title: '$symbol token analysis',
      symbol: symbol,
      status: 'completed',
      format: 'pdf',
      sizeBytes: 175000,
      createdAt: DateTime.now().toUtc(),
      downloadUrl: '/api/v1/predictions/reports/rep-2.pdf',
    ),
  );

  @override
  Future<Result<WeightsOut, Failure>> getPredictionWeights() async => _ok(
    WeightsOut(
      technical: Decimal.parse('0.5'),
      whale: Decimal.parse('0.3'),
      sentiment: Decimal.parse('0.2'),
    ),
  );

  // Fraud.

  @override
  Future<Result<FraudStatsOut, Failure>> getFraudStats() async => _ok(
    FraudStatsOut(
      totalScans: 48,
      recentScans24h: 6,
      alertsBySeverity: const {'high': 3, 'medium': 5},
      monitoredPairs: _watchedPairs.length,
      blacklistedAddresses: 4,
      averageProjectScore: Decimal.parse('71.2'),
    ),
  );

  @override
  Future<Result<ProjectScoreOut, Failure>> getProjectScore(
    String chain,
    String address,
  ) async => _ok(
    ProjectScoreOut(
      id: 'score-1',
      chain: chain,
      address: address,
      symbol: 'DEMO',
      score: 62,
      label: 'fair',
      components: [
        ScoreComponent(
          name: 'Liquidity Depth',
          score: Decimal.parse('18'),
          max: Decimal.parse('25'),
          detail: 'Moderate liquidity.',
        ),
        ScoreComponent(
          name: 'Contract Safety',
          score: Decimal.parse('12'),
          max: Decimal.parse('25'),
          detail: 'Unscanned contract.',
        ),
      ],
      computedAt: DateTime.now().toUtc(),
    ),
  );

  @override
  Future<Result<Page<FraudAlertOut>, Failure>> getFraudAlerts({
    int limit = 25,
    int offset = 0,
  }) async => _ok(
    Page.fromList([
      FraudAlertOut(
        id: 'fraud-1',
        type: 'liquidity_drop',
        severity: 'high',
        chain: 'eth',
        symbol: 'DEMO',
        title: 'Liquidity removed from DEMO/USDT',
        body: 'Pool liquidity fell 63% within 10 minutes.',
        fingerprint: 'demo-fingerprint',
        riskScore: 82,
        createdAt: DateTime.now().toUtc().subtract(const Duration(hours: 2)),
      ),
      FraudAlertOut(
        id: 'fraud-2',
        type: 'honeypot',
        severity: 'critical',
        chain: 'eth',
        symbol: 'SCAM',
        title: 'Honeypot transfer restriction',
        body: 'Sell simulation reverts for all holders.',
        fingerprint: 'demo-fingerprint-2',
        riskScore: 95,
        acknowledgedAt: DateTime.now().toUtc().subtract(
          const Duration(hours: 1),
        ),
        acknowledgedBy: 'analyst',
        createdAt: DateTime.now().toUtc().subtract(const Duration(hours: 4)),
      ),
    ]).withWindow(limit, offset),
  );

  @override
  Future<Result<FraudAlertOut, Failure>> acknowledgeFraudAlert(
    String id, {
    String? note,
  }) async => _ok(
    FraudAlertOut(
      id: id,
      type: 'liquidity_drop',
      severity: 'high',
      chain: 'eth',
      title: 'Liquidity removed',
      body: 'Acknowledged.',
      fingerprint: 'demo-fingerprint',
      riskScore: 82,
      acknowledgedAt: DateTime.now().toUtc(),
      acknowledgedBy: 'you',
      createdAt: DateTime.now().toUtc().subtract(const Duration(hours: 2)),
    ),
  );

  @override
  Future<Result<List<WatchedPairOut>, Failure>> getWatchedPairs() async =>
      _ok(List.unmodifiable(_watchedPairs));

  @override
  Future<Result<WatchedPairOut, Failure>> addWatchedPair({
    required String chain,
    required String pairAddress,
    String? baseSymbol,
  }) async {
    final pair = WatchedPairOut(
      id: 'pair-${_watchedPairs.length + 1}',
      chain: chain,
      pairAddress: pairAddress,
      baseSymbol: baseSymbol,
      active: true,
      createdAt: DateTime.now().toUtc(),
    );
    _watchedPairs.add(pair);
    return _ok(pair);
  }

  @override
  Future<Result<void, Failure>> removeWatchedPair(String id) async {
    _watchedPairs.removeWhere((p) => p.id == id);
    return _ok(null);
  }

  @override
  Future<Result<List<BlacklistOut>, Failure>> getBlacklist() async => _ok([
    BlacklistOut(
      id: 'bl-1',
      address: '0x3333333333333333333333333333333333333333',
      chain: 'eth',
      riskScore: 92,
      reason: 'Confirmed drainer contract',
      status: 'blocked',
      source: 'manual',
      tags: const ['drainer'],
      createdAt: DateTime.utc(2026, 9, 1),
    ),
  ]);

  @override
  Future<Result<BlacklistOut?, Failure>> checkBlacklist(String address) async {
    if (address.toLowerCase().startsWith('0x3333')) {
      return _ok(
        BlacklistOut(
          id: 'bl-1',
          address: address,
          chain: 'eth',
          riskScore: 92,
          reason: 'Confirmed drainer contract',
          status: 'blocked',
          source: 'manual',
          createdAt: DateTime.utc(2026, 9, 1),
        ),
      );
    }
    return _ok(null);
  }

  @override
  Future<Result<ScanOut, Failure>> scanContract({
    required String chain,
    String? address,
    String? sourceCode,
    String? contractName,
  }) async => _ok(
    ScanOut(
      id: 'scan-1',
      userId: _user.id,
      chain: chain,
      address: address,
      contractName: contractName ?? 'DEMO',
      verified: address == null,
      isProxy: false,
      kind: 'token',
      findings: [
        const Finding(
          id: 'f-1',
          swc: 'SWC-105',
          title: 'Unprotected mint function',
          severity: 'critical',
          category: 'access_control',
          description: 'Anyone can mint new tokens.',
          recommendation: 'Restrict minting to an owner role.',
          lines: [42],
          function: 'mint',
        ),
      ],
      riskScore: 88,
      riskLabel: 'critical',
      durationMs: 1820,
      createdAt: DateTime.now().toUtc(),
    ),
  );

  // Research.

  @override
  Future<Result<ChartResponse, Failure>> getResearchCharts(
    String symbol, {
    String metrics = 'price,sentiment,whale_volume',
  }) async {
    final now = DateTime.now().toUtc();
    List<Map<String, dynamic>> seriesFor(String metric, int base) =>
        List.generate(
          12,
          (i) => {
            't': now.subtract(Duration(hours: 12 - i)).toIso8601String(),
            'v': base + i * 2,
          },
        );
    return _ok(
      ChartResponse(
        symbol: symbol,
        interval: '1h',
        range: '24h',
        from: now.subtract(const Duration(hours: 12)),
        to: now,
        series: {
          'price': seriesFor('price', 67000),
          'sentiment': seriesFor('sentiment', 40),
          'whale': seriesFor('whale', 120000),
        },
      ),
    );
  }

  @override
  Future<Result<LibraryOut, Failure>> getResearchLibrary() async => _ok(
    LibraryOut(
      sessions: List.unmodifiable(_sessions),
      savedReports: const [
        SavedReportOut(
          id: 'rep-1',
          title: 'BTC token analysis',
          symbol: 'BTC',
          status: 'completed',
          format: 'pdf',
        ),
      ],
      trendingTopics: const [
        TrendingTopicOut(name: 'BTC', count: 12),
        TrendingTopicOut(name: 'volatility', count: 8),
      ],
      latestInsight: (await getResearchInsights()).valueOrNull?.first,
      assistantMode: 'bounded',
    ),
  );

  @override
  Future<Result<List<InsightOut>, Failure>> getResearchInsights() async => _ok([
    InsightOut(
      id: 'ins-1',
      period: 'monthly',
      periodStart: DateTime.utc(2026, 11, 1),
      periodEnd: DateTime.utc(2026, 12, 1),
      title: 'November market recap',
      summary: 'Risk-on tone dominated, led by BTC and large-cap DeFi.',
      highlights: const [
        'BTC outperformed ETH by 4.2%.',
        'Whale netflow turned positive mid-month.',
      ],
      generatedBy: 'ai',
      inProgress: false,
      updatedAt: DateTime.utc(2026, 12, 1),
    ),
  ]);

  @override
  Future<Result<String, Failure>> exportResearch(
    String symbol,
    String format,
  ) async => _ok(
    format == 'json'
        ? jsonEncode({
            'symbol': symbol,
            'exported_at': DateTime.now().toUtc().toIso8601String(),
          })
        : 'ts,price,sentiment\n${DateTime.now().toUtc().toIso8601String()},67432.80,0.28\n',
  );

  @override
  Future<Result<List<ChatSessionOut>, Failure>> getChatSessions() async =>
      _ok(List.unmodifiable(_sessions));

  @override
  Future<Result<ChatSessionOut, Failure>> createChatSession({
    String? title,
  }) async {
    final session = ChatSessionOut(
      id: 'sess-${_sessions.length + 1}',
      title: title ?? 'New research session',
      model: 'quantachain-research',
      messageCount: 0,
      pinned: false,
      archived: false,
      createdAt: DateTime.now().toUtc(),
    );
    _sessions.add(session);
    return _ok(session);
  }

  @override
  Future<Result<SessionDetailOut, Failure>> getChatSession(String id) async {
    final session = _sessions.firstWhere(
      (s) => s.id == id,
      orElse: () => ChatSessionOut(
        id: id,
        title: 'Research session',
        model: 'quantachain-research',
        messageCount: 0,
        pinned: false,
        archived: false,
        createdAt: DateTime.now().toUtc(),
      ),
    );
    return _ok(
      SessionDetailOut(
        session: session,
        messages: _messages.where((m) => true).toList(),
      ),
    );
  }

  @override
  Future<Result<ChatReply, Failure>> sendChatMessage(
    String sessionId,
    String content,
  ) async => _chatReply(sessionId, content);

  @override
  Future<Result<void, Failure>> deleteChatSession(String id) async {
    _sessions.removeWhere((s) => s.id == id);
    return _ok(null);
  }

  @override
  Future<Result<ChatReply, Failure>> quickChat(String content) async =>
      _chatReply(null, content);

  Future<Result<ChatReply, Failure>> _chatReply(
    String? sessionId,
    String content,
  ) async {
    var session = sessionId == null
        ? null
        : _sessions.where((s) => s.id == sessionId).firstOrNull;
    session ??= ChatSessionOut(
      id: 'sess-${_sessions.length + 1}',
      title: content.length > 40 ? '${content.substring(0, 40)}…' : content,
      model: 'quantachain-research',
      messageCount: 0,
      pinned: false,
      archived: false,
      createdAt: DateTime.now().toUtc(),
    );
    if (!_sessions.any((s) => s.id == session!.id)) _sessions.add(session);
    final userMessage = ChatMessageOut(
      id: 'msg-u-${_messages.length + 1}',
      role: 'user',
      content: content,
      createdAt: DateTime.now().toUtc(),
    );
    final assistantMessage = ChatMessageOut(
      id: 'msg-a-${_messages.length + 2}',
      role: 'assistant',
      content:
          'Based on observed market data: BTC sentiment is constructive and '
          '24h volatility is moderate. This is analytical output, not advice.',
      model: 'quantachain-research',
      createdAt: DateTime.now().toUtc(),
    );
    _messages.addAll([userMessage, assistantMessage]);
    return _ok(
      ChatReply(
        session: session,
        userMessage: userMessage,
        assistantMessage: assistantMessage,
      ),
    );
  }

  // Trading.

  @override
  Future<Result<TradingCapabilities, Failure>> getTradingMode() async => _ok(
    TradingCapabilities(
      paper: true,
      liveEnabled: false,
      supportedExchanges: const ['paper'],
      defaultExchange: 'paper',
      quoteAsset: 'USDT',
      paperStartingBalance: Decimal.parse('100000'),
      paperFeeRate: Decimal.parse('0.001'),
      paperSlippageBps: 5,
      orderTypes: const ['market', 'limit', 'stop_loss'],
    ),
  );

  @override
  Future<Result<PortfolioOut, Failure>> getPortfolio({
    String mode = 'paper',
  }) async {
    final btcPrice = _assets.first.price!;
    final btcQty = Decimal.parse('0.2');
    final btcValue = btcQty * btcPrice;
    final cash = Decimal.parse('100000') - btcQty * Decimal.parse('45000');
    final unrealized = btcQty * (btcPrice - Decimal.parse('45000'));
    return _ok(
      PortfolioOut(
        mode: mode,
        quoteAsset: 'USDT',
        cash: cash,
        positionsValue: btcValue,
        equity: cash + btcValue,
        unrealizedPnl: unrealized,
        unrealizedPnlPct: Decimal.parse('5.7'),
        realizedPnl: Decimal.zero,
        feesPaid: Decimal.parse('2.5'),
        startingBalance: Decimal.parse('100000'),
        totalReturnPct: Decimal.parse('0.48'),
        dayChangePct: Decimal.parse('1.5'),
        equityHighWater: Decimal.parse('101000'),
        drawdownPct: Decimal.parse('1.0'),
        positions: [
          PortfolioPosition(
            symbol: 'BTC',
            quantity: btcQty,
            avgEntryPrice: Decimal.parse('45000'),
            currentPrice: btcPrice,
            marketValue: btcValue,
            unrealizedPnl: unrealized,
            unrealizedPnlPct: Decimal.parse('5.7'),
            realizedPnl: Decimal.zero,
            allocationPct: Decimal.parse('12.6'),
          ),
        ],
        allocation: [
          AllocationSlice(
            symbol: 'BTC',
            pct: Decimal.parse('12.6'),
            value: btcValue,
          ),
        ],
        updatedAt: DateTime.now().toUtc(),
      ),
    );
  }

  @override
  Future<Result<List<PortfolioHistoryPoint>, Failure>> getPortfolioHistory({
    String mode = 'paper',
  }) async => _ok(
    List.generate(
      30,
      (i) => PortfolioHistoryPoint(
        ts: DateTime.now().toUtc().subtract(Duration(days: 30 - i)),
        equity: Decimal.fromInt(100000 + (sin(i / 3) * 2400).round()),
        cash: Decimal.parse('91000'),
        positionsValue: Decimal.parse('9000'),
        unrealizedPnl: Decimal.parse('500'),
        realizedPnl: Decimal.zero,
      ),
    ),
  );

  @override
  Future<Result<Page<OrderOut>, Failure>> getOrders({
    int limit = 25,
    int offset = 0,
    String mode = 'paper',
  }) async => _ok(Page.fromList(List.unmodifiable(_orders)));

  @override
  Future<Result<Page<FillOut>, Failure>> getFills({
    int limit = 25,
    int offset = 0,
    String mode = 'paper',
  }) async => _ok(Page.fromList(List.unmodifiable(_fills)));

  @override
  Future<Result<OrderOut, Failure>> placeOrder(OrderCreateInput order) async {
    final id = 'ord-${_orderSeq++}';
    final status = order.type == 'market' ? 'filled' : 'open';
    final created = OrderOut(
      id: id,
      mode: order.mode,
      exchange: 'paper',
      symbol: order.symbol,
      pair: '${order.symbol}/USDT',
      side: order.side,
      type: order.type,
      quantity: order.quantity,
      price: order.price,
      stopPrice: order.stopPrice,
      status: status,
      filledQuantity: status == 'filled' ? order.quantity : Decimal.zero,
      remainingQuantity: status == 'filled' ? Decimal.zero : order.quantity,
      avgFillPrice: status == 'filled' ? order.price : null,
      fee: Decimal.parse('0.5'),
      feeAsset: 'USDT',
      clientOrderId: order.clientOrderId,
      createdAt: DateTime.now().toUtc(),
      filledAt: status == 'filled' ? DateTime.now().toUtc() : null,
    );
    _orders.insert(0, created);
    if (status == 'filled') {
      _fills.insert(
        0,
        FillOut(
          id: 'fill-${_fills.length + 1}',
          orderId: id,
          symbol: order.symbol,
          side: order.side,
          quantity: order.quantity,
          price: order.price ?? Decimal.zero,
          notional: order.quantity * (order.price ?? Decimal.zero),
          fee: Decimal.parse('0.5'),
          feeAsset: 'USDT',
          realizedPnl: Decimal.zero,
          createdAt: DateTime.now().toUtc(),
        ),
      );
    }
    return _ok(created);
  }

  @override
  Future<Result<OrderOut, Failure>> cancelOrder(String orderId) async {
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index < 0) throw const NotFoundFailure('Order not found.');
    final old = _orders[index];
    final cancelled = OrderOut(
      id: old.id,
      mode: old.mode,
      exchange: old.exchange,
      symbol: old.symbol,
      pair: old.pair,
      side: old.side,
      type: old.type,
      quantity: old.quantity,
      price: old.price,
      stopPrice: old.stopPrice,
      status: 'canceled',
      filledQuantity: old.filledQuantity,
      remainingQuantity: old.remainingQuantity,
      avgFillPrice: old.avgFillPrice,
      fee: old.fee,
      feeAsset: old.feeAsset,
      clientOrderId: old.clientOrderId,
      createdAt: old.createdAt,
    );
    _orders[index] = cancelled;
    return _ok(cancelled);
  }

  @override
  Future<Result<PaperResetOut, Failure>> resetPaperAccount() async {
    _orders.clear();
    _fills.clear();
    final portfolio = (await getPortfolio()).valueOrNull!;
    return _ok(
      PaperResetOut(
        canceledOrders: 0,
        closedPositions: 0,
        portfolio: portfolio,
      ),
    );
  }

  // Notifications.

  @override
  Future<Result<Page<NotificationOut>, Failure>> getNotifications({
    int limit = 25,
    int offset = 0,
    bool unreadOnly = false,
  }) async {
    final items = unreadOnly
        ? _notifications.where((n) => !n.isRead).toList()
        : _notifications;
    return _ok(Page.fromList(items).withWindow(limit, offset));
  }

  @override
  Future<Result<int, Failure>> getUnreadNotificationCount() async =>
      _ok(_notifications.where((n) => !n.isRead).length);

  @override
  Future<Result<NotificationOut, Failure>> markNotificationRead(
    String id,
  ) async {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index < 0) throw const NotFoundFailure('Notification not found.');
    final updated = _notifications[index].copyWith(
      readAt: DateTime.now().toUtc(),
    );
    _notifications[index] = updated;
    return _ok(updated);
  }

  @override
  Future<Result<int, Failure>> markAllNotificationsRead() async {
    final now = DateTime.now().toUtc();
    for (var i = 0; i < _notifications.length; i++) {
      if (!_notifications[i].isRead) {
        _notifications[i] = _notifications[i].copyWith(readAt: now);
      }
    }
    return _ok(0);
  }

  // Admin console.

  @override
  Future<Result<AdminOverviewOut, Failure>> getAdminOverview() async => _ok(
    AdminOverviewOut(
      sourcesConnected: _ingestionSources.where((s) => !s.stale).length,
      sourcesTotal: _ingestionSources.length,
      eventsPerMinute: Decimal.parse('32.5'),
      uptimePct24h: Decimal.parse('99.8'),
      registeredUsers: _adminUsers.length + 126,
      usersGrowth30dPct: Decimal.parse('8.2'),
      activeUsers24h: 24,
      openAlerts24h: _notifications.where((n) => !n.isRead).length,
      generatedAt: DateTime.now().toUtc(),
    ),
  );

  @override
  Future<Result<SystemMetricsOut, Failure>> getSystemMetrics() async => _ok(
    SystemMetricsOut(
      host: 'quantachain-host',
      pid: 1,
      cpuPercent: Decimal.parse('6.2'),
      cpuCount: 8,
      loadAvg: [Decimal.parse('0.8'), Decimal.parse('0.6')],
      memory: const {'percent': 55.4, 'used_mb': 103.8},
      disk: const {'percent': 41.0},
      process: const {'threads': 7},
      eventLoopLagMs: Decimal.parse('1.2'),
      python: '3.12',
      platform: 'linux',
      sampledAt: DateTime.now().toUtc(),
    ),
  );

  @override
  Future<Result<List<AdminMetricPoint>, Failure>> getMetricsHistory({
    String range = '24h',
    String interval = '5m',
  }) async {
    final now = DateTime.now().toUtc();
    return _ok(
      List.generate(
        24,
        (i) => AdminMetricPoint(
          ts: now.subtract(Duration(hours: 24 - i)),
          cpuPercent: Decimal.fromInt(10 + i % 15),
          memoryPercent: Decimal.fromInt(40 + i % 10),
          eventLoopLagMs: Decimal.parse('1.2'),
          latencyP95Ms: Decimal.parse('42.0'),
        ),
      ),
    );
  }

  @override
  Future<Result<List<AdminProviderOut>, Failure>> getProviders() async => _ok([
    AdminProviderOut(
      name: 'coingecko',
      calls: 1200,
      errors: 3,
      errorRate: Decimal.parse('0.0025'),
      avgLatencyMs: Decimal.parse('210'),
    ),
    AdminProviderOut(
      name: 'newsapi',
      calls: 340,
      errors: 1,
      errorRate: Decimal.parse('0.0029'),
      avgLatencyMs: Decimal.parse('480'),
    ),
  ]);

  @override
  Future<Result<List<AdminJobOut>, Failure>> getJobs() async =>
      _ok(List.unmodifiable(_adminJobs));

  @override
  Future<Result<AdminJobOut, Failure>> pauseJob(String name) async =>
      _updateJob(name, paused: true);

  @override
  Future<Result<AdminJobOut, Failure>> resumeJob(String name) async =>
      _updateJob(name, paused: false);

  @override
  Future<Result<AdminJobOut, Failure>> runJob(String name) async =>
      _updateJob(name, running: false, incrementRuns: true);

  Future<Result<AdminJobOut, Failure>> _updateJob(
    String name, {
    bool? paused,
    bool? running,
    bool incrementRuns = false,
  }) async {
    final index = _adminJobs.indexWhere((j) => j.name == name);
    if (index < 0) throw NotFoundFailure('Job $name not found.');
    final old = _adminJobs[index];
    final updated = old.copyWith(
      paused: paused,
      running: running,
      runCount: incrementRuns ? old.runCount + 1 : old.runCount,
    );
    _adminJobs[index] = updated;
    return _ok(updated);
  }

  @override
  Future<Result<List<ModelControlOut>, Failure>> getModels() async =>
      _ok(List.unmodifiable(_adminModels));

  @override
  Future<Result<ModelControlOut, Failure>> pauseModel(
    String name, {
    String reason = 'Admin pause',
  }) async => _updateModel(name, paused: true);

  @override
  Future<Result<ModelControlOut, Failure>> resumeModel(String name) async =>
      _updateModel(name, paused: false);

  @override
  Future<Result<ModelControlOut, Failure>> overrideModel(
    String name,
    Map<String, dynamic> override, {
    int? expiresInMinutes,
  }) async => _updateModel(name, overrideActive: true, override: override);

  @override
  Future<Result<ModelControlOut, Failure>> clearOverride(String name) async =>
      _updateModel(name, overrideActive: false, override: {});

  Future<Result<ModelControlOut, Failure>> _updateModel(
    String name, {
    bool? paused,
    bool? overrideActive,
    Map<String, dynamic>? override,
  }) async {
    final index = _adminModels.indexWhere((m) => m.name == name);
    if (index < 0) throw NotFoundFailure('Model $name not found.');
    final updated = _adminModels[index].copyWith(
      paused: paused,
      overrideActive: overrideActive,
      override: override,
    );
    _adminModels[index] = updated;
    return _ok(updated);
  }

  @override
  Future<Result<Page<AdminUserOut>, Failure>> getAdminUsers({
    int limit = 25,
    int offset = 0,
  }) async => _ok(Page.fromList(List.unmodifiable(_adminUsers)));

  @override
  Future<Result<AdminUserOut, Failure>> updateUser(
    String id, {
    String? role,
    bool? isActive,
  }) async {
    final index = _adminUsers.indexWhere((u) => u.id == id);
    if (index < 0) throw NotFoundFailure('User $id not found.');
    final updated = _adminUsers[index].copyWith(role: role, isActive: isActive);
    _adminUsers[index] = updated;
    return _ok(updated);
  }

  @override
  Future<Result<int, Failure>> revokeUserSessions(String id) async => _ok(2);

  @override
  Future<Result<AdminUserOut, Failure>> resetUserMfa(String id) async {
    final index = _adminUsers.indexWhere((u) => u.id == id);
    if (index < 0) throw NotFoundFailure('User $id not found.');
    final updated = _adminUsers[index].copyWith(mfaEnabled: false);
    _adminUsers[index] = updated;
    return _ok(updated);
  }

  @override
  Future<Result<Page<AdminAuditLogOut>, Failure>> getAuditLogs({
    int limit = 50,
    int offset = 0,
  }) async => _ok(
    Page.fromList([
      AdminAuditLogOut(
        id: 'audit-1',
        seq: 128,
        actorEmail: 'admin@quantachain.app',
        action: 'admin.job.pause',
        resource: 'job',
        resourceId: 'market_ingestion',
        outcome: 'success',
        ip: '127.0.0.1',
        createdAt: DateTime.now().toUtc().subtract(const Duration(hours: 2)),
        prevHash: 'a1b2c3d4',
        hash: 'e5f6a7b8c9d0',
      ),
      AdminAuditLogOut(
        id: 'audit-2',
        seq: 127,
        actorEmail: 'researcher@quantachain.local',
        action: 'auth.login',
        resource: 'session',
        outcome: 'success',
        ip: '127.0.0.1',
        createdAt: DateTime.now().toUtc().subtract(const Duration(hours: 3)),
        prevHash: '00112233',
        hash: '4455667788',
      ),
    ]),
  );

  @override
  Future<Result<AuditVerifyOut, Failure>> verifyAuditChain() async =>
      _ok(const AuditVerifyOut(valid: true, checked: 128));

  @override
  Future<Result<String, Failure>> exportAudit(String format) async => _ok(
    format == 'json'
        ? jsonEncode({'seq': 128, 'action': 'admin.job.pause'})
        : 'seq,action,outcome\n128,admin.job.pause,success\n',
  );

  @override
  Future<Result<List<AdminLogRecordOut>, Failure>> getRecentLogs({
    int limit = 50,
  }) async => _ok([
    AdminLogRecordOut(
      timestamp: DateTime.now().toUtc().toIso8601String(),
      level: 'info',
      logger: 'app.http',
      event: 'GET /api/v1/health/detailed 200',
      requestId: 'req-1',
    ),
    AdminLogRecordOut(
      timestamp: DateTime.now().toUtc().toIso8601String(),
      level: 'warning',
      logger: 'app.jobs',
      event: 'market_ingestion slow cycle',
      job: 'market_ingestion',
    ),
  ]);

  @override
  Future<Result<AlertTestOut, Failure>> sendTestAlert() async =>
      _ok(const AlertTestOut(emailSent: true, adminsNotified: 2));

  @override
  Future<Result<IngestionOverview, Failure>> getIngestion() async => _ok(
    IngestionOverview(
      sources: List.unmodifiable(_ingestionSources),
      eventsPerMinute: Decimal.parse('21.9'),
      avgLatencyMs: Decimal.parse('180'),
      workerOnline: true,
      ticksLastHour: 1240,
      generatedAt: DateTime.now().toUtc(),
    ),
  );

  @override
  Future<Result<IngestionSourceOut, Failure>> toggleIngestionSource(
    String name,
    bool enabled,
  ) async {
    final index = _ingestionSources.indexWhere((s) => s.name == name);
    if (index < 0) throw NotFoundFailure('Source $name not found.');
    final updated = _ingestionSources[index].copyWith(enabled: enabled);
    _ingestionSources[index] = updated;
    return _ok(updated);
  }

  @override
  Future<Result<WeightsOut, Failure>> updatePredictionWeights({
    Decimal? technical,
    Decimal? whale,
    Decimal? sentiment,
  }) async => _ok(
    WeightsOut(
      technical: technical ?? Decimal.parse('0.5'),
      whale: whale ?? Decimal.parse('0.3'),
      sentiment: sentiment ?? Decimal.parse('0.2'),
      updatedAt: DateTime.now().toUtc(),
      updatedBy: _user.email,
    ),
  );

  @override
  Future<Result<void, Failure>> refreshPredictions({String? symbol}) async =>
      _ok(null);

  // --- Mock KYC, Dataset, Feeds, Wallets & Tests ---

  final List<WithdrawalOut> _mockWithdrawals = [
    WithdrawalOut(
      id: 'wd-1',
      userId: 'user-demo',
      chain: 'tron',
      asset: 'USDT',
      amount: Decimal.parse('150'),
      fee: Decimal.parse('1'),
      netAmount: Decimal.parse('149'),
      toAddress: 'T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb',
      status: 'pending',
      createdAt: DateTime.now().toUtc().subtract(const Duration(minutes: 20)),
    ),
  ];

  final List<KycSubmissionAdminOut> _mockKycSubmissions = [
    KycSubmissionAdminOut(
      id: 'kyc-1',
      userId: 'user-demo',
      userEmail: 'researcher@quantachain.local',
      status: 'pending',
      legalFullName: 'Demo Researcher',
      dateOfBirth: '1998-04-12',
      nationality: 'Pakistan',
      countryOfResidence: 'Pakistan',
      addressLine: '123 Quanta Street',
      city: 'Islamabad',
      postalCode: '44000',
      idType: 'passport',
      idNumber: 'AB1234567',
      idFrontData: 'data:image/png;base64,mock_front_data_payload',
      selfieData: 'data:image/png;base64,mock_selfie_data_payload',
      sourceOfFunds: 'Salary & Savings',
      submittedAt: DateTime.now().toUtc().subtract(const Duration(hours: 2)),
    ),
  ];

  @override
  Future<Result<KycStatusResponse, Failure>> getKycStatus() async => _ok(
    KycStatusResponse(
      kycStatus: _user.kycStatus,
      kycVerifiedAt: _user.kycVerifiedAt,
      latestSubmission: _mockKycSubmissions.isEmpty
          ? null
          : KycSubmissionPublic(
              id: _mockKycSubmissions.first.id,
              status: _mockKycSubmissions.first.status,
              legalFullName: _mockKycSubmissions.first.legalFullName,
              dateOfBirth: _mockKycSubmissions.first.dateOfBirth,
              nationality: _mockKycSubmissions.first.nationality,
              countryOfResidence: _mockKycSubmissions.first.countryOfResidence,
              addressLine: _mockKycSubmissions.first.addressLine,
              city: _mockKycSubmissions.first.city,
              postalCode: _mockKycSubmissions.first.postalCode,
              idType: _mockKycSubmissions.first.idType,
              idNumber: _mockKycSubmissions.first.idNumber,
              sourceOfFunds: _mockKycSubmissions.first.sourceOfFunds,
              submittedAt: _mockKycSubmissions.first.submittedAt,
            ),
    ),
  );

  @override
  Future<Result<KycSubmissionPublic, Failure>> submitKyc(
    KycSubmitInput input,
  ) async {
    final now = DateTime.now().toUtc();
    _user = UserPublic(
      id: _user.id,
      email: _user.email,
      fullName: _user.fullName,
      avatarUrl: _user.avatarUrl,
      role: _user.role,
      isActive: _user.isActive,
      isVerified: _user.isVerified,
      kycStatus: 'pending',
      kycVerifiedAt: null,
      mfaEnabled: _user.mfaEnabled,
      oauthProviders: _user.oauthProviders,
      preferences: _user.preferences,
      createdAt: _user.createdAt,
      lastLoginAt: _user.lastLoginAt,
    );
    return _ok(
      KycSubmissionPublic(
        id: 'kyc-${now.millisecondsSinceEpoch}',
        status: 'pending',
        legalFullName: input.legalFullName,
        dateOfBirth: input.dateOfBirth,
        nationality: input.nationality,
        countryOfResidence: input.countryOfResidence,
        addressLine: input.addressLine,
        city: input.city,
        postalCode: input.postalCode,
        idType: input.idType,
        idNumber: input.idNumber,
        sourceOfFunds: input.sourceOfFunds,
        submittedAt: now,
      ),
    );
  }

  @override
  Future<Result<List<WalletOut>, Failure>> getWallets() async => _ok([
    WalletOut(
      chain: 'tron',
      chainName: 'TRON (TRC20)',
      asset: 'USDT',
      available: Decimal.parse('2500.00'),
      locked: Decimal.parse('150.00'),
      total: Decimal.parse('2650.00'),
      address: 'TQn9Y2khEsLJW1ChVWFMSMeRDow5KcbLSE',
    ),
    WalletOut(
      chain: 'ethereum',
      chainName: 'Ethereum (ERC20)',
      asset: 'USDT',
      available: Decimal.parse('1200.00'),
      locked: Decimal.zero,
      total: Decimal.parse('1200.00'),
      address: '0x71C7656EC7ab88b098defB751B7401B5f6d8976F',
    ),
  ]);

  @override
  Future<Result<WalletSummary, Failure>> getWalletSummary() async => _ok(
    WalletSummary(
      enabled: true,
      totalAssets: 2,
      pendingWithdrawals:
          _mockWithdrawals.where((w) => w.status == 'pending').length,
      networks: 2,
      updatedAt: DateTime.now().toUtc(),
    ),
  );

  @override
  Future<Result<List<WalletNetwork>, Failure>> getWalletNetworks() async =>
      _ok(const [
        WalletNetwork(
          key: 'tron',
          name: 'TRON (TRC20)',
          kind: 'tron',
          nativeSymbol: 'TRX',
          confirmations: 20,
          explorer: 'https://tronscan.org',
          assets: [WalletAsset(symbol: 'USDT', decimals: 6)],
        ),
        WalletNetwork(
          key: 'ethereum',
          name: 'Ethereum (ERC20)',
          kind: 'evm',
          nativeSymbol: 'ETH',
          confirmations: 12,
          explorer: 'https://etherscan.io',
          assets: [WalletAsset(symbol: 'USDT', decimals: 6)],
        ),
      ]);

  @override
  Future<Result<DepositAddressOut, Failure>> getDepositAddress(
    String chain,
  ) async => _ok(
    DepositAddressOut(
      chain: chain,
      chainName: chain == 'tron' ? 'TRON (TRC20)' : 'Ethereum (ERC20)',
      kind: chain == 'tron' ? 'tron' : 'evm',
      address: chain == 'tron'
          ? 'TQn9Y2khEsLJW1ChVWFMSMeRDow5KcbLSE'
          : '0x71C7656EC7ab88b098defB751B7401B5f6d8976F',
      nativeSymbol: chain == 'tron' ? 'TRX' : 'ETH',
      explorer: chain == 'tron' ? 'https://tronscan.org' : 'https://etherscan.io',
      assets: const [WalletAsset(symbol: 'USDT', decimals: 6)],
    ),
  );

  @override
  Future<Result<Page<WalletTransactionOut>, Failure>> getWalletTransactions({
    int limit = 25,
    int offset = 0,
    String? chain,
    String? asset,
  }) async => _ok(
    Page.fromList([
      WalletTransactionOut(
        id: 'wtx-1',
        chain: 'tron',
        asset: 'USDT',
        type: 'deposit',
        direction: 'credit',
        amount: Decimal.parse('2500'),
        balanceAfter: Decimal.parse('2500'),
        status: 'confirmed',
        txHash: '0xmockdeposit001',
        confirmations: 24,
        createdAt: DateTime.now().toUtc().subtract(const Duration(days: 1)),
      ),
    ]),
  );

  @override
  Future<Result<WithdrawalOut, Failure>> requestWithdrawal({
    required String chain,
    required String asset,
    required Decimal amount,
    required String toAddress,
    String? clientWithdrawalId,
  }) async {
    final w = WithdrawalOut(
      id: 'wd-${_mockWithdrawals.length + 1}',
      userId: _user.id,
      chain: chain,
      asset: asset,
      amount: amount,
      fee: Decimal.one,
      netAmount: amount > Decimal.one ? amount - Decimal.one : amount,
      toAddress: toAddress,
      status: 'pending',
      createdAt: DateTime.now().toUtc(),
    );
    _mockWithdrawals.insert(0, w);
    return _ok(w);
  }

  @override
  Future<Result<Page<WithdrawalOut>, Failure>> getWithdrawals({
    int limit = 25,
    int offset = 0,
  }) async => _ok(Page.fromList(List.unmodifiable(_mockWithdrawals)));

  @override
  Future<Result<WithdrawalOut, Failure>> cancelWithdrawal(String id) async {
    final idx = _mockWithdrawals.indexWhere((w) => w.id == id);
    final w = idx >= 0 ? _mockWithdrawals[idx] : _mockWithdrawals.first;
    final canceled = WithdrawalOut(
      id: w.id,
      userId: w.userId,
      chain: w.chain,
      asset: w.asset,
      amount: w.amount,
      fee: w.fee,
      netAmount: w.netAmount,
      toAddress: w.toAddress,
      status: 'cancelled',
      createdAt: w.createdAt,
    );
    if (idx >= 0) _mockWithdrawals[idx] = canceled;
    return _ok(canceled);
  }

  @override
  Future<Result<Page<KycSubmissionAdminOut>, Failure>> getKycSubmissions({
    String? status,
    String? q,
    int limit = 25,
    int offset = 0,
  }) async => _ok(Page.fromList(List.unmodifiable(_mockKycSubmissions)));

  @override
  Future<Result<KycSubmissionAdminOut, Failure>> getKycSubmission(
    String id,
  ) async => _ok(
    _mockKycSubmissions.firstWhere(
      (s) => s.id == id,
      orElse: () => _mockKycSubmissions.first,
    ),
  );

  @override
  Future<Result<KycSubmissionAdminOut, Failure>> reviewKyc(
    String id, {
    required String decision,
    String? reviewNotes,
    String? rejectionReason,
  }) async {
    final normalized = switch (decision) {
      'approve' => 'approved',
      'reject' => 'rejected',
      _ => decision,
    };
    final idx = _mockKycSubmissions.indexWhere((s) => s.id == id);
    final cur = idx >= 0 ? _mockKycSubmissions[idx] : _mockKycSubmissions.first;
    final updated = KycSubmissionAdminOut(
      id: cur.id,
      userId: cur.userId,
      userEmail: cur.userEmail,
      status: normalized,
      legalFullName: cur.legalFullName,
      dateOfBirth: cur.dateOfBirth,
      nationality: cur.nationality,
      countryOfResidence: cur.countryOfResidence,
      addressLine: cur.addressLine,
      city: cur.city,
      postalCode: cur.postalCode,
      idType: cur.idType,
      idNumber: cur.idNumber,
      idFrontData: cur.idFrontData,
      idBackData: cur.idBackData,
      selfieData: cur.selfieData,
      sourceOfFunds: cur.sourceOfFunds,
      submittedAt: cur.submittedAt,
      reviewedAt: DateTime.now().toUtc(),
      reviewNotes: reviewNotes,
      rejectionReason: rejectionReason,
    );
    if (idx >= 0) _mockKycSubmissions[idx] = updated;
    return _ok(updated);
  }

  @override
  Future<Result<List<DatasetCollectionInfo>, Failure>>
  getDatasetCollections() async => _ok(const [
    DatasetCollectionInfo(
      name: 'market_ticks',
      count: 1420,
      isTimeseries: true,
      sampleFields: ['symbol', 'price', 'ts'],
    ),
    DatasetCollectionInfo(
      name: 'users',
      count: 12,
      sampleFields: ['email', 'role', 'kyc_status'],
    ),
  ]);

  @override
  Future<Result<DatasetPageOut, Failure>> getDatasetPage(
    String collection, {
    int page = 1,
    int pageSize = 25,
    String? q,
    String? sortBy,
    String? sortDir,
  }) async => _ok(
    DatasetPageOut(
      collection: collection,
      items: const [
        {'symbol': 'BTC', 'price': 91250.0, 'source': 'binance'},
      ],
      total: 1,
      page: page,
      pageSize: pageSize,
      pages: 1,
      fields: const ['symbol', 'price', 'source'],
    ),
  );

  @override
  Future<Result<String, Failure>> exportDataset(
    String collection, {
    String format = 'json',
  }) async => _ok('{"collection":"$collection","items":[]}');

  @override
  Future<Result<LiveFeedResponse, Failure>> getLiveFeeds({
    String? platform,
    String? symbol,
    String? q,
    int limit = 60,
  }) async => _ok(
    LiveFeedResponse(
      items: [
        LiveFeedItem(
          id: 'feed-1',
          platform: 'rss',
          sourceName: 'CoinDesk',
          title: 'Bitcoin holds above key support amid institutional inflows',
          symbols: const ['BTC'],
          sentimentLabel: 'positive',
          sentimentScore: Decimal.parse('0.74'),
          publishedAt: DateTime.now().toUtc().subtract(const Duration(minutes: 8)),
        ),
      ],
      platformCounts24h: const {'rss': 18, 'reddit': 12},
      generatedAt: DateTime.now().toUtc(),
    ),
  );

  @override
  Future<Result<Page<WithdrawalOut>, Failure>> getAdminWithdrawals({
    String status = 'pending',
    int limit = 50,
    int offset = 0,
  }) async => _ok(Page.fromList(List.unmodifiable(_mockWithdrawals)));

  @override
  Future<Result<WithdrawalOut, Failure>> decideWithdrawal(
    String id, {
    required bool approve,
    String? note,
  }) async {
    final idx = _mockWithdrawals.indexWhere((w) => w.id == id);
    final w = idx >= 0 ? _mockWithdrawals[idx] : _mockWithdrawals.first;
    final updated = WithdrawalOut(
      id: w.id,
      userId: w.userId,
      chain: w.chain,
      asset: w.asset,
      amount: w.amount,
      fee: w.fee,
      netAmount: w.netAmount,
      toAddress: w.toAddress,
      status: approve ? 'approved' : 'rejected',
      adminNote: note,
      createdAt: w.createdAt,
      decidedAt: DateTime.now().toUtc(),
    );
    if (idx >= 0) _mockWithdrawals[idx] = updated;
    return _ok(updated);
  }

  @override
  Future<Result<WithdrawalOut, Failure>> markWithdrawalSent(
    String id,
    String txHash,
  ) async {
    final idx = _mockWithdrawals.indexWhere((w) => w.id == id);
    final w = idx >= 0 ? _mockWithdrawals[idx] : _mockWithdrawals.first;
    final updated = WithdrawalOut(
      id: w.id,
      userId: w.userId,
      chain: w.chain,
      asset: w.asset,
      amount: w.amount,
      fee: w.fee,
      netAmount: w.netAmount,
      toAddress: w.toAddress,
      status: 'broadcast',
      txHash: txHash,
      createdAt: w.createdAt,
      broadcastAt: DateTime.now().toUtc(),
    );
    if (idx >= 0) _mockWithdrawals[idx] = updated;
    return _ok(updated);
  }

  @override
  Future<Result<List<HotWalletOut>, Failure>> getAdminHotWallets() async =>
      _ok([
        HotWalletOut(
          chain: 'tron',
          chainName: 'TRON (TRC20)',
          asset: 'USDT',
          address: 'TQn9Y2khEsLJW1ChVWFMSMeRDow5KcbLSE',
          balance: Decimal.parse('18500'),
          minBalance: Decimal.parse('5000'),
          low: false,
        ),
      ]);

  @override
  Future<Result<Map<String, dynamic>, Failure>> scanDeposits() async =>
      _ok(const {'scanned': 2, 'credited': 0});

  @override
  Future<Result<Map<String, dynamic>, Failure>> runSweep() async =>
      _ok(const {'swept': 0});

  @override
  Future<Result<TestCatalogOut, Failure>> getTestsCatalog({
    bool refresh = false,
  }) async => _ok(
    const TestCatalogOut(
      totalTests: 18,
      modules: [
        TestCatalogModule(
          module: 'tests/test_auth_module.py',
          count: 8,
          tests: ['test_register_and_login', 'test_mfa_and_kyc'],
        ),
        TestCatalogModule(
          module: 'tests/test_trading_module.py',
          count: 3,
          tests: ['test_paper_order_idempotency'],
        ),
      ],
      featureMapping: [
        TestFeatureMapping(
          feature: 'Auth & KYC',
          modules: ['tests/test_auth_module.py'],
          covered: true,
          testCount: 8,
        ),
        TestFeatureMapping(
          feature: 'Trading & Orders',
          modules: ['tests/test_trading_module.py'],
          covered: true,
          testCount: 3,
        ),
      ],
    ),
  );

  @override
  Future<Result<TestRunDetail, Failure>> runAdminTests({
    required String scope,
    String? target,
  }) async => _ok(
    TestRunDetail(
      id: 'run-mock-1',
      scope: scope,
      target: target,
      status: 'passed',
      triggeredBy: _user.email,
      triggeredAt: DateTime.now().toUtc(),
      durationMs: 1240,
      total: 18,
      passed: 18,
      failed: 0,
      skipped: 0,
      errors: 0,
      cases: [
        TestCaseOut(
          nodeid: 'tests/test_auth_module.py::test_register_and_login',
          module: 'tests/test_auth_module.py',
          name: 'test_register_and_login',
          status: 'passed',
          durationMs: Decimal.parse('120'),
        ),
      ],
      rawOutput: '18 passed in 1.24s',
    ),
  );

  @override
  Future<Result<List<TestRunSummary>, Failure>> getTestRuns({
    int limit = 25,
  }) async => _ok([
    TestRunSummary(
      id: 'run-mock-1',
      scope: 'full',
      status: 'passed',
      triggeredBy: _user.email,
      triggeredAt: DateTime.now().toUtc().subtract(const Duration(minutes: 5)),
      durationMs: 1240,
      total: 18,
      passed: 18,
      failed: 0,
      skipped: 0,
      errors: 0,
    ),
  ]);

  @override
  Future<Result<TestRunDetail, Failure>> getTestRun(String runId) =>
      runAdminTests(scope: 'full');

  @override
  Future<Result<List<int>, Failure>> downloadFile(String path) async =>
      _ok(utf8.encode('mock file for $path'));

  @override
  void dispose() {}
}

// ===== 8. Riverpod providers =====

/// Returns the HTTP gateway against the real backend, or the deterministic
/// mock when `--dart-define=USE_MOCK=true`.
final backendGatewayProvider = Provider<BackendGateway>((ref) {
  final BackendGateway gateway = BackendConfig.useMock
      ? MockBackendGateway()
      : HttpBackendGateway();
  ref.onDispose(gateway.dispose);
  return gateway;
});

/// Unread notification count for the Alerts badge; refresh with
/// `ref.invalidate(unreadNotificationsProvider)`.
final unreadNotificationsProvider = FutureProvider.autoDispose<int>((
  ref,
) async {
  final result = await ref
      .watch(backendGatewayProvider)
      .getUnreadNotificationCount();
  return result.valueOrNull ?? 0;
});
