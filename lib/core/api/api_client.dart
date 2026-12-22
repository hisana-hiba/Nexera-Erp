import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../error/api_exception.dart';

class ApiResponse {
  ApiResponse(this.data, this.meta, this.status);

  final dynamic data;
  final Map<String, dynamic> meta;
  final int status;

  int get total {
    final pagination = meta['pagination'];
    if (pagination is Map && pagination['total'] is num) {
      return (pagination['total'] as num).toInt();
    }
    return 0;
  }
}

/// HTTP transport for the tenant API and the platform availability check.
/// Response objects are decoded by the model classes, not here.
class ApiClient {
  ApiClient({
    http.Client? httpClient,
    this.platformBaseUrl = 'https://api.nexeraerp.com/api/v1',
    this.rootDomain = 'nexeraerp.com',
  }) : _http = httpClient ?? http.Client();

  final http.Client _http;
  final String platformBaseUrl;
  final String rootDomain;

  String? tenantBaseUrl;
  String? accessToken;
  final Map<String, String> cookies = {};

  void useSubdomain(String subdomain) {
    tenantBaseUrl = 'https://$subdomain.$rootDomain/api/v1';
  }

  /// Points later requests at `https://{host}/api/v1`.
  void useHost(String host) {
    tenantBaseUrl = 'https://${host.trim().toLowerCase()}/api/v1';
  }

  void clearSession() {
    accessToken = null;
    cookies.clear();
  }

  Future<ApiResponse> get(
    String path, {
    Map<String, String>? query,
    bool auth = true,
    bool session = true,
    String? base,
  }) {
    return _send('GET', path, query: query, auth: auth, session: session, base: base);
  }

  Future<ApiResponse> post(
    String path, {
    Object? body,
    Map<String, String>? query,
    bool auth = true,
    bool session = true,
    String? base,
  }) {
    return _send('POST', path, body: body, query: query, auth: auth, session: session, base: base);
  }

  Future<ApiResponse> patch(
    String path, {
    Object? body,
    bool auth = true,
    bool session = true,
  }) {
    return _send('PATCH', path, body: body, auth: auth, session: session);
  }

  Future<ApiResponse> put(
    String path, {
    Object? body,
    bool auth = true,
    bool session = true,
  }) {
    return _send('PUT', path, body: body, auth: auth, session: session);
  }

  Future<ApiResponse> delete(String path, {bool auth = true, bool session = true}) {
    return _send('DELETE', path, auth: auth, session: session);
  }

  Future<ApiResponse> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    required bool auth,
    required bool session,
    String? base,
  }) async {
    final root = base ?? tenantBaseUrl;
    if (root == null || root.isEmpty) {
      const message = 'Connect to your company domain before continuing.';
      _console('$method $path failed: $message');
      throw ApiException(message);
    }
    final normalized = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$root$normalized').replace(
      queryParameters: (query == null || query.isEmpty) ? null : query,
    );
    final request = http.Request(method, uri);
    request.headers['Accept'] = 'application/json';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    if (auth && (accessToken ?? '').isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $accessToken';
    }
    if (cookies.isNotEmpty) {
      request.headers['Cookie'] = cookies.entries.map((entry) => '${entry.key}=${entry.value}').join('; ');
    }
    _console('→ $method $uri');
    if (body != null) _console('request ${_pretty(_redact(body))}');

    late http.StreamedResponse streamed;
    try {
      streamed = await _http.send(request).timeout(const Duration(seconds: 30));
    } on TimeoutException {
      const message = 'The server took too long to respond. Try again.';
      _console('← $method $uri failed: $message');
      throw ApiException(message);
    } on SocketException {
      const message = 'You are offline. Check your connection and try again.';
      _console('← $method $uri failed: $message');
      throw ApiException(message);
    } on http.ClientException {
      const message = 'You are offline. Check your connection and try again.';
      _console('← $method $uri failed: $message');
      throw ApiException(message);
    }

    final raw = await streamed.stream.bytesToString();
    _storeCookies(streamed.headers);
    dynamic decoded;
    if (raw.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(raw);
      } catch (_) {
        decoded = raw;
      }
    }
    final status = streamed.statusCode;
    _console('← $status $method $uri');
    _console('response ${_pretty(_compact(decoded ?? raw))}');
    if (status == 401 && session) {
      _console('session expired');
      throw SessionExpiredException();
    }
    if (decoded is Map && decoded['success'] == false) {
      final message = _message(decoded) ?? 'Request failed.';
      _console('error $message');
      throw ApiException(message, status: status, code: _code(decoded));
    }
    if (status < 200 || status >= 300) {
      final message = _message(decoded) ?? 'Request failed ($status).';
      _console('error $message');
      throw ApiException(message, status: status, code: _code(decoded));
    }
    if (decoded is Map && decoded.containsKey('success') && decoded.containsKey('data')) {
      final meta = decoded['meta'] is Map
          ? Map<String, dynamic>.from(decoded['meta'] as Map)
          : <String, dynamic>{};
      return ApiResponse(decoded['data'], meta, status);
    }
    return ApiResponse(decoded, const {}, status);
  }

  void _storeCookies(Map<String, String> headers) {
    final header = headers['set-cookie'];
    if (header == null || header.isEmpty) return;
    for (final part in header.split(',')) {
      final piece = part.split(';').first.trim();
      final split = piece.indexOf('=');
      if (split <= 0) continue;
      final name = piece.substring(0, split).trim();
      if (name.toLowerCase() == 'path' || name.toLowerCase() == 'expires') continue;
      cookies[name] = piece.substring(split + 1).trim();
    }
  }

  void _console(String message) {
    if (!kDebugMode) return;
    for (final line in message.split('\n')) {
      debugPrint('[API] $line');
    }
  }

  Object? _redact(Object? value) {
    if (value is Map) {
      return value.map((key, item) {
        final name = key.toString().toLowerCase();
        final secret = name.contains('password') || name.contains('token') || name == 'authorization';
        return MapEntry(key, secret ? '***' : _redact(item));
      });
    }
    if (value is List) return value.map(_redact).toList();
    return value;
  }

  Object? _compact(Object? value) {
    if (value is Map) {
      return value.map((key, item) {
        if (key.toString().toLowerCase() == 'permissions' && item is List && item.length > 8) {
          return MapEntry(key, '<${item.length} permissions>');
        }
        return MapEntry(key, _compact(item));
      });
    }
    if (value is List && value.length > 8 && value.every((item) => item is String || item is num || item == null)) {
      return '<${value.length} items>';
    }
    if (value is List) return value.map(_compact).toList();
    return value;
  }

  String _pretty(Object? value) {
    if (value == null) return '';
    if (value is String) return value;
    try {
      return const JsonEncoder.withIndent('  ').convert(value);
    } catch (_) {
      return value.toString();
    }
  }

  String? _code(dynamic decoded) {
    if (decoded is Map) {
      final error = decoded['error'];
      if (error is Map && error['code'] != null) return error['code'].toString();
    }
    return null;
  }

  String? _message(dynamic decoded) {
    if (decoded is Map) {
      final error = decoded['error'];
      if (error is Map && error['message'] != null) return error['message'].toString();
      if (decoded['message'] != null) return decoded['message'].toString();
    }
    if (decoded is String && decoded.trim().isNotEmpty) return decoded.trim();
    return null;
  }
}
