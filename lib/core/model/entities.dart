import 'json_values.dart';

enum DeviceStage {
  serviceEntry,
  incoming,
  repair,
  waitingSpare,
  qualityCheck,
  readyRack,
  collectBill,
  completed,
  cancelled,
}

enum EntryStatus { open, ready, closed, cancelled }

enum ChargeKind { labour, part, consumable, diagnostic, other }

enum ProductKind { spare, consumable }

enum SpareRequestStatus { pending, approved, fulfilled, rejected, cancelled }

enum ComplaintRequestStatus { pending, approved, rejected }

enum PurchaseStatus { submitted, inReview, purchased, fulfilled }

enum BillPaymentStatus { unpaid, partial, paid }

enum AssignmentKind { initial, reassign, handoff }

EntryStatus deriveEntryStatus(Iterable<ServiceDevice> devices) {
  final list = devices.toList();
  if (list.isEmpty) return EntryStatus.open;
  if (list.every((device) => device.stage == DeviceStage.cancelled)) {
    return EntryStatus.cancelled;
  }
  if (list.every(
    (device) =>
        device.stage == DeviceStage.completed ||
        device.stage == DeviceStage.cancelled,
  )) {
    return EntryStatus.closed;
  }
  final stillWorking = list.any(
    (device) =>
        device.stage == DeviceStage.serviceEntry ||
        device.stage == DeviceStage.incoming ||
        device.stage == DeviceStage.repair ||
        device.stage == DeviceStage.waitingSpare ||
        device.stage == DeviceStage.qualityCheck,
  );
  if (!stillWorking) return EntryStatus.ready;
  return EntryStatus.open;
}

class AppUser {
  AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.branchIds,
    required this.permissions,
    required this.joinedAt,
    this.phone,
    this.employeeCode,
    this.designation,
    List<String>? serviceTypeIds,
  }) : serviceTypeIds = serviceTypeIds ?? [];

  final String id;
  final String name;
  final String email;
  final String role;
  final String? phone;
  final String? employeeCode;
  final String? designation;
  final DateTime joinedAt;
  final List<String> branchIds;
  final List<String> permissions;
  final List<String> serviceTypeIds;

  bool can(String permission) => permissions.contains(permission);

  bool canAny(Iterable<String> codes) => codes.any(can);

  bool get isTechnician => serviceTypeIds.isNotEmpty;
}

class Branch {
  Branch({
    required this.id,
    required this.name,
    required this.code,
    this.documentPrefix,
    this.city,
  });

  final String id;
  final String name;
  final String code;
  final String? documentPrefix;
  final String? city;
}

class Customer {
  Customer({
    required this.id,
    required this.code,
    required this.name,
    required this.phone,
    required this.createdAt,
    this.email = '',
    this.address = '',
    this.gstin = '',
  });

  final String id;
  final String code;
  String name;
  String phone;
  String email;
  String address;
  String gstin;
  final DateTime createdAt;
}

class ServiceType {
  ServiceType({
    required this.id,
    required this.name,
    List<String>? complaintTemplates,
    List<String>? accessoryTemplates,
    List<String>? qcTemplates,
    List<CustomFieldDef>? customFields,
  }) : complaintTemplates = complaintTemplates ?? [],
       accessoryTemplates = accessoryTemplates ?? [],
       qcTemplates = qcTemplates ?? [],
       customFields = customFields ?? [];

  final String id;
  String name;
  List<String> complaintTemplates;
  List<String> accessoryTemplates;
  List<String> qcTemplates;
  List<CustomFieldDef> customFields;
}

class CustomFieldDef {
  CustomFieldDef({
    required this.id,
    required this.label,
    this.required = false,
  });

  final String id;
  String label;
  bool required;
}

class DeviceModel {
  DeviceModel({
    required this.id,
    required this.name,
    required this.serviceTypeId,
    this.brand = '',
    this.brandId = '',
  });

  final String id;
  String name;
  String serviceTypeId;
  String brand;
  String brandId;
}

class ServicePrice {
  ServicePrice({required this.id, required this.modelId, required this.labour});

  final String id;
  String modelId;
  double labour;
}

class CatalogProduct {
  CatalogProduct({
    required this.id,
    required this.name,
    required this.sku,
    required this.kind,
    required this.price,
    required this.stockByBranch,
  });

  final String id;
  String name;
  String sku;
  ProductKind kind;
  double price;
  final Map<String, int> stockByBranch;

  int stockAt(String branchId) => stockByBranch[branchId] ?? 0;
}

class StorageRack {
  StorageRack({
    required this.id,
    required this.branchId,
    required this.name,
    List<String>? shelves,
  }) : shelves = shelves ?? [];

  final String id;
  String branchId;
  String name;
  List<String> shelves;
}

class NumberConfig {
  NumberConfig({
    this.prefix = 'SVC',
    this.nextNumber = 16,
    this.includeBranchPrefix = true,
  });

  String prefix;
  int nextNumber;
  bool includeBranchPrefix;

  String preview(Branch branch) {
    final head = includeBranchPrefix && (branch.documentPrefix ?? '').isNotEmpty
        ? '${branch.documentPrefix}-$prefix'
        : prefix;
    return '$head-$nextNumber';
  }
}

class StickerConfig {
  StickerConfig({
    this.showServiceNo = true,
    this.showCustomer = true,
    this.showDevice = true,
    this.showBranch = true,
    this.showDate = true,
    this.showBarcode = true,
    this.footer = 'Handle with care',
  });

  bool showServiceNo;
  bool showCustomer;
  bool showDevice;
  bool showBranch;
  bool showDate;
  bool showBarcode;
  String footer;
}

class LedgerConfig {
  LedgerConfig({
    this.serviceIncomeName = 'Service income',
    this.serviceIncomeCode = '4001',
    this.spareIncomeName = 'Spare parts income',
    this.spareIncomeCode = '4002',
    this.cashName = 'Cash in hand',
    this.cashCode = '1001',
    this.taxName = 'Output GST',
    this.taxRate = 0.18,
    this.autoGenerateOnCollect = false,
  });

  String serviceIncomeName;
  String serviceIncomeCode;
  String spareIncomeName;
  String spareIncomeCode;
  String cashName;
  String cashCode;
  String taxName;
  double taxRate;
  bool autoGenerateOnCollect;

  String ledgerFor(ChargeKind kind) {
    switch (kind) {
      case ChargeKind.part:
      case ChargeKind.consumable:
        return spareIncomeCode;
      case ChargeKind.labour:
      case ChargeKind.diagnostic:
      case ChargeKind.other:
        return serviceIncomeCode;
    }
  }
}

class ActivityEvent {
  ActivityEvent({
    required this.id,
    required this.title,
    required this.detail,
    required this.actor,
    required this.at,
    this.deviceId,
  });

  final String id;
  final String? deviceId;
  final String title;
  final String detail;
  final String actor;
  final DateTime at;
}

class DeviceComplaint {
  DeviceComplaint({
    required this.id,
    required this.title,
    this.resolved = false,
    this.unresolvedReason = '',
    this.addedFromRequest = false,
  });

  final String id;
  String title;
  bool resolved;
  String unresolvedReason;
  bool addedFromRequest;
}

class WorkNote {
  WorkNote({
    required this.id,
    required this.text,
    required this.actor,
    required this.at,
  });

  final String id;
  final String text;
  final String actor;
  final DateTime at;
}

class ServiceCharge {
  ServiceCharge({
    required this.id,
    required this.label,
    required this.amount,
    required this.kind,
    this.qty = 1,
    this.productId,
  });

  final String id;
  String label;
  double amount;
  ChargeKind kind;
  int qty;
  String? productId;
}

class PartIssue {
  PartIssue({
    required this.id,
    required this.deviceId,
    required this.productId,
    required this.productName,
    required this.unitPrice,
    required this.qtyIssued,
    required this.chargeId,
    this.qtyReturned = 0,
  });

  final String id;
  final String deviceId;
  final String productId;
  final String productName;
  final double unitPrice;
  int qtyIssued;
  int qtyReturned;
  final String chargeId;

  int get unused => qtyIssued - qtyReturned;
}

class DecisionRecord {
  DecisionRecord({
    required this.action,
    required this.actor,
    required this.at,
    this.remarks,
  });

  final String action;
  final String actor;
  final String? remarks;
  final DateTime at;
}

class SpareRequest {
  SpareRequest({
    required this.id,
    required this.deviceId,
    required this.productId,
    required this.productName,
    required this.qty,
    required this.requestedById,
    required this.requestedByName,
    required this.createdAt,
    this.status = SpareRequestStatus.pending,
    this.note = '',
    this.rejectionReason,
    this.reviewerRemark,
    this.purchaseRequestId,
    this.serviceNo = '',
    this.deviceLabel = '',
    List<DecisionRecord>? history,
  }) : history = history ?? [];

  final String id;
  final String deviceId;
  final String productId;
  final String productName;
  final int qty;
  SpareRequestStatus status;
  final String requestedById;
  final String requestedByName;
  final DateTime createdAt;
  String note;
  String? rejectionReason;
  String? reviewerRemark;
  String? purchaseRequestId;
  final String serviceNo;
  final String deviceLabel;
  final List<DecisionRecord> history;
}

class ComplaintRequest {
  ComplaintRequest({
    required this.id,
    required this.deviceId,
    required this.title,
    required this.detail,
    required this.requestedById,
    required this.requestedByName,
    required this.createdAt,
    this.status = ComplaintRequestStatus.pending,
    this.serviceNo = '',
    this.deviceLabel = '',
    List<DecisionRecord>? history,
  }) : history = history ?? [];

  final String id;
  final String deviceId;
  String title;
  String detail;
  ComplaintRequestStatus status;
  final String requestedById;
  final String requestedByName;
  final DateTime createdAt;
  String? reviewerRemark;
  final String serviceNo;
  final String deviceLabel;
  final List<DecisionRecord> history;
}

class PurchaseRequest {
  PurchaseRequest({
    required this.id,
    required this.deviceId,
    required this.spareRequestId,
    required this.productName,
    required this.qty,
    required this.requestedByName,
    required this.createdAt,
    this.status = PurchaseStatus.submitted,
  });

  final String id;
  final String deviceId;
  final String spareRequestId;
  final String productName;
  final int qty;
  PurchaseStatus status;
  final String requestedByName;
  final DateTime createdAt;
  String? purchaseVoucherNo;
}

class QcCheck {
  QcCheck({
    required this.id,
    required this.label,
    this.passed,
    this.remark = '',
  });

  final String id;
  final String label;
  bool? passed;
  String remark;
}

class QcSubmission {
  QcSubmission({
    required this.id,
    required this.at,
    required this.passed,
    required this.remarks,
    required this.actor,
    required this.checks,
  });

  final String id;
  final DateTime at;
  final bool passed;
  final String remarks;
  final String actor;
  final List<QcCheck> checks;
}

class ServiceDevice {
  ServiceDevice({
    required this.id,
    required this.entryId,
    required this.modelId,
    required this.serviceTypeId,
    required this.stage,
    this.description = '',
    this.technicianId,
    this.estimate = 0,
    this.spareEstimate = 0,
    this.inWarranty = false,
    this.warrantyNote = '',
    this.diagnosis = '',
    this.assignmentKind = AssignmentKind.initial,
    List<String>? accessories,
    Map<String, String>? customValues,
    List<DeviceComplaint>? complaints,
    List<WorkNote>? notes,
    List<ServiceCharge>? charges,
    List<QcCheck>? qcDraft,
    List<QcSubmission>? qcHistory,
    List<ActivityEvent>? activity,
  }) : accessories = accessories ?? [],
       customValues = customValues ?? {},
       complaints = complaints ?? [],
       notes = notes ?? [],
       charges = charges ?? [],
       qcDraft = qcDraft ?? [],
       qcHistory = qcHistory ?? [],
       activity = activity ?? [];

  final String id;
  final String entryId;
  final String modelId;
  final String serviceTypeId;
  DeviceStage stage;
  String description;
  String? technicianId;
  double estimate;
  double spareEstimate;
  bool inWarranty;
  String warrantyNote;
  String diagnosis;
  AssignmentKind assignmentKind;
  bool cantRepair = false;
  String cantRepairExplanation = '';
  String? rackId;
  String? shelf;
  String? rejectionReason;
  final List<String> accessories;
  final Map<String, String> customValues;
  final List<DeviceComplaint> complaints;
  final List<WorkNote> notes;
  final List<ServiceCharge> charges;
  final List<QcCheck> qcDraft;
  final List<QcSubmission> qcHistory;
  final List<ActivityEvent> activity;

  bool get isTerminal =>
      stage == DeviceStage.completed || stage == DeviceStage.cancelled;
}

class ServiceEntry {
  ServiceEntry({
    required this.id,
    required this.serviceNo,
    required this.branchId,
    required this.customerId,
    required this.receivedAt,
    required this.createdAt,
    this.estimatedReady,
    this.notes = '',
    this.isReturn = false,
    this.returnOfEntryId,
    this.returnOfServiceNo,
    List<String>? deviceIds,
    List<ActivityEvent>? activity,
  }) : deviceIds = deviceIds ?? [],
       activity = activity ?? [];

  final String id;
  final String serviceNo;
  final String branchId;
  final String customerId;
  final DateTime receivedAt;
  final DateTime createdAt;
  DateTime? estimatedReady;
  String notes;
  bool isReturn;
  String? returnOfEntryId;
  String? returnOfServiceNo;
  bool cancelled = false;
  final List<String> deviceIds;
  final List<ActivityEvent> activity;
}

class CashPayment {
  CashPayment({
    required this.id,
    required this.amount,
    required this.at,
    required this.receivedBy,
  });

  final String id;
  final double amount;
  final DateTime at;
  final String receivedBy;
}

class BillTaxRow {
  BillTaxRow({
    required this.name,
    required this.rate,
    required this.taxableAmount,
    required this.taxAmount,
  });

  final String name;
  final double rate;
  final double taxableAmount;
  final double taxAmount;
}

class BillLine {
  BillLine({
    required this.label,
    required this.amount,
    required this.kind,
    required this.ledgerCode,
    this.id = '',
    this.itemId = '',
    this.sourceId = '',
    this.productId = '',
    this.qty = 1,
    this.unitPrice = 0,
    this.taxableAmount = 0,
    this.taxAmount = 0,
    this.deviceLabel = '',
    this.isWarrantyClaim = false,
    this.warrantyPeriodValue,
    this.warrantyPeriodUnit = '',
    this.warrantyValidFrom,
    this.warrantyValidUntil,
  });

  factory BillLine.fromJson(Map<String, dynamic> json) =>
      billLineFromJson(json);

  final String id;
  final String itemId;
  final String sourceId;
  final String productId;
  final String label;
  final double amount;
  final ChargeKind kind;
  final String ledgerCode;
  final int qty;
  final double unitPrice;
  final double taxableAmount;
  final double taxAmount;
  final String deviceLabel;
  final bool isWarrantyClaim;
  final int? warrantyPeriodValue;
  final String warrantyPeriodUnit;
  final DateTime? warrantyValidFrom;
  final DateTime? warrantyValidUntil;
}

class ServiceBill {
  ServiceBill({
    required this.id,
    required this.billNo,
    required this.entryId,
    required this.branchId,
    required this.customerId,
    required this.createdAt,
    required this.taxRate,
    required this.taxName,
    required this.deviceIds,
    required this.lines,
    this.discount = 0,
    this.isServiceBill = true,
    this.apiTotal,
    this.apiPaid,
    this.apiOutstanding,
    this.apiSubtotal,
    this.apiTaxTotal,
    this.status = '',
    this.customerName = '',
    this.customerPhone = '',
    this.customerAddress = '',
    this.voucherId = '',
    this.scope = '',
    this.discountType = '',
    this.discountValue,
    this.discountApplyMode = '',
    this.spareDiscountAmount = 0,
    this.serviceDiscountAmount = 0,
    this.warrantyAdjustmentAmount = 0,
    this.refundTotal = 0,
    this.serviceRefundTotal = 0,
    this.spareRefundTotal = 0,
    this.advanceApplied = 0,
    this.adjustedTotal,
    this.adjustedAmount = 0,
    this.customerCredit = 0,
    this.fullyReversed = false,
    List<BillTaxRow>? taxRows,
    List<CashPayment>? payments,
  }) : taxRows = taxRows ?? [],
       payments = payments ?? [];

  factory ServiceBill.fromJson(Map<String, dynamic> json) => billFromJson(json);

  final String id;
  final String billNo;
  final String entryId;
  final String branchId;
  final String customerId;
  final DateTime createdAt;
  final double taxRate;
  final String taxName;
  final List<String> deviceIds;
  final List<BillLine> lines;
  final double discount;
  final bool isServiceBill;
  final double? apiTotal;
  final double? apiPaid;
  final double? apiOutstanding;
  final double? apiSubtotal;
  final double? apiTaxTotal;
  final String status;
  final String customerName;
  final String customerPhone;
  final String customerAddress;
  final String voucherId;
  final String scope;
  final String discountType;
  final double? discountValue;
  final String discountApplyMode;
  final double spareDiscountAmount;
  final double serviceDiscountAmount;
  final double warrantyAdjustmentAmount;
  final double refundTotal;
  final double serviceRefundTotal;
  final double spareRefundTotal;
  final double advanceApplied;
  final double? adjustedTotal;
  final double adjustedAmount;
  final double customerCredit;
  final bool fullyReversed;
  final List<BillTaxRow> taxRows;
  final List<CashPayment> payments;

  double get subtotal =>
      apiSubtotal ?? lines.fold(0, (sum, line) => sum + line.amount);

  double get taxable => (subtotal - discount).clamp(0, double.infinity);

  double get taxAmount {
    if (apiTaxTotal != null) return apiTaxTotal!;
    if (taxRows.isNotEmpty)
      return taxRows.fold(0, (sum, row) => sum + row.taxAmount);
    return taxable * taxRate;
  }

  double get total => apiTotal ?? (taxable + taxAmount);

  double get paid {
    if (apiPaid != null) return apiPaid!;
    if (apiOutstanding != null && apiTotal != null) {
      final value = apiTotal! - apiOutstanding!;
      return value < 0 ? 0 : value;
    }
    return payments.fold(0, (sum, payment) => sum + payment.amount);
  }

  double get outstanding {
    if (apiOutstanding != null)
      return apiOutstanding! < 0.009 ? 0 : apiOutstanding!;
    final value = total - paid;
    return value < 0.009 ? 0 : value;
  }

  BillPaymentStatus get paymentStatus {
    final text = status.toUpperCase();
    if (text == 'PAID') return BillPaymentStatus.paid;
    if (text.contains('PARTIAL')) return BillPaymentStatus.partial;
    if (text == 'UNPAID' || text == 'DUE') return BillPaymentStatus.unpaid;
    if (paid <= 0.009) return BillPaymentStatus.unpaid;
    if (outstanding <= 0.009) return BillPaymentStatus.paid;
    return BillPaymentStatus.partial;
  }
}

class ServiceReturn {
  ServiceReturn({
    required this.id,
    required this.returnNo,
    required this.originalEntryId,
    required this.originalServiceNo,
    required this.originalDeviceId,
    required this.newEntryId,
    required this.newServiceNo,
    required this.reason,
    required this.complaints,
    required this.underWarranty,
    required this.createdAt,
    required this.actor,
    String? customerName,
    String? deviceLabel,
    String? branchName,
    String? creditNoteNo,
    this.creditNoteTotal,
    this.creditNoteDate,
    this.warrantyNote = '',
    this.partName,
    this.partQty = 0,
    this.partCondition,
    this.refund,
  }) : _customerName = customerName,
       _deviceLabel = deviceLabel,
       _branchName = branchName,
       _creditNoteNo = creditNoteNo;

  final String id;
  final String returnNo;
  final String originalEntryId;
  final String originalServiceNo;
  final String originalDeviceId;
  final String newEntryId;
  final String newServiceNo;
  final String reason;
  final List<String> complaints;
  final bool underWarranty;
  final String warrantyNote;
  final String? partName;
  final int partQty;
  final String? partCondition;
  final double? refund;
  final double? creditNoteTotal;
  final DateTime? creditNoteDate;
  final DateTime createdAt;
  final String actor;
  final String? _customerName;
  final String? _deviceLabel;
  final String? _branchName;
  final String? _creditNoteNo;
  String get customerName => _customerName ?? '';
  String get deviceLabel => _deviceLabel ?? '';
  String get branchName => _branchName ?? '';
  String get creditNoteNo => _creditNoteNo ?? '';

  ServiceReturn withDeviceLabel(String label) {
    return ServiceReturn(
      id: id,
      returnNo: returnNo,
      originalEntryId: originalEntryId,
      originalServiceNo: originalServiceNo,
      originalDeviceId: originalDeviceId,
      newEntryId: newEntryId,
      newServiceNo: newServiceNo,
      reason: reason,
      complaints: complaints,
      underWarranty: underWarranty,
      createdAt: createdAt,
      actor: actor,
      customerName: customerName,
      deviceLabel: label,
      branchName: branchName,
      creditNoteNo: creditNoteNo,
      creditNoteTotal: creditNoteTotal,
      creditNoteDate: creditNoteDate,
      warrantyNote: warrantyNote,
      partName: partName,
      partQty: partQty,
      partCondition: partCondition,
      refund: refund,
    );
  }
}

class AppNotification {
  AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.message,
    required this.type,
    required this.createdAt,
    this.deviceId,
    this.entryId,
    this.billId,
    this.openApprovals = false,
    this.unread = true,
  });

  final String id;
  final String userId;
  final String title;
  final String message;
  final String type;
  final String? deviceId;
  final String? entryId;
  final String? billId;
  final bool openApprovals;
  final DateTime createdAt;
  bool unread;
}

class WorkItem {
  WorkItem({
    required this.deviceId,
    required this.entryId,
    required this.serviceNo,
    required this.customerName,
    required this.deviceLabel,
    required this.complaintSummary,
    required this.stage,
    required this.branchId,
    required this.branchName,
    required this.receivedAt,
    required this.dueToday,
    required this.overdue,
    required this.cantRepair,
    required this.isReturn,
    required this.nextAction,
    required this.searchText,
    this.expectedReady,
    this.technicianName,
  });

  final String deviceId;
  final String entryId;
  final String serviceNo;
  final String customerName;
  final String deviceLabel;
  final String complaintSummary;
  final DeviceStage stage;
  final DateTime? expectedReady;
  final DateTime receivedAt;
  final String branchId;
  final String branchName;
  final bool dueToday;
  final bool overdue;
  final bool cantRepair;
  final bool isReturn;
  final String nextAction;
  final String? technicianName;
  final String searchText;
}

class Credential {
  Credential({
    required this.email,
    required this.password,
    required this.userId,
  });

  final String email;
  final String password;
  final String userId;
}

DeviceStage stageFrom(dynamic value) {
  if (value is Map) {
    final map = Map<String, dynamic>.from(value);
    return stageFrom(map['type'] ?? map['key'] ?? map['name'] ?? map['stage']);
  }
  final text = '${value ?? ''}'.toUpperCase().replaceAll(RegExp(r'[^A-Z]'), '');
  if (text.contains('CANCEL')) return DeviceStage.cancelled;
  if (text.contains('COMPLETE') || text.contains('DELIVER'))
    return DeviceStage.completed;
  if (text.contains('COLLECT') ||
      text.contains('HANDOVER') ||
      text.contains('DELIVERY')) {
    return DeviceStage.collectBill;
  }
  if (text.contains('RACK') || text.contains('READY'))
    return DeviceStage.readyRack;
  if (text.contains('QUALITY') || text.contains('QC'))
    return DeviceStage.qualityCheck;
  if (text.contains('SPARE') || text.contains('WAITING'))
    return DeviceStage.waitingSpare;
  if (text.contains('REPAIR') || text.contains('WORK'))
    return DeviceStage.repair;
  if (text.contains('INCOMING') || text.contains('ASSIGN'))
    return DeviceStage.incoming;
  if (text.contains('INTAKE')) return DeviceStage.serviceEntry;
  return DeviceStage.serviceEntry;
}

String stageLabel(DeviceStage stage) {
  switch (stage) {
    case DeviceStage.serviceEntry:
      return 'Service entry';
    case DeviceStage.incoming:
      return 'Incoming';
    case DeviceStage.repair:
      return 'Repair';
    case DeviceStage.waitingSpare:
      return 'Waiting for spare';
    case DeviceStage.qualityCheck:
      return 'QC';
    case DeviceStage.readyRack:
      return 'Ready';
    case DeviceStage.collectBill:
      return 'Collect & Bill';
    case DeviceStage.completed:
      return 'Delivered';
    case DeviceStage.cancelled:
      return 'Cancelled';
  }
}

EntryStatus entryStatusFrom(dynamic value, {bool cancelled = false}) {
  if (cancelled) return EntryStatus.cancelled;
  final text = '${value ?? ''}'.toUpperCase();
  if (text.contains('CANCEL')) return EntryStatus.cancelled;
  if (text.contains('CLOSE') ||
      text.contains('DELIVER') ||
      text.contains('COMPLETE')) {
    return EntryStatus.closed;
  }
  if (text.contains('READY')) return EntryStatus.ready;
  return EntryStatus.open;
}

String entryStatusLabel(EntryStatus status) {
  switch (status) {
    case EntryStatus.open:
      return 'In progress';
    case EntryStatus.ready:
      return 'Ready';
    case EntryStatus.closed:
      return 'Delivered';
    case EntryStatus.cancelled:
      return 'Cancelled';
  }
}

SpareRequestStatus spareStatusFrom(dynamic value) {
  final text = '${value ?? ''}'.toUpperCase();
  if (text.contains('CANCEL')) return SpareRequestStatus.cancelled;
  if (text.contains('REJECT')) return SpareRequestStatus.rejected;
  if (text.contains('FULFIL')) return SpareRequestStatus.fulfilled;
  if (text.contains('APPROV')) return SpareRequestStatus.approved;
  return SpareRequestStatus.pending;
}

ComplaintRequestStatus complaintStatusFrom(dynamic value) {
  final text = '${value ?? ''}'.toUpperCase();
  if (text.contains('REJECT')) return ComplaintRequestStatus.rejected;
  if (text.contains('APPROV')) return ComplaintRequestStatus.approved;
  return ComplaintRequestStatus.pending;
}

PurchaseStatus purchaseStatusFrom(dynamic value) {
  final text = '${value ?? ''}'.toUpperCase();
  if (text.contains('FULFIL')) return PurchaseStatus.fulfilled;
  if (text.contains('PURCHAS')) return PurchaseStatus.purchased;
  if (text.contains('REVIEW')) return PurchaseStatus.inReview;
  return PurchaseStatus.submitted;
}

ChargeKind chargeKindFrom(dynamic value) {
  final text = '${value ?? ''}'.toUpperCase();
  if (text.contains('PART') || text.contains('SPARE')) return ChargeKind.part;
  if (text.contains('CONSUM')) return ChargeKind.consumable;
  if (text.contains('DIAG')) return ChargeKind.diagnostic;
  if (text.contains('LABOUR') ||
      text.contains('LABOR') ||
      text.contains('SERVICE') ||
      text.contains('CHARGE') ||
      text.contains('COMPLAINT')) {
    return ChargeKind.labour;
  }
  return ChargeKind.other;
}

ProductKind productKindFrom(dynamic value) {
  final text = '${value ?? ''}'.toUpperCase();
  if (text.contains('CONSUM')) return ProductKind.consumable;
  return ProductKind.spare;
}

List<String> permissionList(dynamic value) {
  if (value is List) {
    return [
      for (final item in value)
        if (item is String && item.trim().isNotEmpty)
          item.trim()
        else if (item is Map)
          pick(asMap(item), const ['code', 'key', 'name', 'permission']),
    ].where((item) => item.isNotEmpty).toList();
  }
  if (value is Map) {
    final list = <String>[];
    value.forEach((key, item) {
      if (item is List) {
        list.addAll(permissionList(item));
      } else if (item == true) {
        list.add(key.toString());
      }
    });
    return list;
  }
  return [];
}

AppUser userFromJson(Map<String, dynamic> json) {
  final first = pick(json, const ['firstName', 'first_name']);
  final last = pick(json, const ['lastName', 'last_name']);
  final combined = [first, last].where((part) => part.isNotEmpty).join(' ');
  final branches = json['branches'] ?? json['branchIds'] ?? json['branch_ids'];
  final branchIds = <String>[];
  if (branches is List) {
    for (final item in branches) {
      if (item is Map) {
        final id = pick(asMap(item), const ['id']);
        if (id.isNotEmpty) branchIds.add(id);
      } else if ('$item'.isNotEmpty) {
        branchIds.add('$item');
      }
    }
  }
  final branchId = pick(json, const ['branchId', 'branch_id']);
  if (branchId.isNotEmpty && !branchIds.contains(branchId))
    branchIds.add(branchId);
  final types =
      json['serviceTypes'] ??
      json['serviceTypeIds'] ??
      json['service_type_ids'];
  return AppUser(
    id: pick(json, const ['id', 'userId', '_id']),
    name: pick(json, const [
      'name',
      'fullName',
      'displayName',
    ], combined.isEmpty ? 'User' : combined),
    email: pick(json, const ['email', 'login']),
    role: pick(json, const ['role', 'roleName', 'designation'], 'User'),
    phone: pick(json, const ['phone', 'mobile', 'mobileNumber']).isEmpty
        ? null
        : pick(json, const ['phone', 'mobile', 'mobileNumber']),
    employeeCode:
        pick(json, const ['employeeCode', 'staffId', 'employeeId']).isEmpty
        ? null
        : pick(json, const ['employeeCode', 'staffId', 'employeeId']),
    designation: pick(json, const ['designation', 'title']).isEmpty
        ? null
        : pick(json, const ['designation', 'title']),
    joinedAt: dateOf(
      json['joinedAt'] ?? json['createdAt'] ?? json['created_at'],
    ),
    branchIds: branchIds,
    permissions: permissionList(json['permissions'] ?? json['permissionCodes']),
    serviceTypeIds: [
      for (final item in (types is List ? types : const []))
        if (item is Map) pick(asMap(item), const ['id']) else '$item',
    ].where((id) => id.isNotEmpty).toList(),
  );
}

Branch branchFromJson(Map<String, dynamic> json) {
  return Branch(
    id: pick(json, const ['id']),
    name: pick(json, const ['name', 'branchName'], 'Branch'),
    code: pick(json, const ['code', 'branchCode']),
    documentPrefix: pick(json, const ['documentPrefix', 'prefix']).isEmpty
        ? null
        : pick(json, const ['documentPrefix', 'prefix']),
    city: pick(json, const ['city']).isEmpty
        ? null
        : pick(json, const ['city']),
  );
}

Customer customerFromJson(Map<String, dynamic> json) {
  return Customer(
    id: pick(json, const ['id']),
    code: pick(json, const ['code', 'customerCode']),
    name: pick(json, const ['fullName', 'name', 'customerName'], 'Customer'),
    phone: pick(json, const ['mobileNumber', 'phone', 'mobile']),
    email: pick(json, const ['email']),
    address: pick(json, const ['address']),
    gstin: pick(json, const ['taxNumber', 'gstin', 'gst']),
    createdAt: dateOf(json['createdAt'] ?? json['created_at']),
  );
}

ServiceType serviceTypeFromJson(Map<String, dynamic> json) {
  final complaints = json['complaints'] ?? json['complaintTemplates'];
  final accessories =
      json['collectedItems'] ??
      json['accessories'] ??
      json['accessoryTemplates'];
  final qc = json['qcCriteria'] ?? json['qcTemplates'];
  final fields = json['customFields'];
  return ServiceType(
    id: pick(json, const ['id']),
    name: pick(json, const ['name'], 'Service'),
    complaintTemplates: stringList(complaints),
    accessoryTemplates: stringList(accessories),
    qcTemplates: stringList(qc),
    customFields: [
      for (final item in mapList(fields))
        CustomFieldDef(
          id: pick(item, const ['id']),
          label: pick(item, const ['label', 'name'], 'Field'),
          required: boolOf(item['required'] ?? item['isRequired']),
        ),
    ],
  );
}

DeviceModel modelFromJson(Map<String, dynamic> json) {
  return DeviceModel(
    id: pick(json, const ['id']),
    name: pick(json, const ['name', 'modelName'], 'Device'),
    serviceTypeId: pick(json, const ['serviceTypeId', 'typeId']),
    brand: pick(json, const ['brand', 'brandName']),
    brandId: pick(json, const ['brandId']),
  );
}

ServicePrice priceFromJson(Map<String, dynamic> json) {
  return ServicePrice(
    id: pick(json, const ['id']),
    modelId: pick(json, const ['modelId', 'deviceModelId']),
    labour: numOf(
      json['labour'] ??
          json['labor'] ??
          json['amount'] ??
          json['price'] ??
          json['serviceCharge'],
    ),
  );
}

CatalogProduct productFromJson(Map<String, dynamic> json) {
  final stock = <String, int>{};
  final raw =
      json['stockByBranch'] ??
      json['balances'] ??
      json['warehouses'] ??
      json['stock'];
  if (raw is Map) {
    raw.forEach((key, value) {
      if (value is Map) {
        stock[key.toString()] = intOf(
          value['quantity'] ?? value['available'] ?? value['onHand'],
        );
      } else {
        stock[key.toString()] = intOf(value);
      }
    });
  } else if (raw is List) {
    for (final item in raw.whereType<Map>()) {
      final map = asMap(item);
      final branch = pick(map, const ['branchId', 'warehouseId']);
      if (branch.isNotEmpty) {
        stock[branch] = intOf(
          map['quantity'] ?? map['available'] ?? map['onHand'],
        );
      }
    }
  }
  final branchId = pick(json, const ['branchId']);
  if (branchId.isNotEmpty && !stock.containsKey(branchId)) {
    stock[branchId] = intOf(
      json['availableQty'] ??
          json['quantity'] ??
          json['stockQty'] ??
          json['stock'],
    );
  } else if (stock.isEmpty && json['stock'] != null) {
    stock[''] = intOf(json['stock']);
  }
  return CatalogProduct(
    id: pick(json, const ['id', 'productId']),
    name: pick(json, const ['name', 'productName'], 'Product'),
    sku: pick(json, const ['sku', 'code']),
    kind: productKindFrom(json['kind'] ?? json['type'] ?? json['productType']),
    price: numOf(
      json['price'] ??
          json['sellingPrice'] ??
          json['rate'] ??
          json['unitPrice'],
    ),
    stockByBranch: stock,
  );
}

StorageRack rackFromJson(Map<String, dynamic> json) {
  final shelves = json['shelves'];
  return StorageRack(
    id: pick(json, const ['id']),
    branchId: pick(json, const ['branchId']),
    name: pick(json, const ['name'], 'Rack'),
    shelves: shelves is List
        ? [
            for (final item in shelves)
              if (item is Map)
                pick(asMap(item), const ['name', 'label'])
              else
                '$item',
          ].where((item) => item.isNotEmpty).toList()
        : stringList(shelves),
  );
}

NumberConfig numberConfigFromJson(Map<String, dynamic> json) {
  return NumberConfig(
    prefix: pick(json, const ['prefix', 'servicePrefix'], 'SVC'),
    nextNumber: intOf(
      json['nextNumber'] ?? json['next'] ?? json['sequence'] ?? 1,
    ),
    includeBranchPrefix: boolOf(
      json['includeBranchPrefix'] ?? json['useBranchPrefix'] ?? true,
    ),
  );
}

StickerConfig stickerFromJson(Map<String, dynamic> json) {
  bool flag(String key, bool fallback) =>
      json.containsKey(key) ? boolOf(json[key]) : fallback;
  return StickerConfig(
    showServiceNo: flag('showServiceNo', true),
    showCustomer: flag('showCustomer', true),
    showDevice: flag('showDevice', true),
    showBranch: flag('showBranch', true),
    showDate: flag('showDate', true),
    showBarcode: flag('showBarcode', true),
    footer: pick(json, const ['footer'], 'Handle with care'),
  );
}

LedgerConfig ledgerFromJson(Map<String, dynamic> json) {
  final service = asMap(json['serviceIncome'] ?? json['service']);
  final spare = asMap(json['spareIncome'] ?? json['spare']);
  final cash = asMap(json['cash']);
  final tax = asMap(json['tax']);
  return LedgerConfig(
    serviceIncomeName: pick(service, const [
      'name',
    ], pick(json, const ['serviceIncomeName'], 'Service income')),
    serviceIncomeCode: pick(service, const [
      'code',
    ], pick(json, const ['serviceIncomeCode'], '')),
    spareIncomeName: pick(spare, const [
      'name',
    ], pick(json, const ['spareIncomeName'], 'Spare parts income')),
    spareIncomeCode: pick(spare, const [
      'code',
    ], pick(json, const ['spareIncomeCode'], '')),
    cashName: pick(cash, const [
      'name',
    ], pick(json, const ['cashName'], 'Cash')),
    cashCode: pick(cash, const ['code'], pick(json, const ['cashCode'], '')),
    taxName: pick(tax, const ['name'], pick(json, const ['taxName'], 'Tax')),
    taxRate: numOf(tax['rate'] ?? json['taxRate']),
    autoGenerateOnCollect: boolOf(json['autoGenerateOnCollect']),
  );
}

ActivityEvent activityFromJson(Map<String, dynamic> json) {
  final actor = asMap(
    json['actor'] ?? json['user'] ?? json['performedBy'] ?? json['createdBy'],
  );
  final from = pick(json, const ['fromStage', 'from']);
  final to = pick(json, const ['toStage', 'to']);
  final stage = [from, to].where((part) => part.isNotEmpty).join(' → ');
  final title = pick(json, const [
    'title',
    'summary',
    'action',
    'event',
    'label',
    'message',
    'kind',
    'type',
  ], 'Update');
  var detail = pick(json, const [
    'detail',
    'description',
    'note',
    'text',
    'remarks',
    'message',
  ]);
  if (detail == title) detail = '';
  if (stage.isNotEmpty && !detail.contains(stage)) {
    detail = detail.isEmpty ? stage : '$detail\n$stage';
  }
  return ActivityEvent(
    id: pick(json, const ['id']),
    title: title,
    detail: detail,
    actor: actor.isEmpty
        ? pick(json, const [
            'actorName',
            'userName',
            'performedByName',
            'createdByName',
            'by',
            'actor',
          ], 'System')
        : pick(actor, const ['name', 'fullName'], 'System'),
    at: dateOf(
      json['occurredAt'] ??
          json['at'] ??
          json['createdAt'] ??
          json['timestamp'] ??
          json['updatedAt'],
    ),
    deviceId: pick(json, const ['deviceId', 'itemId', 'serviceItemId']).isEmpty
        ? null
        : pick(json, const ['deviceId', 'itemId', 'serviceItemId']),
  );
}

DeviceComplaint complaintFromJson(Map<String, dynamic> json) {
  return DeviceComplaint(
    id: pick(json, const ['id']),
    title: pick(json, const [
      'text',
      'title',
      'name',
      'complaint',
    ], 'Complaint'),
    resolved: boolOf(json['resolved'] ?? json['isResolved']),
    unresolvedReason: pick(json, const ['note', 'notes', 'unresolvedReason']),
    addedFromRequest: boolOf(json['addedFromRequest'] ?? json['fromRequest']),
  );
}

WorkNote noteFromJson(Map<String, dynamic> json) {
  return WorkNote(
    id: pick(json, const ['id']),
    text: pick(json, const ['note', 'text', 'description']),
    actor: pick(json, const ['actor', 'actorName', 'userName'], 'Technician'),
    at: dateOf(json['at'] ?? json['createdAt']),
  );
}

ServiceCharge chargeFromJson(Map<String, dynamic> json) {
  return ServiceCharge(
    id: pick(json, const ['id']),
    label: pick(json, const ['label', 'description', 'name'], 'Charge'),
    amount: numOf(json['amount'] ?? json['total'] ?? json['rate']),
    kind: chargeKindFrom(json['kind'] ?? json['type']),
    qty: intOf(json['qty'] ?? json['quantity'] ?? 1),
    productId: pick(json, const ['productId']).isEmpty
        ? null
        : pick(json, const ['productId']),
  );
}

PartIssue partFromJson(Map<String, dynamic> json, {String deviceId = ''}) {
  return PartIssue(
    id: pick(json, const ['id', 'spareId']),
    deviceId: pick(json, const ['deviceId', 'itemId'], deviceId),
    productId: pick(json, const ['productId']).isNotEmpty
        ? pick(json, const ['productId'])
        : pick(asMap(json['product']), const ['id', 'productId']),
    productName: pick(json, const [
      'productName',
      'name',
      'description',
      'product',
    ], pick(asMap(json['product']), const ['name', 'productName', 'label'], 'Part')),
    unitPrice: numOf(
      json['unitPrice'] ??
          json['rate'] ??
          json['price'] ??
          json['estimatedUnitPrice'],
    ),
    qtyIssued: () {
      final qty = numOf(
        json['quantity'] ?? json['qtyIssued'] ?? json['qty'] ?? 1,
      );
      return qty <= 0 ? 1 : qty.round();
    }(),
    chargeId: pick(json, const ['chargeId']),
    qtyReturned: intOf(json['qtyReturned'] ?? json['returnedQuantity']),
  );
}

DecisionRecord decisionFromJson(Map<String, dynamic> json) {
  return DecisionRecord(
    action: pick(json, const ['action', 'status', 'type'], 'Update'),
    actor: pick(json, const ['actor', 'actorName'], 'User'),
    at: dateOf(json['at'] ?? json['createdAt']),
    remarks: pick(json, const ['remarks', 'note', 'reason']).isEmpty
        ? null
        : pick(json, const ['remarks', 'note', 'reason']),
  );
}

SpareRequest spareRequestFromJson(Map<String, dynamic> json) {
  return SpareRequest(
    id: pick(json, const ['id']),
    deviceId: pick(json, const ['itemId', 'deviceId', 'serviceItemId']),
    productId: pick(json, const ['productId']),
    productName: pick(json, const [
      'productName',
      'description',
      'name',
    ], 'Spare'),
    qty: intOf(json['quantity'] ?? json['qty'] ?? 1),
    requestedById: pick(json, const ['requestedById', 'createdById']),
    requestedByName: pick(json, const [
      'requestedByName',
      'createdByName',
      'requestedBy',
    ], 'Technician'),
    createdAt: dateOf(json['createdAt']),
    status: spareStatusFrom(json['status']),
    note: pick(json, const ['note', 'description']),
    serviceNo: pick(json, const ['serviceNo']),
    deviceLabel: pick(json, const ['deviceLabel', 'deviceName']),
    rejectionReason: pick(json, const ['rejectionReason', 'reason']).isEmpty
        ? null
        : pick(json, const ['rejectionReason', 'reason']),
    reviewerRemark: pick(json, const ['reviewerRemark', 'remarks']).isEmpty
        ? null
        : pick(json, const ['reviewerRemark', 'remarks']),
    purchaseRequestId:
        pick(json, const ['purchaseRequestId', 'purchaseVoucherId']).isEmpty
        ? null
        : pick(json, const ['purchaseRequestId', 'purchaseVoucherId']),
    history: [
      for (final item in mapList(json['history'])) decisionFromJson(item),
    ],
  );
}

ComplaintRequest complaintRequestFromJson(Map<String, dynamic> json) {
  final request = ComplaintRequest(
    id: pick(json, const ['id']),
    deviceId: pick(json, const ['itemId', 'deviceId', 'serviceItemId']),
    title: pick(json, const ['text', 'title', 'name'], 'Complaint'),
    detail: pick(json, const ['note', 'detail', 'description']),
    requestedById: pick(json, const ['requestedById', 'createdById']),
    requestedByName: pick(json, const [
      'requestedByName',
      'createdByName',
    ], 'Technician'),
    createdAt: dateOf(json['createdAt']),
    status: complaintStatusFrom(json['status']),
    serviceNo: pick(json, const ['serviceNo']),
    deviceLabel: pick(json, const ['deviceLabel', 'deviceName']),
    history: [
      for (final item in mapList(json['history'])) decisionFromJson(item),
    ],
  );
  request.reviewerRemark =
      pick(json, const ['reviewerRemark', 'remarks']).isEmpty
      ? null
      : pick(json, const ['reviewerRemark', 'remarks']);
  return request;
}

PurchaseRequest purchaseFromJson(Map<String, dynamic> json) {
  final request = PurchaseRequest(
    id: pick(json, const ['id']),
    deviceId: pick(json, const ['itemId', 'deviceId']),
    spareRequestId: pick(json, const ['spareRequestId']),
    productName: pick(json, const ['productName', 'name'], 'Part'),
    qty: intOf(json['quantity'] ?? json['qty'] ?? 1),
    requestedByName: pick(json, const ['requestedByName'], 'Technician'),
    createdAt: dateOf(json['createdAt']),
    status: purchaseStatusFrom(json['status']),
  );
  final voucher = pick(json, const ['purchaseVoucherNo', 'voucherNo']);
  if (voucher.isNotEmpty) request.purchaseVoucherNo = voucher;
  return request;
}

QcCheck qcCheckFromJson(Map<String, dynamic> json) {
  final passed = json['passed'];
  return QcCheck(
    id: pick(json, const ['id', 'criterionId']),
    label: pick(json, const ['label', 'name', 'criterion'], 'Check'),
    passed: passed == null ? null : boolOf(passed),
    remark: pick(json, const ['note', 'remark']),
  );
}

ServiceDevice deviceFromJson(Map<String, dynamic> json, {String entryId = ''}) {
  final currentStage = asMap(json['currentStage']);
  final stageValue =
      json['stage'] ??
      json['workflowStage'] ??
      (currentStage.isEmpty ? null : currentStage) ??
      json['status'];
  final assigned = mapList(json['assignedTechnicians'] ?? json['technicians']);
  final device = ServiceDevice(
    id: pick(json, const ['id', 'itemId']),
    entryId: pick(json, const ['entryId', 'serviceEntryId'], entryId),
    modelId: pick(json, const ['deviceModelId', 'modelId']),
    serviceTypeId: pick(asMap(json['serviceType']), const [
      'id',
    ], pick(json, const ['serviceTypeId', 'typeId'])),
    stage: stageFrom(stageValue),
    description: pick(json, const ['description']),
    technicianId: () {
      final direct = pick(json, const ['technicianId']);
      if (direct.isNotEmpty) return direct;
      if (assigned.isEmpty) return null;
      final id = pick(assigned.first, const ['id']);
      return id.isEmpty ? null : id;
    }(),
    estimate: numOf(
      json['estimatedServiceAmount'] ??
          json['estimate'] ??
          json['serviceCharge'],
    ),
    spareEstimate: numOf(
      json['estimatedSpareAmount'] ?? json['spareAmount'] ?? json['partsAmount'],
    ),
    inWarranty: boolOf(json['isWarrantyService'] ?? json['inWarranty']),
    warrantyNote: pick(json, const ['warrantyNote']),
    diagnosis: pick(json, const ['diagnosis', 'workNote', 'note']),
    accessories: stringList(json['collectedItems'] ?? json['accessories']),
    customValues: {
      for (final item in mapList(json['customFields'] ?? json['customValues']))
        pick(item, const ['id', 'fieldId']): pick(item, const ['value']),
    },
    complaints: [
      for (final item in mapList(json['complaints'])) complaintFromJson(item),
    ],
    notes: [
      for (final item in mapList(json['notes'] ?? json['workNotes']))
        noteFromJson(item),
    ],
    charges: [
      for (final item in mapList(json['charges'])) chargeFromJson(item),
    ],
    qcDraft: [
      for (final item in mapList(
        json['qc'] ?? json['qcDraft'] ?? json['results'],
      ))
        qcCheckFromJson(item),
    ],
    activity: [
      for (final item in mapList(json['activity'])) activityFromJson(item),
    ],
  );
  device.cantRepair = boolOf(json['cantRepair'] ?? json['cannotRepair']);
  device.cantRepairExplanation = pick(json, const [
    'cantRepairExplanation',
    'cannotRepairNote',
  ]);
  device.rackId = pick(json, const ['rackId']).isEmpty
      ? null
      : pick(json, const ['rackId']);
  device.shelf = pick(json, const ['shelf']).isEmpty
      ? null
      : pick(json, const ['shelf']);
  device.rejectionReason = pick(json, const ['rejectionReason']).isEmpty
      ? null
      : pick(json, const ['rejectionReason']);
  return device;
}

ServiceEntry entryFromJson(Map<String, dynamic> json) {
  final items = mapList(json['items'] ?? json['devices']);
  final entry = ServiceEntry(
    id: pick(json, const ['id']),
    serviceNo: pick(json, const [
      'serviceNo',
      'entryNo',
      'number',
      'code',
    ], 'Service'),
    branchId: pick(json, const ['branchId']),
    customerId: pick(json, const ['customerId']),
    receivedAt: dateOf(
      json['entryDate'] ?? json['receivedAt'] ?? json['createdAt'],
    ),
    createdAt: dateOf(json['createdAt'] ?? json['entryDate']),
    estimatedReady: dateOrNull(
      json['estimatedReadyAt'] ?? json['estimatedReady'],
    ),
    notes: pick(json, const ['notes']),
    isReturn: boolOf(json['isReturn'] ?? json['returnOnly']),
    returnOfEntryId:
        pick(json, const ['returnOfEntryId', 'originalEntryId']).isEmpty
        ? null
        : pick(json, const ['returnOfEntryId', 'originalEntryId']),
    returnOfServiceNo:
        pick(json, const ['returnOfServiceNo', 'originalServiceNo']).isEmpty
        ? null
        : pick(json, const ['returnOfServiceNo', 'originalServiceNo']),
    deviceIds: [
      for (final item in items) pick(item, const ['id', 'itemId']),
    ].where((id) => id.isNotEmpty).toList(),
    activity: [
      for (final item in mapList(json['activity'])) activityFromJson(item),
    ],
  );
  entry.cancelled =
      boolOf(json['cancelled']) ||
      '${json['status'] ?? ''}'.toUpperCase().contains('CANCEL');
  return entry;
}

BillTaxRow billTaxRowFromJson(Map<String, dynamic> json) {
  return BillTaxRow(
    name: pick(json, const ['name', 'label', 'taxName'], 'Tax'),
    rate: numOf(json['rate'] ?? json['taxRate']),
    taxableAmount: numOf(json['taxableAmount'] ?? json['taxable']),
    taxAmount: numOf(json['taxAmount'] ?? json['amount'] ?? json['tax']),
  );
}

BillLine billLineFromJson(Map<String, dynamic> json) {
  final quantity = numOf(json['quantity'] ?? json['qty'] ?? 1);
  final period = json['warrantyPeriodValue'];
  return BillLine(
    id: pick(json, const ['id']),
    itemId: pick(json, const ['itemId']),
    sourceId: pick(json, const ['sourceId']),
    productId: pick(json, const ['productId']),
    label: pick(json, const ['description', 'label', 'name'], 'Line'),
    amount: numOf(json['lineTotal'] ?? json['total'] ?? json['amount']),
    kind: chargeKindFrom(json['kind'] ?? json['type']),
    ledgerCode: pick(json, const ['ledgerCode', 'accountCode']),
    qty: quantity <= 0 ? 1 : quantity.round(),
    unitPrice: numOf(json['unitPrice'] ?? json['rate'] ?? json['price']),
    taxableAmount: numOf(json['taxableAmount'] ?? json['taxable']),
    taxAmount: numOf(json['taxAmount'] ?? json['tax']),
    deviceLabel: pick(json, const ['deviceLabel', 'itemLabel']),
    isWarrantyClaim: boolOf(json['isWarrantyClaim']),
    warrantyPeriodValue: period == null ? null : intOf(period),
    warrantyPeriodUnit: pick(json, const ['warrantyPeriodUnit']),
    warrantyValidFrom: dateOrNull(json['warrantyValidFrom']),
    warrantyValidUntil: dateOrNull(json['warrantyValidUntil']),
  );
}

double? _moneyField(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    if (json.containsKey(key) && json[key] != null) return numOf(json[key]);
  }
  return null;
}

ServiceBill billFromJson(Map<String, dynamic> json) {
  return ServiceBill(
    id: pick(json, const ['id']),
    billNo: pick(json, const ['billNo', 'number', 'code'], 'Bill'),
    entryId: pick(json, const ['entryId', 'serviceEntryId']),
    branchId: pick(json, const ['branchId']),
    customerId: pick(json, const ['customerId']),
    createdAt: dateOf(json['billDate'] ?? json['createdAt']),
    taxRate: numOf(json['taxRate'] ?? json['taxPercent']),
    taxName: pick(json, const ['taxName'], 'Tax'),
    deviceIds: stringList(json['itemIds'] ?? json['deviceIds']),
    lines: [
      for (final item in mapList(json['lines'] ?? json['items']))
        billLineFromJson(item),
    ],
    discount: numOf(
      json['discount'] ?? json['discountAmount'] ?? json['discountValue'],
    ),
    isServiceBill: json['isServiceBill'] == null
        ? true
        : boolOf(json['isServiceBill']),
    apiTotal: _moneyField(json, const [
      'grandTotal',
      'total',
      'amount',
      'netAmount',
    ]),
    apiPaid: _moneyField(json, const [
      'paidTotal',
      'paid',
      'paidAmount',
      'collectedAmount',
    ]),
    apiOutstanding: _moneyField(json, const [
      'dueBalance',
      'outstanding',
      'balance',
      'dueAmount',
      'balanceAmount',
    ]),
    apiSubtotal: _moneyField(json, const ['subtotal', 'subTotal']),
    apiTaxTotal: _moneyField(json, const ['taxTotal', 'taxAmount']),
    status: pick(json, const ['status']),
    customerName: pick(json, const [
      'customerName',
    ], pick(asMap(json['customer']), const ['fullName', 'name'])),
    customerPhone: pick(json, const [
      'customerPhone',
      'phone',
    ], pick(asMap(json['customer']), const ['phone', 'mobile'])),
    customerAddress: pick(json, const [
      'customerAddress',
      'address',
    ], pick(asMap(json['customer']), const ['address'])),
    voucherId: pick(json, const ['voucherId']),
    scope: pick(json, const ['scope']),
    discountType: pick(json, const ['discountType']),
    discountValue: _moneyField(json, const ['discountValue']),
    discountApplyMode: pick(json, const ['discountApplyMode']),
    spareDiscountAmount: numOf(json['spareDiscountAmount']),
    serviceDiscountAmount: numOf(json['serviceDiscountAmount']),
    warrantyAdjustmentAmount: numOf(json['warrantyAdjustmentAmount']),
    refundTotal: numOf(json['refundTotal']),
    serviceRefundTotal: numOf(json['serviceRefundTotal']),
    spareRefundTotal: numOf(json['spareRefundTotal']),
    advanceApplied: numOf(json['advanceApplied']),
    adjustedTotal: _moneyField(json, const ['adjustedTotal']),
    adjustedAmount: numOf(json['adjustedAmount']),
    customerCredit: numOf(json['customerCredit']),
    fullyReversed: boolOf(json['fullyReversed']),
    taxRows: [
      for (final item in mapList(json['taxRows'] ?? json['taxes']))
        billTaxRowFromJson(item),
    ],
    payments: [
      for (final item in mapList(
        json['payments'] ?? json['settlements'] ?? json['collections'],
      ))
        CashPayment(
          id: pick(item, const ['id']),
          amount: numOf(item['amount']),
          at: dateOf(item['createdAt'] ?? item['paidAt'] ?? item['at']),
          receivedBy: pick(item, const [
            'receivedBy',
            'createdByName',
          ], 'Cashier'),
        ),
    ],
  );
}

ServiceReturn returnFromJson(Map<String, dynamic> json) {
  final customer = asMap(json['customer']);
  final original = asMap(json['originalEntry'] ?? json['returnOf']);
  final items = mapList(json['items'] ?? json['devices']);
  final complaints = <String>[
    ...stringList(json['complaints']),
    for (final item in items)
      for (final row in mapList(item['complaints']))
        pick(row, const ['text', 'title', 'name', 'complaint']),
  ].where((text) => text.trim().isNotEmpty).toSet().toList();
  final deviceLabel = [
    for (final item in items)
      pick(item, const [
        'deviceLabel',
        'label',
      ], pick(asMap(item['deviceModel']), const ['name'])),
  ].where((label) => label.isNotEmpty).join(', ');
  final rawRefund = json['refund'];
  final refund = asMap(rawRefund);
  final listedRefund =
      numOf(json['serviceRefundTotal']) + numOf(json['spareRefundTotal']);
  final status = pick(json, const ['status']).toUpperCase();
  double? refundAmount;
  if (rawRefund != null || json['refundAmount'] != null) {
    refundAmount = rawRefund is num || rawRefund is String
        ? numOf(rawRefund)
        : numOf(
            refund['serviceAmount'] ??
                refund['amount'] ??
                refund['total'] ??
                json['refundAmount'],
          );
  }
  if ((refundAmount == null || refundAmount == 0) && listedRefund > 0) {
    refundAmount = listedRefund;
  } else if (refundAmount == null && status == 'REFUNDED') {
    final credited = numOf(
      json['creditNoteTotal'] ?? json['paymentVoucherTotal'],
    );
    refundAmount = credited;
  }
  final warrantyText = '${json['warrantyStatus'] ?? ''}'.toUpperCase();
  final primaryDevice = pick(json, const ['primaryDeviceLabel', 'deviceLabel']);
  final branch = asMap(json['branch']);
  final creditNote = asMap(json['creditNote']);
  final creditNoteNo = pick(
    json,
    const ['creditNoteNo', 'creditNoteNumber'],
    pick(creditNote, const ['creditNoteNo', 'number', 'no', 'code', 'entryNo']),
  );
  return ServiceReturn(
    id: pick(json, const ['id']),
    returnNo: pick(json, const ['returnNo', 'entryNo', 'serviceNo', 'number']),
    originalEntryId: pick(json, const [
      'originalEntryId',
      'returnOfEntryId',
    ], pick(original, const ['id'])),
    originalServiceNo: pick(json, const [
      'originalServiceNo',
      'returnOfServiceNo',
      'returnReference',
      'openEntryNo',
    ], pick(original, const ['serviceNo', 'entryNo'])),
    originalDeviceId: pick(json, const ['originalItemId', 'originalDeviceId']),
    newEntryId: pick(json, const ['entryId', 'newEntryId', 'id']),
    newServiceNo: pick(json, const ['serviceNo', 'entryNo', 'newServiceNo']),
    reason: pick(json, const ['reason', 'notes']),
    complaints: complaints,
    underWarranty:
        boolOf(json['underWarranty'] ?? json['isWarranty']) ||
        warrantyText == 'IN_WARRANTY',
    warrantyNote: pick(json, const ['warrantyNote']),
    createdAt: dateOf(json['createdAt'] ?? json['entryDate']),
    actor: pick(json, const [
      'actor',
      'createdByName',
    ], pick(customer, const ['fullName', 'name'], 'User')),
    customerName: pick(json, const [
      'customerName',
    ], pick(customer, const ['fullName', 'name'])),
    deviceLabel: deviceLabel.isEmpty ? primaryDevice : deviceLabel,
    branchName: pick(json, const ['branchName'], pick(branch, const ['name'])),
    creditNoteNo: creditNoteNo.isEmpty
        ? pick(json, const ['entryNo', 'returnNo'])
        : creditNoteNo,
    creditNoteTotal:
        json['creditNoteTotal'] == null &&
            creditNote['total'] == null &&
            creditNote['grandTotal'] == null
        ? null
        : numOf(
            json['creditNoteTotal'] ??
                creditNote['total'] ??
                creditNote['grandTotal'],
          ),
    creditNoteDate: dateOrNull(
      json['creditNoteDate'] ??
          creditNote['date'] ??
          creditNote['creditNoteDate'],
    ),
    refund: refundAmount,
  );
}

AppNotification notificationFromJson(Map<String, dynamic> json) {
  return AppNotification(
    id: pick(json, const ['id']),
    userId: pick(json, const ['userId']),
    title: pick(json, const ['title'], 'Notification'),
    message: pick(json, const ['message', 'body', 'description']),
    type: pick(json, const ['type', 'event'], 'info'),
    createdAt: dateOf(json['createdAt']),
    deviceId: pick(json, const ['itemId', 'deviceId']).isEmpty
        ? null
        : pick(json, const ['itemId', 'deviceId']),
    entryId: pick(json, const ['entryId']).isEmpty
        ? null
        : pick(json, const ['entryId']),
    billId: pick(json, const ['billId']).isEmpty
        ? null
        : pick(json, const ['billId']),
    unread: json.containsKey('readAt')
        ? json['readAt'] == null
        : !boolOf(json['read'] ?? json['isRead']),
  );
}

WorkItem workItemFromJson(Map<String, dynamic> json) {
  final customer = asMap(json['customer']);
  final entry = asMap(json['entry'] ?? json['serviceEntry']);
  final model = asMap(json['deviceModel'] ?? json['model']);
  final stage = stageFrom(
    json['stage'] ?? json['workflowStage'] ?? json['filter'] ?? json['status'],
  );
  final serviceNo = pick(json, const [
    'serviceNo',
  ], pick(entry, const ['serviceNo', 'number']));
  final customerName = pick(json, const [
    'customerName',
  ], pick(customer, const ['fullName', 'name'], 'Customer'));
  final deviceLabel = pick(json, const [
    'deviceLabel',
    'deviceName',
  ], pick(model, const ['name'], pick(json, const ['description'], 'Device')));
  final complaint = pick(json, const [
    'complaintSummary',
    'complaint',
    'description',
  ]);
  final branchName = pick(json, const [
    'branchName',
  ], pick(asMap(json['branch']), const ['name']));
  final due = dateOrNull(
    json['estimatedReadyAt'] ?? json['dueAt'] ?? entry['estimatedReadyAt'],
  );
  final received = dateOf(
    json['receivedAt'] ??
        json['entryDate'] ??
        entry['entryDate'] ??
        json['createdAt'],
  );
  final technician = pick(json, const [
    'technicianName',
  ], pick(asMap(json['technician']), const ['name']));
  return WorkItem(
    deviceId: pick(json, const ['id', 'itemId', 'deviceId']),
    entryId: pick(json, const [
      'entryId',
      'serviceEntryId',
    ], pick(entry, const ['id'])),
    serviceNo: serviceNo,
    customerName: customerName,
    deviceLabel: deviceLabel,
    complaintSummary: complaint,
    stage: stage,
    expectedReady: due,
    receivedAt: received,
    branchId: pick(json, const ['branchId'], pick(entry, const ['branchId'])),
    branchName: branchName,
    dueToday:
        boolOf(json['dueToday']) ||
        (due != null && _sameDay(due, DateTime.now())),
    overdue:
        boolOf(json['overdue']) ||
        (due != null &&
            due.isBefore(DateTime.now()) &&
            stage != DeviceStage.completed),
    cantRepair: boolOf(json['cantRepair'] ?? json['cannotRepair']),
    isReturn: boolOf(json['isReturn']),
    nextAction: pick(json, const ['nextAction'], stageLabel(stage)),
    technicianName: technician.isEmpty ? null : technician,
    searchText: '$serviceNo $customerName $deviceLabel $complaint $branchName'
        .toLowerCase(),
  );
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
