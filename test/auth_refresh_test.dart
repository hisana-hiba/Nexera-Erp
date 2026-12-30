import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nexera_erp/app/nexera_app.dart';
import 'package:nexera_erp/core/api/api_client.dart';
import 'package:nexera_erp/core/session/session_store.dart';

void main() {
  test('jwt expiry is read from the access token', () {
    final expired = _jwt(exp: DateTime.now().toUtc().subtract(const Duration(minutes: 1)));
    final fresh = _jwt(exp: DateTime.now().toUtc().add(const Duration(minutes: 15)));
    expect(accessTokenExpired(expired), isTrue);
    expect(accessTokenExpired(fresh), isFalse);
    expect(accessTokenExpired('token-1'), isFalse);
  });

  testWidgets('expired access token is refreshed and keeps the session', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final expired = _jwt(exp: DateTime.now().toUtc().subtract(const Duration(minutes: 1)));
    final store = MemorySessionStore()
      ..domain = 'nexcrest'
      ..token = expired
      ..refreshToken = 'refresh-1';
    final client = _RefreshClient();
    await tester.pumpWidget(buildApp(httpClient: client, sessionStore: store));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining(RegExp(r'^Good (morning|afternoon|evening),$')), findsOneWidget);
    expect(find.text('Please sign in again'), findsNothing);
    expect(store.token, 'token-2');
    expect(store.refreshToken, 'refresh-2');
    expect(client.refreshCalls, 1);
    expect(client.refreshCookie, contains('refresh_token=refresh-1'));
  });

  testWidgets('a 401 refreshes the session and retries the original request', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = MemorySessionStore()
      ..domain = 'nexcrest'
      ..token = 'stale'
      ..refreshToken = 'refresh-1';
    final client = _RefreshClient(rejectAccessToken: 'stale');
    await tester.pumpWidget(buildApp(httpClient: client, sessionStore: store));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining(RegExp(r'^Good (morning|afternoon|evening),$')), findsOneWidget);
    expect(store.token, 'token-2');
    expect(store.refreshToken, 'refresh-2');
    expect(client.refreshCalls, 1);
    expect(client.meCalls, greaterThan(1));
  });

  testWidgets('failed refresh still returns to the login screen', (tester) async {
    final store = MemorySessionStore()
      ..domain = 'nexcrest'
      ..token = 'stale'
      ..refreshToken = 'refresh-dead';
    await tester.pumpWidget(buildApp(httpClient: _RefreshClient(rejectRefresh: true), sessionStore: store));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Please sign in again'), findsOneWidget);
    expect(store.token, isNull);
    expect(store.refreshToken, isNull);
    expect(store.domain, 'nexcrest');
  });
}

String _jwt({required DateTime exp}) {
  String encode(Map<String, Object> value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${encode({'alg': 'none', 'typ': 'JWT'})}.${encode({'exp': exp.millisecondsSinceEpoch ~/ 1000, 'typ': 'access'})}.sig';
}

class _RefreshClient extends http.BaseClient {
  _RefreshClient({this.rejectAccessToken, this.rejectRefresh = false});

  final String? rejectAccessToken;
  final bool rejectRefresh;
  int refreshCalls = 0;
  int meCalls = 0;
  String refreshCookie = '';
  String currentAccess = 'token-2';

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    final authorization = request.headers['authorization'] ?? '';
    if (path.endsWith('/auth/refresh')) {
      refreshCalls += 1;
      refreshCookie = request.headers['cookie'] ?? '';
      if (rejectRefresh || !refreshCookie.contains('refresh_token=')) {
        return _json({
          'success': false,
          'error': {'code': 'UNAUTHORIZED', 'message': 'Not signed in'},
        }, 401);
      }
      currentAccess = 'token-2';
      return _json({
        'success': true,
        'data': {
          'accessToken': 'token-2',
          'refreshToken': 'refresh-2',
          'tokenType': 'Bearer',
        },
      }, 200);
    }
    if (path.endsWith('/auth/me')) {
      meCalls += 1;
      final accepted = authorization == 'Bearer $currentAccess' ||
          (rejectAccessToken == null && authorization == 'Bearer token-2');
      final rejected = rejectAccessToken != null && authorization == 'Bearer $rejectAccessToken';
      if (!accepted || rejected || authorization.contains('Bearer ey')) {
        return _json({
          'success': false,
          'error': {'code': 'UNAUTHORIZED', 'message': 'Unauthorized'},
        }, 401);
      }
      return _json({'success': true, 'data': _user}, 200);
    }
    if (path.contains('unread-count')) {
      return _json({
        'success': true,
        'data': {'count': 0},
      }, 200);
    }
    if (path.contains('work-queue')) {
      return _json({
        'success': true,
        'data': {'rows': []},
        'meta': {
          'pagination': {'total': 0},
        },
      }, 200);
    }
    if (path.endsWith('/branches')) {
      return _json({
        'success': true,
        'data': [
          {'id': 'b1', 'name': 'Main Branch', 'code': 'MAIN'},
        ],
      }, 200);
    }
    return _json({'success': true, 'data': []}, 200);
  }

  http.StreamedResponse _json(Object body, int status) {
    final bytes = utf8.encode(jsonEncode(body));
    return http.StreamedResponse(
      Stream<List<int>>.value(bytes),
      status,
      headers: {'content-type': 'application/json'},
    );
  }
}

const _user = {
  'id': 'u1',
  'firstName': 'Arun',
  'lastName': 'Kumar',
  'email': 'nexeraerp@gmail.com',
  'role': 'Technician',
  'permissions': <String>[],
};
