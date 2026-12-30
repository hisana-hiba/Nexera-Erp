import 'package:flutter_test/flutter_test.dart';
import 'package:nexera_erp/core/model/collect_bill.dart';
import 'package:nexera_erp/core/model/details.dart';
import 'package:nexera_erp/core/model/entities.dart';

void main() {
  test('billing work maps issued spares and warranty claims', () {
    final work = billingWorkFromJson({
      'spares': [
        {
          'id': 'spare-1',
          'productId': 'prod-1',
          'productName': 'S23 Ultra Display',
          'quantity': 1,
          'unitPrice': 2500,
          'lineTotal': 2500,
        },
      ],
      'warrantyClaims': [
        {
          'sourceId': 'complaint-1',
          'isWarrantyClaim': true,
          'warrantyPeriodValue': 1,
          'warrantyPeriodUnit': 'DAY',
        },
      ],
    });

    expect(work.spares, hasLength(1));
    expect(work.spares.single.productName, 'S23 Ultra Display');
    expect(work.spares.single.unitPrice, 2500);
    expect(work.warrantyClaims.single.sourceId, 'complaint-1');
    expect(work.warrantyClaims.single.isWarrantyClaim, isTrue);
    expect(work.warrantyClaims.single.warrantyPeriodUnit, 'DAY');
  });

  test('warranty until date follows the selected period unit', () {
    final base = DateTime(2026, 12, 23);
    expect(warrantyUntil(base, 1, 'DAY'), DateTime(2026, 12, 24));
    expect(warrantyUntil(base, 1, 'WEEK'), DateTime(2026, 12, 30));
    expect(warrantyUntil(base, 1, 'MONTH'), DateTime(2027, 1, 23));
    expect(warrantyUntil(base, 1, 'YEAR'), DateTime(2027, 12, 23));
  });

  test('preview maps discount apply mode and advance available', () {
    final preview = previewFromJson(
      {
        'subtotal': 550,
        'discountAmount': 0,
        'taxTotal': 0,
        'grandTotal': 550,
        'advanceAvailable': 1000,
        'discountApplyMode': 'BOTH',
        'lines': [
          {
            'kind': 'CHARGE',
            'description': 'Service charge',
            'quantity': 1,
            'unitPrice': 550,
            'taxableAmount': 550,
            'taxAmount': 0,
            'lineTotal': 550,
          },
        ],
      },
      entryId: 'entry-1',
      discount: 0,
    );

    expect(preview.total, 550);
    expect(preview.advanceAvailable, 1000);
    expect(preview.discountApplyMode, 'BOTH');
    expect(preview.serviceAmount, 550);
  });

  test('loyalty and coupon payloads map live eligibility fields', () {
    final offer = loyaltyOfferFromJson({
      'qualified': true,
      'programId': 'prog-1',
      'programName': 'Service rewards',
      'pointValue': 120,
      'maxRedemptionPercent': 10,
    });
    final coupon = serviceCouponFromJson({
      'id': 'coupon-1',
      'name': 'SVC10',
      'discountAmount': 50,
      'minimumBillAmount': 400,
      'status': 'AVAILABLE',
      'eligible': true,
    });

    expect(offer.qualified, isTrue);
    expect(offer.programId, 'prog-1');
    expect(coupon.eligible, isTrue);
    expect(coupon.discountAmount, 50);
  });

  test('entry complaints keep warranty status and collected return flags', () {
    final complaint = complaintFromJson({
      'id': 'complaint-1',
      'text': 'Screen Broken',
      'resolved': true,
      'warrantyStatus': 'COVERED',
      'price': 0,
    });
    final accessory = collectedAccessoryFromJson({
      'id': 'acc-1',
      'name': 'SIM tray',
      'returned': false,
    });

    expect(complaint.warrantyStatus, 'COVERED');
    expect(complaint.resolved, isTrue);
    expect(accessory.returned, isFalse);
  });

  test(
    'posted bill collapses complaint lines into the live service charge',
    () {
      final bill = billFromJson({
        'id': 'bill-14',
        'billNo': 'SVC-0014',
        'entryId': 'entry-14',
        'subtotal': '550.00',
        'taxTotal': '0.00',
        'grandTotal': '550.00',
        'paidTotal': '550.00',
        'dueBalance': '0.00',
        'lines': [
          {
            'itemId': 'device-1',
            'kind': 'COMPLAINT',
            'description': 'Screen Broken',
            'quantity': '1',
            'unitPrice': '0.00',
            'taxableAmount': '0.00',
            'taxAmount': '0.00',
            'lineTotal': '0.00',
          },
          {
            'itemId': 'device-1',
            'kind': 'CHARGE',
            'description': 'Service charge',
            'quantity': '1',
            'unitPrice': '550.00',
            'taxableAmount': '550.00',
            'taxAmount': '0.00',
            'lineTotal': '550.00',
          },
        ],
      });

      final lines = postedBillLines(bill);
      expect(bill.deviceIds, ['device-1']);
      expect(lines, hasLength(1));
      expect(lines.single.label, 'Service charge');
      expect(lines.single.qty, 1);
      expect(lines.single.unitPrice, 550);
      expect(lines.single.amount, 550);
    },
  );
}
