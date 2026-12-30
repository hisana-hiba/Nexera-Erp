import 'entities.dart';
import 'json_values.dart';

/// Issued spare shown on Collect & Bill.
class BillingSpare {
  BillingSpare({
    required this.id,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    this.lineTotal = 0,
  });

  final String id;
  final String productId;
  final String productName;
  final double quantity;
  final double unitPrice;
  final double lineTotal;
}

/// Warranty choice saved independently from bill generation.
class WarrantyClaim {
  WarrantyClaim({
    required this.sourceId,
    required this.isWarrantyClaim,
    this.warrantyPeriodValue,
    this.warrantyPeriodUnit,
  });

  final String sourceId;
  bool isWarrantyClaim;
  int? warrantyPeriodValue;
  String? warrantyPeriodUnit;

  Map<String, dynamic> toJson() => {
        'sourceId': sourceId,
        'isWarrantyClaim': isWarrantyClaim,
        if (isWarrantyClaim && warrantyPeriodValue != null)
          'warrantyPeriodValue': warrantyPeriodValue,
        if (isWarrantyClaim && (warrantyPeriodUnit ?? '').isNotEmpty)
          'warrantyPeriodUnit': warrantyPeriodUnit,
      };
}

/// Work payload used by Collect & Bill.
class BillingWork {
  BillingWork({
    this.spares = const [],
    this.warrantyClaims = const [],
  });

  final List<BillingSpare> spares;
  final List<WarrantyClaim> warrantyClaims;
}

class LoyaltyOffer {
  const LoyaltyOffer({
    this.qualified = false,
    this.programId = '',
    this.programName = '',
    this.pointValue = 0,
    this.maxRedemptionPercent = 0,
  });

  final bool qualified;
  final String programId;
  final String programName;
  final double pointValue;
  final double maxRedemptionPercent;
}

class ServiceCoupon {
  const ServiceCoupon({
    required this.id,
    required this.name,
    required this.discountAmount,
    required this.minimumBillAmount,
    required this.status,
    this.eligible = false,
    this.ineligibilityReason = '',
  });

  final String id;
  final String name;
  final double discountAmount;
  final double minimumBillAmount;
  final String status;
  final bool eligible;
  final String ineligibilityReason;
}

BillingSpare billingSpareFromJson(Map<String, dynamic> json) {
  final qty = numOf(json['quantity'] ?? json['qty'] ?? 1);
  final rate = numOf(json['unitPrice'] ?? json['rate'] ?? json['price']);
  return BillingSpare(
    id: pick(json, const ['id', 'spareId']),
    productId: pick(json, const ['productId']),
    productName: pick(
      json,
      const ['productName', 'name', 'description'],
      pick(asMap(json['product']), const ['name', 'productName'], 'Product'),
    ),
    quantity: qty <= 0 ? 1 : qty,
    unitPrice: rate,
    lineTotal: json['lineTotal'] == null && json['total'] == null
        ? rate * (qty <= 0 ? 1 : qty)
        : numOf(json['lineTotal'] ?? json['total']),
  );
}

WarrantyClaim warrantyClaimFromJson(Map<String, dynamic> json) {
  final period = json['warrantyPeriodValue'];
  final unit = pick(json, const ['warrantyPeriodUnit']);
  return WarrantyClaim(
    sourceId: pick(json, const ['sourceId', 'id']),
    isWarrantyClaim: boolOf(json['isWarrantyClaim']),
    warrantyPeriodValue: period == null ? null : intOf(period),
    warrantyPeriodUnit: unit.isEmpty ? null : unit,
  );
}

BillingWork billingWorkFromJson(Map<String, dynamic> json) {
  final item = asMap(json['item']).isEmpty ? json : asMap(json['item']);
  final spares = mapList(
    firstFilledList([
      json['spares'],
      item['spares'],
      item['issuedSpares'],
    ]),
  );
  final claims = mapList(
    firstFilledList([
      json['warrantyClaims'],
      item['warrantyClaims'],
    ]),
  );
  return BillingWork(
    spares: [
      for (final row in spares)
        if (pick(row, const ['id', 'spareId']).isNotEmpty)
          billingSpareFromJson(row),
    ],
    warrantyClaims: [
      for (final row in claims)
        if (pick(row, const ['sourceId', 'id']).isNotEmpty)
          warrantyClaimFromJson(row),
    ],
  );
}

LoyaltyOffer loyaltyOfferFromJson(Map<String, dynamic> json) {
  return LoyaltyOffer(
    qualified: boolOf(json['qualified']),
    programId: pick(json, const ['programId']),
    programName: pick(json, const ['programName']),
    pointValue: numOf(json['pointValue']),
    maxRedemptionPercent: numOf(json['maxRedemptionPercent']),
  );
}

ServiceCoupon serviceCouponFromJson(Map<String, dynamic> json) {
  return ServiceCoupon(
    id: pick(json, const ['id']),
    name: pick(json, const ['name', 'couponCode'], 'Coupon'),
    discountAmount: numOf(json['discountAmount']),
    minimumBillAmount: numOf(json['minimumBillAmount']),
    status: pick(json, const ['status'], 'AVAILABLE'),
    eligible: json['eligible'] == null ? true : boolOf(json['eligible']),
    ineligibilityReason: pick(json, const ['ineligibilityReason']),
  );
}

DateTime warrantyUntil(DateTime base, int value, String unit) {
  final amount = value < 1 ? 1 : value;
  switch (unit.toUpperCase()) {
    case 'DAY':
      return DateTime(base.year, base.month, base.day + amount);
    case 'WEEK':
      return DateTime(base.year, base.month, base.day + (amount * 7));
    case 'YEAR':
      return DateTime(base.year + amount, base.month, base.day);
    default:
      return DateTime(base.year, base.month + amount, base.day);
  }
}

double roundMoney(double value) => (value * 100).round() / 100;

/// Web posted-bill table: spare lines stay separate; complaint/charge lines
/// collapse into one "Service charge" row using live API amounts.
List<BillLine> postedBillLines(ServiceBill bill) {
  final spares = [
    for (final line in bill.lines)
      if (line.kind == ChargeKind.part) line,
  ];
  final service = [
    for (final line in bill.lines)
      if (line.kind != ChargeKind.part) line,
  ];
  if (service.isEmpty) {
    return spares.isEmpty ? bill.lines : spares;
  }
  var taxable = 0.0;
  var tax = 0.0;
  var total = 0.0;
  for (final line in service) {
    final lineTaxable = line.taxableAmount > 0.0001
        ? line.taxableAmount
        : (line.unitPrice * line.qty);
    taxable += lineTaxable;
    tax += line.taxAmount;
    total +=
        line.amount > 0.0001 ? line.amount : (lineTaxable + line.taxAmount);
  }
  taxable = roundMoney(taxable);
  tax = roundMoney(tax);
  total = roundMoney(total);
  if (taxable <= 0.0001 && tax <= 0.0001 && total <= 0.0001) {
    return [...spares, ...service];
  }
  return [
    ...spares,
    BillLine(
      id: 'service-charge',
      itemId: service.first.itemId,
      label: 'Service charge',
      amount: total > 0.0001 ? total : roundMoney(taxable + tax),
      kind: ChargeKind.labour,
      ledgerCode: service.first.ledgerCode,
      qty: 1,
      unitPrice: taxable,
      taxableAmount: taxable,
      taxAmount: tax,
      deviceLabel: service.first.deviceLabel,
    ),
  ];
}

List<BillLine> warrantyBillLines(ServiceBill bill) => [
      for (final line in bill.lines)
        if (line.isWarrantyClaim) line,
    ];

/// One customer advance receipt on a job card.
class EntryAdvanceRow {
  const EntryAdvanceRow({
    required this.id,
    required this.receiptNo,
    required this.amount,
    required this.remaining,
    required this.status,
  });

  final String id;
  final String receiptNo;
  final double amount;
  final double remaining;
  final String status;
}

/// `GET /service-billing/entries/{id}/advances`
class EntryAdvanceLedger {
  const EntryAdvanceLedger({
    this.collected = 0,
    this.remaining = 0,
    this.advances = const [],
  });

  final double collected;
  final double remaining;
  final List<EntryAdvanceRow> advances;
}

EntryAdvanceRow entryAdvanceRowFromJson(Map<String, dynamic> json) {
  return EntryAdvanceRow(
    id: pick(json, const ['id']),
    receiptNo: pick(json, const ['receiptNo', 'receipt', 'voucherNo']),
    amount: numOf(json['amount'] ?? json['collectedAmount']),
    remaining: numOf(json['remaining'] ?? json['balance']),
    status: pick(json, const ['status'], 'OPEN'),
  );
}

EntryAdvanceLedger entryAdvanceLedgerFromJson(dynamic data) {
  var map = asMap(data);
  if (map['data'] is Map &&
      map['totalCollected'] == null &&
      map['advances'] == null) {
    map = asMap(map['data']);
  }
  final rows = [
    for (final row in mapList(map['advances'] ?? map['items'] ?? map['rows']))
      entryAdvanceRowFromJson(row),
  ];
  final collected = map.containsKey('totalCollected') ||
          map.containsKey('collected') ||
          map.containsKey('collectedAmount')
      ? numOf(
          map['totalCollected'] ?? map['collected'] ?? map['collectedAmount'],
        )
      : rows.fold<double>(0, (sum, row) => sum + row.amount);
  final remaining = map.containsKey('totalRemaining') ||
          map.containsKey('remaining') ||
          map.containsKey('balance')
      ? numOf(map['totalRemaining'] ?? map['remaining'] ?? map['balance'])
      : rows.fold<double>(0, (sum, row) => sum + row.remaining);
  return EntryAdvanceLedger(
    collected: collected,
    remaining: remaining,
    advances: rows,
  );
}

String billStatusLabel(ServiceBill bill) {
  if (bill.fullyReversed) return 'Reversed';
  final status = bill.status.trim();
  if (status.isNotEmpty) return status.replaceAll('_', ' ');
  switch (bill.paymentStatus) {
    case BillPaymentStatus.paid:
      return 'Paid';
    case BillPaymentStatus.partial:
      return 'Partially paid';
    case BillPaymentStatus.unpaid:
      return 'Unpaid';
  }
}
