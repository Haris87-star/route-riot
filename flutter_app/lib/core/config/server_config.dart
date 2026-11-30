import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../auth/auth_api_client.dart';
import '../auth/secure_token_storage.dart';

/// Validation status and metadata for a backend server URL
class ServerConfigState {
  final String baseUrl;
  final bool isLocalDevelopment;
  final bool isValid;
  final String? validationError;
  final bool isCheckingHealth;
  final bool? isHealthy;
  final String? serverVersion;
  final int? latencyMs;
  final String? healthMessage;
  final DateTime? lastChecked;

  const ServerConfigState({
    required this.baseUrl,
    required this.isLocalDevelopment,
    required this.isValid,
    this.validationError,
    this.isCheckingHealth = false,
    this.isHealthy,
    this.serverVersion,
    this.latencyMs,
    this.healthMessage,
    this.lastChecked,
  });

  ServerConfigState copyWith({
    String? baseUrl,
    bool? isLocalDevelopment,
    bool? isValid,
    String? validationError,
    bool? isCheckingHealth,
    bool? isHealthy,
    String? serverVersion,
    int? latencyMs,
    String? healthMessage,
    DateTime? lastChecked,
  }) {
    return ServerConfigState(
      baseUrl: baseUrl ?? this.baseUrl,
      isLocalDevelopment: isLocalDevelopment ?? this.isLocalDevelopment,
      isValid: isValid ?? this.isValid,
      validationError: validationError,
      isCheckingHealth: isCheckingHealth ?? this.isCheckingHealth,
      isHealthy: isHealthy ?? this.isHealthy,
      serverVersion: serverVersion ?? this.serverVersion,
      latencyMs: latencyMs ?? this.latencyMs,
      healthMessage: healthMessage ?? this.healthMessage,
      lastChecked: lastChecked ?? this.lastChecked,
    );
  }

  /// Extracts origin string (scheme://host:port) for token isolation
  String get origin {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null) return baseUrl;
    final portPart = uri.hasPort ? ':${uri.port}' : '';
    return '${uri.scheme}://${uri.host}$portPart';
  }
}

/// Authoritative Server Configuration & URL Manager
class ServerConfigNotifier extends StateNotifier<ServerConfigState> {
  static const String prefKey = 'route_riot_backend_url_v1';
  final SecureTokenStorage _tokenStorage;
  final AuthApiClient _authClient;

  ServerConfigNotifier([
    String? initialUrl,
    SecureTokenStorage? tokenStorage,
    AuthApiClient? authClient,
  ])  : _tokenStorage = tokenStorage ?? secureTokenStorage,
        _authClient = authClient ?? authApiClient,
        super(_createInitialState(initialUrl ?? ApiConstants.defaultBaseUrl)) {
    // If not supplied an explicit URL, load from SharedPreferences
    if (initialUrl == null) {
      _loadFromPrefs();
    } else {
      // Ensure auth client matches immediately
      _authClient.updateBaseUrl(state.baseUrl);
    }
  }

  static ServerConfigState _createInitialState(String url) {
    final sanitized = normalizeUrl(url);
    final validationErr = validateUrl(sanitized);
    final isLocal = isLocalDevUrl(sanitized);
    return ServerConfigState(
      baseUrl: sanitized,
      isLocalDevelopment: isLocal,
      isValid: validationErr == null,
      validationError: validationErr,
    );
  }

  /// Loads persisted configuration from SharedPreferences
  Future<void> loadFromPrefs() async {
    await _loadFromPrefs();
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(prefKey);
      if (saved != null && saved.trim().isNotEmpty) {
        final sanitized = normalizeUrl(saved);
        final validationErr = validateUrl(sanitized);
        final isLocal = isLocalDevUrl(sanitized);
        state = state.copyWith(
          baseUrl: sanitized,
          isLocalDevelopment: isLocal,
          isValid: validationErr == null,
          validationError: validationErr,
        );
        _authClient.updateBaseUrl(sanitized);
      }
    } catch (_) {}
  }

  /// Normalizes whitespace, schemes and trailing slashes
  static String normalizeUrl(String rawUrl) {
    var trimmed = rawUrl.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'http://$trimmed';
    }
    return trimmed;
  }

  /// Checks if URL is a private/local network address
  static bool isLocalDevUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    final host = uri.host.toLowerCase();
    if (uri.scheme == 'http') {
      if (host == 'localhost' ||
          host == '127.0.0.1' ||
          host == '10.0.2.2' ||
          host.startsWith('10.') ||
          host.startsWith('192.168.') ||
          host.startsWith('172.16.') ||
          host.startsWith('172.17.') ||
          host.startsWith('172.18.') ||
          host.startsWith('172.19.') ||
          host.startsWith('172.20.') ||
          host.startsWith('172.21.') ||
          host.startsWith('172.22.') ||
          host.startsWith('172.23.') ||
          host.startsWith('172.24.') ||
          host.startsWith('172.25.') ||
          host.startsWith('172.26.') ||
          host.startsWith('172.27.') ||
          host.startsWith('172.28.') ||
          host.startsWith('172.29.') ||
          host.startsWith('172.30.') ||
          host.startsWith('172.31.')) {
        return true;
      }
    }
    return false;
  }

  /// Validates URL syntax and production security rules
  static String? validateUrl(String url) {
    if (url.trim().isEmpty) {
      return 'Server URL cannot be empty.';
    }
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return 'Invalid URL format. Expected http://<host>:<port>';
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      return 'Scheme must be http:// or https://';
    }

    // Production check: In release mode, non-local public hosts must use HTTPS
    if (kReleaseMode && uri.scheme == 'http' && !isLocalDevUrl(url)) {
      return 'Production public endpoints must use HTTPS encryption.';
    }

    return null;
  }

  /// Persists and updates the active backend URL across all networking clients
  /// If the server origin changes, clears session tokens for security isolation.
  Future<bool> setBaseUrl(String newUrl, {bool confirmOriginChange = true}) async {
    final sanitized = normalizeUrl(newUrl);
    final validationErr = validateUrl(sanitized);
    if (validationErr != null) {
      state = state.copyWith(
        isValid: false,
        validationError: validationErr,
      );
      return false;
    }

    final isLocal = isLocalDevUrl(sanitized);
    final oldOrigin = state.origin;
    final newUri = Uri.parse(sanitized);
    final portPart = newUri.hasPort ? ':${newUri.port}' : '';
    final newOrigin = '${newUri.scheme}://${newUri.host}$portPart';

    final originChanged = oldOrigin != newOrigin;

    // Token isolation: clear server-bound auth session when origin changes
    if (originChanged) {
      await _tokenStorage.clearAuthSession();
    }

    // Persist in SharedPreferences
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefKey, sanitized);
    } catch (_) {}

    // Synchronize AuthApiClient
    _authClient.updateBaseUrl(sanitized);

    state = state.copyWith(
      baseUrl: sanitized,
      isLocalDevelopment: isLocal,
      isValid: true,
      validationError: null,
      isHealthy: null,
      healthMessage: null,
      latencyMs: null,
    );

    return true;
  }

  /// Live Health Check Probe to verify backend connectivity
  Future<bool> probeHealth([String? urlToProbe]) async {
    final targetUrl = normalizeUrl(urlToProbe ?? state.baseUrl);
    final validationErr = validateUrl(targetUrl);
    if (validationErr != null) {
      state = state.copyWith(
        isCheckingHealth: false,
        isHealthy: false,
        healthMessage: validationErr,
      );
      return false;
    }

    state = state.copyWith(
      isCheckingHealth: true,
      healthMessage: 'Connecting to $targetUrl/health...',
    );

    final dio = Dio(
      BaseOptions(
        baseUrl: targetUrl,
        connectTimeout: const Duration(milliseconds: 3000),
        receiveTimeout: const Duration(milliseconds: 4000),
        headers: {
          'Accept': 'application/json',
          'X-Client-Platform': 'Flutter-Connection-Probe',
        },
      ),
    );

    final sw = Stopwatch()..start();
    try {
      final response = await dio.get('/health');
      sw.stop();
      final latency = sw.elapsedMilliseconds;

      if (response.statusCode == 200 && response.data is Map) {
        final data = response.data as Map;
        final version = data['version']?.toString() ?? '1.2.0';
        final status = data['status']?.toString() ?? 'ok';
        final services = data['services'] is Map ? (data['services'] as Map) : null;
        final dbStatus = services?['database']?.toString() ?? 'connected';
        final yoloStatus = services?['model_device']?.toString() ?? 'cuda';

        final msg = 'Connected (HTTP 200) • v$version • ${latency}ms • DB: $dbStatus, YOLO: $yoloStatus';

        state = state.copyWith(
          isCheckingHealth: false,
          isHealthy: status == 'ok',
          serverVersion: version,
          latencyMs: latency,
          healthMessage: msg,
          lastChecked: DateTime.now(),
        );
        return true;
      } else {
        state = state.copyWith(
          isCheckingHealth: false,
          isHealthy: false,
          healthMessage: 'Unexpected HTTP ${response.statusCode} response from server.',
          lastChecked: DateTime.now(),
        );
        return false;
      }
    } catch (e) {
      sw.stop();
      String diagnosis = 'Cannot connect to server at $targetUrl.';
      if (e is DioException) {
        if (e.type == DioExceptionType.connectionTimeout) {
          diagnosis = 'Connection timed out (3000ms). Verify phone and laptop are on the same Wi-Fi subnet.';
        } else if (e.type == DioExceptionType.connectionError) {
          diagnosis = 'Connection refused on port 8000. Ensure uvicorn is running with --host 0.0.0.0.';
        } else if (e.type == DioExceptionType.badResponse) {
          diagnosis = 'Server responded with HTTP ${e.response?.statusCode}. Expected Route Riot backend.';
        } else {
          diagnosis = e.message ?? 'Network socket error.';
        }
      }
      state = state.copyWith(
        isCheckingHealth: false,
        isHealthy: false,
        healthMessage: diagnosis,
        lastChecked: DateTime.now(),
      );
      return false;
    }
  }
}

/// Authoritative Server Configuration Provider
final serverConfigProvider =
    StateNotifierProvider<ServerConfigNotifier, ServerConfigState>((ref) {
  return ServerConfigNotifier();
});
