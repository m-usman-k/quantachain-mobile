// ============================================================================
// backend_gateway.dart: THE ONLY external-interface file (spec §5).
//
// All REST, WebSocket, OAuth, Supabase and push-device communication lives here.
// No other file may contain a URL, endpoint path, header name, Supabase table
// or channel name, or construct Dio, WebSocketChannel, or SupabaseClient.
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../errors/error_mapper.dart';
import '../errors/failure.dart';
import '../logging/app_logger.dart';

part 'backend_gateway.freezed.dart';
part 'backend_gateway.g.dart';

// ===== 1. BACKEND CONFIG =====

class BackendConfig {
  const BackendConfig._();

  static const bool useMock = bool.fromEnvironment(
    'USE_MOCK',
    defaultValue: true,
  );

  static const String restBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.quantachain.local',
  );

  static const String wsBaseUrl = String.fromEnvironment(
    'WS_BASE_URL',
    defaultValue: 'wss://api.quantachain.local',
  );

  static const String apiVersion = '/api/v1';

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 20);
  static const Duration orderSubmitTimeout = Duration(seconds: 15);

  static const int staleThresholdMs = 2000;
  static const Duration staleThreshold = Duration(
    milliseconds: staleThresholdMs,
  );

  static const int maxRetries = 3;
  static const Duration retryBaseDelay = Duration(milliseconds: 500);
  static const Duration retryMaxDelay = Duration(seconds: 4);

  static const Duration wsHeartbeatInterval = Duration(seconds: 20);

  static const String appMinVersion = String.fromEnvironment(
    'APP_MIN_VERSION',
    defaultValue: '0.1.0',
  );
  static const String currentAppVersion = '1.0.0';

  static String get apiBaseUrl => '$restBaseUrl$apiVersion';
}

class SupabaseConfig {
  const SupabaseConfig._();

  static const String url = BackendConfig.supabaseUrl;
  static const String anonKey = BackendConfig.supabaseAnonKey;

  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;

  static const String notificationsTable = 'notifications';
  static const String pushDevicesTable = 'push_devices';
  static const String notificationPreferencesTable = 'notification_preferences';

  static String notificationsChannel(String userId) => 'notifications:$userId';

  /// Safe bootstrap hook called from `main.dart` when Supabase config is set.
  static Future<void> initializeIfConfigured() async {
    if (!isConfigured) {
      log.warning(
        'Supabase URL/anonKey not provided via --dart-define; '
        'running without Supabase Realtime.',
      );
      return;
    }
    await Supabase.initialize(url: url, publishableKey: anonKey);
  }
}

// ===== 2. ENDPOINTS =====

class Endpoints {
  const Endpoints._();

  // Auth & profile (M1)
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static String oauth(String provider) => '/auth/oauth/$provider';
  static const String refresh = '/auth/refresh';
  static const String mfaVerify = '/auth/mfa/verify';
  static const String mfaEnable = '/auth/mfa/enable';
  static const String mfaDisable = '/auth/mfa/disable';
  static const String recover = '/auth/recover';
  static const String logout = '/auth/logout';
  static const String realtimeToken = '/auth/realtime-token';
  static const String me = '/me';

  // Markets (M2)
  static const String markets = '/markets';
  static String marketDetail(String symbol) => '/markets/$symbol';
  static String marketOhlc(String symbol) => '/markets/$symbol/ohlc';

  // On-chain intelligence (M3)
  static const String onchainTransfers = '/onchain/transfers';
  static String onchainTransferCommentary(String id) =>
      '/onchain/transfers/$id/commentary';
  static const String onchainWatchlist = '/onchain/watchlist';
  static String onchainWatchlistItem(String address) =>
      '/onchain/watchlist/$address';
  static String onchainWallet(String address) => '/onchain/wallets/$address';
  static const String onchainClusters = '/onchain/clusters';

  // Sentiment & news (M4)
  static const String sentimentHeatmap = '/sentiment/heatmap';
  static const String sentimentGeoImpact = '/sentiment/geo-impact';
  static const String sentimentTopics = '/sentiment/topics';
  static const String news = '/news';

  // AI prediction & signals (M5)
  static String forecast(String symbol) => '/forecast/$symbol';
  static String forecastVolatility(String symbol) =>
      '/forecast/$symbol/volatility';
  static String tokenReport(String symbol) => '/reports/token/$symbol';
  static const String signalSubscriptions = '/signals/subscriptions';
  static String signalSubscription(String symbol) =>
      '/signals/subscriptions/$symbol';

  // Risk & fraud (M6)
  static String risk(String tokenAddress) => '/risk/$tokenAddress';
  static const String riskScan = '/risk/scan';
  static const String riskReport = '/risk/report';

  // Alerts detail (list/read state live in Supabase notifications table)
  static String alertDetail(String id) => '/alerts/${Uri.encodeComponent(id)}';

  // Research & insights (M8)
  static const String researchChat = '/research/chat';
  static const String researchHistory = '/research/history';
  static const String researchExport = '/research/export';
  static const String insights = '/insights';

  // Exchange, orders & portfolio (M9)
  static const String exchangeConnection = '/exchange/connection';
  static const String orders = '/orders';
  static const String ordersOpen = '/orders/open';
  static const String ordersHistory = '/orders/history';
  static String orderById(String clientOrderId) => '/orders/$clientOrderId';
  static const String portfolio = '/portfolio';

  // Audit & system
  static const String auditEvents = '/audit/events';
  static const String systemStatus = '/system/status';

  // WebSocket channels
  static const String wsPrices = '/ws/prices';
  static const String wsOnchain = '/ws/onchain';
  static const String wsOrders = '/ws/orders';
  static const String wsAlerts = '/ws/alerts';
}

// ===== 3. DTOS =====

class DecimalConverter implements JsonConverter<Decimal, String> {
  const DecimalConverter();

  @override
  Decimal fromJson(String json) => Decimal.parse(json);

  @override
  String toJson(Decimal object) => object.toString();
}

class NullableDecimalConverter implements JsonConverter<Decimal?, String?> {
  const NullableDecimalConverter();

  @override
  Decimal? fromJson(String? json) => json == null ? null : Decimal.parse(json);

  @override
  String? toJson(Decimal? object) => object?.toString();
}

class UtcDateTimeConverter implements JsonConverter<DateTime, String> {
  const UtcDateTimeConverter();

  @override
  DateTime fromJson(String json) => DateTime.parse(json).toUtc();

  @override
  String toJson(DateTime object) => object.toUtc().toIso8601String();
}

enum OrderSide { buy, sell }

enum OrderType { market, limit, stopLoss }

enum OrderStatusKind {
  pending,
  submitted,
  partiallyFilled,
  filled,
  cancelled,
  rejected,
  unknown,
}

// --- Auth & Profile DTOs ---

@freezed
abstract class AuthTokensDto with _$AuthTokensDto {
  const factory AuthTokensDto({
    required String accessToken,
    required String refreshToken,
    @UtcDateTimeConverter() required DateTime expiresAt,
  }) = _AuthTokensDto;

  factory AuthTokensDto.fromJson(Map<String, dynamic> json) =>
      _$AuthTokensDtoFromJson(json);
}

@freezed
abstract class UserProfileDto with _$UserProfileDto {
  const factory UserProfileDto({
    required String id,
    required String name,
    required String email,
    required String role,
    required bool mfaEnabled,
    @UtcDateTimeConverter() required DateTime createdAt,
  }) = _UserProfileDto;

  factory UserProfileDto.fromJson(Map<String, dynamic> json) =>
      _$UserProfileDtoFromJson(json);
}

@freezed
abstract class LoginRequest with _$LoginRequest {
  const factory LoginRequest({
    required String email,
    required String password,
  }) = _LoginRequest;

  factory LoginRequest.fromJson(Map<String, dynamic> json) =>
      _$LoginRequestFromJson(json);
}

@freezed
abstract class LoginResponse with _$LoginResponse {
  const factory LoginResponse({
    required bool mfaRequired,
    String? mfaChallengeId,
    AuthTokensDto? tokens,
    UserProfileDto? user,
  }) = _LoginResponse;

  factory LoginResponse.fromJson(Map<String, dynamic> json) =>
      _$LoginResponseFromJson(json);
}

@freezed
abstract class RegisterRequest with _$RegisterRequest {
  const factory RegisterRequest({
    required String name,
    required String email,
    required String password,
    required bool acceptedTerms,
  }) = _RegisterRequest;

  factory RegisterRequest.fromJson(Map<String, dynamic> json) =>
      _$RegisterRequestFromJson(json);
}

@freezed
abstract class OAuthRequest with _$OAuthRequest {
  const factory OAuthRequest({
    required String idTokenOrCode,
    String? redirectUri,
  }) = _OAuthRequest;

  factory OAuthRequest.fromJson(Map<String, dynamic> json) =>
      _$OAuthRequestFromJson(json);
}

@freezed
abstract class RefreshRequest with _$RefreshRequest {
  const factory RefreshRequest({required String refreshToken}) =
      _RefreshRequest;

  factory RefreshRequest.fromJson(Map<String, dynamic> json) =>
      _$RefreshRequestFromJson(json);
}

@freezed
abstract class MfaVerifyRequest with _$MfaVerifyRequest {
  const factory MfaVerifyRequest({required String code, String? challengeId}) =
      _MfaVerifyRequest;

  factory MfaVerifyRequest.fromJson(Map<String, dynamic> json) =>
      _$MfaVerifyRequestFromJson(json);
}

@freezed
abstract class MfaEnableResponse with _$MfaEnableResponse {
  const factory MfaEnableResponse({
    required String secret,
    required String otpauthUri,
  }) = _MfaEnableResponse;

  factory MfaEnableResponse.fromJson(Map<String, dynamic> json) =>
      _$MfaEnableResponseFromJson(json);
}

@freezed
abstract class MfaDisableRequest with _$MfaDisableRequest {
  const factory MfaDisableRequest({required String code}) = _MfaDisableRequest;

  factory MfaDisableRequest.fromJson(Map<String, dynamic> json) =>
      _$MfaDisableRequestFromJson(json);
}

@freezed
abstract class RecoverRequest with _$RecoverRequest {
  const factory RecoverRequest({required String email}) = _RecoverRequest;

  factory RecoverRequest.fromJson(Map<String, dynamic> json) =>
      _$RecoverRequestFromJson(json);
}

@freezed
abstract class UpdateProfileRequest with _$UpdateProfileRequest {
  const factory UpdateProfileRequest({required String name}) =
      _UpdateProfileRequest;

  factory UpdateProfileRequest.fromJson(Map<String, dynamic> json) =>
      _$UpdateProfileRequestFromJson(json);
}

@freezed
abstract class RealtimeTokenResponse with _$RealtimeTokenResponse {
  const factory RealtimeTokenResponse({
    required String token,
    @UtcDateTimeConverter() required DateTime expiresAt,
  }) = _RealtimeTokenResponse;

  factory RealtimeTokenResponse.fromJson(Map<String, dynamic> json) =>
      _$RealtimeTokenResponseFromJson(json);
}

// --- Market DTOs ---

@freezed
abstract class MarketAssetDto with _$MarketAssetDto {
  const factory MarketAssetDto({
    required String symbol,
    required String name,
    @DecimalConverter() required Decimal price,
    @DecimalConverter() required Decimal change24hPct,
    @DecimalConverter() required Decimal volume24h,
    @DecimalConverter() required Decimal marketCap,
    required String riskStatus,
    @UtcDateTimeConverter() required DateTime updatedAt,
  }) = _MarketAssetDto;

  factory MarketAssetDto.fromJson(Map<String, dynamic> json) =>
      _$MarketAssetDtoFromJson(json);
}

@freezed
abstract class OhlcCandleDto with _$OhlcCandleDto {
  const factory OhlcCandleDto({
    @UtcDateTimeConverter() required DateTime timestamp,
    @DecimalConverter() required Decimal open,
    @DecimalConverter() required Decimal high,
    @DecimalConverter() required Decimal low,
    @DecimalConverter() required Decimal close,
    @DecimalConverter() required Decimal volume,
  }) = _OhlcCandleDto;

  factory OhlcCandleDto.fromJson(Map<String, dynamic> json) =>
      _$OhlcCandleDtoFromJson(json);
}

@freezed
abstract class PriceTickDto with _$PriceTickDto {
  const factory PriceTickDto({
    required String symbol,
    @DecimalConverter() required Decimal price,
    @DecimalConverter() required Decimal change24hPct,
    @UtcDateTimeConverter() required DateTime timestamp,
  }) = _PriceTickDto;

  factory PriceTickDto.fromJson(Map<String, dynamic> json) =>
      _$PriceTickDtoFromJson(json);
}

// --- On-chain DTOs ---

@freezed
abstract class OnchainTransferDto with _$OnchainTransferDto {
  const factory OnchainTransferDto({
    required String id,
    required String symbol,
    @DecimalConverter() required Decimal amount,
    @DecimalConverter() required Decimal usdValue,
    required String fromAddress,
    required String toAddress,
    required String fromLabel,
    required String toLabel,
    required String network,
    required int confirmations,
    required String status,
    @UtcDateTimeConverter() required DateTime timestamp,
  }) = _OnchainTransferDto;

  factory OnchainTransferDto.fromJson(Map<String, dynamic> json) =>
      _$OnchainTransferDtoFromJson(json);
}

@freezed
abstract class TransferCommentaryDto with _$TransferCommentaryDto {
  const factory TransferCommentaryDto({
    required String transferId,
    required String commentary,
    required String limitations,
    @UtcDateTimeConverter() required DateTime generatedAt,
  }) = _TransferCommentaryDto;

  factory TransferCommentaryDto.fromJson(Map<String, dynamic> json) =>
      _$TransferCommentaryDtoFromJson(json);
}

@freezed
abstract class WatchlistEntryDto with _$WatchlistEntryDto {
  const factory WatchlistEntryDto({
    required String address,
    required String network,
    required String label,
    @DecimalConverter() required Decimal balanceUsd,
    @UtcDateTimeConverter() required DateTime addedAt,
  }) = _WatchlistEntryDto;

  factory WatchlistEntryDto.fromJson(Map<String, dynamic> json) =>
      _$WatchlistEntryDtoFromJson(json);
}

@freezed
abstract class AddWatchlistRequest with _$AddWatchlistRequest {
  const factory AddWatchlistRequest({
    required String address,
    required String network,
    required String label,
  }) = _AddWatchlistRequest;

  factory AddWatchlistRequest.fromJson(Map<String, dynamic> json) =>
      _$AddWatchlistRequestFromJson(json);
}

@freezed
abstract class WalletDetailDto with _$WalletDetailDto {
  const factory WalletDetailDto({
    required String address,
    required String network,
    @DecimalConverter() required Decimal balanceNative,
    @DecimalConverter() required Decimal balanceUsd,
    required List<OnchainTransferDto> recentTransfers,
    @UtcDateTimeConverter() required DateTime updatedAt,
  }) = _WalletDetailDto;

  factory WalletDetailDto.fromJson(Map<String, dynamic> json) =>
      _$WalletDetailDtoFromJson(json);
}

@freezed
abstract class ClusterNodeDto with _$ClusterNodeDto {
  const factory ClusterNodeDto({
    required String id,
    required String label,
    required String clusterId,
    @DecimalConverter() required Decimal volumeUsd,
  }) = _ClusterNodeDto;

  factory ClusterNodeDto.fromJson(Map<String, dynamic> json) =>
      _$ClusterNodeDtoFromJson(json);
}

@freezed
abstract class ClusterEdgeDto with _$ClusterEdgeDto {
  const factory ClusterEdgeDto({
    required String fromId,
    required String toId,
    @DecimalConverter() required Decimal amountUsd,
  }) = _ClusterEdgeDto;

  factory ClusterEdgeDto.fromJson(Map<String, dynamic> json) =>
      _$ClusterEdgeDtoFromJson(json);
}

@freezed
abstract class ClusterGraphDto with _$ClusterGraphDto {
  const factory ClusterGraphDto({
    required List<ClusterNodeDto> nodes,
    required List<ClusterEdgeDto> edges,
    required String disclaimer,
  }) = _ClusterGraphDto;

  factory ClusterGraphDto.fromJson(Map<String, dynamic> json) =>
      _$ClusterGraphDtoFromJson(json);
}

// --- Sentiment & News DTOs ---

@freezed
abstract class SentimentCellDto with _$SentimentCellDto {
  const factory SentimentCellDto({
    required String symbol,
    required String sector,
    @DecimalConverter() required Decimal score,
    required String label,
    @DecimalConverter() required Decimal change24h,
  }) = _SentimentCellDto;

  factory SentimentCellDto.fromJson(Map<String, dynamic> json) =>
      _$SentimentCellDtoFromJson(json);
}

@freezed
abstract class SentimentTrendPointDto with _$SentimentTrendPointDto {
  const factory SentimentTrendPointDto({
    @UtcDateTimeConverter() required DateTime timestamp,
    @DecimalConverter() required Decimal sentimentScore,
    @DecimalConverter() required Decimal geoRiskScore,
  }) = _SentimentTrendPointDto;

  factory SentimentTrendPointDto.fromJson(Map<String, dynamic> json) =>
      _$SentimentTrendPointDtoFromJson(json);
}

@freezed
abstract class GeoImpactDto with _$GeoImpactDto {
  const factory GeoImpactDto({
    @DecimalConverter() required Decimal score,
    required String level,
    required String summary,
    required String disclaimer,
    @UtcDateTimeConverter() required DateTime updatedAt,
    @NullableDecimalConverter() Decimal? marketSentimentScore,
    String? marketSentimentLabel,
    @Default(<SentimentTrendPointDto>[])
    List<SentimentTrendPointDto> trendSeries,
  }) = _GeoImpactDto;

  factory GeoImpactDto.fromJson(Map<String, dynamic> json) =>
      _$GeoImpactDtoFromJson(json);
}

@freezed
abstract class TrendingTopicDto with _$TrendingTopicDto {
  const factory TrendingTopicDto({
    required String topic,
    required String sentimentLabel,
    required int mentionCount,
  }) = _TrendingTopicDto;

  factory TrendingTopicDto.fromJson(Map<String, dynamic> json) =>
      _$TrendingTopicDtoFromJson(json);
}

@freezed
abstract class NewsItemDto with _$NewsItemDto {
  const factory NewsItemDto({
    required String id,
    required String title,
    required String source,
    required String sentimentLabel,
    @UtcDateTimeConverter() required DateTime publishedAt,
  }) = _NewsItemDto;

  factory NewsItemDto.fromJson(Map<String, dynamic> json) =>
      _$NewsItemDtoFromJson(json);
}

// --- Forecast, Signals & Reports DTOs ---

@freezed
abstract class ForecastPointDto with _$ForecastPointDto {
  const factory ForecastPointDto({
    @UtcDateTimeConverter() required DateTime timestamp,
    @DecimalConverter() required Decimal price,
    @NullableDecimalConverter() Decimal? lowerBound,
    @NullableDecimalConverter() Decimal? upperBound,
    @Default(false) bool isProjected,
  }) = _ForecastPointDto;

  factory ForecastPointDto.fromJson(Map<String, dynamic> json) =>
      _$ForecastPointDtoFromJson(json);
}

@freezed
abstract class ForecastDto with _$ForecastDto {
  const factory ForecastDto({
    required String symbol,
    required String horizon,
    @DecimalConverter() required Decimal currentPrice,
    @DecimalConverter() required Decimal predictedPrice,
    @DecimalConverter() required Decimal lowerBound,
    @DecimalConverter() required Decimal upperBound,
    @DecimalConverter() required Decimal confidencePct,
    required String limitations,
    @UtcDateTimeConverter() required DateTime generatedAt,
    @Default(<ForecastPointDto>[]) List<ForecastPointDto> series,
  }) = _ForecastDto;

  factory ForecastDto.fromJson(Map<String, dynamic> json) =>
      _$ForecastDtoFromJson(json);
}

@freezed
abstract class VolatilityDto with _$VolatilityDto {
  const factory VolatilityDto({
    required String symbol,
    @DecimalConverter() required Decimal annualizedPct,
    required String regime,
    required String limitations,
    @UtcDateTimeConverter() required DateTime updatedAt,
  }) = _VolatilityDto;

  factory VolatilityDto.fromJson(Map<String, dynamic> json) =>
      _$VolatilityDtoFromJson(json);
}

@freezed
abstract class ReportExportDto with _$ReportExportDto {
  const factory ReportExportDto({
    required String id,
    required String format,
    required String filename,
    required String contentBase64,
    @UtcDateTimeConverter() required DateTime generatedAt,
  }) = _ReportExportDto;

  factory ReportExportDto.fromJson(Map<String, dynamic> json) =>
      _$ReportExportDtoFromJson(json);
}

@freezed
abstract class SignalSubscriptionDto with _$SignalSubscriptionDto {
  const factory SignalSubscriptionDto({
    required String symbol,
    required String cadence,
    required bool enabled,
    @UtcDateTimeConverter() required DateTime subscribedAt,
  }) = _SignalSubscriptionDto;

  factory SignalSubscriptionDto.fromJson(Map<String, dynamic> json) =>
      _$SignalSubscriptionDtoFromJson(json);
}

@freezed
abstract class SubscribeSignalRequest with _$SubscribeSignalRequest {
  const factory SubscribeSignalRequest({
    required String symbol,
    required String cadence,
  }) = _SubscribeSignalRequest;

  factory SubscribeSignalRequest.fromJson(Map<String, dynamic> json) =>
      _$SubscribeSignalRequestFromJson(json);
}

// --- Risk DTOs ---

@freezed
abstract class RiskFactorDto with _$RiskFactorDto {
  const factory RiskFactorDto({
    required String label,
    required String value,
    required String severity,
    int? riskScore,
    int? weightPct,
  }) = _RiskFactorDto;

  factory RiskFactorDto.fromJson(Map<String, dynamic> json) =>
      _$RiskFactorDtoFromJson(json);
}

@freezed
abstract class RiskAssessmentDto with _$RiskAssessmentDto {
  const factory RiskAssessmentDto({
    required String tokenAddress,
    required String symbol,
    int? safetyScore,
    required String riskLevel,
    required bool isCriticalBlocked,
    required String headline,
    required String warningMessage,
    required List<RiskFactorDto> factors,
    required String disclaimer,
    @UtcDateTimeConverter() required DateTime assessedAt,
  }) = _RiskAssessmentDto;

  factory RiskAssessmentDto.fromJson(Map<String, dynamic> json) =>
      _$RiskAssessmentDtoFromJson(json);
}

@freezed
abstract class ContractScanRequest with _$ContractScanRequest {
  const factory ContractScanRequest({
    required String contractAddress,
    required String network,
  }) = _ContractScanRequest;

  factory ContractScanRequest.fromJson(Map<String, dynamic> json) =>
      _$ContractScanRequestFromJson(json);
}

@freezed
abstract class ReportSuspiciousTokenRequest
    with _$ReportSuspiciousTokenRequest {
  const factory ReportSuspiciousTokenRequest({
    required String tokenAddress,
    required String symbol,
    required String reason,
  }) = _ReportSuspiciousTokenRequest;

  factory ReportSuspiciousTokenRequest.fromJson(Map<String, dynamic> json) =>
      _$ReportSuspiciousTokenRequestFromJson(json);
}

// --- Alerts DTOs ---

@freezed
abstract class AlertItemDto with _$AlertItemDto {
  const factory AlertItemDto({
    required String id,
    required String userId,
    required String type,
    required String title,
    required String body,
    String? entityId,
    required Map<String, dynamic> payload,
    @UtcDateTimeConverter() required DateTime createdAt,
    DateTime? readAt,
    String? dedupeKey,
  }) = _AlertItemDto;

  factory AlertItemDto.fromJson(Map<String, dynamic> json) =>
      _$AlertItemDtoFromJson(json);
}

@freezed
abstract class AlertDetailDto with _$AlertDetailDto {
  const factory AlertDetailDto({
    required String id,
    required String type,
    required String title,
    required String subtitle,
    required String primaryMetric,
    required String secondaryMetric,
    required String statusLabel,
    required Map<String, String> evidenceRows,
    required String whatThisMeans,
    String? entityId,
    @UtcDateTimeConverter() required DateTime timestamp,
  }) = _AlertDetailDto;

  factory AlertDetailDto.fromJson(Map<String, dynamic> json) =>
      _$AlertDetailDtoFromJson(json);
}

// --- Research & Insights DTOs ---

@freezed
abstract class ResearchChatRequest with _$ResearchChatRequest {
  const factory ResearchChatRequest({
    required String question,
    String? conversationId,
  }) = _ResearchChatRequest;

  factory ResearchChatRequest.fromJson(Map<String, dynamic> json) =>
      _$ResearchChatRequestFromJson(json);
}

@freezed
abstract class ResearchSourceDto with _$ResearchSourceDto {
  const factory ResearchSourceDto({
    required String index,
    required String title,
    required String timestampLabel,
  }) = _ResearchSourceDto;

  factory ResearchSourceDto.fromJson(Map<String, dynamic> json) =>
      _$ResearchSourceDtoFromJson(json);
}

@freezed
abstract class ResearchBriefDto with _$ResearchBriefDto {
  const factory ResearchBriefDto({
    required String conversationId,
    required String question,
    required String headline,
    required String body,
    required List<ResearchSourceDto> sources,
    required String limitations,
    String? entityId,
    @UtcDateTimeConverter() required DateTime createdAt,
  }) = _ResearchBriefDto;

  factory ResearchBriefDto.fromJson(Map<String, dynamic> json) =>
      _$ResearchBriefDtoFromJson(json);
}

@freezed
abstract class ResearchExportRequest with _$ResearchExportRequest {
  const factory ResearchExportRequest({
    required String format, // pdf | csv
    required String period, // monthly | quarterly
    String? symbol,
  }) = _ResearchExportRequest;

  factory ResearchExportRequest.fromJson(Map<String, dynamic> json) =>
      _$ResearchExportRequestFromJson(json);
}

@freezed
abstract class InsightItemDto with _$InsightItemDto {
  const factory InsightItemDto({
    required String id,
    required String periodLabel,
    required String title,
    required String summary,
    required String limitations,
    @UtcDateTimeConverter() required DateTime publishedAt,
  }) = _InsightItemDto;

  factory InsightItemDto.fromJson(Map<String, dynamic> json) =>
      _$InsightItemDtoFromJson(json);
}

// --- Exchange, Trading & Portfolio DTOs ---

@freezed
abstract class ExchangeConnectionDto with _$ExchangeConnectionDto {
  const factory ExchangeConnectionDto({
    required String exchangeName,
    required String maskedKey,
    required bool canReadBalances,
    required bool canTrade,
    required bool withdrawalsDisabled,
    @UtcDateTimeConverter() required DateTime connectedAt,
  }) = _ExchangeConnectionDto;

  factory ExchangeConnectionDto.fromJson(Map<String, dynamic> json) =>
      _$ExchangeConnectionDtoFromJson(json);
}

@freezed
abstract class ConnectExchangeRequest with _$ConnectExchangeRequest {
  const factory ConnectExchangeRequest({
    required String exchangeName,
    required String apiKey,
    required String apiSecret,
    required bool withdrawalsEnabled,
  }) = _ConnectExchangeRequest;

  factory ConnectExchangeRequest.fromJson(Map<String, dynamic> json) =>
      _$ConnectExchangeRequestFromJson(json);
}

@freezed
abstract class PlaceOrderRequest with _$PlaceOrderRequest {
  const factory PlaceOrderRequest({
    required String clientOrderId,
    required String symbol,
    required OrderSide side,
    required OrderType type,
    @DecimalConverter() required Decimal quantity,
    @NullableDecimalConverter() Decimal? limitPrice,
    @NullableDecimalConverter() Decimal? stopPrice,
  }) = _PlaceOrderRequest;

  factory PlaceOrderRequest.fromJson(Map<String, dynamic> json) =>
      _$PlaceOrderRequestFromJson(json);
}

@freezed
abstract class OrderDto with _$OrderDto {
  const factory OrderDto({
    required String clientOrderId,
    String? exchangeOrderId,
    required String symbol,
    required OrderSide side,
    required OrderType type,
    required OrderStatusKind status,
    @DecimalConverter() required Decimal quantity,
    @DecimalConverter() required Decimal filledQuantity,
    @NullableDecimalConverter() Decimal? limitPrice,
    @NullableDecimalConverter() Decimal? stopPrice,
    @NullableDecimalConverter() Decimal? avgFillPrice,
    @DecimalConverter() required Decimal fee,
    required String feeAsset,
    required String exchangeName,
    String? rejectionReason,
    @UtcDateTimeConverter() required DateTime updatedAt,
  }) = _OrderDto;

  factory OrderDto.fromJson(Map<String, dynamic> json) =>
      _$OrderDtoFromJson(json);
}

@freezed
abstract class HoldingDto with _$HoldingDto {
  const factory HoldingDto({
    required String symbol,
    @DecimalConverter() required Decimal allocationPct,
    @DecimalConverter() required Decimal quantity,
    @DecimalConverter() required Decimal valueUsd,
    @DecimalConverter() required Decimal change24hPct,
  }) = _HoldingDto;

  factory HoldingDto.fromJson(Map<String, dynamic> json) =>
      _$HoldingDtoFromJson(json);
}

@freezed
abstract class PortfolioTimeframeSeriesDto with _$PortfolioTimeframeSeriesDto {
  const factory PortfolioTimeframeSeriesDto({
    required String timeframe,
    @DecimalConverter() required List<Decimal> points,
    @Default(<String>[]) List<String> labels,
  }) = _PortfolioTimeframeSeriesDto;

  factory PortfolioTimeframeSeriesDto.fromJson(Map<String, dynamic> json) =>
      _$PortfolioTimeframeSeriesDtoFromJson(json);
}

@freezed
abstract class PortfolioDto with _$PortfolioDto {
  const factory PortfolioDto({
    @DecimalConverter() required Decimal totalValueUsd,
    @DecimalConverter() required Decimal pnlTodayUsd,
    @DecimalConverter() required Decimal pnlTodayPct,
    @DecimalConverter() required Decimal pnl1MonthUsd,
    @DecimalConverter() required Decimal pnl1MonthPct,
    @DecimalConverter() required Decimal availableQuoteUsd,
    required String quoteSymbol,
    required List<HoldingDto> holdings,
    @DecimalConverter() required List<Decimal> performanceSeries,
    @UtcDateTimeConverter() required DateTime updatedAt,
    @Default(<PortfolioTimeframeSeriesDto>[])
    List<PortfolioTimeframeSeriesDto> timeframeSeries,
  }) = _PortfolioDto;

  factory PortfolioDto.fromJson(Map<String, dynamic> json) =>
      _$PortfolioDtoFromJson(json);
}

// --- Audit, System & Notifications DTOs ---

@freezed
abstract class AuditEventRequest with _$AuditEventRequest {
  const factory AuditEventRequest({
    required String action,
    required Map<String, String> metadata,
    @UtcDateTimeConverter() required DateTime occurredAt,
  }) = _AuditEventRequest;

  factory AuditEventRequest.fromJson(Map<String, dynamic> json) =>
      _$AuditEventRequestFromJson(json);
}

@freezed
abstract class SystemStatusDto with _$SystemStatusDto {
  const factory SystemStatusDto({
    required String status, // ok | maintenance
    required String minAppVersion,
    String? maintenanceMessage,
    @UtcDateTimeConverter() required DateTime serverTimeUtc,
  }) = _SystemStatusDto;

  factory SystemStatusDto.fromJson(Map<String, dynamic> json) =>
      _$SystemStatusDtoFromJson(json);
}

@freezed
abstract class NotificationPreferencesDto with _$NotificationPreferencesDto {
  const factory NotificationPreferencesDto({
    required String userId,
    required bool whale,
    required bool signal,
    required bool order,
    required bool insight,
    @UtcDateTimeConverter() required DateTime updatedAt,
  }) = _NotificationPreferencesDto;

  factory NotificationPreferencesDto.fromJson(Map<String, dynamic> json) =>
      _$NotificationPreferencesDtoFromJson(json);
}

@freezed
abstract class PushDeviceRequest with _$PushDeviceRequest {
  const factory PushDeviceRequest({
    required String userId,
    required String platform, // android | ios
    required String token,
    required String appVersion,
  }) = _PushDeviceRequest;

  factory PushDeviceRequest.fromJson(Map<String, dynamic> json) =>
      _$PushDeviceRequestFromJson(json);
}

// ===== 4. GATEWAY INTERFACE & RESULT =====

sealed class Result<T, E> {
  const Result();

  bool get isSuccess => this is Success<T, E>;
  T? get valueOrNull => switch (this) {
    Success<T, E>(:final value) => value,
    Err<T, E>() => null,
  };
  E? get errorOrNull => switch (this) {
    Success<T, E>() => null,
    Err<T, E>(:final error) => error,
  };

  R fold<R>(R Function(T value) onSuccess, R Function(E error) onError) =>
      switch (this) {
        Success<T, E>(:final value) => onSuccess(value),
        Err<T, E>(:final error) => onError(error),
      };
}

final class Success<T, E> extends Result<T, E> {
  const Success(this.value);
  final T value;
}

final class Err<T, E> extends Result<T, E> {
  const Err(this.error);
  final E error;
}

/// State of the Supabase Realtime notification link.
///
/// [paused] means the channel errored, timed out, closed, or the realtime
/// token could not be fetched. It drives the D-17 "Live alerts paused -
/// reconnecting..." indicator.
enum RealtimeLinkState { connecting, live, paused }

/// Caches the short-lived Supabase realtime token and coalesces concurrent
/// fetches so N simultaneous operations trigger exactly one network call.
///
/// The token value is never logged.
class RealtimeTokenCache {
  RealtimeTokenCache({
    required Future<Result<RealtimeTokenResponse, Failure>> Function() fetch,
    DateTime Function()? clock,
    Duration minRemaining = const Duration(seconds: 60),
  }) : _fetch = fetch,
       _clock = clock ?? (() => DateTime.now().toUtc()),
       _minRemaining = minRemaining;

  final Future<Result<RealtimeTokenResponse, Failure>> Function() _fetch;
  final DateTime Function() _clock;
  final Duration _minRemaining;

  RealtimeTokenResponse? _current;
  Future<RealtimeTokenResponse?>? _inFlight;

  /// Bumped by [clear]; a fetch started under an older epoch never writes
  /// [_current] and resolves to `null` (CR-03: a sign-out during an
  /// in-flight fetch must not hand user A's token to user B).
  int _epoch = 0;

  RealtimeTokenResponse? get current => _current;

  Future<RealtimeTokenResponse?> ensure() {
    final cur = _current;
    if (cur != null && cur.expiresAt.difference(_clock()) > _minRemaining) {
      return Future.value(cur);
    }
    final existing = _inFlight;
    if (existing != null) return existing;
    final epoch = _epoch;
    late final Future<RealtimeTokenResponse?> future;
    // whenComplete always runs asynchronously, so `_inFlight` is assigned
    // before it is cleared even when `_fetch` throws synchronously.
    future = _doFetch(epoch).whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    });
    _inFlight = future;
    return future;
  }

  Future<RealtimeTokenResponse?> _doFetch(int epoch) async {
    final res = await _fetch();
    if (epoch != _epoch) return null;
    return res.fold((t) {
      _current = t;
      return t;
    }, (_) => null);
  }

  /// Drops the cached token and detaches any in-flight fetch.
  void clear() {
    _epoch++;
    _current = null;
    _inFlight = null;
  }
}

/// Inbox ordering: newest `createdAt` first, `id` descending as a stable
/// tie-breaker (matches the Supabase `order(created_at).order(id)` keyset,
/// WR-06).
int compareAlertsNewestFirst(AlertItemDto a, AlertItemDto b) {
  final byTime = b.createdAt.compareTo(a.createdAt);
  return byTime != 0 ? byTime : b.id.compareTo(a.id);
}

/// App-level realtime reconnect delay: 2 s base doubled per attempt
/// (2, 4, 8, 16, 32, 60...), +/-20% jitter, clamped to 1..60 s.
/// (Backoff shape is the Claude's-discretion choice from CONTEXT.)
Duration realtimeReconnectDelay(int attempt, {Random? random}) {
  final rng = random ?? Random();
  final a = attempt < 0 ? 0 : (attempt > 10 ? 10 : attempt);
  final baseMs = 2000 * (1 << a);
  final jitter = 1 + (rng.nextDouble() * 0.4 - 0.2);
  final ms = (baseMs * jitter).round().clamp(1000, 60000);
  return Duration(milliseconds: ms);
}

enum GatewayConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting,
}

enum MockScenario {
  normal,
  slowNetwork,
  stale,
  offline,
  serverError,
  orderTimeout,
  criticalRisk,
  sessionExpired,
  rateLimited,
  mfaRequired,
}

abstract interface class BackendGateway {
  // Streams & session events
  Stream<GatewayConnectionState> get connectionStateStream;
  Stream<PriceTickDto> get priceTicksStream;
  Stream<OnchainTransferDto> get onchainStream;
  Stream<OrderDto> get orderUpdatesStream;
  Stream<AlertItemDto> get alertsStream;
  Stream<void> get sessionExpiredStream;

  // Token management
  void setTokens(AuthTokensDto? tokens);

  // Auth & profile
  Future<Result<OAuthRequest?, Failure>> acquireOAuthCredential(
    String provider,
  );
  Future<Result<LoginResponse, Failure>> login(LoginRequest request);
  Future<Result<LoginResponse, Failure>> register(RegisterRequest request);
  Future<Result<LoginResponse, Failure>> oauthLogin(
    String provider,
    OAuthRequest request,
  );
  Future<Result<AuthTokensDto, Failure>> refreshToken(RefreshRequest request);
  Future<Result<LoginResponse, Failure>> verifyMfa(MfaVerifyRequest request);
  Future<Result<MfaEnableResponse, Failure>> enableMfa();
  Future<Result<void, Failure>> disableMfa(MfaDisableRequest request);
  Future<Result<void, Failure>> recoverAccount(RecoverRequest request);
  Future<Result<void, Failure>> logout();
  Future<Result<RealtimeTokenResponse, Failure>> getRealtimeToken();
  Future<Result<UserProfileDto, Failure>> getProfile();
  Future<Result<UserProfileDto, Failure>> updateProfile(
    UpdateProfileRequest request,
  );

  // Markets
  Future<Result<List<MarketAssetDto>, Failure>> getMarkets({String? query});
  Future<Result<MarketAssetDto, Failure>> getMarketDetail(String symbol);
  Future<Result<List<OhlcCandleDto>, Failure>> getMarketOhlc(
    String symbol, {
    required String interval,
  });

  // On-chain
  Future<Result<List<OnchainTransferDto>, Failure>> getOnchainTransfers();
  Future<Result<TransferCommentaryDto, Failure>> getTransferCommentary(
    String transferId,
  );
  Future<Result<List<WatchlistEntryDto>, Failure>> getWatchlist();
  Future<Result<WatchlistEntryDto, Failure>> addWatchlist(
    AddWatchlistRequest request,
  );
  Future<Result<void, Failure>> removeWatchlist(String address);
  Future<Result<WalletDetailDto, Failure>> getWalletDetail(String address);
  Future<Result<ClusterGraphDto, Failure>> getClusters();

  // Sentiment & news
  Future<Result<List<SentimentCellDto>, Failure>> getSentimentHeatmap({
    String? sector,
    String? range,
  });
  Future<Result<GeoImpactDto, Failure>> getGeoImpact();
  Future<Result<List<TrendingTopicDto>, Failure>> getTrendingTopics();
  Future<Result<List<NewsItemDto>, Failure>> getNews({String? symbol});

  // Forecast & signals
  Future<Result<ForecastDto, Failure>> getForecast(String symbol);
  Future<Result<VolatilityDto, Failure>> getVolatility(String symbol);
  Future<Result<ReportExportDto, Failure>> generateTokenReport(String symbol);
  Future<Result<List<SignalSubscriptionDto>, Failure>> getSignalSubscriptions();
  Future<Result<SignalSubscriptionDto, Failure>> subscribeSignal(
    SubscribeSignalRequest request,
  );
  Future<Result<void, Failure>> unsubscribeSignal(String symbol);

  // Risk & fraud
  Future<Result<RiskAssessmentDto, Failure>> getRiskAssessment(
    String tokenAddress,
  );
  Future<Result<RiskAssessmentDto, Failure>> scanContract(
    ContractScanRequest request,
  );
  Future<Result<void, Failure>> reportSuspiciousToken(
    ReportSuspiciousTokenRequest request,
  );

  // Alerts detail (FastAPI) + Inbox/Realtime/Preferences/Push (Supabase)
  Future<Result<AlertDetailDto, Failure>> getAlertDetail(String alertId);
  Future<Result<List<AlertItemDto>, Failure>> getNotifications(
    String userId, {
    DateTime? since,
    DateTime? before,
    String? beforeId,
    int? limit,
  });
  Future<Result<void, Failure>> markNotificationRead(String notificationId);
  Future<Result<void, Failure>> markAllNotificationsRead(String userId);
  Stream<AlertItemDto> subscribeSupabaseNotifications(String userId);
  Stream<RealtimeLinkState> get realtimeStatusStream;
  RealtimeLinkState get realtimeStatus;
  Future<void> unsubscribeNotifications();
  Future<Result<NotificationPreferencesDto, Failure>>
  getNotificationPreferences(String userId);
  Future<Result<NotificationPreferencesDto, Failure>>
  saveNotificationPreferences(NotificationPreferencesDto prefs);
  Future<Result<void, Failure>> upsertPushDevice(PushDeviceRequest device);
  Future<Result<void, Failure>> deletePushDevice(String token);

  // Research & insights
  Future<Result<ResearchBriefDto, Failure>> sendResearchChat(
    ResearchChatRequest request,
  );
  Future<Result<List<ResearchBriefDto>, Failure>> getResearchHistory();
  Future<Result<ReportExportDto, Failure>> exportResearchReport(
    ResearchExportRequest request,
  );
  Future<Result<List<InsightItemDto>, Failure>> getInsights();

  // Exchange, orders & portfolio
  Future<Result<ExchangeConnectionDto?, Failure>> getExchangeConnection();
  Future<Result<ExchangeConnectionDto, Failure>> connectExchange(
    ConnectExchangeRequest request,
  );
  Future<Result<void, Failure>> disconnectExchange();
  Future<Result<OrderDto, Failure>> placeOrder(PlaceOrderRequest request);
  Future<Result<List<OrderDto>, Failure>> getOpenOrders();
  Future<Result<List<OrderDto>, Failure>> getOrderHistory();
  Future<Result<OrderDto, Failure>> getOrderStatus(String clientOrderId);
  Future<Result<OrderDto, Failure>> cancelOrder(String clientOrderId);
  Future<Result<PortfolioDto, Failure>> getPortfolio();

  // Audit & system
  Future<Result<void, Failure>> sendAuditEvent(AuditEventRequest request);
  Future<Result<SystemStatusDto, Failure>> getSystemStatus();

  void dispose();
}

// ===== 5. HTTP BACKEND GATEWAY & 5b. SUPABASE SECTION =====

typedef WsConnector = WebSocketChannel Function(Uri uri);

class HttpBackendGateway implements BackendGateway {
  HttpBackendGateway({
    Dio? dio,
    Dio? refreshDio,
    WsConnector? wsConnector,
    SupabaseClient? supabaseClient,
    Duration Function(int attempt)? backoffDelay,
    bool connectWebSockets = false,
  }) : _wsConnector = wsConnector ?? WebSocketChannel.connect,
       _supabaseOverride = supabaseClient,
       _backoffDelay = backoffDelay ?? _defaultBackoff {
    _dio =
        dio ??
        Dio(
          BaseOptions(
            baseUrl: BackendConfig.apiBaseUrl,
            connectTimeout: BackendConfig.connectTimeout,
            receiveTimeout: BackendConfig.receiveTimeout,
            headers: const {'Accept': 'application/json'},
          ),
        );
    _refreshDio =
        refreshDio ??
        Dio(
          BaseOptions(
            baseUrl: BackendConfig.apiBaseUrl,
            connectTimeout: BackendConfig.connectTimeout,
            receiveTimeout: BackendConfig.receiveTimeout,
            headers: const {'Accept': 'application/json'},
          ),
        );
    _installInterceptors();
    if (connectWebSockets) {
      connectStreams();
    }
  }

  late final Dio _dio;
  late final Dio _refreshDio;
  final WsConnector _wsConnector;
  final SupabaseClient? _supabaseOverride;
  final Duration Function(int attempt) _backoffDelay;

  AuthTokensDto? _tokens;
  Completer<bool>? _refreshInFlight;
  Timer? _realtimeRefreshTimer;
  RealtimeChannel? _notificationsChannel;
  Timer? _realtimeRetryTimer;
  int _realtimeRetryAttempt = 0;
  String? _realtimeUserId;
  String? _appliedRealtimeToken;

  /// Bumped by every channel open and by [unsubscribeNotifications]. Opens
  /// bail after each await, and channel callbacks are ignored, once their
  /// generation is superseded (CR-02).
  int _channelGeneration = 0;

  /// Single-flight guard for [_openNotificationsChannel] (CR-02).
  Future<void>? _channelOpening;
  bool _channelReopenRequested = false;

  /// Bumped on unsubscribe so an in-flight [_ensureSupabaseAuth] started for
  /// a previous session never re-applies its token (CR-03).
  int _supabaseAuthEpoch = 0;
  RealtimeLinkState _realtimeStatus = RealtimeLinkState.connecting;
  final StreamController<RealtimeLinkState> _realtimeStatusController =
      StreamController<RealtimeLinkState>.broadcast();
  late final RealtimeTokenCache _tokenCache = RealtimeTokenCache(
    fetch: getRealtimeToken,
  );

  final StreamController<void> _sessionExpiredController =
      StreamController<void>.broadcast();
  final StreamController<GatewayConnectionState> _connStateController =
      StreamController<GatewayConnectionState>.broadcast();
  final StreamController<PriceTickDto> _priceTicksController =
      StreamController<PriceTickDto>.broadcast();
  final StreamController<OnchainTransferDto> _onchainController =
      StreamController<OnchainTransferDto>.broadcast();
  final StreamController<OrderDto> _ordersController =
      StreamController<OrderDto>.broadcast();
  final StreamController<AlertItemDto> _alertsController =
      StreamController<AlertItemDto>.broadcast();

  late final _WsManager _wsManager = _WsManager(
    wsBaseUrl: BackendConfig.wsBaseUrl,
    connector: _wsConnector,
    backoffDelay: _backoffDelay,
    onStateChanged: (s) {
      if (!_connStateController.isClosed) _connStateController.add(s);
    },
    onMessage: _handleWsMessage,
  );

  static final Random _rng = Random.secure();

  static String _newRequestId() {
    final bytes = List<int>.generate(16, (_) => _rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static Duration _defaultBackoff(int attempt) {
    final baseMs = BackendConfig.retryBaseDelay.inMilliseconds * (1 << attempt);
    final cappedMs = min(baseMs, BackendConfig.retryMaxDelay.inMilliseconds);
    final jitterMs = _rng.nextInt(max(1, (cappedMs * 0.25).round()));
    return Duration(milliseconds: cappedMs + jitterMs);
  }

  SupabaseClient? get _supabase {
    if (_supabaseOverride != null) return _supabaseOverride;
    if (!SupabaseConfig.isConfigured) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  @override
  void setTokens(AuthTokensDto? tokens) {
    _tokens = tokens;
    if (tokens == null) _clearSupabaseCredentials();
  }

  /// Drops every trace of the signed-out user's realtime JWT (CR-03). Safe
  /// to call repeatedly; the channel itself is torn down by
  /// [unsubscribeNotifications].
  void _clearSupabaseCredentials() {
    _supabaseAuthEpoch++;
    _realtimeRefreshTimer?.cancel();
    _realtimeRefreshTimer = null;
    _tokenCache.clear();
    _appliedRealtimeToken = null;
    _resetSupabaseAuth();
  }

  void connectStreams() {
    _wsManager.subscribe(Endpoints.wsPrices);
    _wsManager.subscribe(Endpoints.wsOnchain);
    _wsManager.subscribe(Endpoints.wsOrders);
    _wsManager.subscribe(Endpoints.wsAlerts);
  }

  /// Exposes WebSocket subscription for deterministic reconnect testing.
  void subscribeChannel(String channelPath) =>
      _wsManager.subscribe(channelPath);

  void _installInterceptors() {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.extra['_startedAt'] = DateTime.now().toUtc();
          options.headers['X-Request-Id'] ??= _newRequestId();
          final token = _tokens?.accessToken;
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onResponse: (response, handler) {
          _logHttp(response.requestOptions, response.statusCode);
          handler.next(response);
        },
        onError: (err, handler) async {
          _logHttp(err.requestOptions, err.response?.statusCode);

          // Single-flight token refresh on 401.
          if (err.response?.statusCode == 401 &&
              err.requestOptions.extra['_retriedAuth'] != true &&
              err.requestOptions.path != Endpoints.refresh) {
            final refreshed = await _refreshSingleFlight();
            if (refreshed) {
              final opts = err.requestOptions;
              opts.extra['_retriedAuth'] = true;
              opts.headers['Authorization'] = 'Bearer ${_tokens!.accessToken}';
              try {
                final retried = await _dio.fetch<dynamic>(opts);
                return handler.resolve(retried);
              } on DioException catch (retryErr) {
                return handler.next(retryErr);
              }
            }
          }

          // GET-only exponential backoff retry.
          final method = err.requestOptions.method.toUpperCase();
          final attempt =
              (err.requestOptions.extra['_retryAttempt'] as int?) ?? 0;
          if (method == 'GET' &&
              attempt < BackendConfig.maxRetries &&
              _isTransientForRetry(err)) {
            await Future<void>.delayed(_backoffDelay(attempt));
            final opts = err.requestOptions;
            opts.extra['_retryAttempt'] = attempt + 1;
            try {
              final retried = await _dio.fetch<dynamic>(opts);
              return handler.resolve(retried);
            } on DioException catch (retryErr) {
              return handler.next(retryErr);
            }
          }

          handler.next(err);
        },
      ),
    );
  }

  bool _isTransientForRetry(DioException err) {
    if (err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.type == DioExceptionType.connectionError) {
      return true;
    }
    final status = err.response?.statusCode ?? 0;
    return status == 502 || status == 503 || status == 504;
  }

  Future<bool> _refreshSingleFlight() async {
    if (_refreshInFlight != null) {
      return _refreshInFlight!.future;
    }
    final refreshTokenValue = _tokens?.refreshToken;
    if (refreshTokenValue == null || refreshTokenValue.isEmpty) {
      if (!_sessionExpiredController.isClosed) {
        _sessionExpiredController.add(null);
      }
      return false;
    }

    final completer = Completer<bool>();
    _refreshInFlight = completer;
    try {
      final resp = await _refreshDio.post<Map<String, dynamic>>(
        Endpoints.refresh,
        data: RefreshRequest(refreshToken: refreshTokenValue).toJson(),
      );
      final data = resp.data;
      if (data == null) {
        throw const FormatException('Empty refresh response');
      }
      _tokens = AuthTokensDto.fromJson(data);
      completer.complete(true);
      return true;
    } catch (e, s) {
      log.warning('Single-flight token refresh failed: $e');
      log.error('Refresh trace', e, s);
      _tokens = null;
      if (!_sessionExpiredController.isClosed) {
        _sessionExpiredController.add(null);
      }
      completer.complete(false);
      return false;
    } finally {
      _refreshInFlight = null;
    }
  }

  void _logHttp(RequestOptions req, int? status) {
    final started = req.extra['_startedAt'] as DateTime?;
    final ms = started == null
        ? 0
        : DateTime.now().toUtc().difference(started).inMilliseconds;
    final reqId = req.headers['X-Request-Id'] ?? '-';
    log.info(
      '${req.method} ${req.path} -> ${status ?? "ERR"} (${ms}ms) [$reqId]',
    );
  }

  Failure _mapDioException(DioException e, {String? clientOrderId}) {
    if (clientOrderId != null &&
        (e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.sendTimeout)) {
      return UnknownExecutionFailure(clientOrderId);
    }

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.connectionError ||
        e.error is SocketException) {
      return const NetworkFailure();
    }

    final resp = e.response;
    if (resp != null && resp.statusCode != null) {
      final status = resp.statusCode!;
      Map<String, String>? fieldErrors;
      final body = resp.data;
      if (body is Map<String, dynamic>) {
        final rawFields = body['fieldErrors'] ?? body['errors'];
        if (rawFields is Map) {
          fieldErrors = rawFields.map(
            (k, v) => MapEntry(k.toString(), v.toString()),
          );
        }
        final exCode = body['exchangeCode'] as String?;
        final exMsg = body['message'] as String?;
        if (exCode != null && exMsg != null) {
          return ExchangeFailure(exCode, exMsg);
        }
      }
      final retryHeader = resp.headers.value('Retry-After');
      final retrySec = retryHeader == null ? null : int.tryParse(retryHeader);
      return ErrorMapper.fromStatus(
        status,
        fieldErrors: fieldErrors,
        retryAfterSeconds: retrySec,
      );
    }

    return ErrorMapper.fromError(e.error ?? e);
  }

  Future<Result<T, Failure>> _guard<T>(
    Future<T> Function() run, {
    String? clientOrderId,
  }) async {
    try {
      return Success(await run());
    } on Failure catch (f) {
      return Err(f);
    } on DioException catch (e) {
      final f = _mapDioException(e, clientOrderId: clientOrderId);
      log.error('Gateway DioException mapped', f);
      return Err(f);
    } catch (e, s) {
      final f = ErrorMapper.fromError(e);
      log.error('Gateway error mapped', f, s);
      return Err(f);
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    throw const FormatException('Expected JSON object');
  }

  List<dynamic> _asList(dynamic data) {
    if (data is List<dynamic>) return data;
    if (data is Map<String, dynamic> && data['items'] is List<dynamic>) {
      return data['items'] as List<dynamic>;
    }
    throw const FormatException('Expected JSON list');
  }

  void _handleWsMessage(String channel, dynamic raw) {
    try {
      final decoded = raw is String ? jsonDecode(raw) : raw;
      if (decoded is! Map<String, dynamic>) return;
      if (decoded['type'] == 'pong') return;
      if (channel == Endpoints.wsPrices) {
        _priceTicksController.add(PriceTickDto.fromJson(decoded));
      } else if (channel == Endpoints.wsOnchain) {
        _onchainController.add(OnchainTransferDto.fromJson(decoded));
      } else if (channel == Endpoints.wsOrders) {
        _ordersController.add(OrderDto.fromJson(decoded));
      } else if (channel == Endpoints.wsAlerts) {
        _alertsController.add(AlertItemDto.fromJson(decoded));
      }
    } catch (e, s) {
      log.warning('WS message parse failed on $channel: $e');
      log.error('WS parse stack', e, s);
    }
  }

  // --- Streams ---
  @override
  Stream<GatewayConnectionState> get connectionStateStream =>
      _connStateController.stream;
  @override
  Stream<PriceTickDto> get priceTicksStream => _priceTicksController.stream;
  @override
  Stream<OnchainTransferDto> get onchainStream => _onchainController.stream;
  @override
  Stream<OrderDto> get orderUpdatesStream => _ordersController.stream;
  @override
  Stream<AlertItemDto> get alertsStream => _alertsController.stream;
  @override
  Stream<void> get sessionExpiredStream => _sessionExpiredController.stream;

  // --- Auth & Profile ---
  @override
  Future<Result<OAuthRequest?, Failure>> acquireOAuthCredential(
    String provider,
  ) => _guard(() async {
    // Real OAuth provider SDK integration hooks here when USE_MOCK=false.
    throw const UnexpectedFailure(
      'OAuth client IDs are not configured in this build.',
    );
  });

  @override
  Future<Result<LoginResponse, Failure>> login(LoginRequest request) =>
      _guard(() async {
        final r = await _dio.post<dynamic>(
          Endpoints.login,
          data: request.toJson(),
        );
        final res = LoginResponse.fromJson(_asMap(r.data));
        if (res.tokens != null) _tokens = res.tokens;
        return res;
      });

  @override
  Future<Result<LoginResponse, Failure>> register(RegisterRequest request) =>
      _guard(() async {
        final r = await _dio.post<dynamic>(
          Endpoints.register,
          data: request.toJson(),
        );
        final res = LoginResponse.fromJson(_asMap(r.data));
        if (res.tokens != null) _tokens = res.tokens;
        return res;
      });

  @override
  Future<Result<LoginResponse, Failure>> oauthLogin(
    String provider,
    OAuthRequest request,
  ) => _guard(() async {
    final r = await _dio.post<dynamic>(
      Endpoints.oauth(provider),
      data: request.toJson(),
    );
    final res = LoginResponse.fromJson(_asMap(r.data));
    if (res.tokens != null) _tokens = res.tokens;
    return res;
  });

  @override
  Future<Result<AuthTokensDto, Failure>> refreshToken(RefreshRequest request) =>
      _guard(() async {
        final r = await _refreshDio.post<dynamic>(
          Endpoints.refresh,
          data: request.toJson(),
        );
        final tokens = AuthTokensDto.fromJson(_asMap(r.data));
        _tokens = tokens;
        return tokens;
      });

  @override
  Future<Result<LoginResponse, Failure>> verifyMfa(MfaVerifyRequest request) =>
      _guard(() async {
        final r = await _dio.post<dynamic>(
          Endpoints.mfaVerify,
          data: request.toJson(),
        );
        final res = LoginResponse.fromJson(_asMap(r.data));
        if (res.tokens != null) _tokens = res.tokens;
        return res;
      });

  @override
  Future<Result<MfaEnableResponse, Failure>> enableMfa() => _guard(() async {
    final r = await _dio.post<dynamic>(Endpoints.mfaEnable);
    return MfaEnableResponse.fromJson(_asMap(r.data));
  });

  @override
  Future<Result<void, Failure>> disableMfa(MfaDisableRequest request) =>
      _guard(() async {
        await _dio.post<dynamic>(Endpoints.mfaDisable, data: request.toJson());
      });

  @override
  Future<Result<void, Failure>> recoverAccount(RecoverRequest request) =>
      _guard(() async {
        await _dio.post<dynamic>(Endpoints.recover, data: request.toJson());
      });

  @override
  Future<Result<void, Failure>> logout() => _guard(() async {
    try {
      await _dio.post<dynamic>(Endpoints.logout);
    } finally {
      // Local teardown must happen even when the server call fails (CR-03).
      _tokens = null;
      await unsubscribeNotifications();
    }
  });

  @override
  Future<Result<RealtimeTokenResponse, Failure>> getRealtimeToken() =>
      _guard(() async {
        final r = await _dio.post<dynamic>(Endpoints.realtimeToken);
        return RealtimeTokenResponse.fromJson(_asMap(r.data));
      });

  @override
  Future<Result<UserProfileDto, Failure>> getProfile() => _guard(() async {
    final r = await _dio.get<dynamic>(Endpoints.me);
    return UserProfileDto.fromJson(_asMap(r.data));
  });

  @override
  Future<Result<UserProfileDto, Failure>> updateProfile(
    UpdateProfileRequest request,
  ) => _guard(() async {
    final r = await _dio.patch<dynamic>(Endpoints.me, data: request.toJson());
    return UserProfileDto.fromJson(_asMap(r.data));
  });

  // --- Markets ---
  @override
  Future<Result<List<MarketAssetDto>, Failure>> getMarkets({String? query}) =>
      _guard(() async {
        final r = await _dio.get<dynamic>(
          Endpoints.markets,
          queryParameters: query == null ? null : {'q': query},
        );
        return _asList(
          r.data,
        ).map((e) => MarketAssetDto.fromJson(_asMap(e))).toList();
      });

  @override
  Future<Result<MarketAssetDto, Failure>> getMarketDetail(String symbol) =>
      _guard(() async {
        final r = await _dio.get<dynamic>(Endpoints.marketDetail(symbol));
        return MarketAssetDto.fromJson(_asMap(r.data));
      });

  @override
  Future<Result<List<OhlcCandleDto>, Failure>> getMarketOhlc(
    String symbol, {
    required String interval,
  }) => _guard(() async {
    final r = await _dio.get<dynamic>(
      Endpoints.marketOhlc(symbol),
      queryParameters: {'interval': interval},
    );
    return _asList(
      r.data,
    ).map((e) => OhlcCandleDto.fromJson(_asMap(e))).toList();
  });

  // --- On-chain ---
  @override
  Future<Result<List<OnchainTransferDto>, Failure>> getOnchainTransfers() =>
      _guard(() async {
        final r = await _dio.get<dynamic>(Endpoints.onchainTransfers);
        return _asList(
          r.data,
        ).map((e) => OnchainTransferDto.fromJson(_asMap(e))).toList();
      });

  @override
  Future<Result<TransferCommentaryDto, Failure>> getTransferCommentary(
    String transferId,
  ) => _guard(() async {
    final r = await _dio.get<dynamic>(
      Endpoints.onchainTransferCommentary(transferId),
    );
    return TransferCommentaryDto.fromJson(_asMap(r.data));
  });

  @override
  Future<Result<List<WatchlistEntryDto>, Failure>> getWatchlist() =>
      _guard(() async {
        final r = await _dio.get<dynamic>(Endpoints.onchainWatchlist);
        return _asList(
          r.data,
        ).map((e) => WatchlistEntryDto.fromJson(_asMap(e))).toList();
      });

  @override
  Future<Result<WatchlistEntryDto, Failure>> addWatchlist(
    AddWatchlistRequest request,
  ) => _guard(() async {
    final r = await _dio.post<dynamic>(
      Endpoints.onchainWatchlist,
      data: request.toJson(),
    );
    return WatchlistEntryDto.fromJson(_asMap(r.data));
  });

  @override
  Future<Result<void, Failure>> removeWatchlist(String address) =>
      _guard(() async {
        await _dio.delete<dynamic>(Endpoints.onchainWatchlistItem(address));
      });

  @override
  Future<Result<WalletDetailDto, Failure>> getWalletDetail(String address) =>
      _guard(() async {
        final r = await _dio.get<dynamic>(Endpoints.onchainWallet(address));
        return WalletDetailDto.fromJson(_asMap(r.data));
      });

  @override
  Future<Result<ClusterGraphDto, Failure>> getClusters() => _guard(() async {
    final r = await _dio.get<dynamic>(Endpoints.onchainClusters);
    return ClusterGraphDto.fromJson(_asMap(r.data));
  });

  // --- Sentiment & News ---
  @override
  Future<Result<List<SentimentCellDto>, Failure>> getSentimentHeatmap({
    String? sector,
    String? range,
  }) => _guard(() async {
    final r = await _dio.get<dynamic>(
      Endpoints.sentimentHeatmap,
      queryParameters: {'sector': ?sector, 'range': ?range},
    );
    return _asList(
      r.data,
    ).map((e) => SentimentCellDto.fromJson(_asMap(e))).toList();
  });

  @override
  Future<Result<GeoImpactDto, Failure>> getGeoImpact() => _guard(() async {
    final r = await _dio.get<dynamic>(Endpoints.sentimentGeoImpact);
    return GeoImpactDto.fromJson(_asMap(r.data));
  });

  @override
  Future<Result<List<TrendingTopicDto>, Failure>> getTrendingTopics() =>
      _guard(() async {
        final r = await _dio.get<dynamic>(Endpoints.sentimentTopics);
        return _asList(
          r.data,
        ).map((e) => TrendingTopicDto.fromJson(_asMap(e))).toList();
      });

  @override
  Future<Result<List<NewsItemDto>, Failure>> getNews({String? symbol}) =>
      _guard(() async {
        final r = await _dio.get<dynamic>(
          Endpoints.news,
          queryParameters: symbol == null ? null : {'symbol': symbol},
        );
        return _asList(
          r.data,
        ).map((e) => NewsItemDto.fromJson(_asMap(e))).toList();
      });

  // --- Forecast & Signals ---
  @override
  Future<Result<ForecastDto, Failure>> getForecast(String symbol) =>
      _guard(() async {
        final r = await _dio.get<dynamic>(Endpoints.forecast(symbol));
        return ForecastDto.fromJson(_asMap(r.data));
      });

  @override
  Future<Result<VolatilityDto, Failure>> getVolatility(String symbol) =>
      _guard(() async {
        final r = await _dio.get<dynamic>(Endpoints.forecastVolatility(symbol));
        return VolatilityDto.fromJson(_asMap(r.data));
      });

  @override
  Future<Result<ReportExportDto, Failure>> generateTokenReport(String symbol) =>
      _guard(() async {
        final r = await _dio.post<dynamic>(Endpoints.tokenReport(symbol));
        return ReportExportDto.fromJson(_asMap(r.data));
      });

  @override
  Future<Result<List<SignalSubscriptionDto>, Failure>>
  getSignalSubscriptions() => _guard(() async {
    final r = await _dio.get<dynamic>(Endpoints.signalSubscriptions);
    return _asList(
      r.data,
    ).map((e) => SignalSubscriptionDto.fromJson(_asMap(e))).toList();
  });

  @override
  Future<Result<SignalSubscriptionDto, Failure>> subscribeSignal(
    SubscribeSignalRequest request,
  ) => _guard(() async {
    final r = await _dio.post<dynamic>(
      Endpoints.signalSubscriptions,
      data: request.toJson(),
    );
    return SignalSubscriptionDto.fromJson(_asMap(r.data));
  });

  @override
  Future<Result<void, Failure>> unsubscribeSignal(String symbol) =>
      _guard(() async {
        await _dio.delete<dynamic>(Endpoints.signalSubscription(symbol));
      });

  // --- Risk & Fraud ---
  @override
  Future<Result<RiskAssessmentDto, Failure>> getRiskAssessment(
    String tokenAddress,
  ) => _guard(() async {
    final r = await _dio.get<dynamic>(Endpoints.risk(tokenAddress));
    return RiskAssessmentDto.fromJson(_asMap(r.data));
  });

  @override
  Future<Result<RiskAssessmentDto, Failure>> scanContract(
    ContractScanRequest request,
  ) => _guard(() async {
    final r = await _dio.post<dynamic>(
      Endpoints.riskScan,
      data: request.toJson(),
    );
    return RiskAssessmentDto.fromJson(_asMap(r.data));
  });

  @override
  Future<Result<void, Failure>> reportSuspiciousToken(
    ReportSuspiciousTokenRequest request,
  ) => _guard(() async {
    await _dio.post<dynamic>(Endpoints.riskReport, data: request.toJson());
  });

  // --- Alerts Detail + Supabase Section (5b) ---
  @override
  Future<Result<AlertDetailDto, Failure>> getAlertDetail(String alertId) =>
      _guard(() async {
        final r = await _dio.get<dynamic>(Endpoints.alertDetail(alertId));
        return AlertDetailDto.fromJson(_asMap(r.data));
      });

  void _setRealtimeStatus(RealtimeLinkState s) {
    if (_realtimeStatus == s) return;
    _realtimeStatus = s;
    if (!_realtimeStatusController.isClosed) _realtimeStatusController.add(s);
  }

  @override
  Stream<RealtimeLinkState> get realtimeStatusStream =>
      _realtimeStatusController.stream;

  @override
  RealtimeLinkState get realtimeStatus => _realtimeStatus;

  void _scheduleRealtimeRetry() {
    if (_realtimeUserId == null) return;
    _realtimeRetryTimer?.cancel();
    _realtimeRetryTimer = Timer(
      realtimeReconnectDelay(_realtimeRetryAttempt++),
      _requestOpenNotificationsChannel,
    );
  }

  /// Single-flight entry point for opening the notifications channel
  /// (CR-02). While an open is in flight, further requests are coalesced;
  /// [force] requests (new subscription intent) re-run once it settles.
  void _requestOpenNotificationsChannel({bool force = false}) {
    if (_channelOpening != null) {
      if (force) _channelReopenRequested = true;
      return;
    }
    late final Future<void> opening;
    opening = _openNotificationsChannel()
        .catchError((Object e) {
          log.warning('Realtime channel open failed: ${e.runtimeType}');
          if (_realtimeUserId != null) {
            _setRealtimeStatus(RealtimeLinkState.paused);
            _scheduleRealtimeRetry();
          }
        })
        .whenComplete(() {
          if (identical(_channelOpening, opening)) _channelOpening = null;
          if (_channelReopenRequested) {
            _channelReopenRequested = false;
            _requestOpenNotificationsChannel();
          }
        });
    _channelOpening = opening;
  }

  Future<void> _setRealtimeAuthSafely(SupabaseClient client, String token) {
    return client.realtime.setAuth(token).catchError((Object e) {
      log.warning('Realtime setAuth failed: ${e.runtimeType}');
    });
  }

  /// Applies the minted realtime JWT to the Supabase client. Returns `false`
  /// (without any network call) when signed out (CR-01), and never applies a
  /// token whose fetch was superseded by a sign-out (CR-03).
  Future<bool> _ensureSupabaseAuth() async {
    final client = _supabase;
    if (client == null) return false;
    if (_tokens == null) return false;
    final epoch = _supabaseAuthEpoch;
    final rt = await _tokenCache.ensure();
    if (epoch != _supabaseAuthEpoch || _tokens == null) return false;
    if (rt == null) {
      log.warning('Supabase realtime token unavailable');
      if (_realtimeUserId != null) {
        _setRealtimeStatus(RealtimeLinkState.paused);
        _scheduleRealtimeRetry();
      }
      return false;
    }
    if (rt.token != _appliedRealtimeToken) {
      _appliedRealtimeToken = rt.token;
      unawaited(_setRealtimeAuthSafely(client, rt.token));
      // `SupabaseClient.headers` getter is unmodifiable; use the setter so
      // rest/storage/functions/realtime clients all pick up the JWT.
      client.headers = {
        ...client.headers,
        'Authorization': 'Bearer ${rt.token}',
      };
      _realtimeRefreshTimer?.cancel();
      final refreshIn = rt.expiresAt
          .difference(DateTime.now().toUtc())
          .inSeconds
          .clamp(30, 3600);
      _realtimeRefreshTimer = Timer(
        Duration(seconds: (refreshIn * 0.8).round()),
        () {
          if (epoch != _supabaseAuthEpoch) return;
          _tokenCache.clear();
          unawaited(
            _ensureSupabaseAuth().catchError((Object e) {
              log.warning('Realtime token refresh failed: ${e.runtimeType}');
              return false;
            }),
          );
        },
      );
    }
    return true;
  }

  /// Removes the previous user's JWT from the Supabase client and restores
  /// the anon key on the realtime socket (CR-03).
  void _resetSupabaseAuth() {
    final client = _supabase;
    if (client == null) return;
    try {
      if (client.headers.containsKey('Authorization')) {
        client.headers = Map.of(client.headers)..remove('Authorization');
      }
      final anon = SupabaseConfig.anonKey;
      if (anon.isNotEmpty) unawaited(_setRealtimeAuthSafely(client, anon));
    } catch (e) {
      log.warning('Supabase auth reset failed: ${e.runtimeType}');
    }
  }

  /// Supabase client for an authenticated call, or `null` when Supabase is
  /// not configured. Signed out => [UnauthorizedFailure] without hitting
  /// `/auth/realtime-token`, so no spurious session-expired event (CR-01).
  Future<SupabaseClient?> _authedSupabase() async {
    final client = _supabase;
    if (client == null) return null;
    if (_tokens == null) throw const UnauthorizedFailure('Not signed in.');
    await _ensureSupabaseAuth();
    return client;
  }

  @override
  Future<Result<List<AlertItemDto>, Failure>> getNotifications(
    String userId, {
    DateTime? since,
    DateTime? before,
    String? beforeId,
    int? limit,
  }) => _guard(() async {
    final client = await _authedSupabase();
    if (client == null) return const <AlertItemDto>[];
    var q = client
        .from(SupabaseConfig.notificationsTable)
        .select()
        .eq('user_id', userId);
    if (since != null) {
      // Inclusive: equal-timestamp rows are de-duplicated by id client-side
      // (WR-06).
      q = q.gte('created_at', since.toUtc().toIso8601String());
    }
    if (before != null) {
      final ts = before.toUtc().toIso8601String();
      if (beforeId != null && beforeId.isNotEmpty) {
        // Compound keyset cursor (created_at, id) so rows sharing the
        // boundary timestamp are not skipped (WR-06).
        q = q.or(
          'created_at.lt."$ts",'
          'and(created_at.eq."$ts",id.lt."$beforeId")',
        );
      } else {
        q = q.lt('created_at', ts);
      }
    }
    final ordered = q
        .order('created_at', ascending: false)
        .order('id', ascending: false);
    final rows = await (limit != null ? ordered.limit(limit) : ordered);
    return rows
        .map((row) => AlertItemDto.fromJson(_mapSupabaseRow(row)))
        .toList();
  });

  @override
  Future<Result<void, Failure>> markAllNotificationsRead(String userId) =>
      _guard(() async {
        final client = await _authedSupabase();
        if (client == null) return;
        await client
            .from(SupabaseConfig.notificationsTable)
            .update({'read_at': DateTime.now().toUtc().toIso8601String()})
            .eq('user_id', userId)
            .isFilter('read_at', null);
      });

  @override
  Future<Result<void, Failure>> markNotificationRead(String notificationId) =>
      _guard(() async {
        final client = await _authedSupabase();
        if (client == null) return;
        await client
            .from(SupabaseConfig.notificationsTable)
            .update({'read_at': DateTime.now().toUtc().toIso8601String()})
            .eq('id', notificationId);
      });

  @override
  Stream<AlertItemDto> subscribeSupabaseNotifications(String userId) {
    _realtimeUserId = userId;
    _realtimeRetryAttempt = 0;
    _realtimeRetryTimer?.cancel();
    _realtimeRetryTimer = null;
    if (_supabase != null) _requestOpenNotificationsChannel(force: true);
    return _alertsController.stream;
  }

  Future<void> _disposeChannel(
    SupabaseClient client,
    RealtimeChannel channel,
  ) async {
    try {
      await channel.unsubscribe();
      await client.removeChannel(channel);
    } catch (e) {
      log.warning('Realtime channel cleanup failed: ${e.runtimeType}');
    }
  }

  Future<void> _openNotificationsChannel() async {
    final generation = ++_channelGeneration;
    final userId = _realtimeUserId;
    final client = _supabase;
    if (userId == null || client == null) return;
    bool superseded() =>
        generation != _channelGeneration || _realtimeUserId != userId;
    // Signed out: no token to mint, no retry loop.
    if (_tokens == null) {
      _setRealtimeStatus(RealtimeLinkState.connecting);
      return;
    }
    if (!await _ensureSupabaseAuth()) return;
    if (superseded()) return;

    final previous = _notificationsChannel;
    _notificationsChannel = null;
    if (previous != null) await _disposeChannel(client, previous);
    if (superseded() || _tokens == null) return;

    final channel = client
        .channel(SupabaseConfig.notificationsChannel(userId))
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: SupabaseConfig.notificationsTable,
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            if (superseded()) return;
            try {
              final dto = AlertItemDto.fromJson(
                _mapSupabaseRow(payload.newRecord),
              );
              if (!_alertsController.isClosed) _alertsController.add(dto);
            } catch (e) {
              log.warning(
                'Realtime notification parse error: ${e.runtimeType}',
              );
            }
          },
        );
    _notificationsChannel = channel;
    channel.subscribe((status, error) {
      // Stale callbacks (old channel closing during reconnect, or anything
      // after unsubscribe) must not flip the link state (CR-02).
      if (superseded() || !identical(_notificationsChannel, channel)) return;
      switch (status) {
        case RealtimeSubscribeStatus.subscribed:
          _realtimeRetryAttempt = 0;
          _setRealtimeStatus(RealtimeLinkState.live);
        case RealtimeSubscribeStatus.channelError:
        case RealtimeSubscribeStatus.timedOut:
        case RealtimeSubscribeStatus.closed:
          _setRealtimeStatus(RealtimeLinkState.paused);
          // IN-05: never log the raw error (may embed URL params / tokens).
          log.warning(
            'Realtime channel ${status.name}'
            '${error == null ? '' : ' (${error.runtimeType})'}',
          );
          _scheduleRealtimeRetry();
      }
    });
  }

  @override
  Future<void> unsubscribeNotifications() async {
    // Invalidate identity synchronously so in-flight opens/auth bail.
    _channelGeneration++;
    _channelReopenRequested = false;
    _realtimeUserId = null;
    _realtimeRetryTimer?.cancel();
    _realtimeRetryTimer = null;
    _clearSupabaseCredentials();
    _setRealtimeStatus(RealtimeLinkState.connecting);
    final channel = _notificationsChannel;
    _notificationsChannel = null;
    final client = _supabase;
    if (channel != null && client != null) {
      await _disposeChannel(client, channel);
    }
  }

  @override
  Future<Result<NotificationPreferencesDto, Failure>>
  getNotificationPreferences(String userId) => _guard(() async {
    final client = await _authedSupabase();
    if (client == null) {
      return NotificationPreferencesDto(
        userId: userId,
        whale: true,
        signal: true,
        order: true,
        insight: true,
        updatedAt: DateTime.now().toUtc(),
      );
    }
    final row = await client
        .from(SupabaseConfig.notificationPreferencesTable)
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    if (row == null) {
      return NotificationPreferencesDto(
        userId: userId,
        whale: true,
        signal: true,
        order: true,
        insight: true,
        updatedAt: DateTime.now().toUtc(),
      );
    }
    return NotificationPreferencesDto(
      userId: row['user_id'] as String,
      whale: row['whale'] as bool? ?? true,
      signal: row['signal'] as bool? ?? true,
      order: row['order'] as bool? ?? true,
      insight: row['insight'] as bool? ?? true,
      updatedAt: DateTime.parse(row['updated_at'] as String).toUtc(),
    );
  });

  @override
  Future<Result<NotificationPreferencesDto, Failure>>
  saveNotificationPreferences(NotificationPreferencesDto prefs) =>
      _guard(() async {
        final client = await _authedSupabase();
        if (client == null) return prefs;
        await client.from(SupabaseConfig.notificationPreferencesTable).upsert({
          'user_id': prefs.userId,
          'whale': prefs.whale,
          'signal': prefs.signal,
          'order': prefs.order,
          'insight': prefs.insight,
          'updated_at': prefs.updatedAt.toUtc().toIso8601String(),
        });
        return prefs;
      });

  @override
  Future<Result<void, Failure>> upsertPushDevice(PushDeviceRequest device) =>
      _guard(() async {
        final client = await _authedSupabase();
        if (client == null) return;
        await client.from(SupabaseConfig.pushDevicesTable).upsert({
          'user_id': device.userId,
          'platform': device.platform,
          'token': device.token,
          'app_version': device.appVersion,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }, onConflict: 'token');
      });

  @override
  Future<Result<void, Failure>> deletePushDevice(String token) =>
      _guard(() async {
        final client = await _authedSupabase();
        if (client == null) return;
        await client
            .from(SupabaseConfig.pushDevicesTable)
            .delete()
            .eq('token', token);
      });

  Map<String, dynamic> _mapSupabaseRow(Map<String, dynamic> row) => {
    'id': row['id'] as String,
    'userId': row['user_id'] as String,
    'type': row['type'] as String,
    'title': row['title'] as String,
    'body': row['body'] as String,
    'entityId': row['entity_id'] as String?,
    'payload': (row['payload'] as Map<String, dynamic>?) ?? const {},
    'createdAt': row['created_at'] as String,
    'readAt': row['read_at'] as String?,
    'dedupeKey': row['dedupe_key'] as String?,
  };

  // --- Research & Insights ---
  @override
  Future<Result<ResearchBriefDto, Failure>> sendResearchChat(
    ResearchChatRequest request,
  ) => _guard(() async {
    final r = await _dio.post<dynamic>(
      Endpoints.researchChat,
      data: request.toJson(),
    );
    return ResearchBriefDto.fromJson(_asMap(r.data));
  });

  @override
  Future<Result<List<ResearchBriefDto>, Failure>> getResearchHistory() =>
      _guard(() async {
        final r = await _dio.get<dynamic>(Endpoints.researchHistory);
        return _asList(
          r.data,
        ).map((e) => ResearchBriefDto.fromJson(_asMap(e))).toList();
      });

  @override
  Future<Result<ReportExportDto, Failure>> exportResearchReport(
    ResearchExportRequest request,
  ) => _guard(() async {
    final r = await _dio.post<dynamic>(
      Endpoints.researchExport,
      data: request.toJson(),
    );
    return ReportExportDto.fromJson(_asMap(r.data));
  });

  @override
  Future<Result<List<InsightItemDto>, Failure>> getInsights() =>
      _guard(() async {
        final r = await _dio.get<dynamic>(Endpoints.insights);
        return _asList(
          r.data,
        ).map((e) => InsightItemDto.fromJson(_asMap(e))).toList();
      });

  // --- Exchange, Orders & Portfolio ---
  @override
  Future<Result<ExchangeConnectionDto?, Failure>> getExchangeConnection() =>
      _guard(() async {
        final r = await _dio.get<dynamic>(Endpoints.exchangeConnection);
        if (r.data == null) return null;
        return ExchangeConnectionDto.fromJson(_asMap(r.data));
      });

  @override
  Future<Result<ExchangeConnectionDto, Failure>> connectExchange(
    ConnectExchangeRequest request,
  ) => _guard(() async {
    final r = await _dio.post<dynamic>(
      Endpoints.exchangeConnection,
      data: request.toJson(),
    );
    return ExchangeConnectionDto.fromJson(_asMap(r.data));
  });

  @override
  Future<Result<void, Failure>> disconnectExchange() => _guard(() async {
    await _dio.delete<dynamic>(Endpoints.exchangeConnection);
  });

  @override
  Future<Result<OrderDto, Failure>> placeOrder(PlaceOrderRequest request) =>
      _guard(() async {
        final r = await _dio.post<dynamic>(
          Endpoints.orders,
          data: request.toJson(),
          options: Options(
            sendTimeout: BackendConfig.orderSubmitTimeout,
            receiveTimeout: BackendConfig.orderSubmitTimeout,
          ),
        );
        return OrderDto.fromJson(_asMap(r.data));
      }, clientOrderId: request.clientOrderId);

  @override
  Future<Result<List<OrderDto>, Failure>> getOpenOrders() => _guard(() async {
    final r = await _dio.get<dynamic>(Endpoints.ordersOpen);
    return _asList(r.data).map((e) => OrderDto.fromJson(_asMap(e))).toList();
  });

  @override
  Future<Result<List<OrderDto>, Failure>> getOrderHistory() => _guard(() async {
    final r = await _dio.get<dynamic>(Endpoints.ordersHistory);
    return _asList(r.data).map((e) => OrderDto.fromJson(_asMap(e))).toList();
  });

  @override
  Future<Result<OrderDto, Failure>> getOrderStatus(String clientOrderId) =>
      _guard(() async {
        final r = await _dio.get<dynamic>(Endpoints.orderById(clientOrderId));
        return OrderDto.fromJson(_asMap(r.data));
      });

  @override
  Future<Result<OrderDto, Failure>> cancelOrder(String clientOrderId) => _guard(
    () async {
      final r = await _dio.delete<dynamic>(Endpoints.orderById(clientOrderId));
      return OrderDto.fromJson(_asMap(r.data));
    },
  );

  @override
  Future<Result<PortfolioDto, Failure>> getPortfolio() => _guard(() async {
    final r = await _dio.get<dynamic>(Endpoints.portfolio);
    return PortfolioDto.fromJson(_asMap(r.data));
  });

  // --- Audit & System ---
  @override
  Future<Result<void, Failure>> sendAuditEvent(AuditEventRequest request) =>
      _guard(() async {
        await _dio.post<dynamic>(Endpoints.auditEvents, data: request.toJson());
      });

  @override
  Future<Result<SystemStatusDto, Failure>> getSystemStatus() =>
      _guard(() async {
        final r = await _dio.get<dynamic>(Endpoints.systemStatus);
        return SystemStatusDto.fromJson(_asMap(r.data));
      });

  @override
  void dispose() {
    _realtimeRefreshTimer?.cancel();
    _realtimeRetryTimer?.cancel();
    _notificationsChannel?.unsubscribe();
    _realtimeStatusController.close();
    _wsManager.dispose();
    _sessionExpiredController.close();
    _connStateController.close();
    _priceTicksController.close();
    _onchainController.close();
    _ordersController.close();
    _alertsController.close();
  }
}

class _WsManager {
  _WsManager({
    required this.wsBaseUrl,
    required this.connector,
    required this.backoffDelay,
    required this.onStateChanged,
    required this.onMessage,
  });

  final String wsBaseUrl;
  final WsConnector connector;
  final Duration Function(int attempt) backoffDelay;
  final void Function(GatewayConnectionState state) onStateChanged;
  final void Function(String channel, dynamic raw) onMessage;

  final Set<String> _activeChannels = <String>{};
  final Map<String, WebSocketChannel> _channels = {};
  final Map<String, StreamSubscription<dynamic>> _subs = {};
  final Map<String, Timer> _heartbeats = {};
  final Map<String, Timer> _reconnectTimers = {};
  final Map<String, int> _attempts = {};
  bool _disposed = false;

  void subscribe(String path) {
    if (_disposed) return;
    _activeChannels.add(path);
    _connectChannel(path, isReconnect: false);
  }

  void _connectChannel(String path, {required bool isReconnect}) {
    if (_disposed || !_activeChannels.contains(path)) return;
    _cleanupChannel(path);

    onStateChanged(
      isReconnect
          ? GatewayConnectionState.reconnecting
          : GatewayConnectionState.connecting,
    );

    try {
      final uri = Uri.parse('$wsBaseUrl$path');
      final ch = connector(uri);
      _channels[path] = ch;
      _attempts[path] = 0;
      onStateChanged(GatewayConnectionState.connected);
      log.info('WebSocket connected: $path');

      ch.sink.add(jsonEncode({'type': 'subscribe', 'channel': path}));
      _heartbeats[path] = Timer.periodic(BackendConfig.wsHeartbeatInterval, (
        _,
      ) {
        try {
          ch.sink.add(jsonEncode({'type': 'ping'}));
        } catch (_) {}
      });

      _subs[path] = ch.stream.listen(
        (msg) => onMessage(path, msg),
        onError: (Object err) {
          log.warning('WebSocket error on $path: $err');
          _scheduleReconnect(path);
        },
        onDone: () {
          log.warning('WebSocket closed: $path');
          _scheduleReconnect(path);
        },
      );
    } catch (e) {
      log.warning('WebSocket connect failed on $path: $e');
      _scheduleReconnect(path);
    }
  }

  void _scheduleReconnect(String path) {
    if (_disposed || !_activeChannels.contains(path)) return;
    _cleanupChannel(path);
    onStateChanged(GatewayConnectionState.reconnecting);
    final attempt = _attempts[path] ?? 0;
    _attempts[path] = attempt + 1;
    _reconnectTimers[path]?.cancel();
    _reconnectTimers[path] = Timer(
      backoffDelay(attempt),
      () => _connectChannel(path, isReconnect: true),
    );
  }

  void _cleanupChannel(String path) {
    _heartbeats.remove(path)?.cancel();
    _subs.remove(path)?.cancel();
    _channels.remove(path)?.sink.close();
  }

  void dispose() {
    _disposed = true;
    for (final t in _reconnectTimers.values) {
      t.cancel();
    }
    _reconnectTimers.clear();
    for (final path in _channels.keys.toList()) {
      _cleanupChannel(path);
    }
    _activeChannels.clear();
  }
}

// ===== 6. MOCK BACKEND GATEWAY =====

class MockBackendGateway implements BackendGateway {
  MockBackendGateway({
    MockScenario initialScenario = MockScenario.normal,
    Duration? minDelayOverride,
    Duration? maxDelayOverride,
    Duration tickInterval = const Duration(seconds: 1),
  }) : _scenario = initialScenario,
       _minDelay = minDelayOverride ?? const Duration(milliseconds: 300),
       _maxDelay = maxDelayOverride ?? const Duration(milliseconds: 900),
       _tickInterval = tickInterval {
    _startTicker();
  }

  MockScenario _scenario;
  final Duration _minDelay;
  final Duration _maxDelay;
  final Duration _tickInterval;
  final Random _rng = Random();
  Timer? _tickTimer;

  MockScenario get scenario => _scenario;

  void setScenario(MockScenario next) {
    _scenario = next;
    if (_disposed) return;
    switch (next) {
      case MockScenario.offline:
        _connStateController.add(GatewayConnectionState.disconnected);
      case MockScenario.stale:
        _connStateController.add(GatewayConnectionState.reconnecting);
      case MockScenario.sessionExpired:
        _sessionExpiredController.add(null);
      default:
        _connStateController.add(GatewayConnectionState.connected);
    }
  }

  bool _disposed = false;
  AuthTokensDto? _tokens;
  bool _mfaEnabled = true;
  bool _pendingMfaEnable = false;
  String _userName = 'Alex Rivera';
  String _userEmail = 'alex.rivera@example.com';
  String _userRole = 'retail';
  final List<AuditEventRequest> _auditEvents = [];

  @visibleForTesting
  List<AuditEventRequest> get recordedAuditEvents =>
      List.unmodifiable(_auditEvents);
  bool mockOAuthCancelled = false;
  bool mockOAuthPasswordConflict = false;
  ExchangeConnectionDto? _exchange = ExchangeConnectionDto(
    exchangeName: 'Demo Exchange',
    maskedKey: '••••••••••••A7K2',
    canReadBalances: true,
    canTrade: true,
    withdrawalsDisabled: true,
    connectedAt: DateTime.utc(2026, 11, 11, 14, 0),
  );

  final Map<String, Decimal> _livePrices = {
    'BTC': Decimal.parse('67432.80'),
    'ETH': Decimal.parse('3521.42'),
    'SOL': Decimal.parse('168.24'),
    'LINK': Decimal.parse('18.72'),
    'USDC': Decimal.parse('1.00'),
  };
  final Map<String, Decimal> _changes = {
    'BTC': Decimal.parse('2.41'),
    'ETH': Decimal.parse('1.82'),
    'SOL': Decimal.parse('-0.62'),
    'LINK': Decimal.parse('3.12'),
    'USDC': Decimal.parse('0.00'),
  };

  final List<WatchlistEntryDto> _watchlist = [
    WatchlistEntryDto(
      address: 'bc1q9x8a2f7k9m3d5p2n8r4k2m',
      network: 'Bitcoin',
      label: 'Exchange Whale #1',
      balanceUsd: Decimal.parse('84290000.00'),
      addedAt: DateTime.utc(2026, 11, 11, 14, 15),
    ),
  ];

  final List<SignalSubscriptionDto> _signals = [
    SignalSubscriptionDto(
      symbol: 'BTC',
      cadence: '24h',
      enabled: true,
      subscribedAt: DateTime.utc(2026, 11, 11, 12, 0),
    ),
  ];

  final List<ResearchBriefDto> _researchHistory = [
    ResearchBriefDto(
      conversationId: 'conv-demo-1',
      question: 'Why did BTC exchange inflows rise?',
      headline: 'A transfer does not prove intent.',
      body:
          'The sample shows 1,250 BTC moving to an exchange-labeled wallet. Custody changes, internal transfers and selling are possible explanations. Available evidence cannot distinguish them.',
      sources: const [
        ResearchSourceDto(
          index: '01',
          title: 'Sample transfer record',
          timestampLabel: '14:32 UTC',
        ),
        ResearchSourceDto(
          index: '02',
          title: 'Demo market snapshot',
          timestampLabel: '14:32 UTC',
        ),
      ],
      limitations:
          'Limitations: unknown owner identity and unverified exchange attribution. Demo response only.',
      entityId: 'tx-1250-btc',
      createdAt: DateTime.utc(2026, 11, 11, 14, 32),
    ),
  ];

  final List<OrderDto> _orders = [
    OrderDto(
      clientOrderId: 'QC-DEMO-1042',
      exchangeOrderId: 'EX-98120',
      symbol: 'BTC/USDT',
      side: OrderSide.buy,
      type: OrderType.limit,
      status: OrderStatusKind.unknown,
      quantity: Decimal.parse('0.010000'),
      filledQuantity: Decimal.zero,
      limitPrice: Decimal.parse('67400.00'),
      fee: Decimal.parse('0.67'),
      feeAsset: 'USDT',
      exchangeName: 'Demo Exchange',
      updatedAt: DateTime.utc(2026, 11, 11, 14, 32, 20),
    ),
    OrderDto(
      clientOrderId: 'QC-DEMO-1041',
      exchangeOrderId: 'EX-98119',
      symbol: 'ETH/USDT',
      side: OrderSide.sell,
      type: OrderType.limit,
      status: OrderStatusKind.partiallyFilled,
      quantity: Decimal.parse('1.000000'),
      filledQuantity: Decimal.parse('0.400000'),
      limitPrice: Decimal.parse('3600.00'),
      avgFillPrice: Decimal.parse('3600.00'),
      fee: Decimal.parse('1.44'),
      feeAsset: 'USDT',
      exchangeName: 'Demo Exchange',
      updatedAt: DateTime.utc(2026, 11, 11, 14, 15, 0),
    ),
    OrderDto(
      clientOrderId: 'QC-DEMO-1040',
      exchangeOrderId: 'EX-98118',
      symbol: 'BTC/USDT',
      side: OrderSide.buy,
      type: OrderType.market,
      status: OrderStatusKind.filled,
      quantity: Decimal.parse('0.020000'),
      filledQuantity: Decimal.parse('0.020000'),
      avgFillPrice: Decimal.parse('66890.00'),
      fee: Decimal.parse('1.34'),
      feeAsset: 'USDT',
      exchangeName: 'Demo Exchange',
      updatedAt: DateTime.utc(2026, 11, 11, 13, 45, 0),
    ),
    OrderDto(
      clientOrderId: 'QC-DEMO-1039',
      symbol: 'SOL/USDT',
      side: OrderSide.buy,
      type: OrderType.limit,
      status: OrderStatusKind.rejected,
      quantity: Decimal.parse('500.000000'),
      filledQuantity: Decimal.zero,
      limitPrice: Decimal.parse('168.00'),
      fee: Decimal.parse('0.00'),
      feeAsset: 'USDT',
      exchangeName: 'Demo Exchange',
      rejectionReason: 'Insufficient USDT balance on exchange.',
      updatedAt: DateTime.utc(2026, 11, 11, 12, 10, 0),
    ),
  ];

  final List<AlertItemDto> _notifications = [
    AlertItemDto(
      id: 'alert-critical-demo',
      userId: 'user-demo-1',
      type: 'critical_risk',
      title: 'Critical token risk',
      body: 'DEMO · Owner permissions changed\nTrading blocked · 2 min ago',
      entityId: '0xDEMO00000000000000000000000000000000DEMO',
      payload: const {
        'type': 'critical_risk',
        'alertId': 'alert-critical-demo',
        'entityId': '0xDEMO00000000000000000000000000000000DEMO',
        'title': 'Critical token risk',
        'body': 'DEMO · Owner permissions changed',
        'createdAt': '2026-11-11T14:30:00Z',
      },
      createdAt: DateTime.utc(2026, 11, 11, 14, 30),
      dedupeKey: 'critical-demo-1',
    ),
    AlertItemDto(
      id: 'alert-whale-btc',
      userId: 'user-demo-1',
      type: 'whale',
      title: 'Whale transfer',
      body: '1,250 BTC · \$84.29M\nExchange-labeled wallet · 4 min ago',
      entityId: 'tx-1250-btc',
      payload: const {
        'type': 'whale',
        'alertId': 'alert-whale-btc',
        'entityId': 'tx-1250-btc',
        'title': 'Whale transfer',
        'body': '1,250 BTC · \$84.29M',
        'createdAt': '2026-11-11T14:28:00Z',
      },
      createdAt: DateTime.utc(2026, 11, 11, 14, 28),
      dedupeKey: 'whale-btc-1',
    ),
    AlertItemDto(
      id: 'alert-forecast-btc',
      userId: 'user-demo-1',
      type: 'signal',
      title: 'Forecast update',
      body: 'BTC · 24h sample model output\nReview limitations · 18 min ago',
      entityId: 'BTC',
      payload: const {
        'type': 'signal',
        'alertId': 'alert-forecast-btc',
        'entityId': 'BTC',
        'title': 'Forecast update',
        'body': 'BTC · 24h sample model output',
        'createdAt': '2026-11-11T14:14:00Z',
      },
      createdAt: DateTime.utc(2026, 11, 11, 14, 14),
      dedupeKey: 'forecast-btc-1',
    ),
  ];

  NotificationPreferencesDto _notifPrefs = NotificationPreferencesDto(
    userId: 'user-demo-1',
    whale: true,
    signal: true,
    order: true,
    insight: true,
    updatedAt: DateTime.utc(2026, 11, 11, 14, 0),
  );

  final StreamController<GatewayConnectionState> _connStateController =
      StreamController<GatewayConnectionState>.broadcast();
  final StreamController<PriceTickDto> _priceTicksController =
      StreamController<PriceTickDto>.broadcast();
  final StreamController<OnchainTransferDto> _onchainController =
      StreamController<OnchainTransferDto>.broadcast();
  final StreamController<OrderDto> _ordersController =
      StreamController<OrderDto>.broadcast();
  final StreamController<AlertItemDto> _alertsController =
      StreamController<AlertItemDto>.broadcast();
  final StreamController<void> _sessionExpiredController =
      StreamController<void>.broadcast();
  final StreamController<RealtimeLinkState> _realtimeStatusController =
      StreamController<RealtimeLinkState>.broadcast();
  RealtimeLinkState _realtimeStatus = RealtimeLinkState.live;

  void _startTicker() {
    _tickTimer = Timer.periodic(_tickInterval, (_) {
      if (_disposed) return;
      if (_scenario == MockScenario.stale ||
          _scenario == MockScenario.offline) {
        return;
      }
      final now = DateTime.now().toUtc();
      for (final symbol in ['BTC', 'ETH', 'SOL', 'LINK']) {
        final base = _livePrices[symbol]!;
        final bps = _rng.nextInt(15) - 7; // -7 to +7 bps
        final factor = Decimal.parse((1 + bps / 10000).toStringAsFixed(4));
        final next = (base * factor).round(scale: 2);
        _livePrices[symbol] = next;
        _priceTicksController.add(
          PriceTickDto(
            symbol: symbol,
            price: next,
            change24hPct: _changes[symbol]!,
            timestamp: now,
          ),
        );
      }
    });
  }

  Future<void> _delay() async {
    if (_scenario == MockScenario.slowNetwork) {
      await Future<void>.delayed(const Duration(milliseconds: 2200));
      return;
    }
    final minMs = _minDelay.inMilliseconds;
    final maxMs = max(minMs, _maxDelay.inMilliseconds);
    final ms = minMs + (maxMs > minMs ? _rng.nextInt(maxMs - minMs) : 0);
    if (ms > 0) await Future<void>.delayed(Duration(milliseconds: ms));
  }

  Failure? _scenarioFailure({
    bool isOrderSubmit = false,
    bool isLogin = false,
  }) {
    switch (_scenario) {
      case MockScenario.offline:
        return const NetworkFailure('You are offline.');
      case MockScenario.serverError:
        return const ServerFailure(500);
      case MockScenario.rateLimited:
        return const RateLimitFailure(Duration(seconds: 15));
      case MockScenario.sessionExpired:
        if (!isLogin) {
          _sessionExpiredController.add(null);
          return const UnauthorizedFailure();
        }
        return null;
      case MockScenario.stale:
        if (isOrderSubmit) return const StaleDataFailure();
        return null;
      case MockScenario.criticalRisk:
        if (isOrderSubmit) {
          return const ForbiddenFailure(
            'Order submission disabled due to critical token risk.',
          );
        }
        return null;
      case MockScenario.normal:
      case MockScenario.slowNetwork:
      case MockScenario.orderTimeout:
      case MockScenario.mfaRequired:
        return null;
    }
  }

  Future<Result<T, Failure>> _run<T>(
    T Function() build, {
    bool isOrderSubmit = false,
    bool isLogin = false,
  }) async {
    await _delay();
    final fail = _scenarioFailure(
      isOrderSubmit: isOrderSubmit,
      isLogin: isLogin,
    );
    if (fail != null) return Err(fail);
    try {
      return Success(build());
    } on Failure catch (f) {
      return Err(f);
    } catch (_) {
      return const Err(UnexpectedFailure());
    }
  }

  @override
  Stream<GatewayConnectionState> get connectionStateStream =>
      _connStateController.stream;
  @override
  Stream<PriceTickDto> get priceTicksStream => _priceTicksController.stream;
  @override
  Stream<OnchainTransferDto> get onchainStream => _onchainController.stream;

  /// Emits a deterministic transfer event onto [onchainStream] for tests.
  @visibleForTesting
  void emitMockOnchainTransfer(OnchainTransferDto transfer) {
    if (_disposed) return;
    _onchainController.add(transfer);
  }

  @override
  Stream<OrderDto> get orderUpdatesStream => _ordersController.stream;
  @override
  Stream<AlertItemDto> get alertsStream => _alertsController.stream;
  @override
  Stream<void> get sessionExpiredStream => _sessionExpiredController.stream;

  @override
  void setTokens(AuthTokensDto? tokens) => _tokens = tokens;

  AuthTokensDto _demoTokens() => AuthTokensDto(
    accessToken: 'demo-access-token',
    refreshToken: 'demo-refresh-token',
    expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
  );

  UserProfileDto _demoProfile() => UserProfileDto(
    id: 'user-demo-1',
    name: _userName,
    email: _userEmail,
    role: _userRole,
    mfaEnabled: _mfaEnabled,
    createdAt: DateTime.utc(2026, 9, 1),
  );

  @override
  Future<Result<OAuthRequest?, Failure>> acquireOAuthCredential(
    String provider,
  ) => _run(isLogin: true, () {
    if (mockOAuthCancelled) {
      mockOAuthCancelled = false;
      return null;
    }
    if (mockOAuthPasswordConflict) {
      mockOAuthPasswordConflict = false;
      return OAuthRequest(
        idTokenOrCode: 'conflict-password-account',
        redirectUri: provider,
      );
    }
    return OAuthRequest(
      idTokenOrCode: 'mock-$provider-credential',
      redirectUri: provider,
    );
  });

  @override
  Future<Result<LoginResponse, Failure>> login(
    LoginRequest request,
  ) => _run(isLogin: true, () {
    final email = request.email.trim().toLowerCase();
    if (email == 'locked@quantachain.app') {
      throw const ForbiddenFailure(
        'This account is suspended. Contact support@quantachain.app for help.',
      );
    }
    if (email == 'unverified@quantachain.app') {
      throw const ForbiddenFailure(
        'Please verify your email address before signing in. Need help? Contact support@quantachain.app.',
      );
    }
    if (email == 'demo@quantachain.app') {
      if (request.password != 'Demo1234!') {
        throw const UnauthorizedFailure('Email or password is incorrect');
      }
      _userName = 'Retail User';
      _userEmail = 'demo@quantachain.app';
      _userRole = 'retail';
      _mfaEnabled = true;
      _pendingMfaEnable = false;
      return const LoginResponse(
        mfaRequired: true,
        mfaChallengeId: 'mfa-challenge-demo',
      );
    }
    if (email == 'admin@quantachain.app') {
      if (request.password != 'Admin1234!') {
        throw const UnauthorizedFailure('Email or password is incorrect');
      }
      _userName = 'Admin User';
      _userEmail = 'admin@quantachain.app';
      _userRole = 'admin';
      _mfaEnabled = false;
      _pendingMfaEnable = false;
      _tokens = _demoTokens();
      return LoginResponse(
        mfaRequired: false,
        tokens: _tokens,
        user: _demoProfile(),
      );
    }
    if (_scenario == MockScenario.mfaRequired) {
      return const LoginResponse(
        mfaRequired: true,
        mfaChallengeId: 'mfa-challenge-demo',
      );
    }
    throw const UnauthorizedFailure('Email or password is incorrect');
  });

  @override
  Future<Result<LoginResponse, Failure>> register(RegisterRequest request) =>
      _run(isLogin: true, () {
        _userName = request.name.trim();
        _userEmail = request.email.trim().toLowerCase();
        _userRole = 'retail';
        _mfaEnabled = false;
        _pendingMfaEnable = false;
        _tokens = _demoTokens();
        return LoginResponse(
          mfaRequired: false,
          tokens: _tokens,
          user: _demoProfile(),
        );
      });

  @override
  Future<Result<LoginResponse, Failure>> oauthLogin(
    String provider,
    OAuthRequest request,
  ) => _run(isLogin: true, () {
    if (request.idTokenOrCode == 'conflict-password-account') {
      throw const ConflictFailure(
        'This email is already registered with a password. Sign in with your password to link accounts.',
      );
    }
    _userName = provider == 'google'
        ? 'Google Retail User'
        : 'GitHub Retail User';
    _userEmail = 'oauth.$provider@example.com';
    _userRole = 'retail';
    _mfaEnabled = false;
    _pendingMfaEnable = false;
    _tokens = _demoTokens();
    return LoginResponse(
      mfaRequired: false,
      tokens: _tokens,
      user: _demoProfile(),
    );
  });

  @override
  Future<Result<AuthTokensDto, Failure>> refreshToken(RefreshRequest request) =>
      _run(() {
        _tokens = _demoTokens();
        return _tokens!;
      });

  @override
  Future<Result<LoginResponse, Failure>> verifyMfa(MfaVerifyRequest request) =>
      _run(isLogin: true, () {
        final cleaned = request.code.replaceAll(RegExp(r'\s+'), '');
        if (cleaned == '999999') {
          throw const ValidationFailure({
            'code': 'This code has expired. Enter the latest 6-digit code.',
          });
        }
        if (cleaned != '123456') {
          throw const ValidationFailure({'code': 'Invalid 6-digit code.'});
        }
        if (_pendingMfaEnable) {
          _mfaEnabled = true;
          _pendingMfaEnable = false;
        }
        _tokens = _demoTokens();
        return LoginResponse(
          mfaRequired: false,
          tokens: _tokens,
          user: _demoProfile(),
        );
      });

  @override
  Future<Result<MfaEnableResponse, Failure>> enableMfa() => _run(() {
    _pendingMfaEnable = true;
    final encodedEmail = Uri.encodeComponent(_userEmail);
    return MfaEnableResponse(
      secret: 'JBSWY3DPEHPK3PXP',
      otpauthUri:
          'otpauth://totp/QuantaChain:$encodedEmail?secret=JBSWY3DPEHPK3PXP&issuer=QuantaChain',
    );
  });

  @override
  Future<Result<void, Failure>> disableMfa(MfaDisableRequest request) =>
      _run(() {
        final cleaned = request.code.replaceAll(RegExp(r'\s+'), '');
        if (cleaned == '999999') {
          throw const ValidationFailure({
            'code': 'This code has expired. Enter the latest 6-digit code.',
          });
        }
        if (cleaned != '123456') {
          throw const ValidationFailure({'code': 'Invalid 6-digit code.'});
        }
        _mfaEnabled = false;
        _pendingMfaEnable = false;
      });

  @override
  Future<Result<void, Failure>> recoverAccount(RecoverRequest request) =>
      _run(() {});

  @override
  Future<Result<void, Failure>> logout() => _run(() {
    _tokens = null;
    _pendingMfaEnable = false;
  });

  @override
  Future<Result<RealtimeTokenResponse, Failure>> getRealtimeToken() => _run(
    () => RealtimeTokenResponse(
      token: 'demo-supabase-realtime-jwt',
      expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 30)),
    ),
  );

  @override
  Future<Result<UserProfileDto, Failure>> getProfile() => _run(_demoProfile);

  @override
  Future<Result<UserProfileDto, Failure>> updateProfile(
    UpdateProfileRequest request,
  ) => _run(() {
    final trimmed = request.name.trim();
    if (trimmed.length < 2) {
      throw const ValidationFailure({'name': 'Enter at least 2 characters.'});
    }
    _userName = trimmed;
    return _demoProfile();
  });

  @override
  Future<Result<List<MarketAssetDto>, Failure>> getMarkets({String? query}) =>
      _run(() {
        final now = DateTime.utc(2026, 11, 11, 14, 32);
        final all = [
          MarketAssetDto(
            symbol: 'BTC',
            name: 'Bitcoin',
            price: _livePrices['BTC']!,
            change24hPct: Decimal.parse('2.41'),
            volume24h: Decimal.parse('31450000000'),
            marketCap: Decimal.parse('1331000000000'),
            riskStatus: 'unavailable',
            updatedAt: now,
          ),
          MarketAssetDto(
            symbol: 'ETH',
            name: 'Ethereum',
            price: _livePrices['ETH']!,
            change24hPct: Decimal.parse('1.82'),
            volume24h: Decimal.parse('15820000000'),
            marketCap: Decimal.parse('423000000000'),
            riskStatus: 'lower',
            updatedAt: now,
          ),
          MarketAssetDto(
            symbol: 'SOL',
            name: 'Solana',
            price: _livePrices['SOL']!,
            change24hPct: Decimal.parse('-0.62'),
            volume24h: Decimal.parse('3910000000'),
            marketCap: Decimal.parse('79200000000'),
            riskStatus: 'lower',
            updatedAt: now,
          ),
          MarketAssetDto(
            symbol: 'LINK',
            name: 'Chainlink',
            price: _livePrices['LINK']!,
            change24hPct: Decimal.parse('3.12'),
            volume24h: Decimal.parse('642000000'),
            marketCap: Decimal.parse('11800000000'),
            riskStatus: 'lower',
            updatedAt: now,
          ),
          MarketAssetDto(
            symbol: 'USDC',
            name: 'USD Coin',
            price: Decimal.parse('1.00'),
            change24hPct: Decimal.parse('0.00'),
            volume24h: Decimal.parse('5120000000'),
            marketCap: Decimal.parse('36400000000'),
            riskStatus: 'lower',
            updatedAt: now,
          ),
          MarketAssetDto(
            symbol: 'DEMO',
            name: 'Demo Risk Token',
            price: Decimal.parse('0.004210'),
            change24hPct: Decimal.parse('-18.40'),
            volume24h: Decimal.parse('142000'),
            marketCap: Decimal.parse('420000'),
            riskStatus: 'critical',
            updatedAt: now,
          ),
        ];
        if (query == null || query.trim().isEmpty) return all;
        final q = query.trim().toLowerCase();
        return all
            .where(
              (a) =>
                  a.symbol.toLowerCase().contains(q) ||
                  a.name.toLowerCase().contains(q),
            )
            .toList();
      });

  @override
  Future<Result<MarketAssetDto, Failure>> getMarketDetail(String symbol) =>
      _run(() {
        final s = symbol.toUpperCase();
        return MarketAssetDto(
          symbol: s,
          name: s == 'BTC' ? 'Bitcoin' : s,
          price: _livePrices[s] ?? Decimal.parse('67432.80'),
          change24hPct: _changes[s] ?? Decimal.parse('2.41'),
          volume24h: Decimal.parse('31450000000'),
          marketCap: Decimal.parse('1331000000000'),
          riskStatus: s == 'DEMO' ? 'critical' : 'unavailable',
          updatedAt: DateTime.utc(2026, 11, 11, 14, 32),
        );
      });

  static const List<(int open, int high, int low, int close, int volume)>
  _btcBaseOhlc = [
    (65846, 66180, 65810, 66090, 1240),
    (66090, 66340, 65980, 66260, 1380),
    (66260, 66480, 66120, 66180, 1190),
    (66180, 66390, 65920, 66040, 1450),
    (66040, 66410, 65990, 66350, 1620),
    (66350, 66780, 66290, 66710, 1890),
    (66710, 67050, 66620, 66940, 2040),
    (66940, 67180, 66790, 66820, 1710),
    (66820, 66950, 66440, 66510, 1860),
    (66510, 66690, 66210, 66320, 1540),
    (66320, 66580, 66180, 66490, 1490),
    (66490, 66840, 66410, 66780, 1760),
    (66780, 67240, 66720, 67190, 2150),
    (67190, 67580, 67100, 67490, 2340),
    (67490, 67890, 67380, 67780, 2480),
    (67780, 68120, 67640, 67940, 2790),
    (67940, 68060, 67520, 67610, 2210),
    (67610, 67740, 67180, 67290, 1980),
    (67290, 67460, 66880, 66960, 2090),
    (66960, 67120, 66590, 66680, 1920),
    (66680, 66940, 66490, 66870, 1650),
    (66870, 67160, 66750, 67080, 1780),
    (67080, 67320, 66910, 66990, 1590),
    (66990, 67110, 66640, 66730, 1680),
    (66730, 66980, 66520, 66910, 1720),
    (66910, 67290, 66860, 67210, 1950),
    (67210, 67540, 67140, 67460, 2180),
    (67460, 67680, 67220, 67310, 1840),
    (67310, 67490, 67040, 67120, 1670),
    (67120, 67380, 67010, 67320, 1820),
    (67320, 67560, 67210, 67390, 1990),
    (67390, 67640, 67280, 67433, 2310),
  ];

  @override
  Future<Result<List<OhlcCandleDto>, Failure>> getMarketOhlc(
    String symbol, {
    required String interval,
  }) => _run(() {
    final baseSym = symbol.trim().toUpperCase().split('/').first;
    final btcRef = Decimal.parse('67432.80');
    final targetPrice =
        _livePrices[baseSym] ??
        (baseSym == 'DEMO' ? Decimal.parse('0.004210') : btcRef);
    final isBtc = baseSym == 'BTC';
    final scale = isBtc
        ? Decimal.one
        : (targetPrice / btcRef).toDecimal(scaleOnInfinitePrecision: 8);
    final priceDecimals = targetPrice < Decimal.one ? 6 : 2;

    Decimal scaleOhlc(int raw) {
      final d = Decimal.fromInt(raw);
      if (isBtc) return d;
      return (d * scale).round(scale: priceDecimals);
    }

    final normalizedInterval = interval.trim();
    final (Duration step, DateTime start) = switch (normalizedInterval) {
      '1h' => (
        const Duration(minutes: 2),
        DateTime.utc(2026, 11, 11, 14, 32).subtract(const Duration(minutes: 62)),
      ),
      '4h' => (
        const Duration(minutes: 8),
        DateTime.utc(2026, 11, 11, 14, 32).subtract(const Duration(minutes: 248)),
      ),
      '1W' => (const Duration(hours: 6), DateTime.utc(2026, 11, 4, 0, 0)),
      _ => (const Duration(minutes: 45), DateTime.utc(2026, 11, 11, 0, 0)),
    };

    return List<OhlcCandleDto>.generate(_btcBaseOhlc.length, (i) {
      final (o, h, l, c, v) = _btcBaseOhlc[i];
      return OhlcCandleDto(
        timestamp: start.add(step * i),
        open: scaleOhlc(o),
        high: scaleOhlc(h),
        low: scaleOhlc(l),
        close: scaleOhlc(c),
        volume: Decimal.fromInt(v),
      );
    });
  });

  @override
  Future<Result<List<OnchainTransferDto>, Failure>> getOnchainTransfers() =>
      _run(
        () => [
          OnchainTransferDto(
            id: 'tx-1250-btc',
            symbol: 'BTC',
            amount: Decimal.parse('1250'),
            usdValue: Decimal.parse('84290000'),
            fromAddress: 'bc1q9x...4k2m',
            toAddress: 'bc1q7p...8z6n',
            fromLabel: 'Unknown wallet',
            toLabel: 'Exchange-labeled wallet',
            network: 'Bitcoin',
            confirmations: 12,
            status: 'Confirmed · sample record',
            timestamp: DateTime.utc(2026, 11, 11, 14, 32, 18),
          ),
          OnchainTransferDto(
            id: 'tx-3500-eth',
            symbol: 'ETH',
            amount: Decimal.parse('3500'),
            usdValue: Decimal.parse('12320000'),
            fromAddress: '0x7a25...3f91',
            toAddress: '0x4e9c...8b12',
            fromLabel: 'Smart-money cluster #2',
            toLabel: 'DEX liquidity pool',
            network: 'Ethereum',
            confirmations: 24,
            status: 'Confirmed · sample record',
            timestamp: DateTime.utc(2026, 11, 11, 14, 18, 42),
          ),
        ],
      );

  @override
  Future<Result<TransferCommentaryDto, Failure>> getTransferCommentary(
    String transferId,
  ) => _run(
    () => TransferCommentaryDto(
      transferId: transferId,
      commentary:
          'The sample shows 1,250 BTC moving to an exchange-labeled wallet. Custody changes, internal transfers and selling are possible explanations.',
      limitations:
          'Available evidence cannot distinguish custody reshuffles from sell intent.',
      generatedAt: DateTime.utc(2026, 11, 11, 14, 32),
    ),
  );

  @override
  Future<Result<List<WatchlistEntryDto>, Failure>> getWatchlist() =>
      _run(() => List<WatchlistEntryDto>.unmodifiable(_watchlist));

  @override
  Future<Result<WatchlistEntryDto, Failure>> addWatchlist(
    AddWatchlistRequest request,
  ) => _run(() {
    final item = WatchlistEntryDto(
      address: request.address,
      network: request.network,
      label: request.label,
      balanceUsd: Decimal.parse('1250000.00'),
      addedAt: DateTime.now().toUtc(),
    );
    _watchlist.add(item);
    return item;
  });

  @override
  Future<Result<void, Failure>> removeWatchlist(String address) => _run(() {
    _watchlist.removeWhere((w) => w.address == address);
  });

  @override
  Future<Result<WalletDetailDto, Failure>> getWalletDetail(String address) =>
      _run(
        () => WalletDetailDto(
          address: address,
          network: 'Bitcoin',
          balanceNative: Decimal.parse('1250.00'),
          balanceUsd: Decimal.parse('84290000.00'),
          recentTransfers: [
            OnchainTransferDto(
              id: 'tx-1250-btc',
              symbol: 'BTC',
              amount: Decimal.parse('1250'),
              usdValue: Decimal.parse('84290000'),
              fromAddress: 'bc1q9x...4k2m',
              toAddress: 'bc1q7p...8z6n',
              fromLabel: 'Unknown wallet',
              toLabel: 'Exchange-labeled wallet',
              network: 'Bitcoin',
              confirmations: 12,
              status: 'Confirmed · sample record',
              timestamp: DateTime.utc(2026, 11, 11, 14, 32, 18),
            ),
          ],
          updatedAt: DateTime.utc(2026, 11, 11, 14, 32),
        ),
      );

  @override
  Future<Result<ClusterGraphDto, Failure>> getClusters() => _run(
    () => ClusterGraphDto(
      nodes: [
        ClusterNodeDto(
          id: 'n1',
          label: 'bc1q9x...4k2m',
          clusterId: 'cluster-a',
          volumeUsd: Decimal.parse('84290000'),
        ),
        ClusterNodeDto(
          id: 'n2',
          label: 'bc1q7p...8z6n',
          clusterId: 'cluster-b',
          volumeUsd: Decimal.parse('84290000'),
        ),
      ],
      edges: [
        ClusterEdgeDto(
          fromId: 'n1',
          toId: 'n2',
          amountUsd: Decimal.parse('84290000'),
        ),
      ],
      disclaimer:
          'Clusters are inferred from transaction patterns, not verified identities.',
    ),
  );

  static String _sentimentLabelForScore(int score) {
    if (score >= 60) return 'Constructive';
    if (score >= 40) return 'Neutral';
    return 'Bearish';
  }

  @override
  Future<Result<List<SentimentCellDto>, Failure>> getSentimentHeatmap({
    String? sector,
    String? range,
  }) => _run(() {
    final normalizedRange = range?.trim().toLowerCase();
    final delta = normalizedRange == '7d'
        ? 2
        : (normalizedRange == '30d' ? -3 : 0);

    final seeded = [
      SentimentCellDto(
        symbol: 'BTC',
        sector: 'Layer 1',
        score: Decimal.parse('68'),
        label: 'Constructive',
        change24h: Decimal.parse('4.2'),
      ),
      SentimentCellDto(
        symbol: 'ETH',
        sector: 'Layer 1',
        score: Decimal.parse('62'),
        label: 'Constructive',
        change24h: Decimal.parse('2.1'),
      ),
      SentimentCellDto(
        symbol: 'SOL',
        sector: 'Layer 1',
        score: Decimal.parse('49'),
        label: 'Neutral',
        change24h: Decimal.parse('-1.4'),
      ),
      SentimentCellDto(
        symbol: 'LINK',
        sector: 'DeFi',
        score: Decimal.parse('65'),
        label: 'Constructive',
        change24h: Decimal.parse('3.1'),
      ),
      SentimentCellDto(
        symbol: 'UNI',
        sector: 'DeFi',
        score: Decimal.parse('36'),
        label: 'Bearish',
        change24h: Decimal.parse('-4.8'),
      ),
      SentimentCellDto(
        symbol: 'ARB',
        sector: 'Layer 2',
        score: Decimal.parse('54'),
        label: 'Neutral',
        change24h: Decimal.parse('0.9'),
      ),
    ];

    final normalizedSector = sector?.trim().toLowerCase();
    final filtered =
        normalizedSector == null ||
            normalizedSector.isEmpty ||
            normalizedSector == 'all'
        ? seeded
        : seeded
              .where((cell) => cell.sector.toLowerCase() == normalizedSector)
              .toList();

    if (delta == 0) {
      return filtered;
    }

    final changeDelta = Decimal.parse(delta > 0 ? '0.6' : '-0.8');
    return filtered.map((cell) {
      final adjustedScore = (cell.score.toBigInt().toInt() + delta).clamp(
        0,
        100,
      );
      return SentimentCellDto(
        symbol: cell.symbol,
        sector: cell.sector,
        score: Decimal.fromInt(adjustedScore),
        label: _sentimentLabelForScore(adjustedScore),
        change24h: cell.change24h + changeDelta,
      );
    }).toList();
  });

  @override
  Future<Result<GeoImpactDto, Failure>> getGeoImpact() => _run(
    () => GeoImpactDto(
      score: Decimal.parse('42'),
      level: 'Moderate',
      summary: 'Macro rate expectations remain the dominant driver.',
      disclaimer:
          'Sentiment is an indicator, not a guaranteed predictor of price movement.',
      updatedAt: DateTime.utc(2026, 11, 11, 14, 30),
      marketSentimentScore: Decimal.parse('58'),
      marketSentimentLabel: 'Constructive',
      trendSeries: [
        SentimentTrendPointDto(
          timestamp: DateTime.utc(2026, 11, 5, 14, 30),
          sentimentScore: Decimal.parse('46'),
          geoRiskScore: Decimal.parse('51'),
        ),
        SentimentTrendPointDto(
          timestamp: DateTime.utc(2026, 11, 6, 14, 30),
          sentimentScore: Decimal.parse('49'),
          geoRiskScore: Decimal.parse('48'),
        ),
        SentimentTrendPointDto(
          timestamp: DateTime.utc(2026, 11, 7, 14, 30),
          sentimentScore: Decimal.parse('52'),
          geoRiskScore: Decimal.parse('46'),
        ),
        SentimentTrendPointDto(
          timestamp: DateTime.utc(2026, 11, 8, 14, 30),
          sentimentScore: Decimal.parse('50'),
          geoRiskScore: Decimal.parse('49'),
        ),
        SentimentTrendPointDto(
          timestamp: DateTime.utc(2026, 11, 9, 14, 30),
          sentimentScore: Decimal.parse('54'),
          geoRiskScore: Decimal.parse('45'),
        ),
        SentimentTrendPointDto(
          timestamp: DateTime.utc(2026, 11, 10, 14, 30),
          sentimentScore: Decimal.parse('56'),
          geoRiskScore: Decimal.parse('44'),
        ),
        SentimentTrendPointDto(
          timestamp: DateTime.utc(2026, 11, 11, 14, 30),
          sentimentScore: Decimal.parse('58'),
          geoRiskScore: Decimal.parse('42'),
        ),
      ],
    ),
  );

  @override
  Future<Result<List<TrendingTopicDto>, Failure>> getTrendingTopics() => _run(
    () => const [
      TrendingTopicDto(
        topic: 'Exchange BTC inflows',
        sentimentLabel: 'Neutral',
        mentionCount: 1420,
      ),
      TrendingTopicDto(
        topic: 'L2 fee compression',
        sentimentLabel: 'Positive',
        mentionCount: 890,
      ),
    ],
  );

  @override
  Future<Result<List<NewsItemDto>, Failure>> getNews({String? symbol}) =>
      _run(() {
        final items = [
          NewsItemDto(
            id: 'news-1',
            title: 'Large BTC custody transfer observed on-chain',
            source: 'Sample Wire',
            sentimentLabel: 'Neutral',
            publishedAt: DateTime.utc(2026, 11, 11, 14, 20),
          ),
          NewsItemDto(
            id: 'news-2',
            title: 'ETH Layer 2 blob fees reach 30-day low',
            source: 'On-Chain Digest',
            sentimentLabel: 'Positive',
            publishedAt: DateTime.utc(2026, 11, 11, 13, 45),
          ),
          NewsItemDto(
            id: 'news-3',
            title: 'DeFi governance proposal sparks volatility debate',
            source: 'Protocol Desk',
            sentimentLabel: 'Bearish',
            publishedAt: DateTime.utc(2026, 11, 11, 12, 10),
          ),
        ];
        final raw = symbol?.trim().toLowerCase() ?? '';
        if (raw.isEmpty || raw == 'all') {
          return items;
        }
        final query = raw.contains('/') ? raw.split('/').first : raw;
        return items
            .where((item) => item.title.toLowerCase().contains(query))
            .toList();
      });

  @override
  Future<Result<ForecastDto, Failure>> getForecast(String symbol) => _run(() {
    final normalized = symbol.trim().toUpperCase();
    final baseSym = normalized.split('/').first;
    final btcRef = Decimal.parse('67432.80');
    final isBtc = baseSym == 'BTC';
    final current =
        _livePrices[baseSym] ??
        (baseSym == 'DEMO' ? Decimal.parse('0.004210') : btcRef);
    final scale = isBtc
        ? Decimal.one
        : (current / btcRef).toDecimal(scaleOnInfinitePrecision: 8);
    final priceDecimals = current < Decimal.one ? 6 : 2;

    Decimal scalePrice(String btcPrice) {
      final raw = Decimal.parse(btcPrice);
      if (isBtc) return raw;
      return (raw * scale).round(scale: priceDecimals);
    }

    final predicted = scalePrice('68150.00');
    final lower = scalePrice('66100.00');
    final upper = scalePrice('70200.00');
    final generatedAt = DateTime.utc(2026, 11, 11, 14, 14);

    const historicalBtc = [
      '66420.00',
      '66690.00',
      '66540.00',
      '66810.00',
      '67050.00',
      '66920.00',
      '67240.00',
      '67360.00',
    ];

    final six = Decimal.fromInt(6);
    final series = <ForecastPointDto>[
      for (var i = 0; i < historicalBtc.length; i++)
        ForecastPointDto(
          timestamp: generatedAt.subtract(
            Duration(hours: (historicalBtc.length - i) * 3),
          ),
          price: scalePrice(historicalBtc[i]),
        ),
      ForecastPointDto(
        timestamp: generatedAt,
        price: current,
        lowerBound: current,
        upperBound: current,
      ),
      for (var step = 1; step <= 6; step++)
        ForecastPointDto(
          timestamp: generatedAt.add(Duration(hours: step * 4)),
          price: step == 6
              ? predicted
              : (current +
                        (predicted - current) *
                            (Decimal.fromInt(step) / six).toDecimal(
                              scaleOnInfinitePrecision: 8,
                            ))
                    .round(scale: priceDecimals),
          lowerBound: step == 6
              ? lower
              : (current +
                        (lower - current) *
                            (Decimal.fromInt(step) / six).toDecimal(
                              scaleOnInfinitePrecision: 8,
                            ))
                    .round(scale: priceDecimals),
          upperBound: step == 6
              ? upper
              : (current +
                        (upper - current) *
                            (Decimal.fromInt(step) / six).toDecimal(
                              scaleOnInfinitePrecision: 8,
                            ))
                    .round(scale: priceDecimals),
          isProjected: true,
        ),
    ];

    return ForecastDto(
      symbol: normalized,
      horizon: '24h',
      currentPrice: current,
      predictedPrice: predicted,
      lowerBound: lower,
      upperBound: upper,
      confidencePct: Decimal.parse('68.0'),
      limitations:
          '24h sample model output. Forecast bands reflect historical volatility and are not financial advice.',
      generatedAt: generatedAt,
      series: series,
    );
  });

  @override
  Future<Result<VolatilityDto, Failure>> getVolatility(String symbol) => _run(
    () => VolatilityDto(
      symbol: symbol.toUpperCase(),
      annualizedPct: Decimal.parse('52.4'),
      regime: 'Moderate',
      limitations: 'Estimated over a 30-day rolling window.',
      updatedAt: DateTime.utc(2026, 11, 11, 14, 14),
    ),
  );

  @override
  Future<Result<ReportExportDto, Failure>> generateTokenReport(String symbol) =>
      _run(
        () => ReportExportDto(
          id: 'rep-$symbol',
          format: 'pdf',
          filename: '${symbol.toLowerCase()}_analysis_2026-11-11.pdf',
          contentBase64: base64Encode(
            utf8.encode('QuantaChain $symbol Demo Report'),
          ),
          generatedAt: DateTime.now().toUtc(),
        ),
      );

  @override
  Future<Result<List<SignalSubscriptionDto>, Failure>>
  getSignalSubscriptions() =>
      _run(() => List<SignalSubscriptionDto>.unmodifiable(_signals));

  @override
  Future<Result<SignalSubscriptionDto, Failure>> subscribeSignal(
    SubscribeSignalRequest request,
  ) => _run(() {
    final sub = SignalSubscriptionDto(
      symbol: request.symbol.toUpperCase(),
      cadence: request.cadence,
      enabled: true,
      subscribedAt: DateTime.now().toUtc(),
    );
    _signals.removeWhere((s) => s.symbol == sub.symbol);
    _signals.add(sub);
    return sub;
  });

  @override
  Future<Result<void, Failure>> unsubscribeSignal(String symbol) => _run(() {
    _signals.removeWhere((s) => s.symbol == symbol.toUpperCase());
  });

  @override
  Future<Result<RiskAssessmentDto, Failure>> getRiskAssessment(
    String tokenAddress,
  ) => _run(() {
    final isDemoCritical =
        _scenario == MockScenario.criticalRisk ||
        tokenAddress.toUpperCase().contains('DEMO');
    if (!isDemoCritical) {
      return RiskAssessmentDto(
        tokenAddress: tokenAddress,
        symbol: tokenAddress,
        safetyScore: null,
        riskLevel: 'unavailable',
        isCriticalBlocked: false,
        headline: 'Assessment unavailable',
        warningMessage:
            'No supported token contract assessment. This does not mean low risk.',
        factors: const [],
        disclaimer:
            'Illustrative evidence only. Not an allegation about a real token.',
        assessedAt: DateTime.utc(2026, 11, 11, 14, 30),
      );
    }
    return RiskAssessmentDto(
      tokenAddress: tokenAddress,
      symbol: 'DEMO',
      safetyScore: 24,
      riskLevel: 'high',
      isCriticalBlocked: true,
      headline: 'Critical owner-permission change',
      warningMessage:
          'Trading is blocked. This warning cannot be dismissed to enable execution.',
      factors: const [
        RiskFactorDto(
          label: 'Owner privileges',
          value: 'Critical',
          severity: 'critical',
          riskScore: 95,
          weightPct: 50,
        ),
        RiskFactorDto(
          label: 'Liquidity',
          value: 'High concentration',
          severity: 'warning',
          riskScore: 62,
          weightPct: 30,
        ),
        RiskFactorDto(
          label: 'Contract audit',
          value: 'Unavailable',
          severity: 'muted',
          riskScore: 45,
          weightPct: 20,
        ),
      ],
      disclaimer:
          'Illustrative evidence only. Not an allegation about a real token.',
      assessedAt: DateTime.utc(2026, 11, 11, 14, 30),
    );
  });

  @override
  Future<Result<RiskAssessmentDto, Failure>> scanContract(
    ContractScanRequest request,
  ) => _run(() {
    final addr = request.contractAddress.trim();
    final upper = addr.toUpperCase();
    if (_scenario == MockScenario.criticalRisk ||
        upper.contains('DEMO') ||
        upper.contains('HONEY')) {
      return RiskAssessmentDto(
        tokenAddress: addr,
        symbol: upper.contains('HONEY') && !upper.contains('DEMO')
            ? 'HONEY'
            : 'DEMO',
        safetyScore: 24,
        riskLevel: 'high',
        isCriticalBlocked: true,
        headline: 'Critical owner-permission change',
        warningMessage:
            'Trading is blocked. This warning cannot be dismissed to enable execution.',
        factors: const [
          RiskFactorDto(
            label: 'Compiler',
            value: 'Solidity 0.8.19 (unverified)',
            severity: 'warning',
            riskScore: 55,
            weightPct: 5,
          ),
          RiskFactorDto(
            label: 'Honeypot',
            value: 'Detected (sell tax 99%)',
            severity: 'critical',
            riskScore: 98,
            weightPct: 25,
          ),
          RiskFactorDto(
            label: 'Mintable',
            value: 'Yes (owner unrestricted)',
            severity: 'critical',
            riskScore: 88,
            weightPct: 15,
          ),
          RiskFactorDto(
            label: 'Liquidity lock',
            value: 'Unlocked (0% locked)',
            severity: 'critical',
            riskScore: 90,
            weightPct: 20,
          ),
          RiskFactorDto(
            label: 'Owner privileges',
            value: 'Critical',
            severity: 'critical',
            riskScore: 95,
            weightPct: 25,
          ),
          RiskFactorDto(
            label: 'Liquidity',
            value: 'High concentration',
            severity: 'warning',
            riskScore: 62,
            weightPct: 10,
          ),
          RiskFactorDto(
            label: 'Contract audit',
            value: 'Unavailable',
            severity: 'muted',
            riskScore: 45,
            weightPct: 0,
          ),
        ],
        disclaimer:
            'Illustrative evidence only. Not an allegation about a real token.',
        assessedAt: DateTime.utc(2026, 11, 11, 14, 30),
      );
    }

    if (upper.contains('UNKNOWN') || upper.contains('UNVERIFIED')) {
      return RiskAssessmentDto(
        tokenAddress: addr,
        symbol: addr,
        safetyScore: null,
        riskLevel: 'unavailable',
        isCriticalBlocked: false,
        headline: 'Assessment unavailable',
        warningMessage:
            'No supported token contract assessment. This does not mean low risk.',
        factors: const [],
        disclaimer:
            'Illustrative evidence only. Not an allegation about a real token.',
        assessedAt: DateTime.utc(2026, 11, 11, 14, 30),
      );
    }

    return RiskAssessmentDto(
      tokenAddress: addr,
      symbol: addr.isEmpty ? 'SAMPLE' : addr,
      safetyScore: 82,
      riskLevel: 'lower',
      isCriticalBlocked: false,
      headline: 'No critical contract risks detected',
      warningMessage:
          'Automated scan found no critical vulnerabilities. Always verify contract details independently.',
      factors: const [
        RiskFactorDto(
          label: 'Compiler',
          value: 'Solidity 0.8.24 (verified)',
          severity: 'positive',
          riskScore: 12,
          weightPct: 10,
        ),
        RiskFactorDto(
          label: 'Honeypot',
          value: 'Not detected',
          severity: 'positive',
          riskScore: 10,
          weightPct: 20,
        ),
        RiskFactorDto(
          label: 'Mintable',
          value: 'Disabled / Renounced',
          severity: 'positive',
          riskScore: 14,
          weightPct: 15,
        ),
        RiskFactorDto(
          label: 'Liquidity lock',
          value: 'Locked 180 days (92%)',
          severity: 'positive',
          riskScore: 16,
          weightPct: 20,
        ),
        RiskFactorDto(
          label: 'Owner privileges',
          value: 'Renounced',
          severity: 'positive',
          riskScore: 12,
          weightPct: 15,
        ),
        RiskFactorDto(
          label: 'Liquidity',
          value: 'Deep pool',
          severity: 'positive',
          riskScore: 18,
          weightPct: 10,
        ),
        RiskFactorDto(
          label: 'Contract audit',
          value: 'Completed (sample)',
          severity: 'positive',
          riskScore: 20,
          weightPct: 10,
        ),
      ],
      disclaimer:
          'Illustrative evidence only. Not an allegation about a real token.',
      assessedAt: DateTime.utc(2026, 11, 11, 14, 30),
    );
  });

  @override
  Future<Result<void, Failure>> reportSuspiciousToken(
    ReportSuspiciousTokenRequest request,
  ) => _run(() {});

  @override
  Future<Result<AlertDetailDto, Failure>> getAlertDetail(
    String alertId,
  ) => _run(() {
    if (alertId.startsWith('missing-')) {
      throw NotFoundFailure('Alert $alertId not found.');
    }
    if (alertId == 'alert-critical-demo') {
      return AlertDetailDto(
        id: alertId,
        type: 'critical_risk',
        title: 'Critical token risk',
        subtitle: 'DEMO token · 14:30:00 UTC',
        primaryMetric: '24 / 100',
        secondaryMetric: 'Critical owner-permission change',
        statusLabel: 'Trading blocked',
        evidenceRows: const {
          'Owner privileges': 'Critical',
          'Liquidity': 'High concentration',
          'Contract audit': 'Unavailable',
        },
        whatThisMeans:
            'Trading is blocked. This warning cannot be dismissed to enable execution.',
        entityId: 'DEMO',
        timestamp: DateTime.utc(2026, 11, 11, 14, 30),
      );
    }
    return AlertDetailDto(
      id: alertId,
      type: 'whale',
      title: '1,250 BTC transferred',
      subtitle: 'Whale transfer · 14:32:18 UTC',
      primaryMetric: r'$84.29M',
      secondaryMetric: 'Confirmed · sample record',
      statusLabel: 'Confirmed',
      evidenceRows: const {
        'From': 'bc1q9x...4k2m',
        'To': 'bc1q7p...8z6n',
        'Network': 'Bitcoin',
        'Confirmations': '12',
      },
      whatThisMeans:
          'A large transfer occurred in the sample feed. Exchange attribution is illustrative; the transfer does not establish an intent to sell.',
      entityId: 'tx-1250-btc',
      timestamp: DateTime.utc(2026, 11, 11, 14, 32, 18),
    );
  });

  @override
  Future<Result<List<AlertItemDto>, Failure>> getNotifications(
    String userId, {
    DateTime? since,
    DateTime? before,
    String? beforeId,
    int? limit,
  }) => _run(() {
    var items = List<AlertItemDto>.from(_notifications);
    if (since != null) {
      items = items.where((n) => !n.createdAt.isBefore(since)).toList();
    }
    if (before != null) {
      items = items.where((n) => _beforeCursor(n, before, beforeId)).toList();
    }
    items.sort(compareAlertsNewestFirst);
    if (limit != null && items.length > limit) {
      items = items.sublist(0, limit);
    }
    return items;
  });

  @override
  Future<Result<void, Failure>> markAllNotificationsRead(String userId) =>
      _run(() {
        final now = DateTime.now().toUtc();
        for (var i = 0; i < _notifications.length; i++) {
          final n = _notifications[i];
          if (n.userId == userId && n.readAt == null) {
            _notifications[i] = n.copyWith(readAt: now);
          }
        }
      });

  @override
  Stream<RealtimeLinkState> get realtimeStatusStream =>
      _realtimeStatusController.stream;

  @override
  RealtimeLinkState get realtimeStatus => _realtimeStatus;

  static bool _beforeCursor(AlertItemDto n, DateTime before, String? beforeId) {
    if (n.createdAt.isBefore(before)) return true;
    return beforeId != null &&
        n.createdAt.isAtSameMomentAs(before) &&
        n.id.compareTo(beforeId) < 0;
  }

  @override
  Future<void> unsubscribeNotifications() async {}

  /// Mock-only: injects an alert as if it arrived over Realtime.
  void simulateRealtimeAlert(AlertItemDto alert) {
    if (!_notifications.any((n) => n.id == alert.id)) {
      _notifications.insert(0, alert);
    }
    if (!_alertsController.isClosed) _alertsController.add(alert);
  }

  /// Mock-only: flips the realtime link state (debug screen).
  void setRealtimeLinkState(RealtimeLinkState s) {
    _realtimeStatus = s;
    if (!_realtimeStatusController.isClosed) _realtimeStatusController.add(s);
  }

  @override
  Future<Result<void, Failure>> markNotificationRead(String notificationId) =>
      _run(() {
        final idx = _notifications.indexWhere((n) => n.id == notificationId);
        if (idx != -1) {
          _notifications[idx] = _notifications[idx].copyWith(
            readAt: DateTime.now().toUtc(),
          );
        }
      });

  @override
  Stream<AlertItemDto> subscribeSupabaseNotifications(String userId) =>
      _alertsController.stream;

  @override
  Future<Result<NotificationPreferencesDto, Failure>>
  getNotificationPreferences(String userId) => _run(() => _notifPrefs);

  @override
  Future<Result<NotificationPreferencesDto, Failure>>
  saveNotificationPreferences(NotificationPreferencesDto prefs) =>
      _run(() => _notifPrefs = prefs);

  @override
  Future<Result<void, Failure>> upsertPushDevice(PushDeviceRequest device) =>
      _run(() {});

  @override
  Future<Result<void, Failure>> deletePushDevice(String token) => _run(() {});

  @override
  Future<Result<ResearchBriefDto, Failure>> sendResearchChat(
    ResearchChatRequest request,
  ) => _run(() {
    final trimmed = request.question.trim();
    final lower = trimmed.toLowerCase();
    final isBtcInflowPrompt = lower.contains('btc') && lower.contains('inflow');

    final ResearchBriefDto brief;
    if (isBtcInflowPrompt) {
      brief = ResearchBriefDto(
        conversationId: request.conversationId ?? 'conv-demo-1',
        question: request.question,
        headline: 'A transfer does not prove intent.',
        body:
            'The sample shows 1,250 BTC moving to an exchange-labeled wallet. Custody changes, internal transfers and selling are possible explanations. Available evidence cannot distinguish them.',
        sources: const [
          ResearchSourceDto(
            index: '01',
            title: 'Sample transfer record',
            timestampLabel: '14:32 UTC',
          ),
          ResearchSourceDto(
            index: '02',
            title: 'Demo market snapshot',
            timestampLabel: '14:32 UTC',
          ),
        ],
        limitations:
            'Limitations: unknown owner identity and unverified exchange attribution. Demo response only.',
        entityId: 'tx-1250-btc',
        createdAt: DateTime.utc(2026, 11, 11, 14, 32),
      );
    } else {
      final convId =
          request.conversationId ?? 'conv-demo-${_researchHistory.length + 1}';
      final topic = trimmed.isEmpty ? 'market telemetry' : trimmed;
      brief = ResearchBriefDto(
        conversationId: convId,
        question: request.question,
        headline: 'Sample research brief: $topic',
        body:
            'Observed sample data for "$topic" shows mixed exchange netflows and steady liquidity depth across major spot pairs. Available evidence does not establish causal price direction.',
        sources: const [
          ResearchSourceDto(
            index: '01',
            title: 'Sample market & flow dataset',
            timestampLabel: '14:30 UTC',
          ),
          ResearchSourceDto(
            index: '02',
            title: 'Demo on-chain telemetry snapshot',
            timestampLabel: '14:32 UTC',
          ),
        ],
        limitations:
            'Limitations: unknown owner identity and unverified exchange attribution. Demo response only.',
        createdAt: DateTime.now().toUtc(),
      );
    }

    _researchHistory.removeWhere(
      (entry) =>
          entry.conversationId == brief.conversationId &&
          entry.question.trim().toLowerCase() ==
              brief.question.trim().toLowerCase(),
    );
    _researchHistory.insert(0, brief);
    return brief;
  });

  @override
  Future<Result<List<ResearchBriefDto>, Failure>> getResearchHistory() =>
      _run(() => List<ResearchBriefDto>.unmodifiable(_researchHistory));

  @override
  Future<Result<ReportExportDto, Failure>> exportResearchReport(
    ResearchExportRequest request,
  ) => _run(
    () => ReportExportDto(
      id: 'res-export-1',
      format: request.format,
      filename: 'quantachain_research_${request.period}.${request.format}',
      contentBase64: base64Encode(utf8.encode('QuantaChain Research Export')),
      generatedAt: DateTime.now().toUtc(),
    ),
  );

  @override
  Future<Result<List<InsightItemDto>, Failure>> getInsights() => _run(
    () => [
      InsightItemDto(
        id: 'ins-q4-2026',
        periodLabel: 'Quarterly · Q4 2026',
        title: 'On-chain custody trends',
        summary:
            'Exchange netflow variance remained within normal historical bounds.',
        limitations: 'Sample educational insight only.',
        publishedAt: DateTime.utc(2026, 11, 1),
      ),
    ],
  );

  @override
  Future<Result<ExchangeConnectionDto?, Failure>> getExchangeConnection() =>
      _run(() => _exchange);

  @override
  Future<Result<ExchangeConnectionDto, Failure>> connectExchange(
    ConnectExchangeRequest request,
  ) => _run(() {
    if (request.withdrawalsEnabled) {
      throw const ValidationFailure({
        'permissions': 'Keys with withdrawal permission are rejected.',
      });
    }
    final trimmedKey = request.apiKey.trim();
    if (trimmedKey.length < 4 ||
        trimmedKey.toUpperCase().startsWith('INVALID')) {
      throw const ValidationFailure({
        'apiKey': 'Invalid API key. Check the key and try again.',
      });
    }
    if (request.apiSecret.trim().isEmpty) {
      throw const ValidationFailure({'apiSecret': 'API secret is required.'});
    }
    final tail = trimmedKey.substring(trimmedKey.length - 4);
    _exchange = ExchangeConnectionDto(
      exchangeName: request.exchangeName,
      maskedKey: '••••••••••••$tail',
      canReadBalances: true,
      canTrade: true,
      withdrawalsDisabled: true,
      connectedAt: DateTime.now().toUtc(),
    );
    return _exchange!;
  });

  @override
  Future<Result<void, Failure>> disconnectExchange() => _run(() {
    _exchange = null;
  });

  @override
  Future<Result<OrderDto, Failure>> placeOrder(PlaceOrderRequest request) =>
      _run(isOrderSubmit: true, () {
        final exchange = _exchange;
        if (exchange == null) {
          throw const ForbiddenFailure(
            'No exchange connected. Connect an exchange before trading.',
          );
        }

        final base = request.symbol.split('/').first.trim().toUpperCase();
        final existingIdx = _orders.indexWhere(
          (o) => o.clientOrderId == request.clientOrderId,
        );
        if (existingIdx != -1) {
          if (_scenario == MockScenario.orderTimeout &&
              _orders[existingIdx].status == OrderStatusKind.unknown) {
            throw UnknownExecutionFailure(request.clientOrderId);
          }
          return _orders[existingIdx];
        }

        if (base == 'DEMO') {
          throw const ForbiddenFailure(
            'Order submission disabled due to critical token risk.',
          );
        }

        if (_scenario == MockScenario.orderTimeout) {
          final timedOut = OrderDto(
            clientOrderId: request.clientOrderId,
            symbol: request.symbol,
            side: request.side,
            type: request.type,
            status: OrderStatusKind.unknown,
            quantity: request.quantity,
            filledQuantity: Decimal.zero,
            limitPrice: request.limitPrice,
            stopPrice: request.stopPrice,
            fee: Decimal.parse('0.67'),
            feeAsset: 'USDT',
            exchangeName: exchange.exchangeName,
            updatedAt: DateTime.now().toUtc(),
          );
          _orders.insert(0, timedOut);
          throw UnknownExecutionFailure(request.clientOrderId);
        }

        if (base == 'REJECT') {
          final rejected = OrderDto(
            clientOrderId: request.clientOrderId,
            symbol: request.symbol,
            side: request.side,
            type: request.type,
            status: OrderStatusKind.rejected,
            quantity: request.quantity,
            filledQuantity: Decimal.zero,
            limitPrice: request.limitPrice,
            stopPrice: request.stopPrice,
            fee: Decimal.zero,
            feeAsset: 'USDT',
            exchangeName: exchange.exchangeName,
            rejectionReason:
                'Exchange rejected order: insufficient available balance.',
            updatedAt: DateTime.now().toUtc(),
          );
          _orders.insert(0, rejected);
          _ordersController.add(rejected);
          return rejected;
        }

        final marketPrice = _livePrices[base] ?? Decimal.parse('67432.80');
        final effectivePrice =
            request.limitPrice ?? request.stopPrice ?? marketPrice;
        final fee = (request.quantity * effectivePrice * Decimal.parse('0.001'))
            .round(scale: 2);

        final OrderStatusKind status;
        final Decimal filledQuantity;
        final Decimal? avgFillPrice;
        switch (request.type) {
          case OrderType.market:
            status = OrderStatusKind.filled;
            filledQuantity = request.quantity;
            avgFillPrice = marketPrice;
          case OrderType.limit:
            final limit = request.limitPrice ?? marketPrice;
            final isMarketable =
                (request.side == OrderSide.buy && limit >= marketPrice) ||
                (request.side == OrderSide.sell && limit <= marketPrice);
            if (isMarketable) {
              status = OrderStatusKind.filled;
              filledQuantity = request.quantity;
              avgFillPrice = limit;
            } else {
              status = OrderStatusKind.submitted;
              filledQuantity = Decimal.zero;
              avgFillPrice = null;
            }
          case OrderType.stopLoss:
            status = OrderStatusKind.submitted;
            filledQuantity = Decimal.zero;
            avgFillPrice = null;
        }

        final placed = OrderDto(
          clientOrderId: request.clientOrderId,
          exchangeOrderId: 'EX-${10000 + _orders.length}',
          symbol: request.symbol,
          side: request.side,
          type: request.type,
          status: status,
          quantity: request.quantity,
          filledQuantity: filledQuantity,
          limitPrice: request.limitPrice,
          stopPrice: request.stopPrice,
          avgFillPrice: avgFillPrice,
          fee: fee,
          feeAsset: 'USDT',
          exchangeName: exchange.exchangeName,
          updatedAt: DateTime.now().toUtc(),
        );
        _orders.insert(0, placed);
        _ordersController.add(placed);
        return placed;
      });

  @override
  Future<Result<List<OrderDto>, Failure>> getOpenOrders() => _run(
    () => _orders
        .where(
          (o) =>
              o.status == OrderStatusKind.pending ||
              o.status == OrderStatusKind.submitted ||
              o.status == OrderStatusKind.partiallyFilled ||
              o.status == OrderStatusKind.unknown,
        )
        .toList(),
  );

  @override
  Future<Result<List<OrderDto>, Failure>> getOrderHistory() =>
      _run(() => List<OrderDto>.unmodifiable(_orders));

  @override
  Future<Result<OrderDto, Failure>> getOrderStatus(String clientOrderId) =>
      _run(() {
        final idx = _orders.indexWhere((o) => o.clientOrderId == clientOrderId);
        if (idx == -1) {
          throw NotFoundFailure('Order $clientOrderId not found.');
        }
        return _orders[idx];
      });

  @override
  Future<Result<OrderDto, Failure>> cancelOrder(String clientOrderId) =>
      _run(() {
        final idx = _orders.indexWhere((o) => o.clientOrderId == clientOrderId);
        if (idx == -1) throw const NotFoundFailure('Order not found.');
        final existing = _orders[idx];
        if (existing.status == OrderStatusKind.filled) {
          throw const ConflictFailure(
            'Order already filled and cannot be cancelled.',
          );
        }
        if (existing.status == OrderStatusKind.cancelled ||
            existing.status == OrderStatusKind.rejected) {
          throw ConflictFailure('Order is already ${existing.status.name}.');
        }
        final updated = existing.copyWith(
          status: OrderStatusKind.cancelled,
          updatedAt: DateTime.now().toUtc(),
        );
        _orders[idx] = updated;
        _ordersController.add(updated);
        return updated;
      });

  @override
  Future<Result<PortfolioDto, Failure>> getPortfolio() => _run(
    () => PortfolioDto(
      totalValueUsd: Decimal.parse('48290.60'),
      pnlTodayUsd: Decimal.parse('1124.80'),
      pnlTodayPct: Decimal.parse('2.38'),
      pnl1MonthUsd: Decimal.parse('4190.20'),
      pnl1MonthPct: Decimal.parse('9.50'),
      availableQuoteUsd: Decimal.parse('2450.00'),
      quoteSymbol: 'USDT',
      holdings: [
        HoldingDto(
          symbol: 'BTC',
          allocationPct: Decimal.parse('56'),
          quantity: Decimal.parse('0.401032'),
          valueUsd: Decimal.parse('27042.74'),
          change24hPct: Decimal.parse('2.41'),
        ),
        HoldingDto(
          symbol: 'ETH',
          allocationPct: Decimal.parse('29'),
          quantity: Decimal.parse('3.976881'),
          valueUsd: Decimal.parse('14004.27'),
          change24hPct: Decimal.parse('1.82'),
        ),
        HoldingDto(
          symbol: 'USDC',
          allocationPct: Decimal.parse('15'),
          quantity: Decimal.parse('7243.59'),
          valueUsd: Decimal.parse('7243.59'),
          change24hPct: Decimal.parse('0.00'),
        ),
      ],
      performanceSeries: [
        Decimal.parse('44100.00'),
        Decimal.parse('44900.00'),
        Decimal.parse('44600.00'),
        Decimal.parse('45800.00'),
        Decimal.parse('45300.00'),
        Decimal.parse('46700.00'),
        Decimal.parse('48290.60'),
      ],
      timeframeSeries: [
        PortfolioTimeframeSeriesDto(
          timeframe: '1D',
          points: [
            Decimal.parse('47165.80'),
            Decimal.parse('47390.20'),
            Decimal.parse('47280.40'),
            Decimal.parse('47640.00'),
            Decimal.parse('47910.50'),
            Decimal.parse('48080.10'),
            Decimal.parse('48290.60'),
          ],
          labels: const ['00:00', '06:00', '12:00', '18:00', '24:00'],
        ),
        PortfolioTimeframeSeriesDto(
          timeframe: '1W',
          points: [
            Decimal.parse('46120.00'),
            Decimal.parse('46480.50'),
            Decimal.parse('46290.00'),
            Decimal.parse('46950.25'),
            Decimal.parse('47410.80'),
            Decimal.parse('47820.40'),
            Decimal.parse('48290.60'),
          ],
          labels: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
        ),
        PortfolioTimeframeSeriesDto(
          timeframe: '1M',
          points: [
            Decimal.parse('44100.00'),
            Decimal.parse('44900.00'),
            Decimal.parse('44600.00'),
            Decimal.parse('45800.00'),
            Decimal.parse('45300.00'),
            Decimal.parse('46700.00'),
            Decimal.parse('48290.60'),
          ],
          labels: const ['00:00', '06:00', '12:00', '18:00', '24:00'],
        ),
        PortfolioTimeframeSeriesDto(
          timeframe: '1Y',
          points: [
            Decimal.parse('34200.00'),
            Decimal.parse('36850.00'),
            Decimal.parse('35900.00'),
            Decimal.parse('39400.00'),
            Decimal.parse('42150.00'),
            Decimal.parse('45600.00'),
            Decimal.parse('48290.60'),
          ],
          labels: const ['Jan', 'Apr', 'Jul', 'Oct', 'Now'],
        ),
      ],
      updatedAt: DateTime.utc(2026, 11, 11, 14, 32),
    ),
  );

  @override
  Future<Result<void, Failure>> sendAuditEvent(AuditEventRequest request) =>
      _run(() {
        _auditEvents.add(request);
      });

  @override
  Future<Result<SystemStatusDto, Failure>> getSystemStatus() => _run(
    () => SystemStatusDto(
      status: 'ok',
      minAppVersion: BackendConfig.appMinVersion,
      serverTimeUtc: DateTime.now().toUtc(),
    ),
  );

  @override
  void dispose() {
    _disposed = true;
    _tickTimer?.cancel();
    _connStateController.close();
    _priceTicksController.close();
    _onchainController.close();
    _ordersController.close();
    _alertsController.close();
    _realtimeStatusController.close();
    _sessionExpiredController.close();
  }
}

// ===== 7. RIVERPOD PROVIDERS =====

final mockScenarioProvider = StateProvider<MockScenario>(
  (ref) => MockScenario.normal,
);

final backendGatewayProvider = Provider<BackendGateway>((ref) {
  if (BackendConfig.useMock) {
    final gateway = MockBackendGateway(
      initialScenario: ref.read(mockScenarioProvider),
    );
    ref.listen<MockScenario>(mockScenarioProvider, (_, next) {
      gateway.setScenario(next);
    });
    ref.onDispose(gateway.dispose);
    return gateway;
  }

  final gateway = HttpBackendGateway(connectWebSockets: true);
  ref.onDispose(gateway.dispose);
  return gateway;
});

final gatewayConnectionStateProvider = StreamProvider<GatewayConnectionState>((
  ref,
) {
  final gw = ref.watch(backendGatewayProvider);
  return gw.connectionStateStream;
});

final priceTicksStreamProvider = StreamProvider<PriceTickDto>((ref) {
  final gw = ref.watch(backendGatewayProvider);
  return gw.priceTicksStream;
});
