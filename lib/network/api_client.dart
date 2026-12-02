import 'dart:convert';

import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../config/api_config.dart';

class ApiClient {
  static Future<bool>? _refreshFuture;
  static bool _isLoggingOut = false;

  static Map<String, String> buildHeaders(Map<String, String>? headers) {
    return {
      'Content-Type': 'application/json',
      ...?headers,
      if (AuthSession.token != null)
        'Authorization': 'Bearer ${AuthSession.token}',
    };
  }

  static Future<void> logout() async {
    if (_isLoggingOut) return;

    _isLoggingOut = true;

    try {
      final pendingRefresh = _refreshFuture;

      if (pendingRefresh != null) {
        await pendingRefresh;
      }

      final refreshToken = AuthSession.refreshToken;

      if (refreshToken != null) {
        final response = await http
            .post(
              Uri.parse('${ApiConfig.baseUrl}/api/auth/logout'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'refreshToken': refreshToken}),
            )
            .timeout(const Duration(seconds: 10));

        if (response.statusCode != 200) {
          throw Exception('Failed to revoke session');
        }
      }
    } finally {
      try {
        await AuthSession.clear();
      } finally {
        _isLoggingOut = false;
      }
    }
  }

  static Future<bool> refreshSession() async {
    if (_isLoggingOut) {
      return false;
    }
    if (_refreshFuture != null) {
      return await _refreshFuture!;
    }

    final future = _performRefresh();

    _refreshFuture = future;

    try {
      return await future;
    } finally {
      _refreshFuture = null;
    }
  }

  static Future<bool> _performRefresh() async {
    final currentRefreshToken = AuthSession.refreshToken;
    if (currentRefreshToken == null) {
      await AuthSession.expireSession();
      return false;
    }

    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/auth/refresh'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refreshToken': currentRefreshToken}),
      );

      // Ignore the response if the session changed
      // while the refresh request was running.
      if (AuthSession.refreshToken != currentRefreshToken) {
        return false;
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        final user = data['user'];

        await AuthSession.saveSession(
          newToken: data['token'],
          newRefreshToken: data['refreshToken'],
          newUserId: user['id'],
          newBusinessId: user['businessId'],
          newStaffId: user['staffId'],
          newFirstName: user['firstName'],
          newLastName: user['lastName'],
          newEmail: user['email'],
          newRole: user['role'],
        );

        return true;
      }

      if (response.statusCode == 401 || response.statusCode == 403) {
        await AuthSession.expireSession();
      }
      return false;
    } catch (_) {
      // Do not log the user out because of a
      // temporary network or server failure.
      return false;
    }
  }

  static Future<http.Response> _request(
    Future<http.Response> Function() request,
  ) async {
    final originalToken = AuthSession.token;
    final originalUserId = AuthSession.userId;

    final response = await request();
    if (response.statusCode != 401 || _isLoggingOut) {
      return response;
    }

    if (AuthSession.userId != originalUserId || AuthSession.token == null) {
      return response;
    }

    // Another request may have already renewed
    // the access token.
    if (AuthSession.token != originalToken) {
      return await request();
    }

    final refreshed = await refreshSession();

    if (!refreshed || _isLoggingOut || AuthSession.userId != originalUserId) {
      return response;
    }

    return await request();
  }

  static Future<http.Response> get(Uri url, {Map<String, String>? headers}) {
    return _request(() => http.get(url, headers: buildHeaders(headers)));
  }

  static Future<http.Response> post(
    Uri url, {
    Map<String, String>? headers,
    Object? body,
  }) {
    return _request(
      () => http.post(url, headers: buildHeaders(headers), body: body),
    );
  }

  static Future<http.Response> put(
    Uri url, {
    Map<String, String>? headers,
    Object? body,
  }) {
    return _request(
      () => http.put(url, headers: buildHeaders(headers), body: body),
    );
  }

  static Future<http.Response> patch(
    Uri url, {
    Map<String, String>? headers,
    Object? body,
  }) {
    return _request(
      () => http.patch(url, headers: buildHeaders(headers), body: body),
    );
  }

  static Future<http.Response> delete(
    Uri url, {
    Map<String, String>? headers,
    Object? body,
  }) {
    return _request(
      () => http.delete(url, headers: buildHeaders(headers), body: body),
    );
  }
}
