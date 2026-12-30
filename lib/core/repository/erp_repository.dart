import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../error/api_exception.dart';
import '../model/collect_bill.dart';
import '../model/details.dart';
import '../model/drafts.dart';
import '../model/entities.dart';
import '../model/json_values.dart';

class ErpRepository {
  ErpRepository(this._client);

  final ApiClient _client;
  final _Bus _changes = _Bus();
  void Function(String message)? onSessionExpired;

  Listenable get changes => _changes;

  void useSubdomain(String subdomain) => _client.useSubdomain(subdomain);

  void useHost(String host) => _client.useHost(host);

  String get rootDomain => _client.rootDomain;

  String? get accessToken => _client.accessToken;

  String? get refreshToken => _client.refreshToken;

  set onTokensChanged(
    Future<void> Function(String? accessToken, String? refreshToken)? listener,
  ) {
    _client.onTokensChanged = listener;
  }

  void restoreToken(String token) => restoreSession(accessToken: token);

  void restoreSession({String? accessToken, String? refreshToken}) {
    _client.restoreSession(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }

  void forgetLocalSession() => _client.clearSession();

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on SessionExpiredException catch (error) {
      _client.clearSession();
      onSessionExpired?.call(error.message);
      rethrow;
    }
  }

  void _touch() => _changes.ping();

  Map<String, dynamic> _map(dynamic data) => asMap(data);

  Map<String, dynamic> _entryMap(dynamic data) {
    if (data is List) {
      final rows = mapList(data);
      return rows.isEmpty ? <String, dynamic>{} : rows.first;
    }
    final map = asMap(data);
    if (map.isEmpty) return map;
    if (map['entry'] is Map ||
        map['serviceEntry'] is Map ||
        map['id'] != null ||
        map['serviceNo'] != null ||
        map['items'] is List) {
      return map;
    }
    for (final key in ['entry', 'serviceEntry', 'data', 'result']) {
      if (map[key] is Map) return asMap(map[key]);
    }
    return map;
  }

  bool _looksLikeServiceNo(String value) {
    return RegExp(r'^[A-Za-z]{1,12}-\d+$').hasMatch(value.trim());
  }

  List<Map<String, dynamic>> _rows(dynamic data) => mapList(data);

  List<({String id, String name, bool isActive})> _namedMasterRows(
    dynamic data,
  ) {
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      for (final key in [
        'complaints',
        'collectedItems',
        'qcCriteria',
        'criteria',
        'rows',
        'items',
        'results',
        'records',
        'data',
      ]) {
        if (map[key] == null) continue;
        final nested = _namedMasterRows(map[key]);
        if (nested.isNotEmpty) return nested;
      }
    }
    if (data is List) {
      return [
        for (final item in data)
          if (item is Map)
            (
              id: pick(Map<String, dynamic>.from(item), const ['id']),
              name: pick(Map<String, dynamic>.from(item), const [
                'name',
                'label',
                'text',
                'title',
                'complaint',
              ]),
              isActive: Map<String, dynamic>.from(item)['isActive'] == null
                  ? true
                  : boolOf(Map<String, dynamic>.from(item)['isActive']),
            )
          else if ('$item'.trim().isNotEmpty && '$item' != 'null')
            (id: '', name: '$item'.trim(), isActive: true),
      ].where((row) => row.name.isNotEmpty).toList();
    }
    return [];
  }

  /// Confirms the company host is up before login.
  /// `GET https://{host}/api/v1/health/live`
  Future<Map<String, dynamic>> checkDomain(String host) async {
    final response = await _client.get(
      '/health/live',
      auth: false,
      session: false,
      base: 'https://$host/api/v1',
    );
    final data = response.data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return const {};
  }

  Future<List<({String id, String name})>> paymentMethods({String? branchId}) =>
      _guard(() async {
        final rows = await _paymentMethodRows(branchId: branchId);
        return [
          for (final row in rows)
            (
              id: pick(row, const ['id']),
              name: pick(row, const ['name', 'code'], 'Payment'),
            ),
        ].where((item) => item.id.isNotEmpty).toList();
      });

  Future<AppUser> login(String email, String password) => _guard(() async {
    final response = await _client.post(
      '/auth/login',
      body: {'email': email, 'password': password},
      auth: false,
      session: false,
    );
    final data = _map(response.data);
    final token = _token(data);
    if (token.isEmpty) {
      throw ApiException(
        'Sign-in did not return a session. Check your email and password.',
      );
    }
    await _client.applyTokens(
      accessToken: token,
      refreshToken: _refreshToken(data),
    );
    try {
      final me = await this.me();
      return me;
    } catch (_) {
      final user = data['user'];
      if (user is Map) return userFromJson(asMap(user));
      rethrow;
    }
  });

  String _token(Map<String, dynamic> data) {
    final direct = data['accessToken'] ?? data['token'] ?? data['access_token'];
    if (direct != null && '$direct'.isNotEmpty) return '$direct';
    final tokens = data['tokens'];
    if (tokens is Map) {
      final nested =
          tokens['accessToken'] ?? tokens['access_token'] ?? tokens['token'];
      if (nested != null && '$nested'.isNotEmpty) return '$nested';
    }
    return '';
  }

  String _refreshToken(Map<String, dynamic> data) {
    final direct = data['refreshToken'] ?? data['refresh_token'];
    if (direct != null && '$direct'.isNotEmpty) return '$direct';
    final tokens = data['tokens'];
    if (tokens is Map) {
      final nested = tokens['refreshToken'] ?? tokens['refresh_token'];
      if (nested != null && '$nested'.isNotEmpty) return '$nested';
    }
    return _client.refreshToken ?? '';
  }

  Future<void> logout() async {
    try {
      await _client.post('/auth/logout', auth: true, session: false);
    } catch (_) {}
    _client.clearSession();
  }

  Future<AppUser> me() => _guard(() async {
    final response = await _client.get('/auth/me');
    final data = _map(response.data);
    final user = data['user'];
    return userFromJson(user is Map ? asMap(user) : data);
  });

  Future<List<Branch>> branches() => _guard(() async {
    final response = await _client.get('/branches');
    return [for (final row in _rows(response.data)) branchFromJson(row)];
  });

  Future<QueueSnapshot> workQueue({
    required String bucket,
    String query = '',
    String? branchId,
  }) => _guard(() async {
    final params = <String, String>{
      'filter': bucket,
      'page': '1',
      'limit': '100',
      if (query.trim().isNotEmpty) 'search': query.trim(),
      if ((branchId ?? '').isNotEmpty) 'branchId': branchId!,
    };
    final response = await _client.get('/service/work-queue', query: params);
    return queueFromResponse(
      data: response.data,
      total: response.total,
      filter: bucket,
    );
  });

  Future<List<AppNotification>> notifications() => _guard(() async {
    final response = await _client.get(
      '/notifications',
      query: {'page': '1', 'limit': '50'},
    );
    return [for (final row in _rows(response.data)) notificationFromJson(row)];
  });

  Future<int> unreadCount() => _guard(() async {
    final response = await _client.get('/notifications/unread-count');
    final data = response.data;
    if (data is num) return data.toInt();
    final map = _map(data);
    return intOf(map['count'] ?? map['unread'] ?? map['unreadCount'] ?? data);
  });

  Future<void> markRead(String id) => _guard(() async {
    await _client.patch('/notifications/$id/read');
    _touch();
  });

  Future<void> markAllRead() => _guard(() async {
    await _client.patch('/notifications/read-all');
    _touch();
  });

  Future<List<Customer>> searchCustomers(String query) => _guard(() async {
    final response = await _client.get(
      '/customers/lookup',
      query: {
        'page': '1',
        'limit': '50',
        if (query.trim().isNotEmpty) 'search': query.trim(),
      },
    );
    return [for (final row in _rows(response.data)) customerFromJson(row)];
  });

  Future<Customer> customerById(String id) => _guard(() async {
    try {
      final response = await _client.get('/customers/lookup/$id');
      return customerFromJson(_map(response.data));
    } catch (_) {
      final matches = await searchCustomers('');
      return matches.firstWhere((customer) => customer.id == id);
    }
  });

  Future<Customer> createCustomer(CustomerDraft draft) => _guard(() async {
    final types = _rows((await _client.get('/customer-types')).data);
    if (types.isEmpty) {
      throw ApiException('Add a customer type before creating a customer.');
    }
    final branchRows = await branches();
    if (branchRows.isEmpty)
      throw ApiException('No branch is available for this account.');
    final typeId = (draft.customerTypeId ?? '').isNotEmpty
        ? draft.customerTypeId!
        : pick(types.first, const ['id']);
    final branchId = (draft.branchId ?? '').isNotEmpty
        ? draft.branchId!
        : branchRows.first.id;
    final created = await _client.post(
      '/customers',
      body: {
        'fullName': draft.name.trim(),
        'mobileNumber': draft.phone.trim(),
        'customerTypeId': typeId,
        'creditType': draft.creditType.trim().isEmpty
            ? 'CASH'
            : draft.creditType.trim(),
        'branchId': branchId,
        if (draft.email.trim().isNotEmpty) 'email': draft.email.trim(),
        if (draft.address.trim().isNotEmpty) 'address': draft.address.trim(),
        if (draft.gstin.trim().isNotEmpty) 'taxNumber': draft.gstin.trim(),
      },
    );
    _touch();
    return customerFromJson(_map(created.data));
  });

  Future<List<EntrySummary>> listEntries({
    String query = '',
    String status = 'all',
    String? branchId,
  }) => _guard(() async {
    final params = <String, String>{
      'page': '1',
      'limit': '100',
      if (query.trim().isNotEmpty) 'search': query.trim(),
      if ((branchId ?? '').isNotEmpty) 'branchId': branchId!,
    };
    if (status == 'closed') params['lifecycle'] = 'COMPLETED';
    if (status == 'open') params['lifecycle'] = 'OPEN';
    final response = await _client.get('/service/entries', query: params);
    return [for (final row in _rows(response.data)) entrySummaryFromJson(row)];
  });

  Future<EntryDetail> getEntry(String id) => _guard(() async {
    final response = await _client.get('/service/entries/$id');
    return entryDetailFromJson(_entryMap(response.data));
  });

  /// Loads one entry from `GET /service/entries/{id}` or
  /// `GET /service/entries/by-service-no/{serviceNo}`.
  Future<EntryDetail> resolveEntry({String id = '', String serviceNo = ''}) =>
      _guard(() async {
        final trimmedId = id.trim();
        final trimmedNo = serviceNo.trim();
        Object? lastError;

        if (trimmedId.isNotEmpty && !_looksLikeServiceNo(trimmedId)) {
          try {
            final response = await _client.get('/service/entries/$trimmedId');
            final detail = entryDetailFromJson(_entryMap(response.data));
            if (detail.entry.id.isNotEmpty) return detail;
          } on SessionExpiredException {
            rethrow;
          } catch (error) {
            lastError = error;
          }
        }

        final lookupNo = trimmedNo.isNotEmpty
            ? trimmedNo
            : (_looksLikeServiceNo(trimmedId) ? trimmedId : '');
        if (lookupNo.isNotEmpty) {
          try {
            final response = await _client.get(
              '/service/entries/by-service-no/${Uri.encodeComponent(lookupNo)}',
            );
            final detail = entryDetailFromJson(_entryMap(response.data));
            if (detail.entry.id.isNotEmpty) {
              if (detail.devices.isNotEmpty) return detail;
              final full = await _client.get(
                '/service/entries/${detail.entry.id}',
              );
              return entryDetailFromJson(_entryMap(full.data));
            }
          } on SessionExpiredException {
            rethrow;
          } catch (error) {
            lastError = error;
          }
          try {
            final needle = lookupNo.toLowerCase();
            for (final row in _rows(
              (await _client.get(
                '/service/entries',
                query: {'page': '1', 'limit': '100', 'search': lookupNo},
              )).data,
            )) {
              final summary = entrySummaryFromJson(row);
              if (summary.serviceNo.toLowerCase() == needle &&
                  summary.id.isNotEmpty) {
                final response = await _client.get(
                  '/service/entries/${summary.id}',
                );
                return entryDetailFromJson(_entryMap(response.data));
              }
            }
          } on SessionExpiredException {
            rethrow;
          } catch (error) {
            lastError = error;
          }
        }

        if (lastError != null) throw lastError;
        throw ApiException('Service entry not found');
      });

  Future<ServiceEntry> createEntry(EntryDraft draft) => _guard(() async {
    final collectedByType = <String, Map<String, String>>{};
    final items = <Map<String, dynamic>>[];
    for (final item in draft.devices) {
      final collectedItems = await _entryCollectedItems(
        item.serviceTypeId,
        item.accessories,
        collectedByType,
      );
      items.add({
        'serviceTypeId': item.serviceTypeId,
        if ((item.modelId ?? '').isNotEmpty) 'deviceModelId': item.modelId,
        if (item.description.trim().isNotEmpty)
          'description': item.description.trim(),
        if ((item.serviceAmount ?? 0) > 0)
          'estimatedServiceAmount': item.serviceAmount
        else if (item.estimate > 0)
          'estimatedServiceAmount': item.estimate,
        if ((item.spareAmount ?? 0) > 0)
          'estimatedSpareAmount': item.spareAmount,
        if (item.plannedSpares.isNotEmpty)
          'plannedSpares': [
            for (final spare in item.plannedSpares)
              {
                'productId': spare.productId,
                'quantity': spare.quantity < 1 ? 1 : spare.quantity,
                'estimatedUnitPrice': spare.estimatedUnitPrice,
              },
          ],
        'isWarrantyService': item.inWarranty,
        if (item.complaints.isNotEmpty)
          'complaints': [
            for (final complaint in item.complaints) {'text': complaint},
          ],
        if (collectedItems.isNotEmpty) 'collectedItems': collectedItems,
        if (item.customFields.isNotEmpty) 'customFields': item.customFields,
        if ((item.securityType ?? '').isNotEmpty &&
            item.securityValue.trim().isNotEmpty)
          'security': {
            'type': item.securityType,
            'value': item.securityValue.trim(),
          },
      });
    }
    final created = await _client.post(
      '/service/entries',
      body: {
        'branchId': draft.branchId,
        'customerId': draft.customerId,
        if ((draft.bookingId ?? '').isNotEmpty) 'bookingId': draft.bookingId,
        if (draft.notes.trim().isNotEmpty) 'notes': draft.notes.trim(),
        'entryDate': _day(draft.received),
        if (draft.estimatedReady != null)
          'estimatedReadyAt': draft.estimatedReady!.toUtc().toIso8601String(),
        'items': items,
      },
    );
    final entry = entryFromJson(_map(created.data));
    for (
      var index = 0;
      index < draft.devices.length && index < entry.deviceIds.length;
      index++
    ) {
      final technicianId = draft.devices[index].technicianId;
      if ((technicianId ?? '').isNotEmpty) {
        await _client.post(
          '/service/items/${entry.deviceIds[index]}/assign',
          body: {
            'technicianIds': [technicianId],
          },
        );
      }
    }
    _touch();
    return entry;
  });

  Future<void> cancelEntry(String id, String reason) => _guard(() async {
    await _client.post('/service/entries/$id/cancel');
    _touch();
  });

  Future<DeviceDetail> getDevice(String id) => _guard(() async {
    final work = await _client.get('/service/items/$id/work');
    List<Map<String, dynamic>> activity = [];
    try {
      activity = _rows((await _client.get('/service/items/$id/activity')).data);
    } catch (_) {}
    final workMap = _map(work.data);
    final item = asMap(workMap['item']).isEmpty
        ? workMap
        : asMap(workMap['item']);
    var spareRows = _namedRows(
      firstFilledList([
        workMap['requests'],
        workMap['spareRequests'],
        item['requests'],
        item['spareRequests'],
      ]),
      const ['requests', 'spareRequests', 'rows', 'items'],
    );
    if (spareRows.isEmpty) {
      spareRows = [
        for (final row in await _safeRows('/service/spare-requests'))
          if (_spareRowOnDevice(row, id)) row,
      ];
    }
    final complaints = await _safeRows('/service/complaint-requests');
    return deviceDetailFromJson(
      workMap,
      activity: activity,
      spareRequests: [for (final row in spareRows) spareRequestFromJson(row)],
      complaintRequests: [
        for (final row in complaints)
          if (pick(row, const ['itemId', 'deviceId', 'serviceItemId']) == id)
            complaintRequestFromJson(row),
      ],
      deviceId: id,
    );
  });

  Future<List<Map<String, dynamic>>> _safeRows(String path) async {
    try {
      return _rows((await _client.get(path)).data);
    } catch (_) {
      return [];
    }
  }

  bool _spareRowOnDevice(Map<String, dynamic> row, String id) {
    final itemId = pick(row, const ['itemId', 'deviceId', 'serviceItemId']);
    if (itemId.isNotEmpty) return itemId == id;
    return pick(asMap(row['item']), const ['id', 'itemId']) == id;
  }

  Future<void> accept(String id) => _advance(id, const ['ACCEPT']);

  Future<void> reject(String id, String reason) =>
      _advance(id, const ['REJECT'], note: reason);

  Future<ItemWorkflow> itemWorkflow(String id) => _guard(() async {
    final response = await _client.get('/service/items/$id/actions');
    return itemWorkflowFromJson(_map(response.data));
  });

  Future<void> advanceTransition(
    String id,
    String transitionId, {
    String? note,
    bool overrideQcGate = false,
  }) => _guard(() async {
    await _client.post(
      '/service/items/$id/advance',
      body: {
        'transitionId': transitionId,
        if ((note ?? '').trim().isNotEmpty) 'note': note!.trim(),
        if (overrideQcGate) 'overrideQcGate': true,
      },
    );
    _touch();
  });

  Future<ServiceTypeFlow> serviceTypeFlow(String typeId) => _guard(() async {
    final response = await _client.get('/service/types/$typeId/flow');
    return serviceTypeFlowFromJson(_map(response.data));
  });

  Future<void> saveBillingWarranty(
    String deviceId,
    List<({String sourceId, bool isWarrantyClaim})> claims,
  ) => saveWarrantyClaims(deviceId, [
    for (final claim in claims)
      WarrantyClaim(
        sourceId: claim.sourceId,
        isWarrantyClaim: claim.isWarrantyClaim,
      ),
  ]);

  /// `PUT /service/items/{id}/billing-warranty`
  Future<void> saveWarrantyClaims(
    String deviceId,
    List<WarrantyClaim> claims,
  ) => _guard(() async {
    await _client.put(
      '/service/items/$deviceId/billing-warranty',
      body: {
        'claims': [for (final claim in claims) claim.toJson()],
      },
    );
    _touch();
  });

  /// `PUT /service/items/{id}/service-charge`
  Future<void> setServiceCharge(String itemId, double amount) =>
      _guard(() async {
        await _client.put(
          '/service/items/$itemId/service-charge',
          body: {'amount': amount},
        );
        _touch();
      });

  /// `PATCH /service/spares/{id}`
  Future<void> updateSpareRate(String spareId, double unitPrice) =>
      _guard(() async {
        await _client.patch(
          '/service/spares/$spareId',
          body: {'unitPrice': unitPrice},
        );
        _touch();
      });

  /// `PATCH /service/item-collected/{id}`
  Future<void> setCollectedReturned(String collectedId, bool returned) =>
      _guard(() async {
        await _client.patch(
          '/service/item-collected/$collectedId',
          body: {'returned': returned},
        );
        _touch();
      });

  /// Collect & Bill work payload: issued spares and saved warranty claims.
  /// `GET /service/items/{id}/work`
  Future<BillingWork> itemBillingWork(String id) => _guard(() async {
    final response = await _client.get('/service/items/$id/work');
    return billingWorkFromJson(_map(response.data));
  });

  /// `GET /customer-care/bookings` — paginated `{ data, total, page, limit }`.
  Future<List<ServiceBookingRecord>> listBookings({String query = ''}) =>
      _guard(() async {
        final bookings = <ServiceBookingRecord>[];
        var loaded = 0;
        for (var page = 1; page <= 20; page++) {
          final response = await _client.get(
            '/customer-care/bookings',
            query: {
              'page': '$page',
              'limit': '100',
              if (query.trim().isNotEmpty) 'search': query.trim(),
            },
          );
          final rows = _pagedRows(response.data, const [
            'bookings',
            'data',
            'items',
            'rows',
          ]);
          loaded += rows.length;
          bookings.addAll([for (final row in rows) bookingFromJson(row)]);
          final payload = _map(response.data);
          final nested = _map(payload['data']);
          final total = intOf(
            payload['total'] ?? nested['total'] ?? response.total,
          );
          if (rows.isEmpty) break;
          if (total > 0 && loaded >= total) break;
          if (total == 0 && rows.length < 100) break;
        }
        return bookings;
      });

  Future<ServiceBookingRecord> getBooking(String id) => _guard(() async {
    final response = await _client.get('/customer-care/bookings/$id');
    return bookingFromJson(_map(response.data));
  });

  Future<ServiceBookingRecord> createBooking({
    required String customerId,
    required String branchId,
    required String preferredDate,
    String? serviceTypeId,
    String? brandId,
    String brand = '',
    String? modelId,
    String modelNo = '',
    List<String> complaintIds = const [],
    List<String> complaints = const [],
    String notes = '',
    String priority = 'MEDIUM',
    String timeSlot = '',
  }) => _guard(() async {
    final created = await _client.post(
      '/customer-care/bookings',
      body: {
        'customerId': customerId,
        'branchId': branchId,
        'preferredDate': preferredDate,
        'status': 'PENDING',
        if ((serviceTypeId ?? '').isNotEmpty) 'serviceTypeId': serviceTypeId,
        if ((brandId ?? '').isNotEmpty) 'brandId': brandId,
        if (brand.trim().isNotEmpty) 'brand': brand.trim(),
        if ((modelId ?? '').isNotEmpty) 'modelId': modelId,
        if (modelNo.trim().isNotEmpty) 'modelNo': modelNo.trim(),
        if (complaintIds.isNotEmpty) 'complaintIds': complaintIds,
        if (complaints.isNotEmpty) 'complaints': complaints.join(', '),
        if (notes.trim().isNotEmpty) 'notes': notes.trim(),
        if (priority.trim().isNotEmpty)
          'priority': priority.trim().toUpperCase(),
        if (timeSlot.trim().isNotEmpty) 'timeSlot': timeSlot.trim(),
      },
    );
    _touch();
    return bookingFromJson(_map(created.data));
  });

  Future<ServiceBookingRecord> updateBooking(
    String id,
    Map<String, dynamic> body,
  ) => _guard(() async {
    final response = await _client.patch(
      '/customer-care/bookings/$id',
      body: body,
    );
    _touch();
    return bookingFromJson(_map(response.data));
  });

  Future<void> deleteBooking(String id) => _guard(() async {
    await _client.delete('/customer-care/bookings/$id');
    _touch();
  });

  Future<void> convertBookingToIntake(String id) => _guard(() async {
    await _client.post(
      '/customer-care/bookings/$id/convert-to-intake',
      body: {},
    );
    _touch();
  });

  Future<void> assign(String id, String technicianId) => _guard(() async {
    await _client.post(
      '/service/items/$id/assign',
      body: {
        'technicianIds': [technicianId],
      },
    );
    _touch();
  });

  Future<void> saveDiagnosis(String id, String text) => _guard(() async {
    await _client.patch('/service/items/$id/work-note', body: {'note': text});
    _touch();
  });

  Future<void> addNote(String id, String text) => saveDiagnosis(id, text);

  Future<void> setComplaintResolution(
    String deviceId,
    String complaintId,
    bool resolved,
    String explanation,
  ) => _guard(() async {
    await _client.patch(
      '/service/item-complaints/$complaintId',
      body: {'resolved': resolved},
    );
    if (explanation.trim().isNotEmpty) {
      await _client.patch(
        '/service/items/$deviceId/complaint-notes',
        body: {
          'notes': [
            {'id': complaintId, 'note': explanation.trim()},
          ],
        },
      );
    }
    _touch();
  });

  /// `PATCH /service/items/{id}/complaint-notes`
  Future<void> saveComplaintNotes(
    String deviceId,
    List<({String id, String note})> notes,
  ) => _guard(() async {
    await _client.patch(
      '/service/items/$deviceId/complaint-notes',
      body: {
        'notes': [
          for (final note in notes)
            if (note.id.isNotEmpty) {'id': note.id, 'note': note.note.trim()},
        ],
      },
    );
    _touch();
  });

  Future<ComplaintRequest> requestComplaint(
    String deviceId,
    String title,
    String detail,
  ) => _guard(() async {
    final response = await _client.post(
      '/service/items/$deviceId/complaint-requests',
      body: {
        'text': title.trim(),
        if (detail.trim().isNotEmpty) 'note': detail.trim(),
      },
    );
    _touch();
    return complaintRequestFromJson(_map(response.data));
  });

  Future<SpareRequest> requestSpare(
    String deviceId,
    String productId,
    int qty,
    String note, {
    String preferredBatchId = '',
  }) => _guard(() async {
    final response = await _client.post(
      '/service/items/$deviceId/spare-requests',
      body: {
        'productId': productId,
        'quantity': qty,
        if (preferredBatchId.trim().isNotEmpty)
          'preferredBatchId': preferredBatchId.trim(),
        if (note.trim().isNotEmpty) 'description': note.trim(),
      },
    );
    _touch();
    final data = _map(response.data);
    final created = mapList(data['requests'] ?? data['spareRequests']);
    if (created.isNotEmpty) return spareRequestFromJson(created.first);
    return spareRequestFromJson(data);
  });

  Future<void> cancelSpare(String id) => _guard(() async {
    await _client.patch(
      '/service/spare-requests/$id',
      body: {'status': 'CANCELLED'},
    );
    _touch();
  });

  Future<void> approveSpare(String id, String remarks) => approveSpares([id]);

  /// Web Approve: `POST /service/spare-requests/fulfil-from-stock`.
  Future<void> approveSpares(List<String> ids) => _guard(() async {
    final requestIds = [
      for (final id in ids)
        if (id.trim().isNotEmpty) id.trim(),
    ];
    if (requestIds.isEmpty) return;
    final response = await _client.post(
      '/service/spare-requests/fulfil-from-stock',
      body: {'spareRequestIds': requestIds},
    );
    final data = _map(response.data);
    final fulfilled = [
      for (final item
          in data['fulfilledRequestIds'] is List
              ? data['fulfilledRequestIds'] as List
              : const [])
        '$item',
    ];
    if (fulfilled.isEmpty) {
      final results = mapList(data['results']);
      final reason = results.isEmpty
          ? ''
          : pick(results.first, const ['reason']);
      throw ApiException(
        reason.isEmpty ? 'No requests were approved from stock.' : reason,
      );
    }
    _touch();
  });

  Future<void> rejectSpare(String id, String reason) => _guard(() async {
    await _client.post(
      '/service/spare-requests/$id/reject',
      body: {if (reason.trim().isNotEmpty) 'reason': reason.trim()},
    );
    _touch();
  });

  Future<void> approveComplaint(String id, String remarks) => _guard(() async {
    await _client.post(
      '/service/complaint-requests/$id/approve',
      body: {if (remarks.trim().isNotEmpty) 'note': remarks.trim()},
    );
    _touch();
  });

  Future<void> rejectComplaint(String id, String remarks) => _guard(() async {
    await _client.post(
      '/service/complaint-requests/$id/reject',
      body: {if (remarks.trim().isNotEmpty) 'note': remarks.trim()},
    );
    _touch();
  });

  Future<void> recordPurchase(String id) => _guard(() async {
    await _client.post(
      '/service/spare-requests/fulfil-after-purchase',
      body: {
        'spareRequestIds': [id],
      },
    );
    _touch();
  });

  Future<List<({String id, String name})>> suppliers() => _guard(() async {
    final response = await _client.get('/suppliers', query: {'limit': '100'});
    return [
      for (final row in _rows(response.data))
        if (pick(row, const ['id']).isNotEmpty)
          (
            id: pick(row, const ['id']),
            name: pick(row, const ['supplierName', 'name'], 'Supplier'),
          ),
    ];
  });

  Future<List<({String id, String name, String branchId})>> warehouses() =>
      _guard(() async {
        final response = await _client.get(
          '/warehouses',
          query: {'limit': '100'},
        );
        return [
          for (final row in _rows(response.data))
            if (pick(row, const ['id']).isNotEmpty)
              (
                id: pick(row, const ['id']),
                name: pick(row, const ['name'], 'Warehouse'),
                branchId: pick(row, const ['branchId']).isNotEmpty
                    ? pick(row, const ['branchId'])
                    : pick(asMap(row['branch']), const ['id']),
              ),
        ];
      });

  Future<
    ({
      String unitId,
      double purchasePriceExcl,
      double purchasePriceIncl,
      String taxGroupId,
    })
  >
  productPurchaseFacts(String productId) => _guard(() async {
    final row = _map((await _client.get('/products/$productId')).data);
    final unit = asMap(row['baseUnit']);
    return (
      unitId: pick(unit, const ['id']),
      purchasePriceExcl: numOf(row['purchasePriceExcl']),
      purchasePriceIncl: numOf(row['purchasePriceIncl']),
      taxGroupId: pick(row, const ['taxGroupId']),
    );
  });

  Future<String> createPurchase({
    required String branchId,
    required String warehouseId,
    required String supplierId,
    required String billNumber,
    required String billDate,
    required List<Map<String, dynamic>> lines,
  }) => _guard(() async {
    final response = await _client.post(
      '/purchases',
      body: {
        'branchId': branchId,
        'warehouseId': warehouseId,
        'supplierId': supplierId,
        'billNumber': billNumber,
        'billDate': billDate,
        'lines': lines,
      },
    );
    return pick(_map(response.data), const ['id']);
  });

  Future<void> fulfilSparesAfterPurchase({
    required List<String> spareRequestIds,
    required String purchaseVoucherId,
  }) => _guard(() async {
    await _client.post(
      '/service/spare-requests/fulfil-after-purchase',
      body: {
        'spareRequestIds': spareRequestIds,
        'purchaseVoucherId': purchaseVoucherId,
      },
    );
    _touch();
  });

  Future<void> addConsumable(String deviceId, String productId, int qty) =>
      _guard(() async {
        await _client.post(
          '/service/items/$deviceId/consumables',
          body: {'productId': productId},
        );
        _touch();
      });

  Future<void> addCharge(
    String deviceId,
    String label,
    double amount,
    ChargeKind kind,
  ) => _guard(() async {
    await _client.post(
      '/service/items/$deviceId/charges',
      body: {'description': label, 'amount': amount},
    );
    _touch();
  });

  Future<void> returnUnused(String deviceId, String spareId, int qty) =>
      returnUnusedSpares(deviceId, [
        {'spareId': spareId, 'quantity': qty},
      ]);

  /// `POST /service/items/{id}/return-unused-spares`
  Future<void> returnUnusedSpares(
    String deviceId,
    List<Map<String, dynamic>> lines,
  ) => _guard(() async {
    await _client.post(
      '/service/items/$deviceId/return-unused-spares',
      body: {'lines': lines},
    );
    _touch();
  });

  Future<void> submitRepaired(String id) =>
      _advance(id, const ['REPAIRED', 'REPAIR_DONE', 'TO_QC', 'QUALITY_CHECK']);

  Future<void> submitCannotRepair(String id, String explanation) =>
      _advance(id, const [
        'CANT_RESOLVE',
        'CANNOT_REPAIR',
        'CANT_REPAIR',
        'UNREPAIRABLE',
        'NOT_REPAIRABLE',
      ], note: explanation);

  Future<void> reassign(
    String id,
    String technicianId,
    String reason, {
    required bool handoff,
  }) => _guard(() async {
    await _client.post(
      '/service/items/$id/assign',
      body: {
        'technicianIds': [technicianId],
        if (reason.trim().isNotEmpty) 'note': reason.trim(),
      },
    );
    await _advance(
      id,
      handoff ? const ['HANDOFF'] : const ['REASSIGN'],
      note: reason,
      alreadyGuarded: true,
    );
  });

  Future<List<QcCheck>> qcChecklist(String id) async =>
      (await qcChecklistData(id)).checks;

  /// Loads the quality-check criteria configured for this device.
  /// `GET /service/items/{id}/qc`
  Future<QcChecklistData> qcChecklistData(String id) => _guard(() async {
    final response = await _client.get('/service/items/$id/qc');
    final data = response.data;
    final root = _map(data);
    var rows = data is List
        ? _rows(data)
        : _namedRows(root['criteria'] ?? data, const [
            'criteria',
            'results',
            'checks',
            'qcCriteria',
            'items',
          ]);
    if (rows.isEmpty) {
      rows = await _typeQcCriteria(id);
    }
    return QcChecklistData(
      checks: [
        for (final row in rows)
          if (pick(row, const ['criterionId', 'id']).isNotEmpty)
            qcCheckFromJson(row),
      ],
      observation: pick(root, const ['observation', 'remarks', 'note']),
      gatePassed: boolOf(root['gatePassed']),
    );
  });

  Future<List<Map<String, dynamic>>> _typeQcCriteria(String itemId) async {
    var typeId = '';
    try {
      final actions = _map(
        (await _client.get('/service/items/$itemId/actions')).data,
      );
      typeId = pick(actions, const ['serviceTypeId', 'typeId']);
      if (typeId.isEmpty) {
        typeId = pick(asMap(actions['item']), const [
          'serviceTypeId',
          'typeId',
        ]);
      }
    } catch (_) {}
    if (typeId.isEmpty) {
      try {
        final work = _map(
          (await _client.get('/service/items/$itemId/work')).data,
        );
        final item = asMap(work['item']).isEmpty ? work : asMap(work['item']);
        typeId = pick(item, const ['serviceTypeId', 'typeId']);
        if (typeId.isEmpty) {
          typeId = pick(asMap(item['serviceType']), const ['id']);
        }
      } catch (_) {}
    }
    if (typeId.isEmpty) return [];
    try {
      return [
        for (final row in _namedRows(
          (await _client.get('/service/types/$typeId/qc-criteria')).data,
          const ['criteria', 'qcCriteria', 'rows', 'items'],
        ))
          if (row['isActive'] == null || boolOf(row['isActive'])) row,
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> submitQc(
    String id,
    List<QcCheck> checks,
    String remarks, {
    bool passAnyway = false,
    String passReason = '',
  }) => _guard(() async {
    if (checks.isEmpty) {
      await _advance(
        id,
        const ['QC_PASS', 'PASS', 'READY'],
        note: remarks,
        alreadyGuarded: true,
      );
      return;
    }
    final answered = [
      for (final check in checks)
        if (check.id.isNotEmpty && check.passed != null) check,
    ];
    await _client.post(
      '/service/items/$id/qc',
      body: {
        'results': [
          for (final check in answered)
            {
              'criterionId': check.id,
              'passed': check.passed == true,
              if (check.remark.trim().isNotEmpty) 'note': check.remark.trim(),
            },
        ],
        if (remarks.trim().isNotEmpty) 'observation': remarks.trim(),
      },
    );
    final required = [
      for (final check in checks)
        if (check.isGate) check,
    ];
    final gate = required.isEmpty ? checks : required;
    final passed =
        gate.isNotEmpty &&
        gate.every((check) => check.passed == true) &&
        checks.every((check) => check.passed != false);
    if (!passed && passAnyway) {
      await _advance(
        id,
        const ['QC_PASS', 'PASS', 'READY'],
        note: passReason.trim().isEmpty ? remarks : passReason,
        alreadyGuarded: true,
        overrideQcGate: true,
      );
      return;
    }
    await _advance(
      id,
      passed ? const ['QC_PASS', 'PASS', 'READY'] : const ['QC_FAIL', 'FAIL'],
      note: remarks,
      alreadyGuarded: true,
    );
  });

  Future<void> failQualityCheck(String id, {String? note}) =>
      _advance(id, const ['QC_FAIL', 'FAIL'], note: note);

  Future<void> setRack(
    String deviceId,
    String rackId,
    String shelf, {
    String? branchId,
    String? entryId,
  }) => _guard(() async {
    var resolvedBranchId = (branchId ?? '').trim();
    if (resolvedBranchId.isEmpty && (entryId ?? '').trim().isNotEmpty) {
      final detail = entryDetailFromJson(
        _entryMap(
          (await _client.get('/service/entries/${entryId!.trim()}')).data,
        ),
      );
      resolvedBranchId = detail.entry.branchId.isNotEmpty
          ? detail.entry.branchId
          : detail.branch.id;
    }
    if (resolvedBranchId.isEmpty) {
      resolvedBranchId = await _branchIdForRack(rackId);
    }
    if (resolvedBranchId.isEmpty) {
      throw ApiException('Choose a branch before saving the rack.');
    }
    await _client.post(
      '/service/items/$deviceId/rack',
      body: {
        'branchId': resolvedBranchId,
        'rackId': rackId.trim().isEmpty ? null : rackId.trim(),
        'shelf': shelf.trim().isEmpty ? null : shelf.trim(),
      },
    );
    _touch();
  });

  Future<String> _branchIdForRack(String rackId) async {
    final branchRows = await branches();
    for (final branch in branchRows) {
      final response = await _client.get(
        '/service/racks',
        query: {'branchId': branch.id},
      );
      for (final row in _rows(response.data)) {
        if (pick(row, const ['id']) == rackId) return branch.id;
      }
    }
    return '';
  }

  Future<void> moveToCollect(String id) => _advance(id, const [
    'COLLECT',
    'MOVE_TO_COLLECT',
    'BILLING',
    'COLLECT_BILL',
  ]);

  Future<void> completeHandover(String id, {bool allowOutstanding = false}) =>
      _guard(() async {
        await _client.post('/service/items/$id/complete-handover');
        _touch();
      });

  /// `POST /service-billing/items/{itemId}/handover-unrepaired`
  Future<void> handoverUnrepaired(String itemId) => _guard(() async {
    await _client.post('/service-billing/items/$itemId/handover-unrepaired');
    _touch();
  });

  /// `POST /service-billing/entries/{entryId}/ensure-bill`
  Future<void> ensureBill(String entryId) => _guard(() async {
    await _client.post('/service-billing/entries/$entryId/ensure-bill');
    _touch();
  });

  Map<String, dynamic> _billBody({
    required String entryId,
    required List<String> itemIds,
    double discount = 0,
    String? discountType,
    double? serviceCharge,
    List<Map<String, dynamic>> spareRates = const [],
    List<Map<String, dynamic>> complaintPrices = const [],
    List<Map<String, dynamic>> warrantyClaims = const [],
    String? loyaltyProgramId,
    double? loyaltyDiscountAmount,
    String? loyaltyCouponId,
  }) {
    final type = (discountType ?? (discount > 0 ? 'FLAT' : '')).trim();
    return {
      'entryId': entryId,
      if (itemIds.isNotEmpty) 'itemIds': itemIds,
      if (type.isNotEmpty && discount > 0) 'discountType': type,
      if (type.isNotEmpty && discount > 0) 'discountValue': discount,
      'serviceCharge': ?serviceCharge,
      if (spareRates.isNotEmpty) 'spareRates': spareRates,
      if (complaintPrices.isNotEmpty) 'complaintPrices': complaintPrices,
      if (warrantyClaims.isNotEmpty) 'warrantyClaims': warrantyClaims,
      if ((loyaltyProgramId ?? '').isNotEmpty)
        'loyaltyProgramId': loyaltyProgramId,
      if ((loyaltyDiscountAmount ?? 0) > 0)
        'loyaltyDiscountAmount': loyaltyDiscountAmount,
      if ((loyaltyCouponId ?? '').isNotEmpty)
        'loyaltyCouponId': loyaltyCouponId,
    };
  }

  Future<BillPreview> previewBill(
    String entryId,
    double discount, {
    List<String> itemIds = const [],
    double? serviceCharge,
    List<Map<String, dynamic>> spareRates = const [],
    List<Map<String, dynamic>> complaintPrices = const [],
    String? discountType,
    List<Map<String, dynamic>> warrantyClaims = const [],
    String? loyaltyProgramId,
    double? loyaltyDiscountAmount,
    String? loyaltyCouponId,
  }) => _guard(() async {
    final response = await _client.post(
      '/service-billing/bills/preview',
      body: _billBody(
        entryId: entryId,
        itemIds: itemIds,
        discount: discount,
        discountType: discountType,
        serviceCharge: serviceCharge,
        spareRates: spareRates,
        complaintPrices: complaintPrices,
        warrantyClaims: warrantyClaims,
        loyaltyProgramId: loyaltyProgramId,
        loyaltyDiscountAmount: loyaltyDiscountAmount,
        loyaltyCouponId: loyaltyCouponId,
      ),
    );
    return previewFromJson(
      _map(response.data),
      entryId: entryId,
      discount: discount,
    );
  });

  Future<ServiceBill> generateBill(
    String entryId,
    List<String> deviceIds,
    double discount, {
    double? serviceCharge,
    List<Map<String, dynamic>> spareRates = const [],
    List<Map<String, dynamic>> complaintPrices = const [],
    String? discountType,
    List<Map<String, dynamic>> warrantyClaims = const [],
    String? loyaltyProgramId,
    double? loyaltyDiscountAmount,
    String? loyaltyCouponId,
  }) => _guard(() async {
    final response = await _client.post(
      '/service-billing/bills',
      body: _billBody(
        entryId: entryId,
        itemIds: deviceIds,
        discount: discount,
        discountType: discountType,
        serviceCharge: serviceCharge,
        spareRates: spareRates,
        complaintPrices: complaintPrices,
        warrantyClaims: warrantyClaims,
        loyaltyProgramId: loyaltyProgramId,
        loyaltyDiscountAmount: loyaltyDiscountAmount,
        loyaltyCouponId: loyaltyCouponId,
      ),
    );
    _touch();
    return billFromJson(_map(response.data));
  });

  /// `GET /loyalty/evaluate?customerId&branchId&context=SERVICE`
  Future<LoyaltyOffer> evaluateLoyalty({
    required String customerId,
    required String branchId,
  }) => _guard(() async {
    final response = await _client.get(
      '/loyalty/evaluate',
      query: {
        'customerId': customerId,
        'branchId': branchId,
        'context': 'SERVICE',
      },
    );
    return loyaltyOfferFromJson(_map(response.data));
  });

  /// `GET /loyalty/customers/{id}/coupons`
  Future<List<ServiceCoupon>> customerCoupons({
    required String customerId,
    String branchId = '',
    double eligibleAmount = 0,
  }) => _guard(() async {
    final response = await _client.get(
      '/loyalty/customers/$customerId/coupons',
      query: {
        'context': 'SERVICE',
        if (branchId.isNotEmpty) 'branchId': branchId,
        if (eligibleAmount > 0) 'eligibleAmount': eligibleAmount.toString(),
      },
    );
    return [
      for (final row in _namedRows(response.data, const [
        'coupons',
        'items',
        'rows',
      ]))
        if (pick(row, const ['id']).isNotEmpty) serviceCouponFromJson(row),
    ];
  });

  Future<ReadyToBill> readyToBill({String? branchId}) => _guard(() async {
    final response = await _client.get(
      '/billing/ready-customers',
      query: {if ((branchId ?? '').isNotEmpty) 'branchId': branchId!},
    );
    final data = response.data;
    if (data is List) {
      var devices = 0;
      for (final row in _rows(data)) {
        final items = row['devices'] ?? row['items'] ?? row['billableDevices'];
        if (items is List) {
          devices += items.length;
        } else {
          devices += intOf(row['deviceCount'] ?? row['itemCount'] ?? 1);
        }
      }
      return ReadyToBill(customers: data.length, devices: devices);
    }
    final map = _map(data);
    final rows = _rows(map['customers'] ?? map['rows'] ?? map['items']);
    if (rows.isNotEmpty) {
      var devices = 0;
      for (final row in rows) {
        final items = row['devices'] ?? row['items'];
        devices += items is List
            ? items.length
            : intOf(row['deviceCount'] ?? row['itemCount'] ?? 1);
      }
      return ReadyToBill(
        customers: intOf(map['totalCustomers']) > 0
            ? intOf(map['totalCustomers'])
            : rows.length,
        devices: intOf(map['totalDevices']) > 0
            ? intOf(map['totalDevices'])
            : devices,
      );
    }
    return ReadyToBill(
      customers: intOf(
        map['totalCustomers'] ??
            map['customers'] ??
            map['customerCount'] ??
            map['count'],
      ),
      devices: intOf(
        map['totalDevices'] ??
            map['devices'] ??
            map['deviceCount'] ??
            map['itemCount'],
      ),
    );
  });

  Future<List<ReadyCustomerRow>> readyCustomerRows({
    String? branchId,
  }) => _guard(() async {
    final response = await _client.get(
      '/billing/ready-customers',
      query: {if ((branchId ?? '').isNotEmpty) 'branchId': branchId!},
    );
    final data = response.data;
    final rows = data is List
        ? _rows(data)
        : _rows(_map(data)['customers'] ?? _map(data)['rows'] ?? data);
    final result = <ReadyCustomerRow>[];
    for (final row in rows) {
      final nested = row['devices'] ?? row['items'] ?? row['billableDevices'];
      var devices = nested is List
          ? [for (final item in _rows(nested)) readyDeviceFromJson(item)]
          : <ReadyDevice>[];
      final customer = readyCustomerFromJson(row, devices);
      if (devices.isEmpty && customer.id.isNotEmpty) {
        try {
          final invoiceBranch = customer.branchId.isNotEmpty
              ? customer.branchId
              : (branchId ?? '');
          final extra = await _client.get(
            '/billing/billable-devices',
            query: {
              'customerId': customer.id,
              if (invoiceBranch.isNotEmpty) 'branchId': invoiceBranch,
            },
          );
          devices = [
            for (final item in _billableDeviceRows(extra.data))
              readyDeviceFromJson(item),
          ];
        } catch (_) {}
      }
      if (customer.id.isEmpty) continue;
      result.add(
        ReadyCustomerRow(
          id: customer.id,
          name: customer.name,
          code: customer.code,
          branchId: customer.branchId,
          branchName: customer.branchName,
          devices: devices.where((device) => device.id.isNotEmpty).toList(),
        ),
      );
    }
    return result;
  });

  Future<ServiceBill> generateConsolidated({
    required String customerId,
    required String branchId,
    required List<String> itemIds,
    double discount = 0,
    String discountType = 'FLAT',
  }) => _guard(() async {
    final response = await _client.post(
      '/billing/generate',
      body: {
        'customerId': customerId,
        'branchId': branchId,
        'itemIds': itemIds,
        if (discount > 0) 'discountType': discountType,
        if (discount > 0) 'discountValue': discount,
      },
    );
    _touch();
    return billFromJson(_map(response.data));
  });

  Future<BillDetail?> findBill(String code) => _guard(() async {
    final needle = code.trim();
    if (needle.isEmpty) return null;
    final lower = needle.toLowerCase();
    var id = _isBillId(needle) ? needle : '';
    if (id.isEmpty) {
      id = _matchBillId(await listBills(query: needle), needle, lower);
    }
    if (id.isEmpty) {
      id = _matchBillId(await listBills(), needle, lower);
    }
    if (id.isEmpty) return null;
    return getBill(id);
  });

  String _matchBillId(List<BillDetail> bills, String needle, String lower) {
    for (final bill in bills) {
      if (bill.bill.id == needle ||
          bill.bill.billNo.toLowerCase() == lower ||
          bill.serviceNo.toLowerCase() == lower) {
        return bill.bill.id;
      }
    }
    if (bills.length == 1) return bills.first.bill.id;
    return '';
  }

  /// Bill raised for one device, using the job card when the bill id is unknown.
  Future<BillDetail?> billForDevice(
    String deviceId, {
    String entryId = '',
    String serviceNo = '',
  }) => _guard(() async {
    var resolvedEntry = entryId.trim();
    final device = deviceId.trim();
    if (device.isNotEmpty) {
      try {
        final detail = await getDevice(device);
        if (resolvedEntry.isEmpty) resolvedEntry = detail.entry.id;
        final known = detail.bill;
        if (known != null && known.id.isNotEmpty)
          return await getBill(known.id);
      } catch (_) {}
    }
    if (resolvedEntry.isEmpty && serviceNo.trim().isNotEmpty) {
      try {
        resolvedEntry = (await entryByServiceNo(serviceNo.trim())).entry.id;
      } catch (_) {}
      if (resolvedEntry.isEmpty) {
        try {
          final needle = serviceNo.trim().toLowerCase();
          for (final entry in await listEntries(query: serviceNo.trim())) {
            if (entry.serviceNo.toLowerCase() == needle) {
              resolvedEntry = entry.id;
              break;
            }
          }
        } catch (_) {}
      }
    }
    if (resolvedEntry.isNotEmpty) {
      final bills = await entryBills(resolvedEntry);
      ServiceBill? match;
      for (final bill in bills) {
        final onDevice =
            bill.deviceIds.contains(device) ||
            bill.lines.any((line) => line.itemId == device);
        if (device.isEmpty || bill.deviceIds.isEmpty || onDevice) {
          match = bill;
          break;
        }
      }
      match ??= bills.isEmpty ? null : bills.first;
      if (match != null && match.id.isNotEmpty) return getBill(match.id);
    }
    if (device.isEmpty) return null;
    for (final row in await listBills()) {
      if (row.bill.id.isEmpty) continue;
      final detail = await getBill(row.bill.id);
      final onDevice =
          detail.bill.deviceIds.contains(device) ||
          detail.bill.lines.any((line) => line.itemId == device);
      if (onDevice) return detail;
    }
    return null;
  });

  bool _isBillId(String value) {
    final parts = value.split('-');
    return parts.length == 5 && parts.every((part) => part.isNotEmpty);
  }

  Future<EntryDetail> entryByServiceNo(String serviceNo) =>
      resolveEntry(serviceNo: serviceNo);

  Future<List<({String id, String name})>> customerTypes() => _guard(() async {
    final response = await _client.get('/customer-types');
    return [
      for (final row in _rows(response.data))
        (id: pick(row, const ['id']), name: pick(row, const ['name'], 'Type')),
    ].where((type) => type.id.isNotEmpty).toList();
  });

  Future<List<String>> brands({String search = ''}) => _guard(() async {
    final rows = await _loadBrandRecords(search: search);
    return [for (final row in rows) row.name];
  });

  Future<List<({String id, String name})>> brandRecords({String search = ''}) =>
      _guard(() => _loadBrandRecords(search: search));

  Future<List<({String id, String name})>> _loadBrandRecords({
    String search = '',
  }) async {
    final brands = <({String id, String name})>[];
    for (var page = 1; page <= 20; page++) {
      final response = await _client.get(
        '/service/brands',
        query: {
          'page': '$page',
          'limit': '100',
          if (search.trim().isNotEmpty) 'search': search.trim(),
        },
      );
      final rows = _rows(response.data);
      brands.addAll([
        for (final row in rows)
          (
            id: pick(row, const ['id']),
            name: pick(row, const ['name', 'brandName', 'brand', 'label']),
          ),
      ]);
      final total = response.data is Map
          ? intOf((response.data as Map)['total'])
          : 0;
      if (rows.isEmpty) break;
      if (total > 0 && brands.length >= total) break;
      if (total == 0 && rows.length < 100) break;
    }
    return brands
        .where((row) => row.id.isNotEmpty && row.name.isNotEmpty)
        .toList();
  }

  Future<({String id, String name})> saveBrand(String name) => _guard(() async {
    final response = await _client.post('/brands', body: {'name': name.trim()});
    final row = _map(response.data);
    _touch();
    return (
      id: pick(row, const ['id']),
      name: pick(row, const ['name'], name.trim()),
    );
  });

  Future<List<({String id, String name})>> typeComplaints(String typeId) =>
      _guard(() async {
        final response = await _client.get('/service/types/$typeId/complaints');
        return [
          for (final row in _namedMasterRows(response.data))
            if (row.isActive) (id: row.id, name: row.name),
        ];
      });

  Future<List<({String id, String name, bool isActive})>> typeComplaintRecords(
    String typeId,
  ) => _guard(() async {
    final response = await _client.get('/service/types/$typeId/complaints');
    return _namedMasterRows(response.data);
  });

  Future<List<CustomFieldDef>> typeCustomFieldRecords(
    String typeId,
  ) => _guard(() async {
    if (typeId.trim().isEmpty) return const [];
    final response = await _client.get('/service/types/$typeId/custom-fields');
    return [for (final row in _rows(response.data)) customFieldFromJson(row)];
  });

  Future<List<CustomFieldDef>> typeCustomFields(String typeId) async {
    final fields = await typeCustomFieldRecords(typeId);
    return [
      for (final field in fields)
        if (field.isActive) field,
    ];
  }

  Future<CustomFieldDef> createCustomField({
    required String typeId,
    required String label,
    required String fieldType,
    required bool required,
    List<String> options = const [],
  }) => _guard(() async {
    final type = fieldType.trim().isEmpty
        ? 'TEXT'
        : fieldType.trim().toUpperCase();
    final response = await _client.post(
      '/service/types/$typeId/custom-fields',
      body: {
        'label': label.trim(),
        'fieldType': type,
        'required': required,
        'options': type == 'SELECT' ? options : <String>[],
      },
    );
    _touch();
    return customFieldFromJson(_map(response.data));
  });

  Future<CustomFieldDef> updateCustomField({
    required String id,
    String? label,
    String? fieldType,
    bool? required,
    List<String>? options,
    bool? isActive,
  }) => _guard(() async {
    final response = await _client.patch(
      '/service/custom-fields/$id',
      body: {
        if (label != null) 'label': label.trim(),
        if (fieldType != null) 'fieldType': fieldType.trim().toUpperCase(),
        if (required != null) 'required': required,
        if (options != null) 'options': options,
        if (isActive != null) 'isActive': isActive,
      },
    );
    _touch();
    return customFieldFromJson(_map(response.data));
  });

  Future<void> deleteCustomField(String id) => _guard(() async {
    await _client.delete('/service/custom-fields/$id');
    _touch();
  });

  Future<List<String>> typeCollectedItems(String typeId) => _guard(() async {
    final response = await _client.get(
      '/service/types/$typeId/collected-items',
    );
    return [
      for (final row in _namedMasterRows(response.data))
        if (row.isActive) row.name,
    ];
  });

  Future<void> addCollectedItem(String typeId, String name) => _guard(() async {
    await _client.post(
      '/service/types/$typeId/collected-items',
      body: {'name': name},
    );
    _touch();
  });

  /// `POST /service/entries` accepts collected items as `{collectedItemId}` UUIDs
  /// from `GET /service/types/{typeId}/collected-items`.
  Future<List<Map<String, String>>> _entryCollectedItems(
    String? typeId,
    List<String> accessories,
    Map<String, Map<String, String>> collectedByType,
  ) async {
    final names = [
      for (final accessory in accessories)
        if (accessory.trim().isNotEmpty) accessory.trim(),
    ];
    if (names.isEmpty) return const [];
    final type = (typeId ?? '').trim();
    final byName = await _collectedItemIds(type, collectedByType);
    final payload = <Map<String, String>>[];
    final seen = <String>{};
    for (final name in names) {
      var id = _isUuid(name) ? name : (byName[name.toLowerCase()] ?? '');
      if (!_isUuid(id) && type.isNotEmpty) {
        id = await _ensureCollectedItemId(type, name, collectedByType);
      }
      if (!_isUuid(id)) {
        throw ApiException(
          'Collected item "$name" could not be matched to a saved item.',
        );
      }
      if (seen.add(id)) payload.add({'collectedItemId': id});
    }
    return payload;
  }

  Future<Map<String, String>> _collectedItemIds(
    String typeId,
    Map<String, Map<String, String>> collectedByType,
  ) async {
    if (typeId.isEmpty) return <String, String>{};
    final cached = collectedByType[typeId];
    if (cached != null) return cached;
    final byName = <String, String>{};
    try {
      final response = await _client.get(
        '/service/types/$typeId/collected-items',
      );
      for (final row in _namedMasterRows(response.data)) {
        if (row.isActive && _isUuid(row.id)) {
          byName[row.name.trim().toLowerCase()] = row.id;
        }
      }
    } catch (_) {}
    collectedByType[typeId] = byName;
    return byName;
  }

  Future<String> _ensureCollectedItemId(
    String typeId,
    String name,
    Map<String, Map<String, String>> collectedByType,
  ) async {
    try {
      final created = await _client.post(
        '/service/types/$typeId/collected-items',
        body: {'name': name},
      );
      final id = pick(_map(created.data), const ['id']);
      if (_isUuid(id)) {
        collectedByType[typeId]?[name.toLowerCase()] = id;
        return id;
      }
    } catch (_) {}
    collectedByType.remove(typeId);
    final byName = await _collectedItemIds(typeId, collectedByType);
    return byName[name.toLowerCase()] ?? '';
  }

  bool _isUuid(String value) {
    return RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(value.trim());
  }

  Future<Map<String, dynamic>> stickerConfig() => _guard(() async {
    final response = await _client.get('/service/sticker-config');
    return _map(response.data);
  });

  Future<List<WorkItem>> stageItems(DeviceStage stage, {String? branchId}) =>
      _guard(() async {
        final active = await workQueue(bucket: 'ACTIVE', branchId: branchId);
        final matched = active.items
            .where((item) => item.stage == stage)
            .toList();
        if (matched.isNotEmpty) return matched;
        final entries = await listEntries(branchId: branchId);
        final items = <WorkItem>[];
        for (final entry in entries) {
          for (final device in entry.devices) {
            if (device.stage != stage) continue;
            items.add(
              WorkItem(
                deviceId: device.id,
                entryId: entry.id,
                serviceNo: entry.serviceNo,
                customerName: entry.customerName,
                deviceLabel: device.label,
                complaintSummary: '',
                stage: device.stage,
                branchId: entry.branchId,
                branchName: entry.branchName,
                receivedAt: entry.receivedAt,
                expectedReady: entry.estimatedReady,
                dueToday: false,
                overdue: false,
                cantRepair: device.cantRepair,
                isReturn: entry.isReturn,
                nextAction: stageLabel(device.stage),
                technicianName: device.technicianName,
                searchText:
                    '${entry.serviceNo} ${entry.customerName} ${device.label}'
                        .toLowerCase(),
              ),
            );
          }
        }
        return items;
      });

  /// Outstanding service bills for cash collection.
  /// `GET /cash-collect/bills` then `GET /service-billing/bills/{id}`.
  Future<List<BillDetail>> listOutstandingServiceBills({
    String query = '',
    String? branchId,
  }) => _guard(() async {
    final branchesById = {
      for (final branch in await branches()) branch.id: branch.name,
    };
    List<Map<String, dynamic>> rows = [];
    try {
      final response = await _client.get(
        '/cash-collect/bills',
        query: {
          'page': '1',
          'limit': '100',
          if (query.trim().isNotEmpty) 'search': query.trim(),
          if ((branchId ?? '').isNotEmpty) 'branchId': branchId!,
        },
      );
      rows = _pagedRows(response.data, const ['bills']);
    } catch (_) {
      rows = [];
    }
    final dueRows = [
      for (final row in rows)
        if (_isServiceCollectRow(row) &&
            numOf(row['due'] ?? row['dueBalance'] ?? row['outstanding']) >
                0.009)
          row,
    ];
    if (dueRows.isEmpty) {
      final listed = await listBills(query: query, branchId: branchId);
      return [
        for (final bill in listed)
          if (bill.bill.outstanding > 0.009) bill,
      ];
    }
    final bills = <BillDetail>[];
    for (final row in dueRows) {
      final id = pick(row, const ['billId', 'id']);
      BillDetail? detail;
      if (id.isNotEmpty) {
        try {
          detail = await getBill(id);
        } catch (_) {
          detail = null;
        }
      }
      if (detail != null) {
        bills.add(
          BillDetail(
            bill: detail.bill,
            customerName: detail.customerName.isEmpty
                ? pick(row, const ['partyName', 'customerName'])
                : detail.customerName,
            serviceNo: detail.serviceNo,
            branchName: detail.branchName.isNotEmpty
                ? detail.branchName
                : (branchesById[pick(row, const ['branchId'])] ?? ''),
            deviceLabels: detail.deviceLabels,
            customerPhone: detail.customerPhone,
            customerAddress: detail.customerAddress,
          ),
        );
        continue;
      }
      bills.add(
        billDetailFromJson({
          ...row,
          'billNo': pick(row, const ['docNo', 'billNo']),
          'customerName': pick(row, const ['partyName', 'customerName']),
          'dueBalance': row['due'] ?? row['dueBalance'],
          'paidTotal': row['paid'] ?? row['paidTotal'],
          'grandTotal': row['total'] ?? row['grandTotal'],
          'branchName': branchesById[pick(row, const ['branchId'])] ?? '',
        }),
      );
    }
    return bills;
  });

  /// Receipts created from cash collection.
  /// `GET /cash-collect/documents`
  Future<List<CashReceiptSummary>> listCashReceipts({String query = ''}) =>
      _guard(() async {
        final response = await _client.get(
          '/cash-collect/documents',
          query: {
            'page': '1',
            'limit': '50',
            if (query.trim().isNotEmpty) 'search': query.trim(),
          },
        );
        return [
          for (final row in _pagedRows(response.data, const [
            'documents',
            'receipts',
            'vouchers',
          ]))
            if (pick(row, const ['type']).toUpperCase() != 'PAYMENT')
              CashReceiptSummary(
                id: pick(row, const ['id']),
                voucherNo: pick(row, const ['voucherNo', 'number', 'code']),
                voucherDate: dateOf(
                  row['voucherDate'] ?? row['date'] ?? row['createdAt'],
                ),
                party: pick(row, const ['party', 'partyName', 'customerName']),
                amount: numOf(row['amount'] ?? row['total']),
                referenceNo: pick(row, const ['referenceNo']),
                billNo: () {
                  final related = mapList(row['relatedBills']);
                  if (related.isNotEmpty) {
                    return pick(related.first, const [
                      'voucherNo',
                      'billNo',
                      'docNo',
                    ]);
                  }
                  return pick(row, const ['referenceNo']);
                }(),
              ),
        ].where((item) => item.id.isNotEmpty).toList();
      });

  Future<List<BillDetail>> listBills({String query = '', String? branchId}) =>
      _guard(() async {
        final response = await _client.get(
          '/billing/bills',
          query: {
            'page': '1',
            'limit': '100',
            if (query.trim().isNotEmpty) 'search': query.trim(),
            if ((branchId ?? '').isNotEmpty) 'branchId': branchId!,
          },
        );
        final listed = [
          for (final row in _rows(response.data)) billDetailFromJson(row),
        ];
        final hydrated = <BillDetail>[];
        for (final item in listed) {
          if (item.bill.id.isEmpty) {
            hydrated.add(item);
            continue;
          }
          try {
            hydrated.add(await getBill(item.bill.id));
          } catch (_) {
            hydrated.add(item);
          }
        }
        return hydrated;
      });

  Future<BillDetail> getBill(String id) => _guard(() async {
    try {
      final response = await _client.get('/service-billing/bills/$id');
      return billDetailFromJson(_map(response.data));
    } on ApiException {
      final response = await _client.get('/billing/bills/$id');
      return billDetailFromJson(_map(response.data));
    }
  });

  /// Vouchers that settled one service bill.
  /// `GET /cash-collect/bill-settlements?docType=service&id={billId}`
  Future<List<CashPayment>> billSettlements(String billId) => _guard(() async {
    final response = await _client.get(
      '/cash-collect/bill-settlements',
      query: {'docType': 'service', 'id': billId},
    );
    return [
      for (final row in _namedRows(response.data, const [
        'settlements',
        'vouchers',
        'payments',
        'items',
        'rows',
      ]))
        CashPayment(
          id: pick(row, const ['id', 'voucherId']),
          amount: numOf(
            row['amount'] ??
                row['settledAmount'] ??
                row['appliedAmount'] ??
                row['total'],
          ),
          at: dateOf(
            row['date'] ??
                row['voucherDate'] ??
                row['paidAt'] ??
                row['createdAt'] ??
                row['at'],
          ),
          receivedBy: pick(row, const [
            'voucherNo',
            'number',
            'narration',
            'paymentMethodName',
            'method',
            'type',
            'receivedBy',
            'createdByName',
          ], 'Payment'),
        ),
    ];
  });

  /// Collect an advance against a job card before generating a no-credit bill.
  /// `POST /service-billing/entries/{entryId}/advance`
  Future<void> collectEntryAdvance({
    required String entryId,
    required String paymentMethodId,
    required double amount,
  }) => _guard(() async {
    await _client.post(
      '/service-billing/entries/$entryId/advance',
      body: {'paymentMethodId': paymentMethodId, 'amount': amount},
    );
    _touch();
  });

  Future<ServiceBill> collectCash({
    required String billId,
    required double amount,
    required String clientRequestId,
    String method = 'cash',
    String? paymentMethodId,
    String returnExceptionReason = '',
    String referenceNo = '',
    String narration = '',
    String paymentDate = '',
  }) => _guard(() async {
    var branchId = '';
    try {
      branchId = (await getBill(billId)).bill.branchId;
    } catch (_) {}
    final methodId = (paymentMethodId ?? '').trim().isNotEmpty
        ? paymentMethodId!.trim()
        : await _paymentMethodId(method, branchId: branchId);
    final response = await _client.post(
      '/service-billing/bills/$billId/collect',
      body: {
        'paymentMethodId': methodId,
        'amount': amount,
        if (returnExceptionReason.trim().isNotEmpty)
          'returnExceptionReason': returnExceptionReason.trim(),
        if (referenceNo.trim().isNotEmpty) 'referenceNo': referenceNo.trim(),
        if (narration.trim().isNotEmpty) 'narration': narration.trim(),
        if (paymentDate.trim().isNotEmpty) 'paymentDate': paymentDate.trim(),
      },
    );
    _touch();
    return billFromJson(_map(response.data));
  });

  Future<List<Map<String, dynamic>>> _paymentMethodRows({
    String? branchId,
  }) async {
    final wanted = (branchId ?? '').trim();
    late final List<Map<String, dynamic>> rows;
    if (wanted.isEmpty) {
      rows = _rows((await _client.get('/payment-methods')).data);
    } else {
      try {
        rows = _rows(
          (await _client.get(
            '/payment-methods',
            query: {'branchId': wanted},
          )).data,
        );
      } catch (_) {
        rows = _rows((await _client.get('/payment-methods')).data);
      }
    }
    return [
      for (final row in rows)
        if (row['isActive'] != false &&
            row['active'] != false &&
            _paymentMethodOnBranch(row, wanted))
          row,
    ];
  }

  bool _paymentMethodOnBranch(Map<String, dynamic> row, String branchId) {
    if (branchId.isEmpty) return true;
    final methodBranch = _paymentMethodBranchId(row);
    return methodBranch.isEmpty || methodBranch == branchId;
  }

  String _paymentMethodBranchId(Map<String, dynamic> row) {
    final raw = row['branchId'] ?? row['branch_id'];
    if (raw is Map) {
      final id = pick(asMap(raw), const ['id']);
      if (id.isNotEmpty) return id;
    } else {
      final text = '${raw ?? ''}'.trim();
      if (text.isNotEmpty && text != 'null') return text;
    }
    return pick(asMap(row['branch']), const ['id']);
  }

  Future<String> _paymentMethodId(String method, {String? branchId}) async {
    final rows = await _paymentMethodRows(branchId: branchId);
    final wanted = method.toLowerCase();
    Map<String, dynamic>? match;
    for (final row in rows) {
      final name = pick(row, const ['name', 'code', 'type']).toLowerCase();
      if (name.contains(wanted)) {
        match = row;
        break;
      }
    }
    match ??= rows.isEmpty ? null : rows.first;
    if (match == null)
      throw ApiException('No active payment method is available.');
    final id = pick(match, const ['id']);
    if (id.isEmpty)
      throw ApiException('No active payment method is available.');
    return id;
  }

  Future<ServiceReturn> getReturn(ServiceReturn summary) => _guard(() async {
    if (summary.deviceLabel.isNotEmpty ||
        summary.originalServiceNo.trim().isEmpty)
      return summary;
    try {
      final response = await _client.get(
        '/service/entries/by-service-no/${Uri.encodeComponent(summary.originalServiceNo.trim())}',
      );
      final label = _returnDeviceLabel(response.data);
      if (label.isEmpty) return summary;
      return summary.withDeviceLabel(label);
    } catch (_) {
      return summary;
    }
  });

  String _returnDeviceLabel(dynamic data) {
    final root = asMap(data);
    final direct = pick(root, const [
      'primaryDeviceLabel',
      'deviceLabel',
      'label',
      'modelName',
    ]);
    if (direct.isNotEmpty) return direct;
    final labels = <String>[];
    void collect(Map<String, dynamic> map) {
      for (final item in mapList(map['items'] ?? map['devices'])) {
        final label = pick(item, const [
          'deviceLabel',
          'label',
          'modelName',
        ], pick(asMap(item['deviceModel']), const ['name']));
        if (label.isNotEmpty) labels.add(label);
      }
    }

    collect(root);
    for (final key in [
      'previous',
      'original',
      'entry',
      'service',
      'originalEntry',
    ]) {
      collect(asMap(root[key]));
    }
    return labels.join(', ');
  }

  Future<List<ServiceReturn>> listReturns({String? branchId}) => _guard(
    () async {
      final response = await _client.get(
        '/service/entries',
        query: {
          'returnOnly': 'true',
          'page': '1',
          'limit': '100',
          if (branchId != null && branchId.isNotEmpty) 'branchId': branchId,
        },
      );
      return [
        for (final row in _rows(response.data))
          returnFromJson({
            ...row,
            'originalEntryId': row['originalEntryId'] ?? row['returnOfEntryId'],
            'originalServiceNo':
                row['originalServiceNo'] ?? row['returnOfServiceNo'],
          }),
      ];
    },
  );

  Future<List<ReturnEligibility>> eligibleReturns() => _guard(() async {
    final response = await _client.get(
      '/service/entries',
      query: {'lifecycle': 'COMPLETED', 'page': '1', 'limit': '100'},
    );
    final eligible = <ReturnEligibility>[];
    for (final row in _rows(response.data)) {
      final summary = entrySummaryFromJson(row);
      if (summary.isReturn) continue;
      final bill = pick(row, const ['billNo']);
      final paid = numOf(
        row['paidTotal'] ?? row['paidAmount'] ?? row['grandTotal'],
      );
      final embedded = [
        for (final device in summary.devices)
          if (device.stage == DeviceStage.completed ||
              device.stage == DeviceStage.collectBill)
            device,
      ];
      if (embedded.isNotEmpty) {
        for (final device in embedded) {
          eligible.add(
            ReturnEligibility(
              deviceId: device.id,
              entryId: summary.id,
              serviceNo: summary.serviceNo,
              customerName: summary.customerName,
              deviceLabel: device.label,
              billNo: bill.isEmpty ? null : bill,
              paidAmount: paid,
              completedAt: summary.receivedAt,
            ),
          );
        }
        continue;
      }
      final stages = mapList(row['deviceStages']);
      final delivered = [
        for (final stage in stages)
          if (_deliveredStage(stage['stage'] ?? stage['name'])) stage,
      ];
      if (delivered.isEmpty) continue;
      for (final stage in delivered) {
        eligible.add(
          ReturnEligibility(
            deviceId: '',
            entryId: summary.id,
            serviceNo: summary.serviceNo,
            customerName: summary.customerName,
            deviceLabel: pick(stage, const [
              'deviceLabel',
              'label',
            ], pick(row, const ['primaryDeviceLabel'], 'Device')),
            billNo: bill.isEmpty ? null : bill,
            paidAmount: paid,
            completedAt: summary.receivedAt,
          ),
        );
      }
    }
    return eligible;
  });

  bool _deliveredStage(dynamic value) {
    final stage = stageFrom(value);
    return stage == DeviceStage.completed || stage == DeviceStage.collectBill;
  }

  /// The completed-entry list does not include item ids. Load the entry and
  /// attach the delivered device so the return can be saved.
  Future<ReturnEligibility> resolveReturnEligibility(ReturnEligibility item) =>
      _guard(() async {
        if (item.deviceId.isNotEmpty || item.entryId.isEmpty) return item;
        final detail = await getEntry(item.entryId);
        DeviceContext? chosen;
        for (final device in detail.devices) {
          final delivered =
              device.device.stage == DeviceStage.completed ||
              device.device.stage == DeviceStage.collectBill;
          final labelMatches =
              item.deviceLabel.isEmpty || device.label == item.deviceLabel;
          if (delivered && labelMatches) {
            chosen = device;
            break;
          }
        }
        chosen ??= detail.devices.isEmpty ? null : detail.devices.first;
        if (chosen == null || chosen.device.id.isEmpty) return item;
        return ReturnEligibility(
          deviceId: chosen.device.id,
          entryId: item.entryId,
          serviceNo: item.serviceNo,
          customerName: item.customerName,
          deviceLabel: item.deviceLabel.isNotEmpty
              ? item.deviceLabel
              : chosen.label,
          billNo: item.billNo,
          paidAmount: item.paidAmount,
          completedAt: item.completedAt,
        );
      });

  /// Customer, original bill, and delivered device for the return form.
  /// `GET /service/entries/{id}`, `GET /customers/{id}`,
  /// `GET /service-billing/entries/{id}/bills`.
  Future<ReturnFormFacts> returnFormFacts(
    ReturnEligibility item,
  ) => _guard(() async {
    if (item.entryId.isEmpty) return ReturnFormFacts.fallback(item);
    final entry = _map(
      (await _client.get('/service/entries/${item.entryId}')).data,
    );
    final entryCustomer = asMap(entry['customer']);
    final customerId = pick(entryCustomer, const [
      'id',
    ], pick(entry, const ['customerId']));
    var customer = entryCustomer;
    if (customerId.isNotEmpty) {
      try {
        final loaded = _map((await _client.get('/customers/$customerId')).data);
        if (loaded.isNotEmpty) customer = loaded;
      } catch (_) {}
    }
    final bills = <Map<String, dynamic>>[];
    try {
      final response = await _client.get(
        '/service-billing/entries/${item.entryId}/bills',
      );
      bills.addAll(_namedRows(response.data, const ['bills', 'items', 'rows']));
    } catch (_) {}
    final device = _returnDevice(entry, item);
    final deviceId = pick(device, const ['id', 'itemId'], item.deviceId);
    final bill = _returnBill(bills, deviceId);
    final lines = mapList(bill['lines']).where((line) {
      final lineItem = pick(line, const ['itemId']);
      return deviceId.isEmpty || lineItem.isEmpty || lineItem == deviceId;
    }).toList();
    var serviceAmount = 0.0;
    final billed = <({String label, double amount})>[];
    final warrantyClaimIds = <String>{};
    final warrantyClaimText = <String>{};
    for (final line in lines) {
      final kind = pick(line, const ['kind', 'type']).toUpperCase();
      final amount = numOf(
        line['lineTotal'] ?? line['total'] ?? line['amount'],
      );
      final label = pick(line, const ['description', 'label', 'name']);
      if (boolOf(line['isWarrantyClaim'])) {
        final source = pick(line, const ['sourceId']);
        if (source.isNotEmpty) warrantyClaimIds.add(source);
        if (label.isNotEmpty) warrantyClaimText.add(label.toLowerCase());
      }
      if (kind == 'CHARGE' ||
          kind.contains('LABOUR') ||
          kind.contains('LABOR') ||
          kind.contains('SERVICE')) {
        serviceAmount += amount;
      }
      if (label.isEmpty || amount == 0) continue;
      billed.add((label: label, amount: amount));
    }
    final name = pick(customer, const [
      'fullName',
      'name',
    ], pick(entryCustomer, const ['name'], item.customerName));
    final code = pick(customer, const ['customerId', 'customerCode', 'code']);
    final phone = pick(customer, const [
      'mobileNumber',
      'mobile',
      'phone',
    ], pick(entryCustomer, const ['mobileNumber', 'mobile', 'phone']));
    final billNo = pick(bill, const ['billNo', 'number']);
    return ReturnFormFacts(
      eligibility: ReturnEligibility(
        deviceId: deviceId,
        entryId: item.entryId,
        serviceNo: pick(entry, const ['entryNo', 'serviceNo'], item.serviceNo),
        customerName: name.isEmpty ? item.customerName : name,
        deviceLabel: pick(device, const [
          'deviceLabel',
          'deviceModelName',
        ], item.deviceLabel),
        billNo: billNo.isEmpty ? item.billNo : billNo,
        paidAmount: serviceAmount,
        completedAt: _calendarDate(entry['entryDate']) ?? item.completedAt,
      ),
      customerCode: _looksLikeId(code) ? '' : code,
      customerPhone: phone,
      customerEmail: pick(customer, const ['email']),
      customerAddress: pick(customer, const [
        'address',
      ], pick(entryCustomer, const ['address'])),
      branchName: pick(asMap(entry['branch']), const ['name']),
      billStatus: pick(bill, const ['status']),
      billTotal: numOf(bill['grandTotal'] ?? bill['total']),
      billPaid: numOf(bill['paidTotal'] ?? bill['paidAmount']),
      billDue: numOf(bill['dueBalance'] ?? bill['outstanding']),
      itemNo: pick(device, const ['serviceNo', 'itemNo']),
      serviceTypeId: pick(asMap(device['serviceType']), const [
        'id',
      ], pick(device, const ['serviceTypeId', 'typeId'])),
      serviceTypeName: pick(asMap(device['serviceType']), const ['name']),
      technicianName: _assignedName(device),
      complaints: [
        for (final row in mapList(device['complaints']))
          if (pick(row, const ['text', 'title', 'name']).isNotEmpty)
            ReturnIssue(
              id: pick(row, const ['id']).isEmpty
                  ? pick(row, const ['text', 'title', 'name'])
                  : pick(row, const ['id']),
              complaintId: pick(row, const ['complaintId']),
              text: pick(row, const ['text', 'title', 'name']),
              resolved: boolOf(row['resolved']),
              defaultWarranty:
                  warrantyClaimIds.contains(pick(row, const ['id'])) ||
                      warrantyClaimText.contains(
                        pick(row, const [
                          'text',
                          'title',
                          'name',
                        ]).toLowerCase(),
                      )
                  ? 'COVERED'
                  : 'NOT_COVERED',
            ),
      ],
      collectedItems: [
        for (final row in mapList(
          device['collectedItems'] ?? device['accessories'],
        ))
          if (pick(row, const ['name', 'label']).isNotEmpty)
            boolOf(row['returned'])
                ? '${pick(row, const ['name', 'label'])} · returned'
                : pick(row, const ['name', 'label']),
      ],
      billedLines: billed,
    );
  });

  Map<String, dynamic> _returnDevice(
    Map<String, dynamic> entry,
    ReturnEligibility item,
  ) {
    final items = mapList(entry['items'] ?? entry['devices']);
    if (item.deviceId.isNotEmpty) {
      for (final device in items) {
        if (pick(device, const ['id', 'itemId']) == item.deviceId)
          return device;
      }
    }
    for (final device in items) {
      final label = pick(device, const ['deviceLabel', 'deviceModelName']);
      final delivered = _deliveredStage(
        device['status'] ??
            asMap(device['currentStage'])['type'] ??
            asMap(device['currentStage'])['name'],
      );
      if (delivered && (item.deviceLabel.isEmpty || label == item.deviceLabel))
        return device;
    }
    return items.isEmpty ? <String, dynamic>{} : items.first;
  }

  Map<String, dynamic> _returnBill(
    List<Map<String, dynamic>> bills,
    String deviceId,
  ) {
    if (bills.isEmpty) return <String, dynamic>{};
    if (deviceId.isEmpty) return bills.first;
    for (final bill in bills) {
      for (final line in mapList(bill['lines'])) {
        if (pick(line, const ['itemId']) == deviceId) return bill;
      }
    }
    return bills.first;
  }

  String _assignedName(Map<String, dynamic> device) {
    final direct = pick(device, const ['technicianName']);
    if (direct.isNotEmpty) return direct;
    final assigned = mapList(
      device['assignedTechnicians'] ?? device['technicians'],
    );
    if (assigned.isEmpty) return '';
    return pick(assigned.first, const ['name', 'fullName']);
  }

  DateTime? _calendarDate(dynamic value) {
    final text = '${value ?? ''}'.trim();
    if (text.length == 10 && text[4] == '-' && text[7] == '-') {
      final year = int.tryParse(text.substring(0, 4));
      final month = int.tryParse(text.substring(5, 7));
      final day = int.tryParse(text.substring(8, 10));
      if (year != null &&
          month != null &&
          day != null &&
          month >= 1 &&
          month <= 12 &&
          day >= 1 &&
          day <= 31) {
        return DateTime(year, month, day);
      }
    }
    return dateOrNull(value);
  }

  bool _looksLikeId(String value) {
    final text = value.trim();
    return text.length >= 14 && text[8] == '-' && text[13] == '-';
  }

  Future<ServiceReturn> createReturn(ReturnDraft draft) => _guard(() async {
    final response = await _client.post(
      '/service/returns',
      body: {
        'originalItemId': draft.deviceId,
        if (draft.reason.trim().isNotEmpty) 'reason': draft.reason.trim(),
        'complaints': draft.complaintDrafts.isNotEmpty
            ? [
                for (final complaint in draft.complaintDrafts)
                  {
                    'text': complaint.text,
                    if (complaint.originalComplaintId.isNotEmpty)
                      'originalComplaintId': complaint.originalComplaintId,
                    if (complaint.complaintId.isNotEmpty)
                      'complaintId': complaint.complaintId,
                    'warrantyStatus': complaint.warrantyStatus,
                  },
              ]
            : [
                for (final complaint in draft.complaints)
                  {
                    'text': complaint,
                    'warrantyStatus': draft.underWarranty
                        ? 'IN_WARRANTY'
                        : 'OUT_OF_WARRANTY',
                  },
              ],
        if (draft.refund != null && draft.refund! > 0)
          'refund': {'serviceAmount': draft.refund},
      },
    );
    _touch();
    return returnFromJson(_map(response.data));
  });

  Future<List<CatalogProduct>> searchProducts(
    String query,
    String branchId,
    ProductKind kind,
  ) => _guard(() async {
    var resolvedBranch = branchId.trim();
    if (kind == ProductKind.spare && resolvedBranch.isEmpty) {
      final branches = _rows((await _client.get('/branches')).data);
      if (branches.isNotEmpty)
        resolvedBranch = pick(branches.first, const ['id']);
      if (resolvedBranch.isEmpty) return const [];
    }
    final path = kind == ProductKind.consumable
        ? '/service/consumable-products'
        : '/service/spare-products';
    final response = await _client.get(
      path,
      query: {
        'page': '1',
        'limit': '100',
        if (kind == ProductKind.spare) 'branchId': resolvedBranch,
        if (query.trim().isNotEmpty) 'search': query.trim(),
      },
    );
    final rows = _rows(response.data);
    final catalog = rows.isNotEmpty
        ? rows
        : _namedRows(response.data, const [
            'products',
            'catalog',
            'consumables',
          ]);
    return [for (final row in catalog) productFromJson(row)];
  });

  Future<Map<String, AppUser>> _userLookup() async {
    final people = <String, AppUser>{};
    for (final path in const [
      '/users/lookup',
      '/users/technicians',
      '/users',
    ]) {
      try {
        final response = await _client.get(path);
        for (final row in _rows(response.data)) {
          final user = userFromJson(row);
          if (user.id.isEmpty) continue;
          people[user.id] = user;
        }
        if (people.isNotEmpty) return people;
      } catch (_) {}
    }
    return people;
  }

  List<String> _technicianIds(dynamic data) {
    final map = _map(data);
    final raw = map['technicianIds'] ?? map['ids'] ?? map['technicians'];
    if (raw is List) {
      return [
        for (final item in raw)
          if (item is Map)
            pick(asMap(item), const ['id', 'userId', 'technicianId'])
          else
            '$item'.trim(),
      ].where((id) => id.isNotEmpty && id != 'null').toList();
    }
    return [
      for (final row in _rows(data)) pick(row, const ['id', 'userId']),
    ].where((id) => id.isNotEmpty).toList();
  }

  Future<List<AppUser>> technicians() => _guard(() async {
    final types = _rows((await _client.get('/service/types')).data);
    final lookup = await _userLookup();
    final people = <String, AppUser>{};
    for (final type in types) {
      final id = pick(type, const ['id']);
      if (id.isEmpty) continue;
      try {
        final data = (await _client.get('/service/types/$id/technicians')).data;
        final rows = _rows(data);
        if (rows.isNotEmpty) {
          for (final row in rows) {
            final user = userFromJson(row);
            if (user.id.isEmpty) continue;
            final previous = people[user.id];
            people[user.id] = AppUser(
              id: user.id,
              name: user.name,
              email: user.email,
              role: user.role,
              branchIds: {...?previous?.branchIds, ...user.branchIds}.toList(),
              permissions: user.permissions,
              joinedAt: user.joinedAt,
              phone: user.phone,
              employeeCode: user.employeeCode,
              designation: user.designation,
              serviceTypeIds: {
                ...?previous?.serviceTypeIds,
                id,
                ...user.serviceTypeIds,
              }.toList(),
            );
          }
          continue;
        }
        for (final techId in _technicianIds(data)) {
          final user = lookup[techId];
          final previous = people[techId];
          people[techId] = AppUser(
            id: techId,
            name: user?.name ?? previous?.name ?? 'Technician',
            email: user?.email ?? previous?.email ?? '',
            role: user?.role ?? previous?.role ?? 'Technician',
            branchIds: {...?previous?.branchIds, ...?user?.branchIds}.toList(),
            permissions: user?.permissions ?? previous?.permissions ?? const [],
            joinedAt: user?.joinedAt ?? previous?.joinedAt ?? DateTime.now(),
            phone: user?.phone ?? previous?.phone,
            employeeCode: user?.employeeCode ?? previous?.employeeCode,
            designation: user?.designation ?? previous?.designation,
            serviceTypeIds: {
              ...?previous?.serviceTypeIds,
              id,
              ...?user?.serviceTypeIds,
            }.toList(),
          );
        }
      } catch (_) {}
    }
    return people.values.toList();
  });

  Future<List<AppUser>> eligibleTechnicians(
    String deviceId, {
    String entryId = '',
    String serviceNo = '',
  }) => _guard(() async {
    final resolvedEntry = await _entryIdForDevice(
      deviceId,
      entryId: entryId,
      serviceNo: serviceNo,
    );
    if (resolvedEntry.isEmpty) return const [];
    final response = await _client.get(
      '/service/entries/$resolvedEntry/eligible-technicians',
    );
    final data = response.data;
    final people = <String, AppUser>{};
    void addRows(dynamic rows) {
      for (final row in _rows(rows)) {
        final user = userFromJson(row);
        if (user.id.isEmpty) continue;
        people[user.id] = user;
      }
    }

    if (data is List) {
      addRows(data);
    } else {
      final map = _map(data);
      addRows(
        map['technicians'] ?? map['users'] ?? map['items'] ?? map['rows'],
      );
      map.forEach((key, value) {
        if (value is List) {
          addRows(value);
        } else if (value is Map &&
            (value['id'] != null ||
                value['name'] != null ||
                value['userId'] != null)) {
          final user = userFromJson(asMap(value));
          if (user.id.isNotEmpty) people[user.id] = user;
        }
      });
    }
    return people.values.toList();
  });

  Future<String> _entryIdForDevice(
    String deviceId, {
    String entryId = '',
    String serviceNo = '',
  }) async {
    if (entryId.trim().isNotEmpty) return entryId.trim();
    final device = deviceId.trim();
    if (device.isNotEmpty) {
      try {
        final work = _map(
          (await _client.get('/service/items/$device/work')).data,
        );
        final fromWork = pick(
          work,
          const ['entryId'],
          pick(asMap(work['entry']), const [
            'id',
          ], pick(asMap(work['item']), const ['entryId'])),
        );
        if (fromWork.isNotEmpty) return fromWork;
      } catch (_) {}
    }
    if (serviceNo.trim().isNotEmpty) {
      try {
        final detail = await entryByServiceNo(serviceNo.trim());
        if (detail.entry.id.isNotEmpty) return detail.entry.id;
      } catch (_) {}
      try {
        final needle = serviceNo.trim().toLowerCase();
        for (final entry in await listEntries(query: serviceNo.trim())) {
          if (entry.serviceNo.toLowerCase() == needle) return entry.id;
        }
      } catch (_) {}
    }
    if (device.isEmpty) return '';
    for (final summary in await listEntries()) {
      try {
        final detail = await getEntry(summary.id);
        if (detail.devices.any((item) => item.device.id == device))
          return summary.id;
      } catch (_) {}
    }
    return '';
  }

  Future<List<SpareRequest>> spareRequests({
    String? status,
    String? branchId,
  }) => _guard(() async {
    final response = await _client.get(
      '/service/spare-requests',
      query: {
        if ((status ?? '').trim().isNotEmpty) 'status': status!.trim(),
        if ((branchId ?? '').trim().isNotEmpty) 'branchId': branchId!.trim(),
      },
    );
    return [for (final row in _rows(response.data)) spareRequestFromJson(row)];
  });

  Future<List<ComplaintRequest>> complaintRequests({
    String? status,
    String? branchId,
  }) => _guard(() async {
    final response = await _client.get(
      '/service/complaint-requests',
      query: {
        if ((status ?? '').trim().isNotEmpty) 'status': status!.trim(),
        if ((branchId ?? '').trim().isNotEmpty) 'branchId': branchId!.trim(),
      },
    );
    return [
      for (final row in _rows(response.data)) complaintRequestFromJson(row),
    ];
  });

  Future<List<PurchaseRequest>> purchaseRequests() => _guard(() async {
    final rows = await _safeRows('/service/spare-requests');
    return [
      for (final row in rows)
        if (pick(row, const [
          'purchaseRequestId',
          'purchaseVoucherId',
        ]).isNotEmpty)
          purchaseFromJson(row),
    ];
  });

  Future<List<DeviceModel>> models({
    String serviceTypeId = '',
    String brandId = '',
    String search = '',
    bool includeInactive = false,
  }) => _guard(() async {
    final models = <DeviceModel>[];
    var loaded = 0;
    for (var page = 1; page <= 20; page++) {
      final response = await _client.get(
        '/service/device-models',
        query: {
          'page': '$page',
          'limit': '100',
          if (serviceTypeId.trim().isNotEmpty)
            'serviceTypeId': serviceTypeId.trim(),
          if (brandId.trim().isNotEmpty) 'brandId': brandId.trim(),
          if (search.trim().isNotEmpty) 'search': search.trim(),
        },
      );
      final rows = _rows(response.data);
      loaded += rows.length;
      models.addAll([
        for (final row in rows)
          if (includeInactive || row['isActive'] != false) modelFromJson(row),
      ]);
      final total = response.total > 0
          ? response.total
          : response.data is Map
          ? intOf((response.data as Map)['total'])
          : 0;
      if (rows.isEmpty) break;
      if (total > 0 && loaded >= total) break;
      if (total == 0 && rows.length < 100) break;
    }
    return [
      for (final model in models)
        if (model.id.isNotEmpty && model.name.isNotEmpty) model,
    ];
  });

  Future<String> _brandIdForName(String brand) async {
    final name = brand.trim();
    if (name.isEmpty) return '';
    String match(List<({String id, String name})> rows) {
      for (final row in rows) {
        if (row.name.toLowerCase() == name.toLowerCase()) return row.id;
      }
      return '';
    }

    final searched = match(await _loadBrandRecords(search: name));
    if (searched.isNotEmpty) return searched;
    return match(await _loadBrandRecords());
  }

  Future<DeviceModel> saveModel({
    String? id,
    required String name,
    required String serviceTypeId,
    String brand = '',
    String brandId = '',
    bool? isActive,
  }) => _guard(() async {
    var resolvedBrandId = brandId.trim();
    if (id == null) {
      if (resolvedBrandId.isEmpty && brand.trim().isNotEmpty) {
        resolvedBrandId = await _brandIdForName(brand);
      }
      if (resolvedBrandId.isEmpty) {
        throw ApiException('Choose a valid brand before saving the model.');
      }
    }
    final body = {
      if (name.trim().isNotEmpty) 'name': name.trim(),
      if (serviceTypeId.trim().isNotEmpty)
        'serviceTypeId': serviceTypeId.trim(),
      if (id == null) 'brandId': resolvedBrandId,
      if (id != null) 'isActive': ?isActive,
    };
    final response = id == null
        ? await _client.post('/service/device-models', body: body)
        : await _client.patch('/service/device-models/$id', body: body);
    _touch();
    return modelFromJson(_map(response.data));
  });

  Future<void> deleteModel(String id) => _guard(() async {
    await _client.delete('/service/device-models/$id');
    _touch();
  });

  Future<List<ServiceType>> serviceTypes() => _guard(() async {
    final response = await _client.get('/service/types');
    final types = <ServiceType>[];
    for (final row in _rows(response.data)) {
      final type = serviceTypeFromJson(row);
      if (type.id.isEmpty) continue;
      types.add(await _hydrateType(type));
    }
    return types;
  });

  Future<ServiceType> _hydrateType(ServiceType type) async {
    Future<List<String>> names(String path) async {
      try {
        return [
          for (final row in _namedMasterRows((await _client.get(path)).data))
            if (row.isActive) row.name,
        ];
      } catch (_) {
        return [];
      }
    }

    final complaints = type.complaintTemplates.isEmpty
        ? await names('/service/types/${type.id}/complaints')
        : type.complaintTemplates;
    final accessories = type.accessoryTemplates.isEmpty
        ? await names('/service/types/${type.id}/collected-items')
        : type.accessoryTemplates;
    final qc = type.qcTemplates.isEmpty
        ? await names('/service/types/${type.id}/qc-criteria')
        : type.qcTemplates;
    var fields = type.customFields;
    try {
      fields = await typeCustomFields(type.id);
    } catch (_) {}
    return ServiceType(
      id: type.id,
      name: type.name,
      complaintTemplates: complaints,
      accessoryTemplates: accessories,
      qcTemplates: qc,
      customFields: fields,
    );
  }

  Future<ServiceType> saveServiceType({
    String? id,
    required String name,
    required List<String> complaints,
    required List<String> accessories,
    required List<String> qc,
    required List<CustomFieldDef> fields,
  }) => _guard(() async {
    final response = id == null
        ? await _client.post('/service/types', body: {'name': name})
        : await _client.patch('/service/types/$id', body: {'name': name});
    final saved = serviceTypeFromJson(
      _map(response.data).isEmpty
          ? {'id': id, 'name': name}
          : _map(response.data),
    );
    final typeId = saved.id.isEmpty ? id! : saved.id;
    await _syncNamed(
      '/service/types/$typeId/complaints',
      '/service/complaints',
      complaints,
    );
    await _syncNamed(
      '/service/types/$typeId/collected-items',
      '/service/collected-items',
      accessories,
    );
    await _syncNamed(
      '/service/types/$typeId/qc-criteria',
      '/service/qc-criteria',
      qc,
      createBody: (name) => {'label': name, 'isGate': true},
    );
    await _syncFields(typeId, fields);
    _touch();
    return _hydrateType(ServiceType(id: typeId, name: name));
  });

  Future<void> _syncNamed(
    String listPath,
    String itemPath,
    List<String> wanted, {
    Map<String, dynamic> Function(String name)? createBody,
  }) async {
    final existing = _namedMasterRows((await _client.get(listPath)).data);
    for (final name in wanted) {
      if (name.trim().isEmpty) continue;
      final match = existing
          .cast<({String id, String name, bool isActive})?>()
          .firstWhere(
            (row) => row != null && row.name == name,
            orElse: () => null,
          );
      if (match == null) {
        await _client.post(
          listPath,
          body: createBody == null ? {'name': name} : createBody(name),
        );
        continue;
      }
      if (!match.isActive && match.id.isNotEmpty) {
        await _client.patch('$itemPath/${match.id}', body: {'isActive': true});
      }
    }
    final current = _namedMasterRows((await _client.get(listPath)).data);
    for (final row in current) {
      if (row.id.isNotEmpty && row.isActive && !wanted.contains(row.name)) {
        await _client.patch('$itemPath/${row.id}', body: {'isActive': false});
      }
    }
  }

  Future<void> _syncFields(String typeId, List<CustomFieldDef> fields) async {
    final listPath = '/service/types/$typeId/custom-fields';
    final existing = _rows((await _client.get(listPath)).data);
    for (final field in fields) {
      final type = field.fieldType.trim().isEmpty
          ? 'TEXT'
          : field.fieldType.trim().toUpperCase();
      final body = {
        'label': field.label,
        'fieldType': type,
        'required': field.required,
        'options': type == 'SELECT' ? field.options : <String>[],
      };
      final existingId = field.id.isNotEmpty
          ? field.id
          : pick(
              existing.cast<Map<String, dynamic>?>().firstWhere(
                    (row) =>
                        row != null &&
                        pick(row, const ['label', 'name']) == field.label,
                    orElse: () => null,
                  ) ??
                  const {},
              const ['id'],
            );
      if (existingId.isEmpty) {
        await _client.post(listPath, body: body);
      } else {
        await _client.patch('/service/custom-fields/$existingId', body: body);
      }
    }
    final wantedLabels = fields.map((field) => field.label).toSet();
    final wantedIds = fields
        .map((field) => field.id)
        .where((id) => id.isNotEmpty)
        .toSet();
    for (final row in existing) {
      final id = pick(row, const ['id']);
      final label = pick(row, const ['label', 'name']);
      if (id.isNotEmpty &&
          !wantedIds.contains(id) &&
          !wantedLabels.contains(label)) {
        await _client.delete('/service/custom-fields/$id');
      }
    }
  }

  Future<void> deleteServiceType(String id) => _guard(() async {
    await _client.delete('/service/types/$id');
    _touch();
  });

  Future<String> _configBranchId([String? branchId]) async {
    final given = (branchId ?? '').trim();
    if (given.isNotEmpty) return given;
    final rows = await branches();
    return rows.isEmpty ? '' : rows.first.id;
  }

  Future<List<ServicePrice>> prices({String? branchId}) => _guard(() async {
    final scoped = (branchId ?? '').trim();
    final response = await _client.get(
      '/service/prices/overview',
      query: {if (scoped.isNotEmpty) 'branchId': scoped},
    );
    return pricesFromOverview(response.data);
  });

  Future<List<ServicePrice>> pricesForModel(
    String modelId, {
    String? branchId,
  }) => _guard(() async {
    final scoped = (branchId ?? '').trim();
    final response = await _client.get(
      '/service/prices',
      query: {'modelId': modelId, if (scoped.isNotEmpty) 'branchId': scoped},
    );
    final data = _map(response.data);
    final rows = _rows(data['rows'] ?? response.data);
    return [
      for (final row in rows)
        priceFromJson({
          ...row,
          'modelId': pick(data, const ['modelId'], modelId),
          if (scoped.isNotEmpty) 'branchId': scoped,
        }),
    ];
  });

  Future<ServicePrice> savePrice({
    String? id,
    required String modelId,
    required double labour,
    String complaintId = '',
    double? spareAmount,
    String? branchId,
  }) => _guard(() async {
    final scoped = (branchId ?? '').trim();
    var complaint = complaintId.trim();
    if (complaint.isEmpty) {
      final rows = await pricesForModel(modelId, branchId: scoped);
      if (rows.isEmpty) {
        throw ApiException('This model has no complaints to price yet.');
      }
      ServicePrice? saved;
      for (final row in rows) {
        if (row.complaintId.isEmpty) continue;
        saved = await savePrice(
          id: row.id,
          modelId: modelId,
          labour: labour,
          complaintId: row.complaintId,
          spareAmount: spareAmount ?? row.spare,
          branchId: scoped,
        );
      }
      return saved ??
          ServicePrice(id: id ?? modelId, modelId: modelId, labour: labour);
    }
    final response = await _client.put(
      '/service/prices',
      body: {
        'modelId': modelId,
        'complaintId': complaint,
        if (scoped.isNotEmpty) 'branchId': scoped,
        'serviceAmount': labour,
        if (spareAmount != null) 'spareAmount': spareAmount,
      },
    );
    _touch();
    final data = _map(response.data);
    if (data.isEmpty) {
      return ServicePrice(
        id: id ?? complaint,
        modelId: modelId,
        labour: labour,
        complaintId: complaint,
        spare: spareAmount ?? 0,
        branchId: scoped,
      );
    }
    return priceFromJson({...data, 'modelId': modelId});
  });

  Future<void> deletePrice(String id) => _guard(() async {
    await _client.delete('/service/prices/$id');
    _touch();
  });

  Future<List<StorageRack>> racks({String? branchId}) => _guard(() async {
    final ids = <String>[];
    if ((branchId ?? '').trim().isNotEmpty) {
      ids.add(branchId!.trim());
    } else {
      ids.addAll([
        for (final branch in await branches())
          if (branch.id.isNotEmpty) branch.id,
      ]);
    }
    final racks = <StorageRack>[];
    for (final id in ids) {
      final response = await _client.get(
        '/service/racks',
        query: {'branchId': id},
      );
      racks.addAll([for (final row in _rows(response.data)) rackFromJson(row)]);
    }
    return racks;
  });

  /// Racks allocated to job cards, from `GET /service/entries/{id}` item rows.
  /// `GET /service/racks` is the branch rack catalog and is not used here.
  Future<List<StoredRackAllocation>> storedRackAllocations({
    String? branchId,
    String query = '',
    String entryId = '',
  }) => _guard(() async {
    final scopedEntryId = entryId.trim();
    if (scopedEntryId.isNotEmpty) {
      return _allocationsFromEntry(await getEntry(scopedEntryId));
    }
    final entries = await listEntries(query: query, branchId: branchId);
    final stored = <StoredRackAllocation>[];
    for (final summary in entries) {
      if (summary.id.isEmpty) continue;
      try {
        final detail = await getEntry(summary.id);
        stored.addAll(_allocationsFromEntry(detail));
      } on SessionExpiredException {
        rethrow;
      } catch (_) {}
    }
    return stored;
  });

  List<StoredRackAllocation> _allocationsFromEntry(EntryDetail detail) {
    final serviceNo = detail.entry.serviceNo;
    final branchId = detail.entry.branchId.isNotEmpty
        ? detail.entry.branchId
        : detail.branch.id;
    final branchName = detail.branch.name;
    final customerName = detail.customer.name;
    return [
      for (final item in detail.devices)
        if ((item.device.rackId ?? '').trim().isNotEmpty ||
            (item.rackName ?? '').trim().isNotEmpty)
          StoredRackAllocation(
            entryId: detail.entry.id,
            deviceId: item.device.id,
            serviceNo: serviceNo,
            deviceLabel: item.label,
            customerName: customerName,
            branchId: branchId,
            branchName: branchName,
            rackId: (item.device.rackId ?? '').trim(),
            rackName: (item.rackName ?? item.jobSummary?.rackName ?? '').trim(),
            shelf: (item.device.shelf ?? '').trim(),
          ),
    ];
  }

  Future<StorageRack> saveRack({
    String? id,
    required String branchId,
    required String name,
    required List<String> shelves,
    int? capacity,
  }) => _guard(() async {
    final named = [
      for (final shelf in shelves)
        if (shelf.trim().isNotEmpty) shelf.trim(),
    ];
    final slots = capacity ?? (named.isEmpty ? 1 : named.length);
    final body = {
      'branchId': branchId,
      'name': name,
      'capacity': slots < 1 ? 1 : slots,
    };
    final response = id == null
        ? await _client.post('/service/racks', body: body)
        : await _client.patch('/service/racks/$id', body: body);
    _touch();
    return rackFromJson(
      _map(response.data).isEmpty ? {'id': id, ...body} : _map(response.data),
    );
  });

  Future<void> deleteRack(String id) => _guard(() async {
    await _client.delete('/service/racks/$id');
    _touch();
  });

  Future<NumberConfig> numbering() => _guard(() async {
    final response = await _client.get('/service/number-config');
    return numberConfigFromJson(_map(response.data));
  });

  Future<NumberConfig> saveNumbering(NumberConfig value) => _guard(() async {
    final mode = value.deviceMode.trim().isEmpty
        ? (value.includeBranchPrefix ? 'SUFFIX' : 'SERIES')
        : value.deviceMode.trim().toUpperCase();
    final response = await _client.patch(
      '/service/number-config',
      body: {
        'prefix': value.prefix,
        'sequenceStart': value.nextNumber,
        'padding': value.padding < 0 ? 0 : value.padding,
        'deviceMode': mode == 'SERIES' ? 'SERIES' : 'SUFFIX',
        'deviceSequenceStart': value.deviceSequenceStart < 1
            ? 1
            : value.deviceSequenceStart,
      },
    );
    _touch();
    final data = _map(response.data);
    return data.isEmpty ? value : numberConfigFromJson(data);
  });

  Map<String, dynamic>? _stickerRaw;

  Future<StickerConfig> sticker() => _guard(() async {
    final response = await _client.get('/service/sticker-config');
    _stickerRaw = _map(response.data);
    return stickerFromJson(_stickerRaw!);
  });

  bool _stickerKeyMatch(String key, List<String> keys) =>
      keys.contains(key.toLowerCase());

  Future<StickerConfig> saveSticker(StickerConfig value) => _guard(() async {
    final current =
        _stickerRaw ??
        _map((await _client.get('/service/sticker-config')).data);
    final fields = [
      for (final field in mapList(current['fields']))
        Map<String, dynamic>.from(field),
    ];
    void setVisible(List<String> keys, bool visible) {
      for (final field in fields) {
        if (_stickerKeyMatch(pick(field, const ['key']), keys)) {
          field['visible'] = visible;
        }
      }
    }

    setVisible(const [
      'serviceno',
      'entryno',
      'servicenumber',
      'jobno',
    ], value.showServiceNo);
    setVisible(const ['customer', 'customername'], value.showCustomer);
    setVisible(const ['device', 'devicename', 'model'], value.showDevice);
    setVisible(const ['branch', 'branchname'], value.showBranch);
    setVisible(const ['date', 'receiveddate', 'entrydate'], value.showDate);
    setVisible(const ['barcode', 'qr', 'code'], value.showBarcode);
    for (final field in fields) {
      final key = pick(field, const ['key']).toLowerCase();
      if (key == 'footer' || key == 'note' || key == 'custom') {
        field['label'] = value.footer;
      }
    }
    final body = {
      ...current,
      'fields': fields.isEmpty ? current['fields'] : fields,
    };
    final response = await _client.patch('/service/sticker-config', body: body);
    _touch();
    final data = _map(response.data);
    _stickerRaw = data.isEmpty ? body : data;
    return data.isEmpty ? value : stickerFromJson(data);
  });

  Future<LedgerConfig> ledgers({String? branchId}) => _guard(() async {
    final scoped = await _configBranchId(branchId);
    final response = await _client.get(
      '/service-billing/config',
      query: {if (scoped.isNotEmpty) 'branchId': scoped},
    );
    final config = ledgerFromJson(_map(response.data));
    if (config.branchId.isEmpty) config.branchId = scoped;
    return config;
  });

  String _accountIdFor(
    List<LedgerOption> options,
    String selectedId,
    String selectedLabel,
  ) {
    if (selectedId.trim().isNotEmpty) return selectedId.trim();
    final needle = selectedLabel.trim().toLowerCase();
    if (needle.isEmpty) return '';
    for (final option in options) {
      if (option.id.toLowerCase() == needle ||
          option.code.toLowerCase() == needle ||
          option.name.toLowerCase() == needle ||
          option.label.toLowerCase() == needle) {
        return option.id;
      }
    }
    return '';
  }

  Future<LedgerConfig> saveLedgers(LedgerConfig value) => _guard(() async {
    final scoped = await _configBranchId(value.branchId);
    Future<void> savePurpose(
      String purpose,
      String accountId,
      List<LedgerOption> options,
      String label,
    ) async {
      final id = _accountIdFor(options, accountId, label);
      if (id.isEmpty) return;
      await _client.patch(
        '/service-billing/config/ledger',
        body: {
          if (scoped.isNotEmpty) 'branchId': scoped,
          'purpose': purpose,
          'accountId': id,
        },
      );
    }

    await savePurpose(
      'SERVICE',
      value.serviceIncomeAccountId,
      value.serviceIncomeOptions,
      value.serviceIncomeCode.isEmpty
          ? value.serviceIncomeName
          : value.serviceIncomeCode,
    );
    await savePurpose(
      'SERVICE_PARTS',
      value.spareIncomeAccountId,
      value.spareIncomeOptions,
      value.spareIncomeCode.isEmpty
          ? value.spareIncomeName
          : value.spareIncomeCode,
    );
    await savePurpose(
      'SERVICE_DISCOUNT_ALLOWED',
      value.discountAccountId,
      value.discountOptions,
      value.discountCode.isEmpty ? value.discountName : value.discountCode,
    );
    await savePurpose(
      'SERVICE_ADVANCE',
      value.advanceAccountId,
      value.advanceOptions,
      value.cashCode.isEmpty ? value.cashName : value.cashCode,
    );
    var taxGroupId = value.taxGroupId.trim();
    if (taxGroupId.isEmpty) {
      for (final group in value.taxGroups) {
        if (group.name == value.taxName || group.label == value.taxName) {
          taxGroupId = group.id;
          break;
        }
      }
    }
    if (taxGroupId.isNotEmpty) {
      await _client.patch(
        '/service-billing/config/tax-group',
        body: {
          if (scoped.isNotEmpty) 'branchId': scoped,
          'taxGroupId': taxGroupId,
        },
      );
    }
    _touch();
    return ledgers(branchId: scoped);
  });

  Future<void> _advance(
    String id,
    List<String> codes, {
    String? note,
    bool alreadyGuarded = false,
    bool overrideQcGate = false,
  }) {
    final run = () async {
      final response = await _client.get('/service/items/$id/actions');
      final payload = _map(response.data);
      final actions = _rows(payload['actions'] ?? response.data);
      Map<String, dynamic>? match;
      var best = 0;
      for (final action in actions) {
        final score = _score(action, codes);
        if (score > best) {
          best = score;
          match = action;
        }
      }
      if (match == null) {
        throw ApiException(
          'This step is not available for the device right now.',
        );
      }
      final transitionId = pick(match, const ['transitionId', 'id']);
      await _client.post(
        '/service/items/$id/advance',
        body: {
          'transitionId': transitionId,
          if ((note ?? '').trim().isNotEmpty) 'note': note!.trim(),
          if (overrideQcGate) 'overrideQcGate': true,
        },
      );
      _touch();
    };
    if (alreadyGuarded) return run();
    return _guard(run);
  }

  bool _isServiceCollectRow(Map<String, dynamic> row) {
    final type = pick(row, const ['docType', 'type']).toUpperCase();
    if (type.isEmpty) return true;
    return type.contains('SERVICE');
  }

  /// `GET /billing/billable-devices` returns `{ devices: [...] }`, sometimes
  /// grouped by job. Flatten either shape into device rows.
  List<Map<String, dynamic>> _billableDeviceRows(dynamic data) {
    final groups = _namedRows(data, const [
      'devices',
      'jobs',
      'items',
      'billableDevices',
      'rows',
    ]);
    final flat = <Map<String, dynamic>>[];
    for (final row in groups) {
      final nested = row['devices'] ?? row['items'] ?? row['billableDevices'];
      final ownId = pick(row, const ['itemId', 'deviceId']);
      if (ownId.isEmpty && nested is List) {
        for (final item in _rows(nested)) {
          flat.add({
            ...row,
            ...item,
            if (pick(item, const ['entryId', 'serviceEntryId']).isEmpty)
              'entryId': pick(row, const ['entryId', 'id']),
            if (pick(item, const ['entryNo', 'serviceNo']).isEmpty)
              'entryNo': pick(row, const ['entryNo', 'serviceNo']),
          });
        }
      } else {
        flat.add(row);
      }
    }
    return flat;
  }

  List<Map<String, dynamic>> _pagedRows(dynamic data, List<String> keys) {
    final rows = _namedRows(data, keys);
    if (rows.isNotEmpty) return rows;
    final nested = _map(data)['data'];
    if (nested == null || identical(nested, data)) return rows;
    return _namedRows(nested, keys);
  }

  List<Map<String, dynamic>> _namedRows(dynamic data, List<String> keys) {
    final rows = _rows(data);
    if (rows.isNotEmpty) return rows;
    final map = _map(data);
    for (final key in keys) {
      if (map[key] is List) return _rows(map[key]);
    }
    if (map.containsKey('id') || map.containsKey('itemId')) return [map];
    return [];
  }

  /// Devices on a job card and whether each can be billed.
  /// `GET /service-billing/entries/{entryId}/billable`
  Future<List<EntryBillable>> entryBillable(String entryId) => _guard(() async {
    final response = await _client.get(
      '/service-billing/entries/$entryId/billable',
    );
    return [
      for (final row in _namedRows(response.data, const [
        'devices',
        'items',
        'billable',
        'rows',
      ]))
        entryBillableFromJson(row),
    ].where((row) => row.id.isNotEmpty).toList();
  });

  /// Bills already raised on a job card.
  /// `GET /service-billing/entries/{entryId}/bills`
  Future<List<ServiceBill>> entryBills(String entryId) => _guard(() async {
    final response = await _client.get(
      '/service-billing/entries/$entryId/bills',
    );
    return [
      for (final row in _namedRows(response.data, const [
        'bills',
        'items',
        'rows',
      ]))
        billFromJson(row),
    ];
  });

  /// Advances held against a job card.
  /// `GET /service-billing/entries/{entryId}/advances`
  Future<({double collected, double remaining})> entryAdvances(
    String entryId,
  ) => _guard(() async {
    final ledger = await _readAdvanceLedger(entryId);
    return (collected: ledger.collected, remaining: ledger.remaining);
  });

  /// Full advance ledger, including receipt rows.
  /// `GET /service-billing/entries/{entryId}/advances`
  Future<EntryAdvanceLedger> entryAdvanceLedger(String entryId) =>
      _guard(() => _readAdvanceLedger(entryId));

  Future<EntryAdvanceLedger> _readAdvanceLedger(String entryId) async {
    final response = await _client.get(
      '/service-billing/entries/$entryId/advances',
    );
    return entryAdvanceLedgerFromJson(response.data);
  }

  /// Intake photo bytes from `GET /service/photos/{id}`.
  Future<Uint8List> servicePhoto(String id) =>
      _guard(() => _client.getBytes('/service/photos/$id'));

  /// Adds one intake photo with `POST /service/items/{id}/photos`.
  Future<void> addItemPhoto(
    String itemId, {
    required List<int> bytes,
    required String filename,
    String? contentType,
  }) => _guard(() async {
    await _client.upload(
      '/service/items/$itemId/photos',
      field: 'photo',
      bytes: bytes,
      filename: filename,
      contentType: contentType,
    );
    _touch();
  });

  /// Technician note saved on a device.
  /// `GET /service/items/{id}/work`
  Future<String> itemWorkNote(String id) => _guard(() async {
    final work = _map((await _client.get('/service/items/$id/work')).data);
    final item = asMap(work['item']).isEmpty ? work : asMap(work['item']);
    final direct = pick(item, const [
      'workNote',
      'diagnosis',
      'technicianNote',
      'note',
    ], pick(work, const ['workNote', 'diagnosis', 'technicianNote', 'note']));
    if (direct.isNotEmpty) return direct;
    final notes = mapList(
      item['notes'] ?? item['workNotes'] ?? work['notes'] ?? work['workNotes'],
    );
    return [
      for (final row in notes) pick(row, const ['note', 'text', 'description']),
    ].where((text) => text.trim().isNotEmpty).join('\n');
  });

  /// Consumables already added on a device.
  /// `GET /service/items/{id}/work`
  Future<List<PartIssue>> itemConsumables(String id) => _guard(() async {
    final work = _map((await _client.get('/service/items/$id/work')).data);
    final item = asMap(work['item']).isEmpty ? work : asMap(work['item']);
    final rows = _namedRows(
      firstFilledList([
        work['consumables'],
        work['consumablesUsed'],
        work['usedConsumables'],
        work['itemConsumables'],
        item['consumables'],
        item['issuedConsumables'],
        item['consumablesUsed'],
        item['usedConsumables'],
      ]),
      const [
        'consumables',
        'issuedConsumables',
        'consumablesUsed',
        'usedConsumables',
        'rows',
        'items',
      ],
    );
    final charges = [
      for (final row in mapList(work['charges'] ?? item['charges']))
        if ('${row['kind'] ?? row['type'] ?? row['chargeType'] ?? ''}'
            .toUpperCase()
            .contains('CONSUM'))
          row,
    ];
    return [
      for (final row in [...rows, ...charges]) partFromJson(row, deviceId: id),
    ];
  });

  /// Suggested spares captured at service entry.
  /// `GET /service/items/{id}/work`
  Future<List<PartIssue>> itemPlannedSpares(String id) => _guard(() async {
    final work = _map((await _client.get('/service/items/$id/work')).data);
    final item = asMap(work['item']).isEmpty ? work : asMap(work['item']);
    return [
      for (final row in _namedRows(
        work['plannedSpares'] ?? item['plannedSpares'],
        const ['plannedSpares', 'rows'],
      ))
        partFromJson(row, deviceId: id),
    ];
  });

  /// `POST /service/planned-spares/{id}/request`
  Future<void> requestPlannedSpare(String plannedId) => _guard(() async {
    await _client.post('/service/planned-spares/$plannedId/request', body: {});
    _touch();
  });

  /// `DELETE /service/planned-spares/{id}`
  Future<void> deletePlannedSpare(String plannedId) => _guard(() async {
    await _client.delete('/service/planned-spares/$plannedId');
    _touch();
  });

  /// Spare requests already raised on a device.
  /// `GET /service/items/{id}/work`
  Future<List<SpareRequest>> itemSpareRequests(String id) => _guard(() async {
    final work = _map((await _client.get('/service/items/$id/work')).data);
    final item = asMap(work['item']).isEmpty ? work : asMap(work['item']);
    var rows = _namedRows(
      firstFilledList([
        work['requests'],
        work['spareRequests'],
        item['requests'],
        item['spareRequests'],
      ]),
      const ['requests', 'spareRequests', 'rows', 'items'],
    );
    if (rows.isEmpty) {
      rows = [
        for (final row in await _safeRows('/service/spare-requests'))
          if (_spareRowOnDevice(row, id)) row,
      ];
    }
    return [
      for (final row in rows)
        spareRequestFromJson({
          ...row,
          if (pick(row, const ['itemId', 'deviceId', 'serviceItemId']).isEmpty)
            'itemId': id,
        }),
    ];
  });

  /// Open stock batches for a spare in a branch.
  /// `GET /stock/available-batches`
  Future<List<({String id, String label, int qty, double price})>>
  availableSpareBatches(String productId, String branchId) => _guard(() async {
    if (productId.trim().isEmpty || branchId.trim().isEmpty) return const [];
    final response = await _client.get(
      '/stock/available-batches',
      query: {
        'productId': productId,
        'branchId': branchId,
        'groupByPricing': 'true',
      },
    );
    return [
      for (final row in _rows(response.data))
        if (pick(row, const ['id']).isNotEmpty)
          (
            id: pick(row, const ['id']),
            label: [
              pick(row, const ['batchNo'], 'Batch'),
              '${intOf(row['availableQty'] ?? row['quantity'])} PCS',
              if (asMap(row['warehouse']).isNotEmpty)
                pick(asMap(row['warehouse']), const ['name']),
            ].where((part) => part.trim().isNotEmpty).join(' · '),
            qty: intOf(row['availableQty'] ?? row['quantity']),
            price: numOf(row['sellingPrice'] ?? row['salePriceExcl']),
          ),
    ];
  });

  /// Issued spare charges used on Collect & Bill.
  /// `GET /service/items/{id}/work`
  Future<List<PartIssue>> itemIssuedSpares(String id) => _guard(() async {
    final work = _map((await _client.get('/service/items/$id/work')).data);
    final item = asMap(work['item']).isEmpty ? work : asMap(work['item']);
    return [
      for (final row in _namedRows(
        work['spares'] ?? item['spares'] ?? item['issuedSpares'],
        const ['spares', 'issuedSpares', 'rows'],
      ))
        partFromJson(row, deviceId: id),
    ];
  });

  /// Spares already added on a device.
  /// `GET /service/items/{id}/work`
  Future<List<PartIssue>> itemParts(String id) => _guard(() async {
    final work = _map((await _client.get('/service/items/$id/work')).data);
    final item = asMap(work['item']).isEmpty ? work : asMap(work['item']);
    final issued = [
      for (final row in _namedRows(
        work['spares'] ??
            work['parts'] ??
            item['spares'] ??
            item['parts'] ??
            item['issuedSpares'],
        const ['spares', 'parts', 'issuedSpares', 'rows'],
      ))
        partFromJson(row, deviceId: id),
    ];
    final planned = [
      for (final row in _namedRows(
        work['plannedSpares'] ?? item['plannedSpares'],
        const ['plannedSpares', 'rows'],
      ))
        partFromJson(row, deviceId: id),
    ];
    if (issued.isEmpty) return planned;
    final seen = {
      for (final part in issued)
        part.productId.isNotEmpty
            ? part.productId
            : part.productName.toLowerCase(),
    };
    return [
      ...issued,
      for (final part in planned)
        if (!seen.contains(
          part.productId.isNotEmpty
              ? part.productId
              : part.productName.toLowerCase(),
        ))
          part,
    ];
  });

  /// Stage moves, spares and charges for one device.
  /// `GET /service/items/{id}/activity`
  Future<List<ActivityEvent>> itemActivity(String id) => _guard(() async {
    final response = await _client.get('/service/items/$id/activity');
    const markers = [
      'title',
      'summary',
      'action',
      'event',
      'label',
      'message',
      'kind',
      'type',
      'description',
      'note',
      'text',
    ];
    return [
      for (final row in _namedRows(response.data, const [
        'activity',
        'activities',
        'events',
        'timeline',
        'history',
        'logs',
        'items',
        'rows',
      ]))
        if (markers.any(
          (key) => row[key] != null && '${row[key]}'.trim().isNotEmpty,
        ))
          activityFromJson(row),
    ];
  });

  int _score(Map<String, dynamic> action, List<String> codes) {
    final blob =
        [
              action['code'],
              action['key'],
              action['action'],
              action['type'],
              action['name'],
              action['label'],
              action['transition'],
              action['condition'],
            ]
            .where((value) => value != null)
            .join(' ')
            .toUpperCase()
            .replaceAll(RegExp(r'[^A-Z0-9]+'), ' ');
    final words = blob.split(' ').where((word) => word.isNotEmpty).toSet();
    var best = 0;
    for (final code in codes) {
      final token = code.toUpperCase();
      if (blob.trim() == token) best = best < 100 ? 100 : best;
      if (words.contains(token)) best = best < 80 ? 80 : best;
      if (blob.contains(token)) best = best < 40 ? 40 : best;
    }
    if (words.contains('REJECT') && codes.every((code) => code != 'REJECT'))
      return 0;
    return best;
  }

  String _day(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }
}

class ReadyToBill {
  const ReadyToBill({required this.customers, required this.devices});

  final int customers;
  final int devices;
}

class _Bus extends ChangeNotifier {
  void ping() => notifyListeners();
}
