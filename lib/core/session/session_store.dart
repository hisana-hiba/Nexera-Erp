import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the workspace and session tokens between launches.
abstract class SessionStore {
  String? get domain;
  String? get token;
  String? get refreshToken;

  Future<void> saveDomain(String domain);
  Future<void> saveSession({
    required String domain,
    required String token,
    String? refreshToken,
  });
  Future<void> clearToken();
  Future<void> clear();
}

class MemorySessionStore implements SessionStore {
  @override
  String? domain;
  @override
  String? token;
  @override
  String? refreshToken;

  @override
  Future<void> saveDomain(String domain) async {
    this.domain = domain;
  }

  @override
  Future<void> saveSession({
    required String domain,
    required String token,
    String? refreshToken,
  }) async {
    this.domain = domain;
    this.token = token;
    this.refreshToken = _text(refreshToken);
  }

  @override
  Future<void> clearToken() async {
    token = null;
    refreshToken = null;
  }

  @override
  Future<void> clear() async {
    domain = null;
    token = null;
    refreshToken = null;
  }
}

/// Keeps the company domain in preferences and the tokens in secure storage.
class SecureSessionStore implements SessionStore {
  SecureSessionStore._(this._prefs, this._storage, this._domain, this._token, this._refreshToken);

  final SharedPreferences _prefs;
  final FlutterSecureStorage _storage;
  String? _domain;
  String? _token;
  String? _refreshToken;

  static const _domainKey = 'nexera.domain';
  static const _tokenKey = 'nexera.accessToken';
  static const _refreshKey = 'nexera.refreshToken';

  static Future<SecureSessionStore> open({
    SharedPreferences? preferences,
    FlutterSecureStorage? storage,
  }) async {
    final prefs = preferences ?? await SharedPreferences.getInstance();
    final secure = storage ?? const FlutterSecureStorage();
    var access = _text(await secure.read(key: _tokenKey));
    var refresh = _text(await secure.read(key: _refreshKey));
    final legacy = _text(prefs.getString(_tokenKey));
    if (access == null && legacy != null) {
      access = legacy;
      await secure.write(key: _tokenKey, value: legacy);
      await prefs.remove(_tokenKey);
    } else if (legacy != null) {
      await prefs.remove(_tokenKey);
    }
    return SecureSessionStore._(
      prefs,
      secure,
      _text(prefs.getString(_domainKey)),
      access,
      refresh,
    );
  }

  @override
  String? get domain => _domain;

  @override
  String? get token => _token;

  @override
  String? get refreshToken => _refreshToken;

  @override
  Future<void> saveDomain(String domain) async {
    _domain = domain;
    await _prefs.setString(_domainKey, domain);
  }

  @override
  Future<void> saveSession({
    required String domain,
    required String token,
    String? refreshToken,
  }) async {
    _domain = domain;
    _token = token;
    _refreshToken = _text(refreshToken);
    await _prefs.setString(_domainKey, domain);
    await _storage.write(key: _tokenKey, value: token);
    if (_refreshToken == null) {
      await _storage.delete(key: _refreshKey);
    } else {
      await _storage.write(key: _refreshKey, value: _refreshToken);
    }
    await _prefs.remove(_tokenKey);
  }

  @override
  Future<void> clearToken() async {
    _token = null;
    _refreshToken = null;
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _refreshKey);
    await _prefs.remove(_tokenKey);
  }

  @override
  Future<void> clear() async {
    _domain = null;
    await _prefs.remove(_domainKey);
    await clearToken();
  }
}

/// Previous store kept for tests that still construct it directly.
class PreferencesSessionStore implements SessionStore {
  PreferencesSessionStore(this._prefs);

  final SharedPreferences _prefs;
  static const _domainKey = 'nexera.domain';
  static const _tokenKey = 'nexera.accessToken';
  static const _refreshKey = 'nexera.refreshToken';

  @override
  String? get domain => _text(_prefs.getString(_domainKey));

  @override
  String? get token => _text(_prefs.getString(_tokenKey));

  @override
  String? get refreshToken => _text(_prefs.getString(_refreshKey));

  @override
  Future<void> saveDomain(String domain) => _prefs.setString(_domainKey, domain);

  @override
  Future<void> saveSession({
    required String domain,
    required String token,
    String? refreshToken,
  }) async {
    await _prefs.setString(_domainKey, domain);
    await _prefs.setString(_tokenKey, token);
    final refresh = _text(refreshToken);
    if (refresh == null) {
      await _prefs.remove(_refreshKey);
    } else {
      await _prefs.setString(_refreshKey, refresh);
    }
  }

  @override
  Future<void> clearToken() async {
    await _prefs.remove(_tokenKey);
    await _prefs.remove(_refreshKey);
  }

  @override
  Future<void> clear() async {
    await _prefs.remove(_domainKey);
    await clearToken();
  }
}

String? _text(String? value) {
  final text = value?.trim();
  if (text == null || text.isEmpty) return null;
  return text;
}
