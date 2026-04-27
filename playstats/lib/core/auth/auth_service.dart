import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:playstats/core/config/app_config.dart';

class AuthService {
  static const _storage = FlutterSecureStorage();
  static const _accessTokenKey = 'access_token';
  static const _userIdKey = 'user_id';
  static const _expiresAtKey = 'expires_at';
  static const _loggedOutKey = 'logged_out';

  /// Exchange Firebase ID token for Nhost JWT via Vercel API.
  /// For sign-up, pass name and mobileNumber.
  /// For sign-in, only firebaseIdToken is needed.
  Future<AuthResult> exchangeToken(
    String firebaseIdToken, {
    String? name,
    String? mobileNumber,
  }) async {
    final url = Uri.parse('${AppConfig.vercelApiBaseUrl}/api/auth/exchange');

    final body = <String, dynamic>{
      'firebaseIdToken': firebaseIdToken,
    };
    if (name != null) body['name'] = name;
    if (mobileNumber != null) body['mobileNumber'] = mobileNumber;

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final accessToken = data['accessToken'] as String;
      final userId = data['userId'] as String;
      final expiresAt = data['expiresAt'] as int;
      debugPrint('[AUTH-SVC] Got JWT: ${accessToken.substring(0, 50)}...');
      debugPrint('[AUTH-SVC] userId=$userId, expiresAt=$expiresAt');

      await _storeTokens(
        accessToken: accessToken,
        userId: userId,
        expiresAt: expiresAt,
      );

      return AuthResult(
        accessToken: accessToken,
        userId: userId,
        expiresAt: expiresAt,
      );
    } else {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      throw AuthException(data['error'] as String? ?? 'Token exchange failed');
    }
  }

  Future<void> _storeTokens({
    required String accessToken,
    required String userId,
    required int expiresAt,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _userIdKey, value: userId);
    await _storage.write(key: _expiresAtKey, value: expiresAt.toString());
  }

  Future<String?> getAccessToken() async {
    return _storage.read(key: _accessTokenKey);
  }

  Future<String?> getUserId() async {
    return _storage.read(key: _userIdKey);
  }

  Future<bool> isLoggedIn() async {
    final token = await getAccessToken();
    if (token == null || token.isEmpty) return false;

    // Check if token is expired
    final expiresStr = await _storage.read(key: _expiresAtKey);
    if (expiresStr != null) {
      final expiresAt = int.tryParse(expiresStr) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      if (now >= expiresAt) return false;
    }

    return true;
  }

  Future<void> logout() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _userIdKey);
    await _storage.delete(key: _expiresAtKey);
    await _storage.write(key: _loggedOutKey, value: 'true');
  }

  /// Returns true if user explicitly logged out
  Future<bool> wasLoggedOut() async {
    final val = await _storage.read(key: _loggedOutKey);
    return val == 'true';
  }

  /// Clear the logged-out flag (called on successful sign-in/sign-up)
  Future<void> clearLoggedOutFlag() async {
    await _storage.delete(key: _loggedOutKey);
  }
}

class AuthResult {
  final String accessToken;
  final String userId;
  final int expiresAt;

  AuthResult({
    required this.accessToken,
    required this.userId,
    required this.expiresAt,
  });
}

class AuthException implements Exception {
  final String message;
  AuthException(this.message);

  @override
  String toString() => message;
}
