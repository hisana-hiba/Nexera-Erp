import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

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
  String? refreshToken;
  final Map<String, String> cookies = {};
  Future<void> Function(String? accessToken, String? refreshToken)?
      onTokensChanged;
  Future<bool>? _refreshInFlight;

  void useSubdomain(String subdomain) {
    tenantBaseUrl = 'https://$subdomain.$rootDomain/api/v1';
  }

  /// Points later requests at `https://{host}/api/v1`.
  void useHost(String host) {
    tenantBaseUrl = 'https://${host.trim().toLowerCase()}/api/v1';
  }

  void restoreSession({String? accessToken, String? refreshToken}) {
    this.accessToken = _filled(accessToken);
    this.refreshToken = _filled(refreshToken);
    cookies.clear();
    _syncCookies();
  }

  Future<void> applyTokens(
      {String? accessToken, String? refreshToken, bool persist = true}) async {
    final nextAccess = _filled(accessToken);
    final nextRefresh = _filled(refreshToken);
    if (nextAccess != null) this.accessToken = nextAccess;
    if (nextRefresh != null) this.refreshToken = nextRefresh;
    _syncCookies();
    if (persist)
      await onTokensChanged?.call(this.accessToken, this.refreshToken);
  }

  void clearSession() {
    accessToken = null;
    refreshToken = null;
    cookies.clear();
  }

  Future<ApiResponse> get(
    String path, {
    Map<String, String>? query,
    bool auth = true,
    bool session = true,
    String? base,
  }) {
    return _send('GET', path,
        query: query, auth: auth, session: session, base: base);
  }

  Future<ApiResponse> post(
    String path, {
    Object? body,
    Map<String, String>? query,
    bool auth = true,
    bool session = true,
    String? base,
  }) {
    return _send('POST', path,
        body: body, query: query, auth: auth, session: session, base: base);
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

  Future<ApiResponse> delete(String path,
      {bool auth = true, bool session = true}) {
    return _send('DELETE', path, auth: auth, session: session);
  }

  Future<Uint8List> getBytes(String path,
      {bool retried = false, bool allowRefresh = true}) async {
    if (allowRefresh && _shouldRefreshAccessToken()) {
      await refreshSession();
    }
    final root = tenantBaseUrl;
    if (root == null || root.isEmpty) {
      throw ApiException('Connect to your company domain before continuing.');
    }
    final uri = Uri.parse('$root${path.startsWith('/') ? path : '/$path'}');
    final request = http.Request('GET', uri);
    request.headers['Accept'] = '*/*';
    if ((accessToken ?? '').isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $accessToken';
    }
    if (cookies.isNotEmpty) {
      request.headers['Cookie'] = cookies.entries
          .map((entry) => '${entry.key}=${entry.value}')
          .join('; ');
    }
    final streamed =
        await _http.send(request).timeout(const Duration(seconds: 30));
    final bytes = await streamed.stream.toBytes();
    _storeCookies(streamed.headers);
    if (streamed.statusCode == 401 && !retried && await refreshSession()) {
      return getBytes(path, retried: true, allowRefresh: false);
    }
    if (streamed.statusCode == 401) throw SessionExpiredException();
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw ApiException('Could not load photo.', status: streamed.statusCode);
    }
    return bytes;
  }

  Future<ApiResponse> upload(
    String path, {
    required String field,
    required List<int> bytes,
    required String filename,
    String? contentType,
    bool retried = false,
    bool allowRefresh = true,
  }) async {
    if (allowRefresh && _shouldRefreshAccessToken()) {
      await refreshSession();
    }
    final root = tenantBaseUrl;
    if (root == null || root.isEmpty) {
      throw ApiException('Connect to your company domain before continuing.');
    }
    final uri = Uri.parse('$root${path.startsWith('/') ? path : '/$path'}');
    final request = http.MultipartRequest('POST', uri);
    request.headers['Accept'] = 'application/json';
    if ((accessToken ?? '').isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $accessToken';
    }
    if (cookies.isNotEmpty) {
      request.headers['Cookie'] = cookies.entries
          .map((entry) => '${entry.key}=${entry.value}')
          .join('; ');
    }
    request.files.add(
      http.MultipartFile.fromBytes(
        field,
        bytes,
        filename: filename,
        contentType: _mediaType(contentType, filename),
      ),
    );
    final streamed =
        await _http.send(request).timeout(const Duration(seconds: 30));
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
    if (streamed.statusCode == 401 && !retried && await refreshSession()) {
      return upload(
        path,
        field: field,
        bytes: bytes,
        filename: filename,
        contentType: contentType,
        retried: true,
        allowRefresh: false,
      );
    }
    if (streamed.statusCode == 401) throw SessionExpiredException();
    if (decoded is Map && decoded['success'] == false) {
      throw ApiException(_message(decoded) ?? 'Request failed.',
          status: streamed.statusCode, code: _code(decoded));
    }
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw ApiException(
          _message(decoded) ?? 'Request failed (${streamed.statusCode}).',
          status: streamed.statusCode,
          code: _code(decoded));
    }
    if (decoded is Map &&
        decoded.containsKey('success') &&
        decoded.containsKey('data')) {
      return ApiResponse(decoded['data'], const {}, streamed.statusCode);
    }
    return ApiResponse(decoded, const {}, streamed.statusCode);
  }

  /// Uses the stored refresh token to obtain a new access token.
  Future<bool> refreshSession() {
    final pending = _refreshInFlight;
    if (pending != null) return pending;
    final future = _refreshSession();
    _refreshInFlight = future;
    return future.whenComplete(() {
      if (identical(_refreshInFlight, future)) _refreshInFlight = null;
    });
  }

  Future<ApiResponse> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    required bool auth,
    required bool session,
    String? base,
    bool retried = false,
    bool allowRefresh = true,
  }) async {
    if (allowRefresh && auth && session && _shouldRefreshAccessToken()) {
      await refreshSession();
    }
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
      request.headers['Cookie'] = cookies.entries
          .map((entry) => '${entry.key}=${entry.value}')
          .join('; ');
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
      if (allowRefresh && auth && !retried && await refreshSession()) {
        return _send(
          method,
          path,
          body: body,
          query: query,
          auth: auth,
          session: session,
          base: base,
          retried: true,
          allowRefresh: false,
        );
      }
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
    if (decoded is Map &&
        decoded.containsKey('success') &&
        decoded.containsKey('data')) {
      final meta = decoded['meta'] is Map
          ? Map<String, dynamic>.from(decoded['meta'] as Map)
          : <String, dynamic>{};
      return ApiResponse(decoded['data'], meta, status);
    }
    return ApiResponse(decoded, const {}, status);
  }

  Future<bool> _refreshSession() async {
    final token = _filled(refreshToken) ?? _filled(cookies['refresh_token']);
    if (token == null) return false;
    refreshToken = token;
    cookies['refresh_token'] = token;
    _console('refreshing session');
    try {
      final response = await _send(
        'POST',
        '/auth/refresh',
        auth: false,
        session: false,
        allowRefresh: false,
      );
      final data = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : <String, dynamic>{};
      final nextAccess =
          _tokenFrom(data, const ['accessToken', 'token', 'access_token']);
      final nextRefresh =
          _tokenFrom(data, const ['refreshToken', 'refresh_token']) ??
              _filled(cookies['refresh_token']);
      if (nextAccess == null) return false;
      await applyTokens(accessToken: nextAccess, refreshToken: nextRefresh);
      return true;
    } on ApiException catch (error) {
      if (error.status == 401 || error.status == 403) return false;
      rethrow;
    }
  }

  bool _shouldRefreshAccessToken() {
    final token = _filled(accessToken);
    if (token == null)
      return _filled(refreshToken) != null ||
          _filled(cookies['refresh_token']) != null;
    return accessTokenExpired(token);
  }

  void _syncCookies() {
    final access = _filled(accessToken);
    final refresh = _filled(refreshToken);
    if (access != null) cookies['access_token'] = access;
    if (refresh != null) cookies['refresh_token'] = refresh;
  }

  void _storeCookies(Map<String, String> headers) {
    final header = headers['set-cookie'];
    if (header == null || header.isEmpty) return;
    for (final part in header.split(RegExp(r',(?=\s*[^;=\s,]+=)'))) {
      final piece = part.split(';').first.trim();
      final split = piece.indexOf('=');
      if (split <= 0) continue;
      final name = piece.substring(0, split).trim();
      if (name.toLowerCase() == 'path' || name.toLowerCase() == 'expires')
        continue;
      cookies[name] = piece.substring(split + 1).trim();
    }
    final cookieRefresh = _filled(cookies['refresh_token']);
    if (cookieRefresh != null) refreshToken = cookieRefresh;
    final cookieAccess = _filled(cookies['access_token']);
    if (cookieAccess != null && _filled(accessToken) == null)
      accessToken = cookieAccess;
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
        final secret = name.contains('password') ||
            name.contains('token') ||
            name == 'authorization';
        return MapEntry(key, secret ? '***' : _redact(item));
      });
    }
    if (value is List) return value.map(_redact).toList();
    return value;
  }

  Object? _compact(Object? value) {
    if (value is Map) {
      return value.map((key, item) {
        if (key.toString().toLowerCase() == 'permissions' &&
            item is List &&
            item.length > 8) {
          return MapEntry(key, '<${item.length} permissions>');
        }
        return MapEntry(key, _compact(item));
      });
    }
    if (value is List &&
        value.length > 8 &&
        value.every((item) => item is String || item is num || item == null)) {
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
      if (error is Map && error['code'] != null)
        return error['code'].toString();
    }
    return null;
  }

  MediaType? _mediaType(String? contentType, String filename) {
    final raw = (contentType ?? '').trim();
    if (raw.contains('/')) {
      try {
        return MediaType.parse(raw);
      } catch (_) {}
    }
    final lower = filename.trim().toLowerCase();
    const byExt = <String, String>{
      '.jpg': 'image/jpeg',
      '.jpeg': 'image/jpeg',
      '.png': 'image/png',
      '.gif': 'image/gif',
      '.webp': 'image/webp',
      '.bmp': 'image/bmp',
      '.tif': 'image/tiff',
      '.tiff': 'image/tiff',
      '.heic': 'image/heic',
      '.heif': 'image/heif',
      '.avif': 'image/avif',
    };
    for (final entry in byExt.entries) {
      if (lower.endsWith(entry.key)) {
        return MediaType.parse(entry.value);
      }
    }
    return null;
  }

  String? _message(dynamic decoded) {
    if (decoded is Map) {
      final error = decoded['error'];
      if (error is Map && error['message'] != null)
        return error['message'].toString();
      if (decoded['message'] != null) return decoded['message'].toString();
    }
    if (decoded is String && decoded.trim().isNotEmpty) return decoded.trim();
    return null;
  }
}

String? _tokenFrom(Map<String, dynamic> data, List<String> keys) {
  for (final key in keys) {
    final value = _filled(data[key]?.toString());
    if (value != null) return value;
  }
  final nested = data['tokens'];
  if (nested is Map) {
    return _tokenFrom(Map<String, dynamic>.from(nested), keys);
  }
  return null;
}

String? _filled(String? value) {
  final text = value?.trim();
  if (text == null || text.isEmpty || text == 'null') return null;
  return text;
}

/// True when a JWT access token is expired or about to expire.
bool accessTokenExpired(String token,
    {Duration skew = const Duration(seconds: 30)}) {
  final expiry = jwtExpiry(token);
  if (expiry == null) return false;
  return DateTime.now().toUtc().isAfter(expiry.subtract(skew));
}

DateTime? jwtExpiry(String token) {
  final parts = token.split('.');
  if (parts.length < 2) return null;
  try {
    final payload =
        base64.normalize(parts[1].replaceAll('-', '+').replaceAll('_', '/'));
    final decoded = jsonDecode(utf8.decode(base64.decode(payload)));
    if (decoded is! Map || decoded['exp'] is! num) return null;
    return DateTime.fromMillisecondsSinceEpoch(
        (decoded['exp'] as num).toInt() * 1000,
        isUtc: true);
  } catch (_) {
    return null;
  }
}
