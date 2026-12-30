import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nexera_erp/app/nexera_app.dart';
import 'package:nexera_erp/core/model/entities.dart';
import 'package:nexera_erp/core/model/json_values.dart';
import 'package:nexera_erp/core/session/session_store.dart';
import 'package:nexera_erp/core/theme/app_theme.dart';
import 'package:nexera_erp/features/auth/model/login_state.dart';
import 'package:nexera_erp/ui/qc_pages.dart';

void main() {
  test('taken subdomain can be used and a free subdomain cannot', () {
    final taken = SubdomainAvailability.fromJson({
      'subdomain': {
        'value': 'acme',
        'available': false,
        'reason': 'SUBDOMAIN_TAKEN',
      },
    });
    final free = SubdomainAvailability.fromJson({
      'subdomain': {'value': 'acme', 'available': true},
    });
    expect(taken.companyExists, isTrue);
    expect(free.companyExists, isFalse);
  });

  test('health live accepts an ok company host', () {
    final live = DomainLiveStatus.fromJson({
      'status': 'ok',
    }, host: 'salna-nex.techowa.com');
    expect(live.live, isTrue);
    expect(tenantHost('salna-nex.techowa.com'), 'salna-nex.techowa.com');
    expect(
      tenantHost('https://salna-nex.techowa.com/api/v1'),
      'salna-nex.techowa.com',
    );
    expect(tenantHost('nexcrest'), 'nexcrest.nexeraerp.com');
    final down = DomainLiveStatus.fromJson({
      'status': 'down',
    }, host: 'missing.example.com');
    expect(down.companyExists, isFalse);
  });

  testWidgets('domain screen checks availability before login', (tester) async {
    await tester.pumpWidget(buildApp(httpClient: _ScriptedClient()));
    expect(find.text('Connect to Server'), findsOneWidget);
    expect(find.text('Welcome back'), findsNothing);

    await tester.enterText(find.byType(TextField), 'unknown');
    await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('This domain is not registered.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'nexcrest');
    await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('nexcrest.nexeraerp.com'), findsWidgets);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('sign in opens the technician home', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildApp(httpClient: _ScriptedClient()));
    await tester.enterText(find.byType(TextField), 'nexcrest');
    await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.enterText(find.byType(TextField).at(0), 'nexeraerp@gmail.com');
    await tester.enterText(find.byType(TextField).at(1), '12345678');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining(RegExp(r'^Good (morning|afternoon|evening),$')), findsOneWidget);
    expect(find.text('Arun'), findsOneWidget);
    expect(find.text('My work'), findsOneWidget);
    expect(find.text('Incoming'), findsWidgets);
  });

  testWidgets('saved token opens home on the next launch', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = MemorySessionStore()
      ..domain = 'nexcrest'
      ..token = 'token-1';
    await tester.pumpWidget(
      buildApp(httpClient: _ScriptedClient(), sessionStore: store),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining(RegExp(r'^Good (morning|afternoon|evening),$')), findsOneWidget);
    expect(find.text('Arun'), findsOneWidget);
    expect(store.token, 'token-1');
  });

  testWidgets('rejected token returns to the login screen', (tester) async {
    final store = MemorySessionStore()
      ..domain = 'nexcrest'
      ..token = 'expired';
    await tester.pumpWidget(
      buildApp(httpClient: _ScriptedClient(), sessionStore: store),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Please sign in again'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^Good (morning|afternoon|evening),$')), findsNothing);
    expect(store.token, isNull);
    expect(store.domain, 'nexcrest');
  });

  testWidgets('return unused sheet lays out', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showReturnUnusedSheet(context, deviceId: ''),
                  child: const Text('Open sheet'),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Open sheet'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Return unused spares'), findsOneWidget);
    expect(find.text('Pass quality check'), findsNothing);
    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Return unused spares'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('spare product search payload maps catalog names and prices', () {
    final rows = mapList({
      'items': [
        {
          'id': 'bbeabcc5-ecaf-43f5-b62c-046b4c7ac38c',
          'name': 'S23 Ultra Display',
          'price': 2500,
          'sellingPrice': 2500,
          'stock': 14,
          'warehouses': [
            {
              'quantity': 14,
              'warehouseId': '8413c518-f4e5-4e94-be25-ba883328e4fa',
              'warehouseName': 'Main Warehouse',
            },
          ],
        },
      ],
      'total': 1,
      'page': 1,
    });
    expect(rows, hasLength(1));
    final product = productFromJson(rows.first);
    expect(product.id, 'bbeabcc5-ecaf-43f5-b62c-046b4c7ac38c');
    expect(product.name, 'S23 Ultra Display');
    expect(product.price, 2500);
    expect(product.stockAt('8413c518-f4e5-4e94-be25-ba883328e4fa'), 14);
  });

  test('planned spare payload maps product name and estimated price', () {
    final part = partFromJson({
      'id': '63a5d18e-b209-4a4a-b516-41ff428c9f86',
      'productId': '11a261c3-e5a2-4d98-9bbf-bb76396e89da',
      'productName': 'Smart 4K Ultra HD TV 43"',
      'quantity': 1,
      'estimatedUnitPrice': 55000,
    });
    expect(part.productName, 'Smart 4K Ultra HD TV 43"');
    expect(part.qtyIssued, 1);
    expect(part.unitPrice, 55000);
  });
}

class _ScriptedClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    final authorization = request.headers['authorization'] ?? '';
    final authorized = authorization.isNotEmpty;
    if (path.endsWith('/auth/me') && authorization == 'Bearer expired') {
      return _json({
        'success': false,
        'error': {'code': 'UNAUTHORIZED', 'message': 'Unauthorized'},
      }, 401);
    }
    if (path.endsWith('/health/live')) {
      final live = request.url.host.startsWith('nexcrest.');
      if (!live) {
        return _json({
          'success': false,
          'error': {'code': 'TENANT_NOT_FOUND', 'message': 'Unknown workspace'},
        }, 404);
      }
      return _json({
        'success': true,
        'data': {'status': 'ok'},
      }, 200);
    }
    if (path.endsWith('/auth/me') && !authorized) {
      final known = request.url.host.startsWith('nexcrest.');
      final body = known
          ? {
              'success': false,
              'error': {'code': 'UNAUTHORIZED', 'message': 'Unauthorized'},
            }
          : {
              'success': false,
              'error': {
                'code': 'TENANT_NOT_FOUND',
                'message': 'Unknown workspace "$request.url.host"',
              },
            };
      return _json(body, known ? 401 : 404);
    }
    final Object body;
    if (path.endsWith('/auth/login') || path.endsWith('/auth/me')) {
      body = {
        'success': true,
        'data': path.endsWith('/auth/login')
            ? {
                'accessToken': 'token-1',
                'refreshToken': 'refresh-1',
                'user': _user,
              }
            : _user,
      };
    } else if (path.endsWith('/branches')) {
      body = {
        'success': true,
        'data': [
          {'id': 'b1', 'name': 'Main Branch', 'code': 'MAIN'},
        ],
      };
    } else if (path.contains('unread-count')) {
      body = {
        'success': true,
        'data': {'count': 0},
      };
    } else if (path.contains('work-queue')) {
      body = {
        'success': true,
        'data': {'rows': []},
        'meta': {
          'pagination': {'total': 0},
        },
      };
    } else {
      body = {'success': true, 'data': []};
    }
    return _json(body, 200);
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
