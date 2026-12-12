import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/errors/failure.dart';
import '../data/token_storage.dart';

enum AuthStatus { signedOut, signedIn }

@immutable
class AuthState {
  const AuthState({
    this.status = AuthStatus.signedOut,
    this.user,
    this.isLoading = false,
    this.isSubmitting = false,
    this.mfaToken,
    this.errorMessage,
    this.noticeMessage,
  });

  final AuthStatus status;
  final UserPublic? user;
  final bool isLoading;
  final bool isSubmitting;
  final String? mfaToken;
  final String? errorMessage;
  final String? noticeMessage;

  bool get isSignedIn => status == AuthStatus.signedIn;
  bool get isAdmin => user?.role == 'admin';

  AuthState copyWith({
    AuthStatus? status,
    UserPublic? user,
    bool? isLoading,
    bool? isSubmitting,
    String? mfaToken,
    String? errorMessage,
    String? noticeMessage,
    bool clearMfa = false,
    bool clearError = false,
    bool clearNotice = false,
    bool clearUser = false,
  }) => AuthState(
    status: status ?? this.status,
    user: clearUser ? null : (user ?? this.user),
    isLoading: isLoading ?? this.isLoading,
    isSubmitting: isSubmitting ?? this.isSubmitting,
    mfaToken: clearMfa ? null : (mfaToken ?? this.mfaToken),
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    noticeMessage: clearNotice ? null : (noticeMessage ?? this.noticeMessage),
  );
}

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._gateway, this._storage) : super(const AuthState()) {
    _gateway.setTokenListener((tokens) {
      _storage.write(tokens);
    });
  }

  final BackendGateway _gateway;
  final TokenStorage _storage;

  /// Restores a saved session: tokens → `GET /auth/me`.
  Future<void> restoreSession() async {
    state = state.copyWith(isLoading: true);
    final tokens = await _storage.read();
    if (tokens == null) {
      state = state.copyWith(isLoading: false, status: AuthStatus.signedOut);
      return;
    }
    _gateway.setTokens(tokens);
    final me = await _gateway.getMe();
    switch (me) {
      case Success(:final value):
        state = state.copyWith(
          status: AuthStatus.signedIn,
          user: value,
          isLoading: false,
        );
      case Err():
        _gateway.setTokens(null);
        await _storage.write(null);
        state = state.copyWith(
          status: AuthStatus.signedOut,
          isLoading: false,
          clearUser: true,
        );
    }
  }

  Future<bool> login({required String email, required String password}) async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearNotice: true,
    );
    final result = await _gateway.login(email: email, password: password);
    return _applyAuthResult(result);
  }

  Future<bool> verifyMfa(String code) async {
    final token = state.mfaToken;
    if (token == null) return false;
    state = state.copyWith(isSubmitting: true, clearError: true);
    final result = await _gateway.verifyMfa(mfaToken: token, code: code);
    return _applyAuthResult(result);
  }

  Future<bool> register({
    required String email,
    required String password,
    String? fullName,
  }) async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearNotice: true,
    );
    final result = await _gateway.register(
      email: email,
      password: password,
      fullName: fullName,
    );
    return _applyAuthResult(result);
  }

  Future<bool> _applyAuthResult(Result<AuthResponse, Failure> result) async {
    switch (result) {
      case Success(:final value):
        if (value.mfaRequired && value.tokens == null) {
          state = state.copyWith(
            isSubmitting: false,
            mfaToken: value.mfaToken,
            clearError: true,
          );
          return false;
        }
        final tokens = value.tokens;
        if (tokens != null) {
          _gateway.setTokens(tokens);
          unawaited(_storage.write(tokens));
        }
        state = AuthState(
          status: AuthStatus.signedIn,
          user: value.user,
          isLoading: false,
        );
        return true;
      case Err(:final error):
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: _messageFor(error),
        );
        return false;
    }
  }

  String _messageFor(Failure failure) {
    if (failure is NetworkFailure) {
      return 'Backend unreachable. Check your connection.';
    }
    if (failure is ValidationFailure) return failure.message;
    return failure.message;
  }

  Future<void> refreshUser() async {
    final me = await _gateway.getMe();
    if (me case Success(:final value)) {
      state = state.copyWith(user: value, status: AuthStatus.signedIn);
    }
  }

  Future<void> updatePreferences(
    UserPreferences preferences, {
    String? fullName,
  }) async {
    final result = await _gateway.updateMe(
      fullName: fullName,
      preferences: preferences,
    );
    switch (result) {
      case Success(:final value):
        state = state.copyWith(
          user: value,
          noticeMessage: 'Profile and preferences saved.',
        );
      case Err(:final error):
        state = state.copyWith(errorMessage: error.message);
    }
  }

  Future<void> logout({bool allDevices = false}) async {
    await _gateway.logout(allDevices: allDevices);
    await _storage.write(null);
    state = const AuthState(isLoading: false);
  }

  Future<String?> forgotPassword(String email) async {
    final result = await _gateway.forgotPassword(email);
    return switch (result) {
      Success(:final value) => value,
      Err(:final error) => error.message,
    };
  }

  Future<String?> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    final result = await _gateway.resetPassword(
      token: token,
      newPassword: newPassword,
    );
    return switch (result) {
      Success() => null,
      Err(:final error) => error.message,
    };
  }

  Future<String?> oauthStart(String provider) async {
    final result = await _gateway.oauthStart(provider);
    return switch (result) {
      Success(:final value) => value.authorizationUrl,
      Err(:final error) => error.message,
    };
  }

  void setError(String? message) {
    state = state.copyWith(errorMessage: message, clearError: message == null);
  }

  void cancelMfa() => state = state.copyWith(clearMfa: true);
}

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) {
    return AuthController(
      ref.watch(backendGatewayProvider),
      ref.watch(tokenStorageProvider),
    );
  },
);
