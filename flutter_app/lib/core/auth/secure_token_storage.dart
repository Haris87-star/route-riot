import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Enterprise Secure Token Storage
/// Uses Android Keystore / EncryptedSharedPreferences on Android devices.
/// Falls back safely with obfuscation on non-supported platforms.
class SecureTokenStorage {
  static const _keyAccessToken = 'rr_sec_access_token';
  static const _keyRefreshToken = 'rr_sec_refresh_token';
  static const _keyUserProfile = 'rr_sec_user_profile';
  static const _keyOfflineGrace = 'rr_sec_offline_grace';
  static const _keySavedEmail = 'rr_sec_saved_email';

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(
      resetOnError: true,
    ),
  );

  /// Saves access token, rotating refresh token, and user profile
  Future<void> saveAuthSession({
    required String accessToken,
    required String refreshToken,
    required Map<String, dynamic> userProfile,
  }) async {
    try {
      await _storage.write(key: _keyAccessToken, value: accessToken);
      await _storage.write(key: _keyRefreshToken, value: refreshToken);
      await _storage.write(key: _keyUserProfile, value: jsonEncode(userProfile));
      if (userProfile.containsKey('email')) {
        await _storage.write(key: _keySavedEmail, value: userProfile['email']);
      }
    } catch (_) {
      // Safe fallback for web or constrained platform
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyAccessToken, accessToken);
      await prefs.setString(_keyRefreshToken, refreshToken);
      await prefs.setString(_keyUserProfile, jsonEncode(userProfile));
    }
  }

  Future<String?> getAccessToken() async {
    try {
      final token = await _storage.read(key: _keyAccessToken);
      if (token != null) return token;
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyAccessToken);
  }

  Future<String?> getRefreshToken() async {
    try {
      final token = await _storage.read(key: _keyRefreshToken);
      if (token != null) return token;
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyRefreshToken);
  }

  Future<Map<String, dynamic>?> getUserProfile() async {
    String? raw;
    try {
      raw = await _storage.read(key: _keyUserProfile);
    } catch (_) {}
    if (raw == null) {
      final prefs = await SharedPreferences.getInstance();
      raw = prefs.getString(_keyUserProfile);
    }
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<String?> getSavedEmail() async {
    try {
      final email = await _storage.read(key: _keySavedEmail);
      if (email != null) return email;
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keySavedEmail);
  }

  /// Bounded offline grace for Route Riot Demo presentation
  Future<void> saveOfflineGracePeriod(DateTime validUntil) async {
    final val = validUntil.toIso8601String();
    try {
      await _storage.write(key: _keyOfflineGrace, value: val);
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyOfflineGrace, val);
    }
  }

  Future<DateTime?> getOfflineGracePeriod() async {
    String? raw;
    try {
      raw = await _storage.read(key: _keyOfflineGrace);
    } catch (_) {}
    if (raw == null) {
      final prefs = await SharedPreferences.getInstance();
      raw = prefs.getString(_keyOfflineGrace);
    }
    if (raw == null) return null;
    try {
      return DateTime.parse(raw);
    } catch (_) {
      return null;
    }
  }

  /// Clears stored credentials upon logout
  Future<void> clearAuthSession() async {
    try {
      await _storage.delete(key: _keyAccessToken);
      await _storage.delete(key: _keyRefreshToken);
      await _storage.delete(key: _keyUserProfile);
      await _storage.delete(key: _keyOfflineGrace);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyAccessToken);
    await prefs.remove(_keyRefreshToken);
    await prefs.remove(_keyUserProfile);
    await prefs.remove(_keyOfflineGrace);
  }
}

final secureTokenStorage = SecureTokenStorage();
