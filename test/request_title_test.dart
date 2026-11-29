import 'package:custom_rr/util/request_project.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('detected phone puts the codename in the final parentheses', () {
    expect(
      deviceRequestTitle(brand: 'samsung', model: 'SM-A055F', codename: 'a05m'),
      'Device request: samsung SM-A055F (a05m)',
    );
  });

  test('model parentheses are flattened so the codename stays last', () {
    expect(
      deviceRequestTitle(
        brand: 'motorola',
        model: 'moto g(20)',
        codename: 'java',
      ),
      'Device request: motorola moto g 20 (java)',
    );
  });

  test('model number is bracketed and brand is not repeated', () {
    expect(
      deviceRequestTitle(
        brand: 'Samsung',
        model: 'Samsung Galaxy A05',
        codename: 'a05m',
        modelNumber: 'SM-A055F',
      ),
      'Device request: Samsung Galaxy A05 [SM-A055F] (a05m)',
    );
  });

  test('falls back to the search text when nothing is known', () {
    expect(deviceRequestTitle(query: 'ELA-LX2'), 'Device request: ELA-LX2');
    expect(deviceRequestTitle(), 'Device request: ');
  });
}
