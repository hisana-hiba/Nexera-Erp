import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nexera_erp/core/api/api_client.dart';
import 'package:nexera_erp/core/model/drafts.dart';
import 'package:nexera_erp/core/repository/erp_repository.dart';

void main() {
  test('create entry sends collected item UUIDs from the type master list', () async {
    final client = _EntryClient();
    final repository = ErpRepository(ApiClient(httpClient: client))
      ..useSubdomain('nexcrest')
      ..restoreToken('token-1');

    final draft = EntryDraft()
      ..branchId = '00000000-0000-4000-8000-000000000101'
      ..customerId = '00000000-0000-4000-8000-000000000201';
    final device = DeviceDraft()
      ..serviceTypeId = '00000000-0000-4000-8000-000000000302';
    device.complaints.add('Battery Issue');
    device.accessories.add('Memory Card');
    draft.devices.add(device);

    final created = await repository.createEntry(draft);

    expect(created.serviceNo, 'SVC-9');
    expect(client.entryBody, isNotNull);
    final items = client.entryBody!['items'] as List<dynamic>;
    final collected = (items.first as Map)['collectedItems'] as List<dynamic>;
    expect(collected, [
      {'collectedItemId': '78d2b4b7-b622-4652-a38d-c2cf2de414a3'},
    ]);
    expect(jsonEncode(collected), isNot(contains('"name"')));
  });
}

class _EntryClient extends http.BaseClient {
  Map<String, dynamic>? entryBody;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    Object body = {'success': true, 'data': []};
    if (path.endsWith('/collected-items') && request.method == 'GET') {
      body = {
        'success': true,
        'data': [
          {
            'id': '78d2b4b7-b622-4652-a38d-c2cf2de414a3',
            'serviceTypeId': '00000000-0000-4000-8000-000000000302',
            'name': 'Memory Card',
          },
        ],
      };
    } else if (path.endsWith('/service/entries') && request.method == 'POST') {
      final raw = request is http.Request ? request.body : '';
      entryBody = jsonDecode(raw) as Map<String, dynamic>;
      body = {
        'success': true,
        'data': {
          'id': '6c43d324-f523-4839-910e-162376c3e370',
          'entryNo': 'SVC-9',
          'items': [
            {'id': 'item-1'},
          ],
        },
      };
    }
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(jsonEncode(body))),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
}
