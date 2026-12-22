import 'package:flutter_test/flutter_test.dart';
import 'package:nexera_erp/features/auth/model/login_state.dart';

void main() {
  test('availability follows the platform flag, not the word available', () {
    final taken = SubdomainAvailability.fromJson({
      'value': 'acme',
      'available': false,
      'reason': 'SUBDOMAIN_TAKEN',
    });
    expect(taken.available, isFalse);
    expect(taken.companyExists, isTrue);

    final open = SubdomainAvailability.fromJson({
      'subdomain': {'value': 'newco', 'available': true},
    });
    expect(open.companyExists, isFalse);
  });
}
