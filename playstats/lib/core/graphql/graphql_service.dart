import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:playstats/core/config/app_config.dart';
import 'package:playstats/core/auth/auth_service.dart';

class GraphQLService {
  static final AuthService _authService = AuthService();

  /// Execute a GraphQL query/mutation and return the data map.
  /// On JWT errors, automatically refreshes token and retries once.
  static Future<Map<String, dynamic>> query(
    String query, {
    Map<String, dynamic>? variables,
  }) async {
    return _executeWithRetry(query, variables: variables, retried: false);
  }

  static Future<Map<String, dynamic>> _executeWithRetry(
    String query, {
    Map<String, dynamic>? variables,
    required bool retried,
  }) async {
    try {
      final token = await _authService.getAccessToken();
      // Extract query name for logging
      final queryName = RegExp(r'(?:query|mutation)\s+(\w+)').firstMatch(query)?.group(1) ?? 'unknown';
      debugPrint('[GQL] $queryName (token: ${token != null ? "yes" : "null"})');

      final response = await http.post(
        Uri.parse(AppConfig.nhostGraphqlUrl),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'query': query,
          if (variables != null) 'variables': variables,
        }),
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw GraphQLException(
          'HTTP ${response.statusCode}: ${response.body}',
        );
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;

      if (data['errors'] != null) {
        final errors = data['errors'] as List;
        final errorMsg = errors.isNotEmpty
            ? errors[0]['message'] as String? ?? 'Unknown GraphQL error'
            : 'Unknown GraphQL error';

        // If JWT error and haven't retried yet, refresh token and retry
        if (!retried && (errorMsg.contains('JWT') || errorMsg.contains('JWS'))) {
          debugPrint('[GQL] JWT error, refreshing token and retrying...');
          final refreshed = await _refreshToken();
          if (refreshed) {
            return _executeWithRetry(query, variables: variables, retried: true);
          }
        }

        throw GraphQLException(errorMsg);
      }

      return data['data'] as Map<String, dynamic>;
    } on GraphQLException {
      rethrow;
    } catch (e) {
      throw GraphQLException('GraphQL request failed: $e');
    }
  }

  /// Try to get a fresh JWT from Firebase → Vercel exchange
  static Future<bool> _refreshToken() async {
    try {
      final firebaseUser = FirebaseAuth.instance.currentUser;
      if (firebaseUser == null) return false;

      final idToken = await firebaseUser.getIdToken(true);
      if (idToken == null) return false;

      await _authService.exchangeToken(idToken);
      debugPrint('[GQL] Token refreshed successfully');
      return true;
    } catch (e) {
      debugPrint('[GQL] Token refresh failed: $e');
      return false;
    }
  }
}

class GraphQLException implements Exception {
  final String message;
  GraphQLException(this.message);

  @override
  String toString() => 'GraphQLException: $message';
}
