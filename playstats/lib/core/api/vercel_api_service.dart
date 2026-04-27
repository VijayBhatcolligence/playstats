import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:playstats/core/config/app_config.dart';
import 'package:playstats/core/auth/auth_service.dart';

class VercelApiService {
  final AuthService _authService;

  VercelApiService({AuthService? authService})
      : _authService = authService ?? AuthService();

  Future<Map<String, dynamic>> post(
    String endpoint,
    Map<String, dynamic> body,
  ) async {
    return _request('POST', endpoint, body: body, retried: false);
  }

  Future<Map<String, dynamic>> get(String endpoint) async {
    return _request('GET', endpoint, retried: false);
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String endpoint, {
    Map<String, dynamic>? body,
    required bool retried,
  }) async {
    final token = await _authService.getAccessToken();
    final url = Uri.parse('${AppConfig.vercelApiBaseUrl}$endpoint');

    debugPrint('[API] $method $endpoint (token: ${token != null ? "yes" : "null"})');

    late http.Response response;
    if (method == 'POST') {
      response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );
    } else {
      response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );
    }

    // Auto-refresh on 401 and retry once
    if (response.statusCode == 401 && !retried) {
      debugPrint('[API] 401 — refreshing token and retrying...');
      final refreshed = await _refreshToken();
      if (refreshed) {
        return _request(method, endpoint, body: body, retried: true);
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: response.body,
      );
    }
  }

  /// Refresh JWT via Firebase silent token refresh
  Future<bool> _refreshToken() async {
    try {
      final firebaseUser = FirebaseAuth.instance.currentUser;
      if (firebaseUser == null) return false;

      final idToken = await firebaseUser.getIdToken(true);
      if (idToken == null) return false;

      await _authService.exchangeToken(idToken);
      debugPrint('[API] Token refreshed OK');
      return true;
    } catch (e) {
      debugPrint('[API] Token refresh failed: $e');
      return false;
    }
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String message;

  ApiException({required this.statusCode, required this.message});

  @override
  String toString() => 'ApiException($statusCode): $message';
}
