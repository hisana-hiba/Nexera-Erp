// import 'package:flutter_test/flutter_test.dart';
// import 'package:nexera_erp/core/model/details.dart';
// import 'package:nexera_erp/core/model/entities.dart';

// void main() {
//   test('preview maps live composed bill lines and totals', () {
//     final preview = previewFromJson(
//       {
//         'itemIds': ['2c2a9b88-1db2-47b0-88c3-27ab0261a107'],
//         'lines': [
//           {
//             'itemId': '2c2a9b88-1db2-47b0-88c3-27ab0261a107',
//             'kind': 'CHARGE',
//             'description': 'Service charge',
//             'quantity': 1,
//             'unitPrice': 80000,
//             'taxableAmount': 80000,
//             'taxAmount': 0,
//             'lineTotal': 80000,
//           },
//         ],
//         'taxRows': [],
//         'subtotal': 80000,
//         'discountAmount': 0,
//         'taxTotal': 0,
//         'grandTotal': 80000,
//         'advanceAvailable': 0,
//         'credit': {
//           'applies': true,
//           'allowed': false,
//           'reason': 'FULL_PAYMENT_REQUIRED',
//           'limit': null,
//           'outstanding': 0,
//           'unpaid': 80000,
//           'remaining': 0,
//           'newExposure': 80000,
//           'minPay': 80000,
//         },
//       },
//       entryId: 'c12484bf-a51a-4820-8e74-6e048feda3cb',
//       discount: 0,
//     );

//     expect(preview.lines, hasLength(1));
//     expect(preview.serviceAmount, 80000);
//     expect(preview.partsAmount, 0);
//     expect(preview.subtotal, 80000);
//     expect(preview.taxAmount, 0);
//     expect(preview.total, 80000);
//     expect(preview.credit.needsCollection, isTrue);
//     expect(preview.credit.minPay, 80000);
//     expect(preview.credit.reason, 'FULL_PAYMENT_REQUIRED');
//   });

//   test('reversed entry bill keeps live header amounts', () {
//     final bill = billFromJson({
//       'id': '11892f65-323c-46a5-9456-ef3e704680f9',
//       'billNo': 'SVC-0009',
//       'status': 'PAID',
//       'subtotal': '0.00',
//       'taxTotal': '0.00',
//       'grandTotal': '0.00',
//       'paidTotal': '0.00',
//       'dueBalance': '0.00',
//       'fullyReversed': true,
//       'lines': [],
//     });

//     expect(bill.fullyReversed, isTrue);
//     expect(bill.total, 0);
//     expect(bill.lines, isEmpty);
//   });

//   test('generated bill maps tax rows and line totals', () {
//     final bill = billFromJson({
//       'id': 'bill-8',
//       'billNo': 'SVC-0008',
//       'subtotal': '2500.00',
//       'taxTotal': '450.00',
//       'grandTotal': '2950.00',
//       'paidTotal': '0.00',
//       'dueBalance': '2950.00',
//       'taxRows': [
//         {
//           'name': 'CGST 9%',
//           'rate': '9.0000',
//           'taxableAmount': '2500.00',
//           'taxAmount': '225.00',
//         },
//         {
//           'name': 'SGST 9%',
//           'rate': '9.0000',
//           'taxableAmount': '2500.00',
//           'taxAmount': '225.00',
//         },
//       ],
//       'lines': [
//         {
//           'itemId': '8dda9a2a-3538-4fc7-9fa4-733087b5c2f6',
//           'kind': 'SPARE',
//           'description': 'S23 Ultra Display',
//           'quantity': '1.00',
//           'unitPrice': '2500.00',
//           'taxableAmount': '2500.00',
//           'taxAmount': '450.00',
//           'lineTotal': '2950.00',
//         },
//       ],
//     });

//     expect(bill.subtotal, 2500);
//     expect(bill.taxAmount, 450);
//     expect(bill.total, 2950);
//     expect(bill.outstanding, 2950);
//     expect(bill.taxRows, hasLength(2));
//     expect(bill.lines.single.label, 'S23 Ultra Display');
//     expect(bill.lines.single.kind, ChargeKind.part);
//   });
// }
