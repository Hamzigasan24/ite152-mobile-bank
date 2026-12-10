import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'app_config.dart';
import 'token_storage.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.details});

  final String message;
  final int? statusCode;
  final dynamic details;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

class ApiClient {
  factory ApiClient({
    required TokenStorage tokenStorage,
    http.Client? client,
    String? baseUrl,
  }) {
    final resolved = (baseUrl ?? AppConfig.apiBaseUrl).replaceAll(
      RegExp(r'/+$'),
      '',
    );
    AppConfig.validateBaseUrl(resolved);
    return ApiClient._(tokenStorage, client ?? http.Client(), resolved);
  }

  ApiClient._(this._tokenStorage, this._client, this._baseUrl);

  final TokenStorage _tokenStorage;
  final http.Client _client;
  final String _baseUrl;

  String? _accessToken;
  String? _refreshToken;
  Future<bool>? _refreshFuture;

  void Function()? onUnauthorized;

  bool get hasToken => _accessToken != null && _accessToken!.isNotEmpty;

  Future<void> initialize() async {
    try {
      _accessToken = await _tokenStorage.readAccessToken();
      _refreshToken = await _tokenStorage.readRefreshToken();
    } catch (_) {
      _accessToken = null;
      _refreshToken = null;
    }
  }

  Future<void> setTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    try {
      await _tokenStorage.saveTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
    } catch (_) {}
  }

  Future<void> clearToken() async {
    suspendSession();
    try {
      await _tokenStorage.clearTokens();
    } catch (_) {}
  }

  /// Stops attaching credentials without deleting the session from storage.
  void suspendSession() {
    _accessToken = null;
    _refreshToken = null;
  }

  String? get refreshToken => _refreshToken;

  /// Fetches a profile with just-issued credentials without replacing the
  /// saved session until sign-in has completed.
  Future<dynamic> getWithPendingAccessToken(String path, String accessToken) {
    return _send(
      () => _request(
        'GET',
        _buildUri(path),
        headers: _headers(includeAuth: false)
          ..['Authorization'] = 'Bearer $accessToken',
      ),
      retryOnUnauthorized: false,
      affectsSession: false,
    ).then(_decodeBody);
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) {
    final uri = _buildUri(path, query);
    return _send(
      () => _request('GET', uri, headers: _headers()),
      retryOnUnauthorized: true,
    ).then(_decodeBody);
  }

  Future<Uint8List> getBytes(
    String path, {
    Map<String, dynamic>? query,
    String accept = '*/*',
  }) async {
    final uri = _buildUri(path, query);
    final response = await _send(
      () => _request('GET', uri, headers: _headers()..['Accept'] = accept),
      retryOnUnauthorized: true,
    );
    return response.bodyBytes;
  }

  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, String>? headers,
    bool retryOnUnauthorized = true,
  }) {
    final uri = _buildUri(path);
    final requestHeaders = _headers();
    if (headers != null) {
      requestHeaders.addAll(headers);
    }
    return _send(
      () => _request(
        'POST',
        uri,
        headers: requestHeaders,
        body: body == null ? null : jsonEncode(body),
      ),
      retryOnUnauthorized: retryOnUnauthorized,
    ).then(_decodeBody);
  }

  Future<dynamic> delete(String path, {Map<String, dynamic>? query}) {
    final uri = _buildUri(path, query);
    return _send(
      () => _request('DELETE', uri, headers: _headers()),
      retryOnUnauthorized: true,
    ).then(_decodeBody);
  }

  void dispose() {
    _client.close();
  }

  Uri _buildUri(String path, [Map<String, dynamic>? query]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$_baseUrl$normalizedPath');
    if (query == null || query.isEmpty) {
      return uri;
    }

    final parameters = <String, String>{};
    query.forEach((key, value) {
      if (value != null) {
        parameters[key] = value.toString();
      }
    });
    return uri.replace(queryParameters: parameters);
  }

  Map<String, String> _headers({bool includeAuth = true}) {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (includeAuth && _accessToken != null && _accessToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_accessToken';
    }
    return headers;
  }

  Future<http.Response> _request(
    String method,
    Uri uri, {
    required Map<String, String> headers,
    String? body,
  }) async {
    // API routes are canonical. Never forward credentials or data to a redirect.
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll(headers);
    if (body != null) request.body = body;
    return http.Response.fromStream(await _client.send(request));
  }

  Future<http.Response> _send(
    Future<http.Response> Function() request, {
    required bool retryOnUnauthorized,
    bool affectsSession = true,
  }) async {
    try {
      final response = await request().timeout(AppConfig.requestTimeout);
      return await _handleResponse(
        response,
        retryOnUnauthorized: retryOnUnauthorized,
        affectsSession: affectsSession,
        retry: request,
      );
    } on TimeoutException {
      throw const ApiException('The request timed out. Please try again.');
    } on SocketException {
      throw const ApiException(
        'Unable to reach the bank server. Check your connection.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Unable to reach the bank server. Check your connection.',
      );
    }
  }

  Future<http.Response> _handleResponse(
    http.Response response, {
    required bool retryOnUnauthorized,
    required bool affectsSession,
    required Future<http.Response> Function() retry,
  }) async {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response;
    }

    if (response.statusCode == 401 &&
        retryOnUnauthorized &&
        (_refreshToken != null && _refreshToken!.isNotEmpty)) {
      final refreshed = await _refreshAccessToken();
      if (refreshed) {
        final retried = await retry().timeout(AppConfig.requestTimeout);
        return _handleResponse(
          retried,
          retryOnUnauthorized: false,
          affectsSession: affectsSession,
          retry: retry,
        );
      }
    }

    if (response.statusCode == 401 && affectsSession && hasToken) {
      await clearToken();
      onUnauthorized?.call();
    }

    final decoded = _decodeBody(response, allowMalformed: true);
    throw ApiException(
      _errorMessage(decoded, response.statusCode),
      statusCode: response.statusCode,
      details: decoded,
    );
  }

  Future<bool> _refreshAccessToken() async {
    _refreshFuture ??= _doRefreshAccessToken();
    try {
      return await _refreshFuture!;
    } finally {
      _refreshFuture = null;
    }
  }

  Future<bool> _doRefreshAccessToken() async {
    final refreshToken = _refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      return false;
    }
    final uri = _buildUri('/auth/refresh');
    final response = await _request(
      'POST',
      uri,
      headers: _headers(includeAuth: false),
      body: jsonEncode({'refresh_token': refreshToken}),
    ).timeout(AppConfig.requestTimeout);
    if (_refreshToken != refreshToken) {
      return false;
    }
    final status = response.statusCode;
    if (status == 400 || status == 401 || status == 403) {
      return false; // Reject the original 401 and expire the session.
    }
    if (status < 200 || status >= 300) {
      throw const ApiException(
        'Unable to refresh your session. Please try again.',
      );
    }
    final map = _asMap(_decodeBody(response));
    final access = _asString(map['access_token']);
    final refresh = _asString(map['refresh_token']);
    if (access.isEmpty || refresh.isEmpty) {
      throw const ApiException(
        'Unable to refresh your session. Please try again.',
      );
    }
    await setTokens(accessToken: access, refreshToken: refresh);
    return true;
  }

  dynamic _decodeBody(http.Response response, {bool allowMalformed = false}) {
    if (response.bodyBytes.isEmpty) {
      return null;
    }
    final text = utf8.decode(
      response.bodyBytes,
      allowMalformed: allowMalformed,
    );
    if (text.trim().isEmpty) {
      return null;
    }
    try {
      return jsonDecode(text);
    } catch (_) {
      return text;
    }
  }

  String _errorMessage(dynamic data, int statusCode) {
    if (data is Map) {
      final detail = data['detail'];
      if (detail is String && detail.trim().isNotEmpty) {
        return detail.trim();
      }
      if (detail is List) {
        final messages = detail
            .map(_validationMessage)
            .where((message) => message.isNotEmpty)
            .toList();
        if (messages.isNotEmpty) {
          return messages.join('\n');
        }
      }

      final errors = data['errors'];
      if (errors is List) {
        final messages = errors
            .map(_validationMessage)
            .where((message) => message.isNotEmpty)
            .toList();
        if (messages.isNotEmpty) {
          return messages.join('\n');
        }
      }

      final message = data['message'];
      if (message is String && message.trim().isNotEmpty) {
        return message.trim();
      }
    }

    if (data is String &&
        data.trim().isNotEmpty &&
        !data.trimLeft().startsWith('<') &&
        data.length <= 240) {
      return data.trim();
    }

    if (statusCode == 401) {
      return 'Your session has expired. Please sign in again.';
    }
    if (statusCode == 403) {
      return 'You do not have permission to perform this action.';
    }
    if (statusCode == 404) {
      return 'The requested resource was not found.';
    }
    if (statusCode >= 500) {
      return 'The bank server is having trouble. Please try again.';
    }
    return 'Request failed ($statusCode).';
  }

  String _validationMessage(dynamic item) {
    if (item is Map) {
      final message = item['msg'] ?? item['detail'] ?? item['message'];
      if (message is String && message.trim().isNotEmpty) {
        return message.trim();
      }
      return item.toString();
    }
    if (item == null) {
      return '';
    }
    return item.toString();
  }
}

Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }
  throw const ApiException('Unexpected response from the bank server.');
}

String _asString(dynamic value) {
  if (value == null) {
    return '';
  }
  return value.toString();
}
