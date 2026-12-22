import 'package:flutter_test/flutter_test.dart';
import 'package:nexera_erp/core/model/details.dart';
import 'package:nexera_erp/core/util/format.dart';

void main() {
  test('job summary maps live service entry item fields', () {
    final summary = jobSummaryFromJson({
      'id': '2c2a9b88-1db2-47b0-88c3-27ab0261a107',
      'deviceModelName': 'S23 Ultra',
      'deviceLabel': null,
      'estimatedServiceAmount': '80000.00',
      'estimatedSpareAmount': '64000.00',
      'isWarrantyService': true,
      'rackName': null,
      'serviceType': {'id': '85eab512-5bd4-4803-b569-fd1070c6e33e', 'name': 'Mobile'},
      'assignedTechnicians': [
        {'id': '00000000-0000-4000-8000-000000000002', 'name': 'Thejas'},
      ],
    });

    expect(summary.deviceName, 'Mobile');
    expect(summary.technicianLabel, 'Thejas');
    expect(summary.serviceEstimate, 80000);
    expect(summary.partsEstimate, 64000);
    expect(summary.deviceEstimate, 144000);
    expect(summary.hasEstimates, isTrue);
    expect(summary.warrantyService, isTrue);
    expect(summary.rackName, isEmpty);
    expect(money(summary.serviceEstimate), '₹80,000.00');
    expect(money(summary.partsEstimate), '₹64,000.00');
    expect(money(summary.deviceEstimate), '₹1,44,000.00');
  });

  test('job summary prefers deviceLabel and hides empty estimates', () {
    final labeled = jobSummaryFromJson({
      'deviceLabel': 'Front desk unit',
      'serviceType': {'name': 'Mobile'},
      'estimatedServiceAmount': 0,
      'estimatedSpareAmount': 0,
      'isWarrantyService': false,
      'rackName': 'A1',
    });

    expect(labeled.deviceName, 'Front desk unit');
    expect(labeled.technicianLabel, 'Not assigned');
    expect(labeled.hasEstimates, isFalse);
    expect(labeled.warrantyService, isFalse);
    expect(labeled.rackName, 'A1');
  });

  test('entry detail keeps job summary on each device', () {
    final detail = entryDetailFromJson({
      'id': 'entry-1',
      'entryNo': 'SVC-13',
      'customer': {'id': 'c1', 'name': 'Thejas', 'mobile': '9876543282'},
      'branch': {'id': 'b1', 'name': 'Main Branch'},
      'items': [
        {
          'id': 'item-1',
          'deviceModelId': 'm1',
          'deviceModelName': 'S23 Ultra',
          'deviceLabel': null,
          'estimatedServiceAmount': '80000.00',
          'estimatedSpareAmount': '64000.00',
          'isWarrantyService': true,
          'serviceType': {'id': 't1', 'name': 'Mobile'},
          'assignedTechnicians': [
            {'id': 'u1', 'name': 'Thejas'},
          ],
        },
      ],
    });

    final summary = detail.devices.single.jobSummary!;
    expect(summary.deviceName, 'Mobile');
    expect(summary.technicianLabel, 'Thejas');
    expect(summary.serviceEstimate, 80000);
    expect(summary.partsEstimate, 64000);
    expect(summary.warrantyService, isTrue);
  });
}
