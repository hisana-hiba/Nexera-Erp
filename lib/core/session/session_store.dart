import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the workspace and access token between launches.
abstract class SessionStore {
  String? get domain;
  String? get token;

  Future<void> saveDomain(String domain);
  Future<void> saveSession({required String domain, required String token});
  Future<void> clearToken();
  Future<void> clear();
}

class MemorySessionStore implements SessionStore {
  String? domain;
  String? token;

  @override
  Future<void> saveDomain(String domain) async {
    this.domain = domain;
  }

  @override
  Future<void> saveSession({required String domain, required String token}) async {
    this.domain = domain;
    this.token = token;
  }

  @override
  Future<void> clearToken() async {
    token = null;
  }

  @override
  Future<void> clear() async {
    domain = null;
    token = null;
  }
}

class PreferencesSessionStore implements SessionStore {
  PreferencesSessionStore(this._prefs);

  final SharedPreferences _prefs;
  static const _domainKey = 'nexera.domain';
  static const _tokenKey = 'nexera.accessToken';

  @override
  String? get domain => _text(_prefs.getString(_domainKey));

  @override
  String? get token => _text(_prefs.getString(_tokenKey));

  @override
  Future<void> saveDomain(String domain) => _prefs.setString(_domainKey, domain);

  @override
  Future<void> saveSession({required String domain, required String token}) async {
    await _prefs.setString(_domainKey, domain);
    await _prefs.setString(_tokenKey, token);
  }

  @override
  Future<void> clearToken() => _prefs.remove(_tokenKey);

  @override
  Future<void> clear() async {
    await _prefs.remove(_domainKey);
    await _prefs.remove(_tokenKey);
  }

  String? _text(String? value) {
    final text = value?.trim();
    if (text == null || text.isEmpty) return null;
    return text;
  }
}
