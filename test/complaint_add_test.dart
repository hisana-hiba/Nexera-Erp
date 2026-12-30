import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nexera_erp/core/api/api_client.dart';
import 'package:nexera_erp/core/repository/erp_repository.dart';
import 'package:nexera_erp/core/session/session_store.dart';
import 'package:nexera_erp/core/session/session_view_model.dart';
import 'package:nexera_erp/core/theme/app_theme.dart';
import 'package:nexera_erp/ui/booking_pages.dart';
import 'package:nexera_erp/ui/service_pages.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('typed booking complaint is added and shown after Add', (
    tester,
  ) async {
    await _pump(tester, const NewBookingPage(), size: const Size(430, 1200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Complaints *'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Pick a saved complaint or type a new one + Enter',
      ),
      'Charging port loose',
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Add'));
    await tester.pump();

    expect(find.text('Charging port loose'), findsOneWidget);
    expect(find.byType(InputChip), findsOneWidget);
  });

  testWidgets('typed device complaint is added and shown after Add', (
    tester,
  ) async {
    await _pump(tester, const AddDevicePage());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Complaints *'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Pick a saved complaint or type a new one + Enter',
      ),
      'Screen flickers',
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Add'));
    await tester.pump();

    expect(find.text('Screen flickers'), findsOneWidget);
  });

  testWidgets('Add shows saved API complaints and adds the picked one', (
    tester,
  ) async {
    await _pump(tester, const AddDevicePage(), size: const Size(430, 1200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('No power'), findsNothing);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Add'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Complaint'), findsOneWidget);
    expect(find.text('No power'), findsOneWidget);

    await tester.tap(find.text('No power'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('No power'), findsOneWidget);
  });

  test('type complaints reads wrapped API complaint rows', () async {
    final repository =
        ErpRepository(
            ApiClient(httpClient: _ScriptedClient(wrappedComplaints: true)),
          )
          ..useSubdomain('nexcrest')
          ..restoreToken('token-1');

    final complaints = await repository.typeComplaints('t1');
    expect(complaints, hasLength(1));
    expect(complaints.first.name, 'No power');
    expect(complaints.first.id, 'c1');
  });
}

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final repository = ErpRepository(ApiClient(httpClient: _ScriptedClient()))
    ..useSubdomain('nexcrest')
    ..restoreToken('token-1');
  final session = SessionViewModel(
    repository,
    MemorySessionStore()
      ..domain = 'nexcrest'
      ..token = 'token-1',
  );

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ErpRepository>.value(value: repository),
        ChangeNotifierProvider<SessionViewModel>.value(value: session),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: page),
    ),
  );
}

class _ScriptedClient extends http.BaseClient {
  _ScriptedClient({this.wrappedComplaints = false});

  final bool wrappedComplaints;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    final Object body;
    if (path.endsWith('/auth/me')) {
      body = {
        'success': true,
        'data': {
          'id': 'u1',
          'firstName': 'Arun',
          'lastName': 'Kumar',
          'email': 'nexeraerp@gmail.com',
          'role': 'Technician',
          'permissions': <String>[],
        },
      };
    } else if (path.contains('/complaints')) {
      body = {
        'success': true,
        'data': wrappedComplaints
            ? {
                'complaints': [
                  {'id': 'c1', 'title': 'No power'},
                ],
              }
            : [
                {'id': 'c1', 'name': 'No power'},
              ],
      };
    } else if (path.endsWith('/service/types')) {
      body = {
        'success': true,
        'data': [
          {'id': 't1', 'name': 'Laptop'},
        ],
      };
    } else {
      body = {'success': true, 'data': []};
    }
    final bytes = utf8.encode(jsonEncode(body));
    return http.StreamedResponse(
      Stream<List<int>>.value(bytes),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
}
