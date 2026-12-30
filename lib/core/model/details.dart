import 'entities.dart';
import 'json_values.dart';

class QueueSnapshot {
  QueueSnapshot({
    required this.counts,
    required this.items,
    required this.unassigned,
  });

  final Map<String, int> counts;
  final List<WorkItem> items;
  final int unassigned;
}

class EntrySummary {
  EntrySummary({
    required this.id,
    required this.serviceNo,
    required this.customerName,
    required this.branchId,
    required this.branchName,
    required this.status,
    required this.receivedAt,
    required this.isReturn,
    required this.deviceCount,
    required this.devices,
    this.estimatedReady,
    this.returnOfServiceNo,
    this.hasCantRepair = false,
    this.customerPhone = '',
  });

  final String id;
  final String serviceNo;
  final String customerName;
  final String branchId;
  final String branchName;
  final EntryStatus status;
  final DateTime receivedAt;
  final DateTime? estimatedReady;
  final bool isReturn;
  final String? returnOfServiceNo;
  final int deviceCount;
  final List<DeviceSnippet> devices;
  final bool hasCantRepair;
  final String customerPhone;
}

class DeviceSnippet {
  DeviceSnippet({
    required this.id,
    required this.label,
    required this.stage,
    required this.cantRepair,
    this.technicianName,
  });

  final String id;
  final String label;
  final DeviceStage stage;
  final bool cantRepair;
  final String? technicianName;
}

class EntryDetail {
  EntryDetail({
    required this.entry,
    required this.customer,
    required this.branch,
    required this.devices,
    required this.activities,
    required this.bills,
    this.statusCode = '',
  });

  final ServiceEntry entry;
  final Customer customer;
  final Branch branch;
  final List<DeviceContext> devices;
  final List<ActivityEvent> activities;
  final List<ServiceBill> bills;
  final String statusCode;

  EntryStatus get status => entry.cancelled
      ? EntryStatus.cancelled
      : deriveEntryStatus(devices.map((item) => item.device));
}

class DeviceContext {
  DeviceContext({
    required this.device,
    required this.model,
    required this.serviceType,
    this.technicianName,
    this.rackName,
    this.jobSummary,
    this.parts = const [],
    this.consumables = const [],
  });

  final ServiceDevice device;
  final DeviceModel model;
  final ServiceType serviceType;
  final String? technicianName;
  final String? rackName;
  final JobSummary? jobSummary;
  final List<PartIssue> parts;
  final List<PartIssue> consumables;

  String get label => model.name;
}

/// Rack allocated to one device on a job card.
/// Loaded from `GET /service/entries/{id}` item `rackId` / `rackName` / `rackShelf`.
class StoredRackAllocation {
  const StoredRackAllocation({
    required this.entryId,
    required this.deviceId,
    required this.serviceNo,
    required this.deviceLabel,
    required this.customerName,
    required this.branchId,
    required this.branchName,
    required this.rackId,
    required this.rackName,
    this.shelf = '',
  });

  final String entryId;
  final String deviceId;
  final String serviceNo;
  final String deviceLabel;
  final String customerName;
  final String branchId;
  final String branchName;
  final String rackId;
  final String rackName;
  final String shelf;

  String get locationLabel {
    final rack = rackName.trim().isEmpty ? 'Rack' : rackName.trim();
    final slot = shelf.trim();
    return slot.isEmpty ? rack : '$rack · $slot';
  }
}

/// Job Summary fields from `GET /service/entries/{id}` item rows.
/// Matches the web Job summary: device, technician, estimates, rack, warranty.
class JobSummary {
  JobSummary({
    this.deviceLabel = '',
    this.serviceTypeName = '',
    this.technicianName = '',
    this.serviceEstimate = 0,
    this.partsEstimate = 0,
    this.rackName = '',
    this.warrantyService = false,
  });

  final String deviceLabel;
  final String serviceTypeName;
  final String technicianName;
  final double serviceEstimate;
  final double partsEstimate;
  final String rackName;
  final bool warrantyService;

  /// Web: `deviceLabel || serviceType.name || "-"`.
  String get deviceName {
    if (deviceLabel.trim().isNotEmpty) return deviceLabel.trim();
    if (serviceTypeName.trim().isNotEmpty) return serviceTypeName.trim();
    return '-';
  }

  String get technicianLabel =>
      technicianName.trim().isEmpty ? 'Not assigned' : technicianName.trim();

  double get deviceEstimate => serviceEstimate + partsEstimate;

  bool get hasEstimates => serviceEstimate > 0 || partsEstimate > 0;

  JobSummary copyWith({
    String? deviceLabel,
    String? serviceTypeName,
    String? technicianName,
    double? serviceEstimate,
    double? partsEstimate,
    String? rackName,
    bool? warrantyService,
  }) {
    return JobSummary(
      deviceLabel: deviceLabel ?? this.deviceLabel,
      serviceTypeName: serviceTypeName ?? this.serviceTypeName,
      technicianName: technicianName ?? this.technicianName,
      serviceEstimate: serviceEstimate ?? this.serviceEstimate,
      partsEstimate: partsEstimate ?? this.partsEstimate,
      rackName: rackName ?? this.rackName,
      warrantyService: warrantyService ?? this.warrantyService,
    );
  }
}

JobSummary jobSummaryFromJson(Map<String, dynamic> json) {
  final serviceType = asMap(json['serviceType']);
  final assigned = mapList(json['assignedTechnicians'] ?? json['technicians']);
  final technician = pick(json, const ['technicianName']);
  final assignedName = assigned.isEmpty
      ? ''
      : pick(assigned.first, const ['name', 'fullName']);
  return JobSummary(
    deviceLabel: pick(json, const ['deviceLabel']),
    serviceTypeName: pick(serviceType, const [
      'name',
    ], pick(json, const ['serviceTypeName'])),
    technicianName: technician.isNotEmpty ? technician : assignedName,
    serviceEstimate: numOf(json['estimatedServiceAmount']),
    partsEstimate: numOf(json['estimatedSpareAmount']),
    rackName: pick(json, const ['rackName']),
    warrantyService: boolOf(json['isWarrantyService'] ?? json['inWarranty']),
  );
}

class DeviceDetail {
  DeviceDetail({
    required this.device,
    required this.entry,
    required this.customer,
    required this.branch,
    required this.model,
    required this.serviceType,
    required this.spareRequests,
    required this.complaintRequests,
    required this.purchaseRequests,
    required this.parts,
    this.technician,
    this.rack,
    this.bill,
  });

  final ServiceDevice device;
  final ServiceEntry entry;
  final Customer customer;
  final Branch branch;
  final DeviceModel model;
  final ServiceType serviceType;
  final AppUser? technician;
  final StorageRack? rack;
  final ServiceBill? bill;
  final List<SpareRequest> spareRequests;
  final List<ComplaintRequest> complaintRequests;
  final List<PurchaseRequest> purchaseRequests;
  final List<PartIssue> parts;
}

class BillCredit {
  const BillCredit({
    this.applies = false,
    this.allowed = true,
    this.reason = 'NONE',
    this.limit,
    this.outstanding = 0,
    this.unpaid = 0,
    this.remaining = 0,
    this.newExposure = 0,
    this.minPay = 0,
  });

  final bool applies;
  final bool allowed;
  final String reason;
  final double? limit;
  final double outstanding;
  final double unpaid;
  final double remaining;
  final double newExposure;
  final double minPay;

  bool get needsCollection => applies && !allowed && minPay > 0.009;
}

BillCredit billCreditFromJson(Map<String, dynamic> json) {
  if (json.isEmpty) return const BillCredit();
  return BillCredit(
    applies: boolOf(json['applies']),
    allowed: json['allowed'] == null ? true : boolOf(json['allowed']),
    reason: pick(json, const ['reason'], 'NONE'),
    limit: json['limit'] == null ? null : numOf(json['limit']),
    outstanding: numOf(json['outstanding']),
    unpaid: numOf(json['unpaid']),
    remaining: numOf(json['remaining']),
    newExposure: numOf(json['newExposure']),
    minPay: numOf(json['minPay']),
  );
}

class BillPreview {
  BillPreview({
    required this.entryId,
    required this.serviceNo,
    required this.customerName,
    required this.devices,
    required this.subtotal,
    required this.discount,
    required this.taxRate,
    required this.taxName,
    required this.taxAmount,
    required this.total,
    this.lines = const [],
    this.taxRows = const [],
    this.advanceAvailable = 0,
    this.credit = const BillCredit(),
    this.discountApplyMode = 'BOTH',
  });

  final String entryId;
  final String serviceNo;
  final String customerName;
  final List<PreviewDevice> devices;
  final List<BillLine> lines;
  final List<BillTaxRow> taxRows;
  final double subtotal;
  final double discount;
  final double taxRate;
  final String taxName;
  final double taxAmount;
  final double total;
  final double advanceAvailable;
  final BillCredit credit;
  final String discountApplyMode;

  double get partsAmount => lines
      .where((line) => line.kind == ChargeKind.part)
      .fold(
        0,
        (sum, line) =>
            sum +
            (line.taxableAmount > 0
                ? line.taxableAmount
                : line.unitPrice * line.qty),
      );

  double get serviceAmount => lines
      .where(
        (line) =>
            line.kind != ChargeKind.part && line.kind != ChargeKind.consumable,
      )
      .fold(
        0,
        (sum, line) =>
            sum +
            (line.taxableAmount > 0
                ? line.taxableAmount
                : line.unitPrice * line.qty),
      );
}

class PreviewDevice {
  PreviewDevice({
    required this.deviceId,
    required this.label,
    required this.lines,
    required this.eligible,
    this.reason,
  });

  final String deviceId;
  final String label;
  final List<BillLine> lines;
  final bool eligible;
  final String? reason;
}

class CashReceiptSummary {
  CashReceiptSummary({
    required this.id,
    required this.voucherNo,
    required this.voucherDate,
    required this.party,
    required this.amount,
    this.referenceNo = '',
    this.billNo = '',
  });

  final String id;
  final String voucherNo;
  final DateTime voucherDate;
  final String party;
  final double amount;
  final String referenceNo;
  final String billNo;
}

class BillDetail {
  BillDetail({
    required this.bill,
    required this.customerName,
    required this.serviceNo,
    required this.branchName,
    required this.deviceLabels,
    this.customerPhone = '',
    this.customerAddress = '',
  });

  factory BillDetail.fromJson(Map<String, dynamic> json) =>
      billDetailFromJson(json);

  final ServiceBill bill;
  final String customerName;
  final String serviceNo;
  final String branchName;
  final List<String> deviceLabels;
  final String customerPhone;
  final String customerAddress;
}

class ReadyDevice {
  ReadyDevice({
    required this.id,
    required this.entryId,
    required this.serviceNo,
    required this.label,
    required this.complaint,
    required this.amount,
  });

  final String id;
  final String entryId;
  final String serviceNo;
  final String label;
  final String complaint;
  final double amount;
}

class ReadyCustomerRow {
  ReadyCustomerRow({
    required this.id,
    required this.name,
    required this.code,
    required this.branchId,
    required this.branchName,
    required this.devices,
  });

  final String id;
  final String name;
  final String code;
  final String branchId;
  final String branchName;
  final List<ReadyDevice> devices;

  String get label => code.isEmpty ? name : '$name · $code';
}

ReadyDevice readyDeviceFromJson(Map<String, dynamic> json) {
  return ReadyDevice(
    id: pick(json, const ['itemId', 'deviceId', 'id']),
    entryId: pick(json, const ['entryId', 'serviceEntryId']),
    serviceNo: pick(json, const [
      'entryNo',
      'serviceNo',
      'jobNo',
      'number',
      'code',
    ]),
    label: pick(json, const [
      'deviceLabel',
      'label',
      'modelName',
      'name',
    ], 'Device'),
    complaint: pick(json, const [
      'workLabel',
      'complaint',
      'complaintSummary',
      'description',
    ]),
    amount: numOf(
      json['totalInclTax'] ??
          json['total'] ??
          json['amount'] ??
          json['estimatedAmount'] ??
          json['billAmount'],
    ),
  );
}

ReadyCustomerRow readyCustomerFromJson(
  Map<String, dynamic> json,
  List<ReadyDevice> devices,
) {
  final customer = asMap(json['customer']);
  return ReadyCustomerRow(
    id: pick(json, const ['customerId', 'id'], pick(customer, const ['id'])),
    name: pick(json, const [
      'customerName',
      'fullName',
      'name',
    ], pick(customer, const ['fullName', 'name'], 'Customer')),
    code: pick(json, const [
      'customerCode',
      'code',
    ], pick(customer, const ['code'])),
    branchId: pick(json, const [
      'branchId',
    ], pick(asMap(json['branch']), const ['id'])),
    branchName: pick(json, const [
      'branchName',
    ], pick(asMap(json['branch']), const ['name'])),
    devices: devices,
  );
}

class ReturnEligibility {
  ReturnEligibility({
    required this.deviceId,
    required this.entryId,
    required this.serviceNo,
    required this.customerName,
    required this.deviceLabel,
    required this.paidAmount,
    this.billNo,
    this.completedAt,
  });

  final String deviceId;
  final String entryId;
  final String serviceNo;
  final String customerName;
  final String deviceLabel;
  final String? billNo;
  final double paidAmount;
  final DateTime? completedAt;
}

/// Customer, bill, and device fields for the new-return form.
/// Loaded from the entry, the customer, and the entry's bills.
class ReturnIssue {
  const ReturnIssue({
    required this.id,
    required this.text,
    this.complaintId = '',
    this.resolved = false,
    this.defaultWarranty = 'NOT_COVERED',
  });

  final String id;
  final String text;
  final String complaintId;
  final bool resolved;
  final String defaultWarranty;
}

class ReturnFormFacts {
  ReturnFormFacts({
    required this.eligibility,
    this.customerCode = '',
    this.customerPhone = '',
    this.customerEmail = '',
    this.customerAddress = '',
    this.branchName = '',
    this.billStatus = '',
    this.billTotal = 0,
    this.billPaid = 0,
    this.billDue = 0,
    this.itemNo = '',
    this.serviceTypeId = '',
    this.serviceTypeName = '',
    this.technicianName = '',
    this.complaints = const [],
    this.collectedItems = const [],
    this.billedLines = const [],
  });

  final ReturnEligibility eligibility;
  final String customerCode;
  final String customerPhone;
  final String customerEmail;
  final String customerAddress;
  final String branchName;
  final String billStatus;
  final double billTotal;
  final double billPaid;
  final double billDue;
  final String itemNo;
  final String serviceTypeId;
  final String serviceTypeName;
  final String technicianName;
  final List<ReturnIssue> complaints;
  final List<String> collectedItems;
  final List<({String label, double amount})> billedLines;

  factory ReturnFormFacts.fallback(ReturnEligibility item) {
    return ReturnFormFacts(eligibility: item);
  }
}

QueueSnapshot queueFromResponse({
  required dynamic data,
  required int total,
  required String filter,
}) {
  final root = asMap(data);
  final rows = data is List
      ? mapList(data)
      : mapList(root['rows'] ?? root['items'] ?? data);
  final items = [for (final row in rows) workItemFromJson(row)];
  final counts = <String, int>{};
  final kpis = root['summary'] ?? root['kpis'] ?? root['counts'];
  if (kpis is Map) {
    kpis.forEach((key, value) {
      counts[key.toString()] = value is Map
          ? intOf(value['count'] ?? value['total'])
          : intOf(value);
    });
    const aliases = {
      'incoming': 'INCOMING',
      'active': 'ACTIVE',
      'dueToday': 'DUE_TODAY',
      'overdue': 'OVERDUE',
      'waitingForSpare': 'WAITING_SPARE',
      'completedToday': 'COMPLETED',
    };
    aliases.forEach((from, to) {
      if (counts.containsKey(from)) counts.putIfAbsent(to, () => counts[from]!);
    });
  }
  final payloadTotal = intOf(root['total']);
  counts.putIfAbsent(
    filter,
    () => payloadTotal > 0 ? payloadTotal : (total > 0 ? total : items.length),
  );
  return QueueSnapshot(
    counts: counts,
    items: items,
    unassigned: intOf(root['unassigned']),
  );
}

EntrySummary entrySummaryFromJson(Map<String, dynamic> json) {
  final source = unwrapEntryJson(json);
  final entry = entryFromJson(source);
  final devices = mapList(source['items'] ?? source['devices']);
  final stageRows = devices.isNotEmpty
      ? devices
      : mapList(source['deviceStages']);
  final customer = asMap(source['customer']);
  final branch = asMap(source['branch']);
  final status = entry.cancelled
      ? EntryStatus.cancelled
      : entryStatusFrom(source['status'] ?? source['lifecycle']);
  final snippets = [
    for (final item in stageRows)
      DeviceSnippet(
        id: pick(item, const ['id']),
        label: pick(
          item,
          const ['deviceLabel', 'label', 'primaryDeviceLabel'],
          pick(asMap(item['deviceModel']), const [
            'name',
          ], pick(source, const ['primaryDeviceLabel'], 'Device')),
        ),
        stage: deviceStatusClosed(item['status'])
            ? DeviceStage.completed
            : stageFrom(
                item['currentStage'] ??
                    item['stage'] ??
                    item['workflowStage'] ??
                    item['status'],
              ),
        cantRepair:
            boolOf(item['cantRepair'] ?? item['cannotRepair']) ||
            '${item['status'] ?? ''}'.toUpperCase().contains('CANT_REPAIR'),
        technicianName: pick(item, const ['technicianName']).isEmpty
            ? null
            : pick(item, const ['technicianName']),
      ),
  ];
  final counted = intOf(source['itemCount']);
  return EntrySummary(
    id: entry.id,
    serviceNo: entry.serviceNo,
    customerName: pick(source, const [
      'customerName',
    ], pick(customer, const ['fullName', 'name'], 'Customer')),
    customerPhone: pick(source, const [
      'customerPhone',
      'phone',
    ], pick(customer, const ['mobileNumber', 'phone', 'mobile'])),
    branchId: entry.branchId.isEmpty
        ? pick(branch, const ['id'])
        : entry.branchId,
    branchName: pick(source, const [
      'branchName',
    ], pick(branch, const ['name'])),
    status: status,
    receivedAt: entry.receivedAt,
    estimatedReady: entry.estimatedReady,
    isReturn: entry.isReturn,
    returnOfServiceNo: entry.returnOfServiceNo,
    hasCantRepair:
        boolOf(source['hasCantRepair']) ||
        snippets.any((device) => device.cantRepair),
    deviceCount: counted > 0
        ? counted
        : (snippets.isEmpty ? entry.deviceIds.length : snippets.length),
    devices: snippets,
  );
}

String? _technicianName(Map<String, dynamic> json) {
  final direct = pick(json, const ['technicianName']);
  if (direct.isNotEmpty) return direct;
  final assigned = mapList(json['assignedTechnicians'] ?? json['technicians']);
  if (assigned.isEmpty) return null;
  final name = pick(assigned.first, const ['name', 'fullName']);
  return name.isEmpty ? null : name;
}

EntryDetail entryDetailFromJson(Map<String, dynamic> json) {
  final source = unwrapEntryJson(json);
  final entry = entryFromJson(source);
  final customer = customerFromJson(
    asMap(source['customer']).isEmpty ? source : asMap(source['customer']),
  );
  final branch = branchFromJson(
    asMap(source['branch']).isEmpty
        ? {'id': entry.branchId}
        : asMap(source['branch']),
  );
  final items = mapList(source['items'] ?? source['devices']);
  return EntryDetail(
    entry: entry,
    customer: customer.id.isEmpty
        ? Customer(
            id: entry.customerId,
            code: '',
            name: pick(source, const ['customerName'], 'Customer'),
            phone: pick(
              source,
              const ['customerPhone', 'phone'],
              pick(asMap(source['customer']), const [
                'mobileNumber',
                'phone',
                'mobile',
              ]),
            ),
            createdAt: entry.createdAt,
          )
        : customer,
    branch: branch.id.isEmpty
        ? Branch(
            id: entry.branchId,
            name: pick(source, const ['branchName'], 'Branch'),
            code: '',
          )
        : branch,
    devices: [
      for (final item in items)
        DeviceContext(
          device: deviceFromJson(item, entryId: entry.id),
          model: modelFromJson(
            asMap(item['deviceModel']).isEmpty
                ? {
                    'id': pick(item, const ['deviceModelId']),
                    'name': pick(item, const [
                      'deviceLabel',
                      'deviceModelName',
                    ], 'Device'),
                    'serviceTypeId': pick(item, const ['serviceTypeId']),
                  }
                : asMap(item['deviceModel']),
          ),
          serviceType: serviceTypeFromJson(
            asMap(item['serviceType']).isEmpty
                ? {
                    'id': pick(item, const ['serviceTypeId']),
                    'name': pick(item, const ['serviceTypeName'], 'Service'),
                  }
                : asMap(item['serviceType']),
          ),
          technicianName: _technicianName(item),
          rackName: pick(item, const ['rackName']).isEmpty
              ? null
              : pick(item, const ['rackName']),
          jobSummary: jobSummaryFromJson(item),
          parts: [
            for (final row in mapList(
              firstFilledList([
                item['spares'],
                item['parts'],
                item['issuedSpares'],
                item['plannedSpares'],
              ]),
            ))
              partFromJson(row, deviceId: pick(item, const ['id', 'itemId'])),
          ],
          consumables: [
            for (final row in mapList(
              item['consumables'] ?? item['issuedConsumables'],
            ))
              partFromJson(row, deviceId: pick(item, const ['id', 'itemId'])),
          ],
        ),
    ],
    activities: [
      for (final item in mapList(source['activity'] ?? source['history']))
        activityFromJson(item),
    ],
    bills: [for (final item in mapList(source['bills'])) billFromJson(item)],
    statusCode: pick(source, const ['status', 'lifecycle']),
  );
}

DeviceDetail deviceDetailFromJson(
  Map<String, dynamic> json, {
  List<Map<String, dynamic>> activity = const [],
  List<SpareRequest> spareRequests = const [],
  List<ComplaintRequest> complaintRequests = const [],
  String deviceId = '',
}) {
  final item = asMap(json['item']).isEmpty ? json : asMap(json['item']);
  final entryJson = asMap(json['entry'] ?? item['entry']);
  final entry = entryFromJson(
    entryJson.isEmpty
        ? {
            'id': pick(item, const ['entryId']),
          }
        : entryJson,
  );
  final device = deviceFromJson(item, entryId: entry.id);
  if (device.activity.isEmpty && activity.isNotEmpty) {
    device.activity.addAll(activity.map(activityFromJson));
  }
  applyCantRepairActivity(device, device.activity);
  final customerJson = asMap(json['customer'] ?? entryJson['customer']);
  final branchJson = asMap(json['branch'] ?? entryJson['branch']);
  final id = device.id.isEmpty ? deviceId : device.id;
  return DeviceDetail(
    device: device,
    entry: entry,
    customer: customerFromJson(
      customerJson.isEmpty
          ? {
              'id': entry.customerId,
              'fullName': pick(json, const ['customerName'], 'Customer'),
            }
          : customerJson,
    ),
    branch: branchFromJson(
      branchJson.isEmpty
          ? {
              'id': entry.branchId,
              'name': pick(json, const ['branchName'], 'Branch'),
            }
          : branchJson,
    ),
    model: modelFromJson(
      asMap(item['deviceModel']).isEmpty
          ? {
              'id': device.modelId,
              'name': pick(item, const ['deviceLabel'], 'Device'),
              'serviceTypeId': device.serviceTypeId,
            }
          : asMap(item['deviceModel']),
    ),
    serviceType: serviceTypeFromJson(
      asMap(item['serviceType']).isEmpty
          ? {'id': device.serviceTypeId, 'name': 'Service'}
          : asMap(item['serviceType']),
    ),
    technician: asMap(item['technician']).isEmpty
        ? null
        : userFromJson(asMap(item['technician'])),
    rack: asMap(item['rack']).isEmpty
        ? null
        : rackFromJson(asMap(item['rack'])),
    bill: asMap(json['bill']).isEmpty
        ? null
        : billFromJson(asMap(json['bill'])),
    spareRequests: [
      ...spareRequests.where(
        (request) => request.deviceId == id || request.deviceId.isEmpty,
      ),
      for (final row in mapList(
        firstFilledList([
          json['spareRequests'],
          item['spareRequests'],
          json['requests'],
          item['requests'],
        ]),
      ))
        spareRequestFromJson(row),
    ],
    complaintRequests: [
      ...complaintRequests.where(
        (request) => request.deviceId == id || request.deviceId.isEmpty,
      ),
      for (final row in mapList(
        json['complaintRequests'] ?? item['complaintRequests'],
      ))
        complaintRequestFromJson(row),
    ],
    purchaseRequests: [
      for (final row in mapList(json['purchaseRequests'] ?? item['purchases']))
        purchaseFromJson(row),
    ],
    parts: [
      for (final row in mapList(
        firstFilledList([
          json['spares'],
          item['spares'],
          item['parts'],
          json['plannedSpares'],
          item['plannedSpares'],
        ]),
      ))
        partFromJson(row, deviceId: id),
    ],
  );
}

BillPreview previewFromJson(
  Map<String, dynamic> json, {
  required String entryId,
  required double discount,
}) {
  final topLines = [
    for (final line in mapList(json['lines'])) billLineFromJson(line),
  ];
  final devices = mapList(json['devices'] ?? json['items']);
  final grouped = <String, List<BillLine>>{};
  for (final line in topLines) {
    grouped.putIfAbsent(line.itemId, () => []).add(line);
  }
  return BillPreview(
    entryId: pick(json, const ['entryId'], entryId),
    serviceNo: pick(json, const ['serviceNo', 'number']),
    customerName: pick(json, const [
      'customerName',
    ], pick(asMap(json['customer']), const ['fullName', 'name'])),
    devices: [
      if (devices.isNotEmpty)
        for (final item in devices)
          PreviewDevice(
            deviceId: pick(item, const ['id', 'itemId', 'deviceId']),
            label: pick(item, const ['label', 'deviceLabel'], 'Device'),
            lines: [
              for (final line in mapList(item['lines'])) billLineFromJson(line),
              if (mapList(item['lines']).isEmpty)
                ...grouped[pick(item, const ['id', 'itemId', 'deviceId'])] ??
                    const <BillLine>[],
            ],
            eligible: item['eligible'] == null
                ? !boolOf(item['billed'])
                : boolOf(item['eligible']),
            reason: pick(item, const ['reason', 'blockReason']).isEmpty
                ? null
                : pick(item, const ['reason', 'blockReason']),
          )
      else
        for (final entry in grouped.entries)
          PreviewDevice(
            deviceId: entry.key,
            label: entry.value.isEmpty
                ? 'Device'
                : (entry.value.first.deviceLabel.isEmpty
                      ? 'Device'
                      : entry.value.first.deviceLabel),
            lines: entry.value,
            eligible: true,
          ),
    ],
    lines: topLines.isNotEmpty
        ? topLines
        : [
            for (final item in devices)
              for (final line in mapList(item['lines'])) billLineFromJson(line),
          ],
    taxRows: [
      for (final item in mapList(json['taxRows'] ?? json['taxes']))
        billTaxRowFromJson(item),
    ],
    subtotal: numOf(json['subtotal'] ?? json['subTotal']),
    discount: numOf(json['discount'] ?? json['discountAmount'] ?? discount),
    taxRate: numOf(json['taxRate']),
    taxName: pick(json, const ['taxName'], 'Tax'),
    taxAmount: numOf(json['taxTotal'] ?? json['taxAmount'] ?? json['tax']),
    total: numOf(json['grandTotal'] ?? json['total']),
    advanceAvailable: numOf(json['advanceAvailable']),
    credit: billCreditFromJson(asMap(json['credit'])),
    discountApplyMode: pick(json, const ['discountApplyMode'], 'BOTH'),
  );
}

BillDetail billDetailFromJson(Map<String, dynamic> json) {
  final nested = asMap(json['bill']);
  final source = nested.isEmpty ? json : {...json, ...nested};
  final bill = billFromJson(source);
  final labels = stringList(
    source['deviceLabels'] ??
        source['devices'] ??
        json['deviceLabels'] ??
        json['devices'],
  );
  return BillDetail(
    bill: bill,
    customerName: pick(
      source,
      const ['customerName'],
      pick(asMap(source['customer'] ?? json['customer']), const [
        'fullName',
        'name',
      ], 'Customer'),
    ),
    customerPhone: bill.customerPhone,
    customerAddress: bill.customerAddress,
    serviceNo: pick(
      source,
      const ['serviceNo'],
      pick(asMap(source['entry'] ?? json['entry']), const [
        'serviceNo',
        'entryNo',
      ]),
    ),
    branchName: pick(source, const [
      'branchName',
    ], pick(asMap(source['branch'] ?? json['branch']), const ['name'])),
    deviceLabels: labels.isNotEmpty
        ? labels
        : bill.lines
              .map((line) => line.deviceLabel)
              .where((label) => label.isNotEmpty)
              .toSet()
              .toList(),
  );
}

class EntryBillable {
  EntryBillable({
    required this.id,
    required this.label,
    required this.serviceAmount,
    required this.partsAmount,
    required this.total,
    required this.canBill,
    this.reason = '',
  });

  final String id;
  final String label;
  final double serviceAmount;
  final double partsAmount;
  final double total;
  final bool canBill;
  final String reason;
}

EntryBillable entryBillableFromJson(Map<String, dynamic> json) {
  final item = asMap(json['item']).isEmpty ? json : asMap(json['item']);
  final service = numOf(
    item['serviceCharge'] ??
        item['serviceAmount'] ??
        item['estimatedServiceAmount'] ??
        json['serviceCharge'] ??
        json['serviceAmount'] ??
        json['estimatedServiceAmount'],
  );
  final parts = numOf(
    item['spareAmount'] ??
        item['partsAmount'] ??
        item['estimatedSpareAmount'] ??
        json['spareAmount'] ??
        json['partsAmount'] ??
        json['estimatedSpareAmount'],
  );
  final total = numOf(
    json['total'] ?? json['billAmount'] ?? json['amount'] ?? item['total'],
  );
  final billed = boolOf(json['billed'] ?? item['billed']);
  final canBill = json.containsKey('billable')
      ? boolOf(json['billable'])
      : json.containsKey('canBill')
      ? boolOf(json['canBill'])
      : !billed;
  return EntryBillable(
    id: pick(json, const [
      'itemId',
      'deviceId',
      'id',
    ], pick(item, const ['id', 'itemId'])),
    label: pick(json, const [
      'deviceLabel',
      'label',
    ], pick(item, const ['deviceLabel', 'label'], 'Device')),
    serviceAmount: service,
    partsAmount: parts,
    total: total > 0 ? total : service + parts,
    canBill: canBill,
    reason: pick(json, const ['reason', 'blockReason']),
  );
}

ReturnEligibility eligibilityFromJson(Map<String, dynamic> json) {
  return ReturnEligibility(
    deviceId: pick(json, const ['itemId', 'deviceId', 'id']),
    entryId: pick(json, const ['entryId']),
    serviceNo: pick(json, const ['serviceNo']),
    customerName: pick(json, const ['customerName'], 'Customer'),
    deviceLabel: pick(json, const ['deviceLabel', 'label'], 'Device'),
    billNo: pick(json, const ['billNo']).isEmpty
        ? null
        : pick(json, const ['billNo']),
    paidAmount: numOf(json['paidAmount'] ?? json['paid'] ?? json['total']),
    completedAt: dateOrNull(json['completedAt'] ?? json['deliveredAt']),
  );
}

class WorkflowStage {
  WorkflowStage({
    required this.id,
    required this.name,
    required this.type,
    required this.sortOrder,
    this.key = '',
    this.isStart = false,
    this.deviceCount = 0,
    this.assignmentMode = '',
    this.gate = false,
  });

  final String id;
  final String key;
  final String name;
  final String type;
  final int sortOrder;
  final bool isStart;
  final int deviceCount;
  final String assignmentMode;
  final bool gate;
}

class WorkflowTransition {
  WorkflowTransition({
    required this.id,
    required this.fromStageId,
    required this.toStageId,
    required this.condition,
    this.label,
  });

  final String id;
  final String fromStageId;
  final String toStageId;
  final String condition;
  final String? label;
}

class WorkflowAction {
  WorkflowAction({
    required this.transitionId,
    required this.condition,
    required this.label,
    required this.toStageId,
    required this.toStageType,
    required this.toStageName,
  });

  final String transitionId;
  final String condition;
  final String label;
  final String toStageId;
  final String toStageType;
  final String toStageName;
}

class ServiceTypeFlow {
  ServiceTypeFlow({
    required this.id,
    required this.name,
    required this.stages,
    required this.transitions,
    this.templateName = '',
  });

  final String id;
  final String name;
  final String templateName;
  final List<WorkflowStage> stages;
  final List<WorkflowTransition> transitions;
}

class ItemWorkflow {
  ItemWorkflow({
    required this.itemId,
    required this.status,
    required this.stages,
    required this.actions,
    this.currentStageId = '',
    this.currentStageName = '',
    this.currentStageType = '',
    this.technicianName = '',
  });

  final String itemId;
  final String status;
  final String currentStageId;
  final String currentStageName;
  final String currentStageType;
  final String technicianName;
  final List<WorkflowStage> stages;
  final List<WorkflowAction> actions;
}

class ServiceBookingRecord {
  ServiceBookingRecord({
    required this.id,
    required this.code,
    required this.customerId,
    required this.customer,
    required this.phone,
    required this.device,
    required this.complaint,
    required this.schedule,
    required this.branchId,
    required this.branch,
    required this.status,
    required this.priority,
    this.notes = '',
    this.statusCode = '',
    this.priorityCode = '',
    this.serviceTypeId = '',
    this.brandId = '',
    this.modelId = '',
    this.intakeId = '',
    this.timeSlot = '',
  });

  final String id;
  final String code;
  final String customerId;
  final String customer;
  final String phone;
  final String device;
  final String complaint;
  final String schedule;
  final String branchId;
  final String branch;
  final String status;
  final String priority;
  final String notes;
  final String statusCode;
  final String priorityCode;
  final String serviceTypeId;
  final String brandId;
  final String modelId;
  final String intakeId;
  final String timeSlot;
}

WorkflowStage workflowStageFromJson(Map<String, dynamic> json) {
  final config = asMap(json['config']);
  final assignment = asMap(config['assignment']);
  return WorkflowStage(
    id: pick(json, const ['id']),
    key: pick(json, const ['key']),
    name: pick(json, const ['name'], 'Step'),
    type: pick(json, const ['type']),
    sortOrder: intOf(json['sortOrder']),
    isStart: boolOf(json['isStart']),
    deviceCount: intOf(json['deviceCount']),
    assignmentMode: pick(assignment, const ['mode']),
    gate: boolOf(config['gate']),
  );
}

WorkflowTransition workflowTransitionFromJson(Map<String, dynamic> json) {
  final label = pick(json, const ['label']);
  return WorkflowTransition(
    id: pick(json, const ['id', 'transitionId']),
    fromStageId: pick(json, const ['fromStageId']),
    toStageId: pick(json, const ['toStageId']),
    condition: pick(json, const ['condition']),
    label: label.isEmpty ? null : label,
  );
}

WorkflowAction workflowActionFromJson(Map<String, dynamic> json) {
  return WorkflowAction(
    transitionId: pick(json, const ['transitionId', 'id']),
    condition: pick(json, const ['condition', 'code', 'key']),
    label: pick(json, const [
      'label',
      'name',
    ], pick(json, const ['condition'], 'Continue')),
    toStageId: pick(json, const ['toStageId']),
    toStageType: pick(json, const ['toStageType']),
    toStageName: pick(json, const ['toStageName']),
  );
}

ServiceTypeFlow serviceTypeFlowFromJson(Map<String, dynamic> json) {
  final template = asMap(json['template']);
  final stages = [
    for (final row in mapList(json['stages'])) workflowStageFromJson(row),
  ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  return ServiceTypeFlow(
    id: pick(json, const ['id']),
    name: pick(json, const ['name'], 'Service type'),
    templateName: pick(template, const ['name']),
    stages: stages,
    transitions: [
      for (final row in mapList(json['transitions']))
        workflowTransitionFromJson(row),
    ],
  );
}

ItemWorkflow itemWorkflowFromJson(Map<String, dynamic> json) {
  final current = asMap(json['currentStage']);
  final assigned = mapList(json['assignedTechnicians']);
  final stages = [
    for (final row in mapList(json['stages'])) workflowStageFromJson(row),
  ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  return ItemWorkflow(
    itemId: pick(json, const ['itemId', 'id']),
    status: pick(json, const ['status']),
    currentStageId: pick(current, const ['id']),
    currentStageName: pick(current, const ['name']),
    currentStageType: pick(current, const ['type']),
    technicianName: assigned.isEmpty
        ? ''
        : pick(assigned.first, const ['name', 'fullName']),
    stages: stages,
    actions: [
      for (final row in mapList(json['actions'])) workflowActionFromJson(row),
    ],
  );
}

String bookingStatusLabel(String code) {
  switch (code.toUpperCase()) {
    case 'PENDING':
      return 'Pending';
    case 'CONFIRMED':
      return 'Confirmed';
    case 'IN_PROGRESS':
      return 'In Progress';
    case 'CONVERTED_TO_INTAKE':
    case 'CONVERTED':
      return 'Converted';
    case 'CANCELLED':
      return 'Cancelled';
    case 'COMPLETED':
      return 'Completed';
    default:
      return code.isEmpty ? 'Pending' : code;
  }
}

String bookingPriorityLabel(String code) {
  switch (code.toUpperCase()) {
    case 'LOW':
      return 'Low';
    case 'MEDIUM':
      return 'Medium';
    case 'HIGH':
      return 'High';
    case 'URGENT':
      return 'Urgent';
    default:
      return code.isEmpty ? 'Medium' : code;
  }
}

ServiceBookingRecord bookingFromJson(Map<String, dynamic> json) {
  final customer = asMap(json['customer']);
  final branch = asMap(json['branch']);
  final model = asMap(json['deviceModel'] ?? json['model']);
  final serviceType = asMap(json['serviceType']);
  final complaints = [
    ...stringList(json['complaints']),
    pick(json, const ['complaint', 'complaintText']),
  ].where((text) => text.trim().isNotEmpty).toList();
  final brand = pick(json, const [
    'brand',
  ], pick(model, const ['brand', 'brandName']));
  final modelName = pick(json, const [
    'modelNo',
    'modelName',
  ], pick(model, const ['name']));
  final device = [
    if (brand.isNotEmpty) brand,
    if (modelName.isNotEmpty) modelName,
    if (brand.isEmpty && modelName.isEmpty)
      pick(json, const [
        'itemType',
        'deviceLabel',
        'deviceName',
      ], pick(serviceType, const ['name'], 'Device')),
  ].join(' · ');
  final statusCode = pick(json, const ['status'], 'PENDING');
  final priorityCode = pick(json, const ['priority'], 'MEDIUM');
  return ServiceBookingRecord(
    id: pick(json, const ['id']),
    code: pick(json, const ['bookingNo', 'code', 'number'], 'Booking'),
    customerId: pick(json, const ['customerId'], pick(customer, const ['id'])),
    customer: pick(json, const [
      'customerName',
    ], pick(customer, const ['fullName', 'name'], 'Customer')),
    phone: pick(json, const [
      'customerPhone',
      'phone',
      'mobileNumber',
    ], pick(customer, const ['mobileNumber', 'phone'])),
    device: device,
    complaint: complaints.isEmpty
        ? pick(json, const ['complaints'])
        : complaints.join(', '),
    schedule: [
      pick(json, const ['preferredDate', 'schedule', 'scheduledAt']),
      pick(json, const ['timeSlot']),
    ].where((part) => part.trim().isNotEmpty).join(' · '),
    branchId: pick(json, const ['branchId'], pick(branch, const ['id'])),
    branch: pick(json, const ['branchName'], pick(branch, const ['name'])),
    status: bookingStatusLabel(statusCode),
    priority: bookingPriorityLabel(priorityCode),
    notes: pick(json, const ['notes', 'internalNotes']),
    statusCode: statusCode.toUpperCase(),
    priorityCode: priorityCode.toUpperCase(),
    serviceTypeId: pick(json, const [
      'serviceTypeId',
    ], pick(serviceType, const ['id'])),
    brandId: pick(json, const ['brandId']),
    modelId: pick(json, const [
      'modelId',
      'deviceModelId',
    ], pick(model, const ['id'])),
    intakeId: pick(json, const ['intakeId']),
    timeSlot: pick(json, const ['timeSlot']),
  );
}
