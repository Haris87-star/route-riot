import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'secure_token_storage.dart';
import 'auth_api_client.dart';

enum AuthStatus {
  initial,
  loading,
  authenticated,
  unauthenticated,
  unverified,
  offlineAuthenticated,
  error,
}

class UserModel {
  final int id;
  final String fullName;
  final String email;
  final String role;
  final String accountStatus;
  final bool isVerified;
  final String primaryApp;
  final DateTime? lastLoginAt;
  final DateTime createdAt;

  const UserModel({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.accountStatus,
    required this.isVerified,
    required this.primaryApp,
    this.lastLoginAt,
    required this.createdAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as int? ?? 0,
      fullName: json['full_name'] as String? ?? 'User',
      email: json['email'] as String? ?? '',
      role: json['role'] as String? ?? 'commuter',
      accountStatus: json['account_status'] as String? ?? 'active',
      isVerified: json['is_verified'] as bool? ?? false,
      primaryApp: json['primary_app'] as String? ?? 'commuter',
      lastLoginAt: json['last_login_at'] != null ? DateTime.tryParse(json['last_login_at']) : null,
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at']) ?? DateTime.now() : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'full_name': fullName,
    'email': email,
    'role': role,
    'account_status': accountStatus,
    'is_verified': isVerified,
    'primary_app': primaryApp,
    'last_login_at': lastLoginAt?.toIso8601String(),
    'created_at': createdAt.toIso8601String(),
  };

  bool get isAdmin => role == 'admin';
}

class AuthState {
  final AuthStatus status;
  final UserModel? user;
  final String? accessToken;
  final String? refreshToken;
  final String? errorMessage;
  final String? pendingVerificationEmail;
  final int? offlineGraceDaysRemaining;

  const AuthState({
    required this.status,
    this.user,
    this.accessToken,
    this.refreshToken,
    this.errorMessage,
    this.pendingVerificationEmail,
    this.offlineGraceDaysRemaining,
  });

  factory AuthState.initial() => const AuthState(status: AuthStatus.initial);

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    String? accessToken,
    String? refreshToken,
    String? errorMessage,
    String? pendingVerificationEmail,
    int? offlineGraceDaysRemaining,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      errorMessage: errorMessage,
      pendingVerificationEmail: pendingVerificationEmail ?? this.pendingVerificationEmail,
      offlineGraceDaysRemaining: offlineGraceDaysRemaining ?? this.offlineGraceDaysRemaining,
    );
  }

  bool get isAuthenticated => status == AuthStatus.authenticated || status == AuthStatus.offlineAuthenticated;
  bool get isOfflineAuth => status == AuthStatus.offlineAuthenticated;
}

class AuthNotifier extends StateNotifier<AuthState> {
  final SecureTokenStorage _storage;
  final AuthApiClient _api;

  AuthNotifier({
    SecureTokenStorage? storage,
    AuthApiClient? api,
  })  : _storage = storage ?? secureTokenStorage,
        _api = api ?? authApiClient,
        super(AuthState.initial()) {
    checkSession();
  }

  /// Restores session on app startup
  Future<void> checkSession({bool allowOfflineGrace = false}) async {
    state = state.copyWith(status: AuthStatus.loading);
    try {
      final accToken = await _storage.getAccessToken();
      final refToken = await _storage.getRefreshToken();
      final profileMap = await _storage.getUserProfile();

      if (accToken == null || profileMap == null) {
        // Check offline grace period if enabled (for Demo app)
        if (allowOfflineGrace) {
          final graceUntil = await _storage.getOfflineGracePeriod();
          if (graceUntil != null && graceUntil.isAfter(DateTime.now())) {
            final days = graceUntil.difference(DateTime.now()).inDays + 1;
            state = state.copyWith(
              status: AuthStatus.offlineAuthenticated,
              offlineGraceDaysRemaining: days,
              user: profileMap != null ? UserModel.fromJson(profileMap) : null,
            );
            return;
          }
        }
        state = state.copyWith(status: AuthStatus.unauthenticated);
        return;
      }

      final cachedUser = UserModel.fromJson(profileMap);

      // Verify token live with server
      try {
        final liveProfile = await _api.getProfile(accToken);
        final liveUser = UserModel.fromJson(liveProfile);

        // Update 7-day offline grace period
        await _storage.saveOfflineGracePeriod(DateTime.now().add(const Duration(days: 7)));

        state = state.copyWith(
          status: AuthStatus.authenticated,
          user: liveUser,
          accessToken: accToken,
          refreshToken: refToken,
        );
      } on DioException catch (dioErr) {
        // If 401 Unauthorized, try refresh token
        if (dioErr.response?.statusCode == 401 && refToken != null) {
          try {
            final refreshed = await _api.refreshTokens(refreshToken: refToken);
            final newAcc = refreshed['access_token'] as String;
            final newRef = refreshed['refresh_token'] as String;
            final userData = UserModel.fromJson(refreshed['user'] as Map<String, dynamic>);

            await _storage.saveAuthSession(
              accessToken: newAcc,
              refreshToken: newRef,
              userProfile: userData.toJson(),
            );
            await _storage.saveOfflineGracePeriod(DateTime.now().add(const Duration(days: 7)));

            state = state.copyWith(
              status: AuthStatus.authenticated,
              user: userData,
              accessToken: newAcc,
              refreshToken: newRef,
            );
            return;
          } catch (_) {
            await _storage.clearAuthSession();
            state = state.copyWith(status: AuthStatus.unauthenticated);
            return;
          }
        }

        // Network connection error / offline
        if (dioErr.type == DioExceptionType.connectionTimeout ||
            dioErr.type == DioExceptionType.connectionError ||
            allowOfflineGrace) {
          final graceUntil = await _storage.getOfflineGracePeriod();
          if (graceUntil != null && graceUntil.isAfter(DateTime.now())) {
            final days = graceUntil.difference(DateTime.now()).inDays + 1;
            state = state.copyWith(
              status: AuthStatus.offlineAuthenticated,
              user: cachedUser,
              accessToken: accToken,
              refreshToken: refToken,
              offlineGraceDaysRemaining: days,
            );
            return;
          }
        }

        // Unauthenticated fallback
        state = state.copyWith(status: AuthStatus.unauthenticated);
      }
    } catch (e) {
      state = state.copyWith(status: AuthStatus.unauthenticated);
    }
  }

  /// Commuter and Demo application login
  Future<bool> login({
    required String email,
    required String password,
    String appType = 'commuter',
  }) async {
    state = state.copyWith(status: AuthStatus.loading, errorMessage: null);
    try {
      final res = await _api.login(
        email: email,
        password: password,
        appType: appType,
      );

      final accToken = res['access_token'] as String;
      final refToken = res['refresh_token'] as String;
      final user = UserModel.fromJson(res['user'] as Map<String, dynamic>);

      await _storage.saveAuthSession(
        accessToken: accToken,
        refreshToken: refToken,
        userProfile: user.toJson(),
      );
      // Store 7-day offline grace period
      await _storage.saveOfflineGracePeriod(DateTime.now().add(const Duration(days: 7)));

      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
        accessToken: accToken,
        refreshToken: refToken,
        errorMessage: null,
      );
      return true;
    } on DioException catch (e) {
      final msg = _extractErrorMessage(e, fallback: 'Invalid email or password.');
      final isUnverified = msg.toLowerCase().contains('not verified');

      state = state.copyWith(
        status: isUnverified ? AuthStatus.unverified : AuthStatus.unauthenticated,
        errorMessage: msg,
        pendingVerificationEmail: isUnverified ? email.trim().toLowerCase() : null,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: 'Network error. Please check server connection.',
      );
      return false;
    }
  }

  /// Three-factor Administrator Login
  Future<bool> adminLogin({
    required String email,
    required String password,
    required String adminAccessKey,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, errorMessage: null);
    try {
      final res = await _api.adminLogin(
        email: email,
        password: password,
        adminAccessKey: adminAccessKey,
      );

      final accToken = res['access_token'] as String;
      final refToken = res['refresh_token'] as String;
      final user = UserModel.fromJson(res['user'] as Map<String, dynamic>);

      if (user.role != 'admin') {
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: 'Access Denied: Account lacks administrator privileges.',
        );
        return false;
      }

      await _storage.saveAuthSession(
        accessToken: accToken,
        refreshToken: refToken,
        userProfile: user.toJson(),
      );

      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
        accessToken: accToken,
        refreshToken: refToken,
        errorMessage: null,
      );
      return true;
    } on DioException catch (e) {
      final msg = _extractErrorMessage(
        e,
        fallback: 'Invalid administrative credentials or authorization key.',
      );
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: msg,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: 'Server connection failed. Ensure backend is operational.',
      );
      return false;
    }
  }

  /// User Registration
  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    String appType = 'commuter',
  }) async {
    state = state.copyWith(status: AuthStatus.loading, errorMessage: null);
    try {
      await _api.register(
        fullName: fullName,
        email: email,
        password: password,
        appType: appType,
      );

      state = state.copyWith(
        status: AuthStatus.unverified,
        pendingVerificationEmail: email.trim().toLowerCase(),
        errorMessage: null,
      );
      return true;
    } on DioException catch (e) {
      final msg = _extractErrorMessage(e, fallback: 'Registration failed.');
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: msg,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: 'Network error during registration.',
      );
      return false;
    }
  }

  /// Email Verification via OTP or link token
  Future<bool> verifyEmail({
    required String email,
    required String otpCode,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, errorMessage: null);
    try {
      await _api.verifyEmail(
        email: email,
        otpCode: otpCode,
      );

      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        pendingVerificationEmail: null,
        errorMessage: null,
      );
      return true;
    } on DioException catch (e) {
      final msg = _extractErrorMessage(e, fallback: 'Invalid or expired verification code.');
      state = state.copyWith(
        status: AuthStatus.unverified,
        errorMessage: msg,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.unverified,
        errorMessage: 'Connection error while verifying email.',
      );
      return false;
    }
  }

  /// Resend Verification Code
  Future<bool> resendVerification(String email) async {
    try {
      await _api.resendVerification(email: email);
      return true;
    } on DioException catch (e) {
      state = state.copyWith(
        errorMessage: _extractErrorMessage(e, fallback: 'Failed to resend verification code.'),
      );
      return false;
    }
  }

  /// Forgot Password
  Future<bool> forgotPassword(String email) async {
    state = state.copyWith(status: AuthStatus.loading, errorMessage: null);
    try {
      await _api.forgotPassword(email: email);
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        pendingVerificationEmail: email.trim().toLowerCase(),
      );
      return true;
    } on DioException catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: _extractErrorMessage(e, fallback: 'Password reset request failed.'),
      );
      return false;
    }
  }

  /// Reset Password with OTP
  Future<bool> resetPassword({
    required String email,
    required String otpCode,
    required String newPassword,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, errorMessage: null);
    try {
      await _api.resetPassword(
        email: email,
        otpCode: otpCode,
        newPassword: newPassword,
      );
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: null,
      );
      return true;
    } on DioException catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: _extractErrorMessage(e, fallback: 'Password reset failed. Invalid or expired code.'),
      );
      return false;
    }
  }

  /// Logout
  Future<void> logout() async {
    final token = state.accessToken;
    if (token != null) {
      await _api.logout(token);
    }
    await _storage.clearAuthSession();
    state = AuthState.initial().copyWith(status: AuthStatus.unauthenticated);
  }

  String _extractErrorMessage(DioException e, {required String fallback}) {
    if (e.response?.data is Map) {
      final map = e.response!.data as Map;
      if (map.containsKey('detail')) {
        return map['detail'].toString();
      }
      if (map.containsKey('message')) {
        return map['message'].toString();
      }
    }
    return fallback;
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});
