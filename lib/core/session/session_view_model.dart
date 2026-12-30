import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../features/auth/model/login_state.dart';
import '../error/api_exception.dart';
import '../model/entities.dart';
import '../repository/erp_repository.dart';
import 'session_store.dart';

class SessionViewModel extends ChangeNotifier {
  SessionViewModel(this._repository, this._store) {
    _repository.onTokensChanged = persistTokens;
    final savedDomain = _store.domain?.trim().toLowerCase();
    if (savedDomain != null && savedDomain.isNotEmpty) {
      domain = savedDomain;
      if (savedDomain.contains('.')) {
        _repository.useHost(savedDomain);
      } else {
        _repository.useSubdomain(savedDomain);
      }
    }
    final savedToken = _store.token?.trim();
    final savedRefresh = _store.refreshToken?.trim();
    final hasAccess = savedToken != null && savedToken.isNotEmpty;
    final hasRefresh = savedRefresh != null && savedRefresh.isNotEmpty;
    if ((!hasAccess && !hasRefresh) || domain == null) {
      ready = true;
      return;
    }
    _repository.restoreSession(accessToken: savedToken, refreshToken: savedRefresh);
    unawaited(_resume());
  }

  final ErpRepository _repository;
  final SessionStore _store;
  AppUser? user;
  String? message;
  String? branchId;
  String? domain;

  bool get isSignedIn => user != null;
  bool checking = false;
  bool ready = false;

  Future<void> _resume() async {
    try {
      final signedIn = await _repository.me();
      user = signedIn;
      message = null;
      branchId = signedIn.branchIds.length == 1 ? signedIn.branchIds.first : null;
    } on SessionExpiredException catch (error) {
      await _store.clearToken();
      user = null;
      branchId = null;
      message = error.message;
    } on ApiException catch (error) {
      if (error.status == 401) {
        await _store.clearToken();
        user = null;
        branchId = null;
      }
      message = error.message;
    } catch (error) {
      message = error.toString();
    } finally {
      ready = true;
      notifyListeners();
    }
  }

  Future<String?> connectDomain(String value) async {
    final host = tenantHost(value, rootDomain: _repository.rootDomain);
    if (host.isEmpty) return 'Enter your company domain.';
    checking = true;
    notifyListeners();
    try {
      final status = DomainLiveStatus.fromJson(await _repository.checkDomain(host), host: host);
      if (!status.live) return 'This domain is not registered.';
      if (domain != host) {
        _repository.forgetLocalSession();
        await _store.clearToken();
      }
      domain = host;
      _repository.useHost(host);
      await _store.saveDomain(host);
      message = null;
      return null;
    } on ApiException catch (error) {
      if (error.status == 404) return 'This domain is not registered.';
      return error.message;
    } catch (error) {
      return error.toString();
    } finally {
      checking = false;
      notifyListeners();
    }
  }

  void clearDomain() {
    domain = null;
    user = null;
    branchId = null;
    message = null;
    _repository.forgetLocalSession();
    unawaited(_store.clear());
    notifyListeners();
  }

  Future<String?> signIn(String email, String password) async {
    try {
      final signedIn = await _repository.login(email, password);
      user = signedIn;
      message = null;
      branchId = signedIn.branchIds.length == 1 ? signedIn.branchIds.first : null;
      await persistTokens(_repository.accessToken, _repository.refreshToken);
      notifyListeners();
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (error) {
      return error.toString();
    }
  }

  Future<void> signOut() async {
    await _repository.logout();
    await _store.clearToken();
    user = null;
    message = null;
    branchId = null;
    notifyListeners();
  }

  Future<void> persistTokens(String? accessToken, String? refreshToken) async {
    final savedDomain = domain;
    final savedToken = accessToken?.trim();
    if (savedDomain == null || savedToken == null || savedToken.isEmpty) {
      await _store.clearToken();
      return;
    }
    await _store.saveSession(
      domain: savedDomain,
      token: savedToken,
      refreshToken: refreshToken,
    );
  }

  void expire(String message) {
    user = null;
    branchId = null;
    this.message = message;
    _repository.forgetLocalSession();
    unawaited(_store.clearToken());
    notifyListeners();
  }

  void setBranch(String? id) {
    branchId = id;
    notifyListeners();
  }

  Future<void> refreshUser() async {
    try {
      user = await _repository.me();
      notifyListeners();
    } catch (_) {}
  }
}
