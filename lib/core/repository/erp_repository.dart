import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../error/api_exception.dart';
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

  void restoreToken(String token) => _client.accessToken = token;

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

  List<Map<String, dynamic>> _rows(dynamic data) => mapList(data);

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

  Future<List<({String id, String name})>> paymentMethods() => _guard(() async {
    final rows = _rows((await _client.get('/payment-methods')).data);
    return [
      for (final row in rows)
        if (row['isActive'] != false && row['active'] != false)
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
    _client.accessToken = token;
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
    return entryDetailFromJson(_map(response.data));
  });

  Future<ServiceEntry> createEntry(EntryDraft draft) => _guard(() async {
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
        'items': [
          for (final item in draft.devices)
            {
              'serviceTypeId': item.serviceTypeId,
              if ((item.modelId ?? '').isNotEmpty)
                'deviceModelId': item.modelId,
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
              if (item.customFields.isNotEmpty)
                'customFields': item.customFields,
            },
        ],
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
    final spares = await _safeRows('/service/spare-requests');
    final complaints = await _safeRows('/service/complaint-requests');
    return deviceDetailFromJson(
      _map(work.data),
      activity: activity,
      spareRequests: [
        for (final row in spares)
          if (pick(row, const ['itemId', 'deviceId', 'serviceItemId']) == id)
            spareRequestFromJson(row),
      ],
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
  }) => _guard(() async {
    await _client.post(
      '/service/items/$id/advance',
      body: {
        'transitionId': transitionId,
        if ((note ?? '').trim().isNotEmpty) 'note': note!.trim(),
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
  ) => _guard(() async {
    await _client.put(
      '/service/items/$deviceId/billing-warranty',
      body: {
        'claims': [
          for (final claim in claims)
            {
              'sourceId': claim.sourceId,
              'isWarrantyClaim': claim.isWarrantyClaim,
            },
        ],
      },
    );
    _touch();
  });

  Future<List<ServiceBookingRecord>> listBookings({String query = ''}) =>
      _guard(() async {
        final response = await _client.get(
          '/customer-care/bookings',
          query: {
            'page': '1',
            'limit': '100',
            if (query.trim().isNotEmpty) 'search': query.trim(),
          },
        );
        return [for (final row in _rows(response.data)) bookingFromJson(row)];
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
    String note,
  ) => _guard(() async {
    final response = await _client.post(
      '/service/items/$deviceId/spare-requests',
      body: {
        'productId': productId,
        'quantity': qty,
        if (note.trim().isNotEmpty) 'description': note.trim(),
      },
    );
    _touch();
    return spareRequestFromJson(_map(response.data));
  });

  Future<void> cancelSpare(String id) => _guard(() async {
    await _client.patch(
      '/service/spare-requests/$id',
      body: {'status': 'CANCELLED'},
    );
    _touch();
  });

  Future<void> approveSpare(String id, String remarks) => _guard(() async {
    await _client.post('/service/spare-requests/$id/approve');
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

  Future<void> addConsumable(String deviceId, String productId, int qty) =>
      _guard(() async {
        await _client.post(
          '/service/items/$deviceId/consumables',
          body: {'productId': productId, 'quantity': qty},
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
      _guard(() async {
        await _client.post(
          '/service/items/$deviceId/return-unused-spares',
          body: {
            'lines': [
              {'spareId': spareId, 'quantity': qty},
            ],
          },
        );
        _touch();
      });

  Future<void> submitRepaired(String id) =>
      _advance(id, const ['REPAIRED', 'REPAIR_DONE', 'TO_QC', 'QUALITY_CHECK']);

  Future<void> submitCannotRepair(String id, String explanation) => _advance(
    id,
    const ['CANNOT_REPAIR', 'CANT_REPAIR', 'UNREPAIRABLE', 'NOT_REPAIRABLE'],
    note: explanation,
  );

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

  Future<List<QcCheck>> qcChecklist(String id) => _guard(() async {
    final response = await _client.get('/service/items/$id/qc');
    final data = response.data;
    final root = _map(data);
    final rows = data is List
        ? _rows(data)
        : _rows(
            root['criteria'] ??
                root['results'] ??
                root['checks'] ??
                root['items'] ??
                data,
          );
    return [
      for (final row in rows)
        QcCheck(
          id: pick(row, const ['criterionId', 'id']),
          label: pick(row, const [
            'label',
            'name',
            'criterion',
            'text',
          ], 'Check'),
          passed: row.containsKey('passed') ? boolOf(row['passed']) : null,
          remark: pick(row, const ['note', 'remark', 'remarks']),
        ),
    ];
  });

  Future<void> submitQc(
    String id,
    List<QcCheck> checks,
    String remarks,
  ) => _guard(() async {
    await _client.post(
      '/service/items/$id/qc',
      body: {
        'results': [
          for (final check in checks)
            {
              'criterionId': check.id,
              'passed': check.passed ?? false,
              if (check.remark.trim().isNotEmpty) 'note': check.remark.trim(),
            },
        ],
        if (remarks.trim().isNotEmpty) 'observation': remarks.trim(),
      },
    );
    final passed =
        checks.isNotEmpty && checks.every((check) => check.passed == true);
    await _advance(
      id,
      passed ? const ['QC_PASS', 'PASS', 'READY'] : const ['QC_FAIL', 'FAIL'],
      note: remarks,
      alreadyGuarded: true,
    );
  });

  Future<void> failQualityCheck(String id, {String? note}) =>
      _advance(id, const ['QC_FAIL', 'FAIL'], note: note);

  Future<void> setRack(String deviceId, String rackId, String shelf) =>
      _guard(() async {
        final work = _map(
          (await _client.get('/service/items/$deviceId/work')).data,
        );
        final item = asMap(work['item']).isEmpty ? work : asMap(work['item']);
        final branchId = pick(
          work,
          const ['branchId'],
          pick(item, const [
            'branchId',
          ], pick(asMap(work['entry']), const ['branchId'])),
        );
        await _client.post(
          '/service/items/$deviceId/rack',
          body: {
            'branchId': branchId,
            'rackId': rackId,
            if (shelf.isNotEmpty) 'shelf': shelf,
          },
        );
        _touch();
      });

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

  Future<BillPreview> previewBill(
    String entryId,
    double discount, {
    List<String> itemIds = const [],
    double? serviceCharge,
    List<Map<String, dynamic>> spareRates = const [],
    List<Map<String, dynamic>> complaintPrices = const [],
  }) =>
      _guard(() async {
        final response = await _client.post(
          '/service-billing/bills/preview',
          body: {
            'entryId': entryId,
            if (itemIds.isNotEmpty) 'itemIds': itemIds,
            if (discount > 0) 'discountType': 'FLAT',
            if (discount > 0) 'discountValue': discount,
            'serviceCharge': ?serviceCharge,
            if (spareRates.isNotEmpty) 'spareRates': spareRates,
            if (complaintPrices.isNotEmpty) 'complaintPrices': complaintPrices,
          },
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
  }) => _guard(() async {
    final response = await _client.post(
      '/service-billing/bills',
      body: {
        'entryId': entryId,
        if (deviceIds.isNotEmpty) 'itemIds': deviceIds,
        if (discount > 0) 'discountType': 'FLAT',
        if (discount > 0) 'discountValue': discount,
        'serviceCharge': ?serviceCharge,
        if (spareRates.isNotEmpty) 'spareRates': spareRates,
        if (complaintPrices.isNotEmpty) 'complaintPrices': complaintPrices,
      },
    );
    _touch();
    return billFromJson(_map(response.data));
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
      return ReadyToBill(customers: rows.length, devices: devices);
    }
    return ReadyToBill(
      customers: intOf(
        map['customers'] ?? map['customerCount'] ?? map['count'],
      ),
      devices: intOf(map['devices'] ?? map['deviceCount'] ?? map['itemCount']),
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
          final extra = await _client.get(
            '/billing/billable-devices',
            query: {
              'customerId': customer.id,
              if (customer.branchId.isNotEmpty) 'branchId': customer.branchId,
            },
          );
          devices = [
            for (final item in _rows(extra.data)) readyDeviceFromJson(item),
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

  Future<EntryDetail> entryByServiceNo(String serviceNo) => _guard(() async {
    final response = await _client.get(
      '/service/entries/by-service-no/${Uri.encodeComponent(serviceNo)}',
    );
    return entryDetailFromJson(_map(response.data));
  });

  Future<List<({String id, String name})>> customerTypes() => _guard(() async {
    final response = await _client.get('/customer-types');
    return [
      for (final row in _rows(response.data))
        (id: pick(row, const ['id']), name: pick(row, const ['name'], 'Type')),
    ].where((type) => type.id.isNotEmpty).toList();
  });

  Future<List<String>> brands({String search = ''}) => _guard(() async {
    final rows = await brandRecords(search: search);
    return [for (final row in rows) row.name];
  });

  Future<List<({String id, String name})>> brandRecords({String search = ''}) =>
      _guard(() async {
        final response = await _client.get(
          '/service/brands',
          query: {
            'page': '1',
            if (search.trim().isNotEmpty) 'search': search.trim(),
          },
        );
        return [
          for (final row in _rows(response.data))
            (
              id: pick(row, const ['id']),
              name: pick(row, const ['name', 'brand', 'label']),
            ),
        ].where((row) => row.id.isNotEmpty && row.name.isNotEmpty).toList();
      });

  Future<List<({String id, String name})>> typeComplaints(String typeId) =>
      _guard(() async {
        final response = await _client.get('/service/types/$typeId/complaints');
        return [
          for (final row in _rows(response.data))
            (
              id: pick(row, const ['id']),
              name: pick(row, const ['name', 'label', 'text']),
            ),
        ].where((row) => row.name.isNotEmpty).toList();
      });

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
        return [
          for (final row in _rows(response.data)) billDetailFromJson(row),
        ];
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

  Future<ServiceBill> collectCash({
    required String billId,
    required double amount,
    required String clientRequestId,
    String method = 'cash',
  }) => _guard(() async {
    final methodId = await _paymentMethodId(method);
    final response = await _client.post(
      '/service-billing/bills/$billId/collect',
      body: {'paymentMethodId': methodId, 'amount': amount},
    );
    _touch();
    return billFromJson(_map(response.data));
  });

  Future<String> _paymentMethodId(String method) async {
    final rows = _rows((await _client.get('/payment-methods')).data);
    final wanted = method.toLowerCase();
    Map<String, dynamic>? match;
    for (final row in rows) {
      final active = row['isActive'] != false && row['active'] != false;
      if (!active) continue;
      final name = pick(row, const ['name', 'code', 'type']).toLowerCase();
      if (name.contains(wanted)) {
        match = row;
        break;
      }
    }
    match ??= rows.cast<Map<String, dynamic>?>().firstWhere(
      (row) => row != null && row['isActive'] != false,
      orElse: () => rows.isEmpty ? null : rows.first,
    );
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
        if (kind == ProductKind.spare) 'branchId': resolvedBranch,
        if (query.trim().isNotEmpty) 'search': query.trim(),
      },
    );
    final rows = _rows(response.data);
    final catalog = rows.isNotEmpty
        ? rows
        : _namedRows(response.data, const ['products', 'catalog', 'consumables']);
    return [for (final row in catalog) productFromJson(row)];
  });

  Future<List<AppUser>> technicians() => _guard(() async {
    final types = _rows((await _client.get('/service/types')).data);
    final people = <String, AppUser>{};
    for (final type in types) {
      final id = pick(type, const ['id']);
      if (id.isEmpty) continue;
      try {
        final rows = _rows(
          (await _client.get('/service/types/$id/technicians')).data,
        );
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

  Future<List<SpareRequest>> spareRequests() => _guard(() async {
    final response = await _client.get('/service/spare-requests');
    return [for (final row in _rows(response.data)) spareRequestFromJson(row)];
  });

  Future<List<ComplaintRequest>> complaintRequests() => _guard(() async {
    final response = await _client.get('/service/complaint-requests');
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

  Future<List<DeviceModel>> models() => _guard(() async {
    final response = await _client.get('/service/device-models');
    return [for (final row in _rows(response.data)) modelFromJson(row)];
  });

  Future<DeviceModel> saveModel({
    String? id,
    required String name,
    required String serviceTypeId,
    String brand = '',
  }) => _guard(() async {
    final body = {
      'name': name,
      'serviceTypeId': serviceTypeId,
      if (brand.trim().isNotEmpty) 'brand': brand.trim(),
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
          for (final row in _rows((await _client.get(path)).data))
            pick(row, const ['name', 'label', 'text']),
        ].where((name) => name.isNotEmpty).toList();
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
    if (fields.isEmpty) {
      try {
        fields = [
          for (final row in _rows(
            (await _client.get('/service/types/${type.id}/custom-fields')).data,
          ))
            CustomFieldDef(
              id: pick(row, const ['id']),
              label: pick(row, const ['label', 'name'], 'Field'),
              required: boolOf(row['required'] ?? row['isRequired']),
            ),
        ];
      } catch (_) {}
    }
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
    );
    await _syncFields(typeId, fields);
    _touch();
    return _hydrateType(ServiceType(id: typeId, name: name));
  });

  Future<void> _syncNamed(
    String listPath,
    String itemPath,
    List<String> wanted,
  ) async {
    final existing = _rows((await _client.get(listPath)).data);
    final kept = <String>{};
    for (final name in wanted) {
      final match = existing.cast<Map<String, dynamic>?>().firstWhere(
        (row) =>
            row != null && pick(row, const ['name', 'label', 'text']) == name,
        orElse: () => null,
      );
      if (match != null) {
        kept.add(pick(match, const ['id']));
        continue;
      }
      await _client.post(listPath, body: {'name': name});
    }
    for (final row in existing) {
      final id = pick(row, const ['id']);
      final label = pick(row, const ['name', 'label', 'text']);
      if (id.isNotEmpty && !wanted.contains(label)) {
        await _client.delete('$itemPath/$id');
      }
    }
  }

  Future<void> _syncFields(String typeId, List<CustomFieldDef> fields) async {
    final listPath = '/service/types/$typeId/custom-fields';
    final existing = _rows((await _client.get(listPath)).data);
    for (final field in fields) {
      final body = {
        'label': field.label,
        'name': field.label,
        'required': field.required,
      };
      if (field.id.isEmpty) {
        await _client.post(listPath, body: body);
      } else {
        await _client.patch('/service/custom-fields/${field.id}', body: body);
      }
    }
    final wantedIds = fields
        .map((field) => field.id)
        .where((id) => id.isNotEmpty)
        .toSet();
    for (final row in existing) {
      final id = pick(row, const ['id']);
      if (id.isNotEmpty &&
          !wantedIds.contains(id) &&
          !fields.any(
            (field) => field.label == pick(row, const ['label', 'name']),
          )) {
        await _client.delete('/service/custom-fields/$id');
      }
    }
  }

  Future<void> deleteServiceType(String id) => _guard(() async {
    await _client.delete('/service/types/$id');
    _touch();
  });

  Future<List<ServicePrice>> prices() => _guard(() async {
    final response = await _client.get('/service/prices/overview');
    final rows = _rows(response.data);
    if (rows.isNotEmpty) return [for (final row in rows) priceFromJson(row)];
    return [
      for (final row in _rows(
        _map(response.data)['prices'] ?? _map(response.data)['rows'],
      ))
        priceFromJson(row),
    ];
  });

  Future<ServicePrice> savePrice({
    String? id,
    required String modelId,
    required double labour,
  }) => _guard(() async {
    final response = await _client.put(
      '/service/prices',
      body: {
        if ((id ?? '').isNotEmpty) 'id': id,
        'modelId': modelId,
        'labour': labour,
      },
    );
    _touch();
    final data = _map(response.data);
    if (data.isEmpty)
      return ServicePrice(id: id ?? modelId, modelId: modelId, labour: labour);
    return priceFromJson(data);
  });

  Future<void> deletePrice(String id) => _guard(() async {
    await _client.delete('/service/prices/$id');
    _touch();
  });

  Future<List<StorageRack>> racks() => _guard(() async {
    final branchRows = await branches();
    if (branchRows.isEmpty) {
      final response = await _client.get('/service/racks');
      return [for (final row in _rows(response.data)) rackFromJson(row)];
    }
    final racks = <StorageRack>[];
    for (final branch in branchRows) {
      final response = await _client.get(
        '/service/racks',
        query: {'branchId': branch.id},
      );
      racks.addAll([for (final row in _rows(response.data)) rackFromJson(row)]);
    }
    return racks;
  });

  Future<StorageRack> saveRack({
    String? id,
    required String branchId,
    required String name,
    required List<String> shelves,
  }) => _guard(() async {
    final body = {'branchId': branchId, 'name': name, 'shelves': shelves};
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
    final response = await _client.patch(
      '/service/number-config',
      body: {
        'prefix': value.prefix,
        'nextNumber': value.nextNumber,
        'includeBranchPrefix': value.includeBranchPrefix,
      },
    );
    _touch();
    final data = _map(response.data);
    return data.isEmpty ? value : numberConfigFromJson(data);
  });

  Future<StickerConfig> sticker() => _guard(() async {
    final response = await _client.get('/service/sticker-config');
    return stickerFromJson(_map(response.data));
  });

  Future<StickerConfig> saveSticker(StickerConfig value) => _guard(() async {
    final response = await _client.patch(
      '/service/sticker-config',
      body: {
        'showServiceNo': value.showServiceNo,
        'showCustomer': value.showCustomer,
        'showDevice': value.showDevice,
        'showBranch': value.showBranch,
        'showDate': value.showDate,
        'showBarcode': value.showBarcode,
        'footer': value.footer,
      },
    );
    _touch();
    final data = _map(response.data);
    return data.isEmpty ? value : stickerFromJson(data);
  });

  Future<LedgerConfig> ledgers() => _guard(() async {
    final response = await _client.get('/service-billing/config');
    return ledgerFromJson(_map(response.data));
  });

  Future<LedgerConfig> saveLedgers(LedgerConfig value) => _guard(() async {
    await _client.patch(
      '/service-billing/config/ledger',
      body: {
        'serviceIncomeName': value.serviceIncomeName,
        'serviceIncomeCode': value.serviceIncomeCode,
        'spareIncomeName': value.spareIncomeName,
        'spareIncomeCode': value.spareIncomeCode,
        'cashName': value.cashName,
        'cashCode': value.cashCode,
        'taxName': value.taxName,
        'taxRate': value.taxRate,
        'autoGenerateOnCollect': value.autoGenerateOnCollect,
      },
    );
    _touch();
    return value;
  });

  Future<void> _advance(
    String id,
    List<String> codes, {
    String? note,
    bool alreadyGuarded = false,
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
        },
      );
      _touch();
    };
    if (alreadyGuarded) return run();
    return _guard(run);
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
    final response = await _client.get(
      '/service-billing/entries/$entryId/advances',
    );
    final map = _map(response.data);
    if (map.containsKey('collected') ||
        map.containsKey('collectedAmount') ||
        map.containsKey('totalCollected') ||
        map.containsKey('remaining') ||
        map.containsKey('totalRemaining') ||
        map.containsKey('total')) {
      final collected = numOf(
        map['totalCollected'] ??
            map['collected'] ??
            map['collectedAmount'] ??
            map['total'] ??
            map['amount'],
      );
      final remaining = numOf(
        map['totalRemaining'] ??
            map['remaining'] ??
            map['balance'] ??
            map['outstanding'],
      );
      return (collected: collected, remaining: remaining);
    }
    final rows = _namedRows(response.data, const ['advances', 'items', 'rows']);
    final collected = rows.fold<double>(
      0,
      (sum, row) => sum + numOf(row['amount'] ?? row['collectedAmount']),
    );
    final remaining = rows.fold<double>(
      0,
      (sum, row) => sum + numOf(row['remaining'] ?? row['balance']),
    );
    return (collected: collected, remaining: remaining);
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
