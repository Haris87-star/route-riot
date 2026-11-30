import 'package:dio/dio.dart';
import '../constants/api_constants.dart';

/// Centralized Authentication & Admin Management API Service
class AuthApiClient {
  final Dio _dio;
  String _baseUrl;

  AuthApiClient({Dio? dio, String? baseUrl})
      : _baseUrl = baseUrl ?? ApiConstants.defaultBaseUrl,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ?? ApiConstants.defaultBaseUrl,
                connectTimeout: const Duration(seconds: 4),
                receiveTimeout: const Duration(seconds: 8),
                headers: {
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                },
              ),
            );

  String get baseUrl => _baseUrl;

  void updateBaseUrl(String newUrl) {
    var sanitized = newUrl.trim();
    if (sanitized.endsWith('/')) {
      sanitized = sanitized.substring(0, sanitized.length - 1);
    }
    _baseUrl = sanitized;
    _dio.options.baseUrl = _baseUrl;
  }

  // ==========================================================================
  // AUTHENTICATION ENDPOINTS
  // ==========================================================================

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
    String appType = 'commuter',
  }) async {
    final response = await _dio.post(
      '/api/v1/auth/register',
      data: {
        'full_name': fullName.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        'app_type': appType,
      },
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> verifyEmail({
    required String email,
    String? otpCode,
    String? token,
  }) async {
    final response = await _dio.post(
      '/api/v1/auth/verify-email',
      data: {
        'email': email.trim().toLowerCase(),
        if (otpCode != null) 'otp_code': otpCode.trim(),
        if (token != null) 'token': token.trim(),
      },
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> resendVerification({
    required String email,
  }) async {
    final response = await _dio.post(
      '/api/v1/auth/resend-verification',
      data: {
        'email': email.trim().toLowerCase(),
      },
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
    String appType = 'commuter',
    String? deviceInfo,
  }) async {
    final response = await _dio.post(
      '/api/v1/auth/login',
      data: {
        'email': email.trim().toLowerCase(),
        'password': password,
        'app_type': appType,
        'device_info': deviceInfo ?? 'Flutter Device',
      },
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> adminLogin({
    required String email,
    required String password,
    required String adminAccessKey,
    String? deviceInfo,
  }) async {
    final response = await _dio.post(
      '/api/v1/auth/admin/login',
      data: {
        'email': email.trim().toLowerCase(),
        'password': password,
        'admin_access_key': adminAccessKey.trim(),
        'device_info': deviceInfo ?? 'Route Riot Admin Workstation',
      },
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> refreshTokens({
    required String refreshToken,
  }) async {
    final response = await _dio.post(
      '/api/v1/auth/refresh',
      data: {
        'refresh_token': refreshToken,
      },
    );
    return response.data as Map<String, dynamic>;
  }

  Future<void> logout(String accessToken) async {
    try {
      await _dio.post(
        '/api/v1/auth/logout',
        options: Options(
          headers: {'Authorization': 'Bearer $accessToken'},
        ),
      );
    } catch (_) {}
  }

  Future<Map<String, dynamic>> forgotPassword({
    required String email,
  }) async {
    final response = await _dio.post(
      '/api/v1/auth/forgot-password',
      data: {
        'email': email.trim().toLowerCase(),
      },
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String newPassword,
    String? otpCode,
    String? token,
  }) async {
    final response = await _dio.post(
      '/api/v1/auth/reset-password',
      data: {
        'email': email.trim().toLowerCase(),
        'new_password': newPassword,
        if (otpCode != null) 'otp_code': otpCode.trim(),
        if (token != null) 'token': token.trim(),
      },
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getProfile(String accessToken) async {
    final response = await _dio.get(
      '/api/v1/auth/me',
      options: Options(
        headers: {'Authorization': 'Bearer $accessToken'},
      ),
    );
    return response.data as Map<String, dynamic>;
  }

  // ==========================================================================
  // ADMINISTRATOR USER MANAGEMENT ENDPOINTS
  // ==========================================================================

  Future<Map<String, dynamic>> getAdminUserStats(String accessToken) async {
    final response = await _dio.get(
      '/api/v1/admin/users/stats',
      options: Options(
        headers: {'Authorization': 'Bearer $accessToken'},
      ),
    );
    return response.data as Map<String, dynamic>;
  }

  Future<List<dynamic>> listUsers(
    String accessToken, {
    String? search,
    String? appType,
    String? status,
    bool? isVerified,
    int skip = 0,
    int limit = 50,
  }) async {
    final Map<String, dynamic> query = {
      'skip': skip,
      'limit': limit,
    };
    if (search != null && search.isNotEmpty) query['search'] = search;
    if (appType != null) query['app_type'] = appType;
    if (status != null) query['status'] = status;
    if (isVerified != null) query['is_verified'] = isVerified;

    final response = await _dio.get(
      '/api/v1/admin/users',
      queryParameters: query,
      options: Options(
        headers: {'Authorization': 'Bearer $accessToken'},
      ),
    );
    return response.data as List<dynamic>;
  }

  Future<Map<String, dynamic>> getUserDetail(String accessToken, int userId) async {
    final response = await _dio.get(
      '/api/v1/admin/users/$userId',
      options: Options(
        headers: {'Authorization': 'Bearer $accessToken'},
      ),
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> suspendUser(String accessToken, int userId, {String? reason}) async {
    final response = await _dio.post(
      '/api/v1/admin/users/$userId/suspend',
      queryParameters: {if (reason != null) 'reason': reason},
      options: Options(
        headers: {'Authorization': 'Bearer $accessToken'},
      ),
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> reactivateUser(String accessToken, int userId) async {
    final response = await _dio.post(
      '/api/v1/admin/users/$userId/reactivate',
      options: Options(
        headers: {'Authorization': 'Bearer $accessToken'},
      ),
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> revokeUserSessions(String accessToken, int userId) async {
    final response = await _dio.post(
      '/api/v1/admin/users/$userId/revoke-sessions',
      options: Options(
        headers: {'Authorization': 'Bearer $accessToken'},
      ),
    );
    return response.data as Map<String, dynamic>;
  }

  Future<List<dynamic>> getAuditLogs(String accessToken, {int skip = 0, int limit = 50}) async {
    final response = await _dio.get(
      '/api/v1/admin/users/audit-logs',
      queryParameters: {'skip': skip, 'limit': limit},
      options: Options(
        headers: {'Authorization': 'Bearer $accessToken'},
      ),
    );
    return response.data as List<dynamic>;
  }

  Future<List<dynamic>> getLoginActivities(String accessToken, {int skip = 0, int limit = 50}) async {
    final response = await _dio.get(
      '/api/v1/admin/users/login-activity',
      queryParameters: {'skip': skip, 'limit': limit},
      options: Options(
        headers: {'Authorization': 'Bearer $accessToken'},
      ),
    );
    return response.data as List<dynamic>;
  }

  Future<String> exportUsersCsv(String accessToken) async {
    final response = await _dio.get(
      '/api/v1/admin/users/export/csv',
      options: Options(
        headers: {'Authorization': 'Bearer $accessToken'},
        responseType: ResponseType.plain,
      ),
    );
    return response.data.toString();
  }
}

final authApiClient = AuthApiClient();
