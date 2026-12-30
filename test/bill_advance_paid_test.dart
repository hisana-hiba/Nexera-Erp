import 'package:flutter_test/flutter_test.dart';
import 'package:nexera_erp/core/model/entities.dart';

void main() {
  test('advance applied counts as already paid on a settled bill', () {
    final bill = billFromJson({
      'id': 'a197f711-f0a9-460d-97c0-6a139d7603bb',
      'billNo': 'SVC-0010',
      'status': 'PAID',
      'subtotal': '80000.00',
      'taxTotal': '0.00',
      'grandTotal': '80000.00',
      'advanceApplied': '80000.00',
      'paidTotal': '0.00',
      'dueBalance': '0.00',
      'lines': [],
    });

    expect(bill.total, 80000);
    expect(bill.advanceApplied, 80000);
    expect(bill.paid, 80000);
    expect(bill.outstanding, 0);
    expect(bill.paymentStatus, BillPaymentStatus.paid);
  });

  test('partial advance leaves the remaining bill outstanding', () {
    final bill = billFromJson({
      'id': 'bill-3',
      'billNo': 'SVC-0003',
      'status': 'PARTIALLY_PAID',
      'grandTotal': '460.20',
      'advanceApplied': '100.00',
      'paidTotal': '0.00',
      'dueBalance': '360.20',
    });

    expect(bill.paid, 100);
    expect(bill.outstanding, 360.20);
    expect(bill.paymentStatus, BillPaymentStatus.partial);
  });

  test('cash collected still maps when no advance was applied', () {
    final bill = billFromJson({
      'id': 'bill-7',
      'billNo': 'SVC-0007',
      'status': 'PAID',
      'grandTotal': '157.50',
      'advanceApplied': '0.00',
      'paidTotal': '157.50',
      'dueBalance': '0.00',
    });

    expect(bill.paid, 157.50);
    expect(bill.outstanding, 0);
  });
}
