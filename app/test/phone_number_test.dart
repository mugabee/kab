import 'package:flutter_test/flutter_test.dart';
import 'package:kab/features/auth/phone_number.dart';

void main() {
  group('normalizeRwandanPhone accepts', () {
    test('9 digits', () => expect(normalizeRwandanPhone('780000001'), '+250780000001'));
    test('a leading 0', () => expect(normalizeRwandanPhone('0780000001'), '+250780000001'));
    test('spaces and dashes', () => expect(normalizeRwandanPhone('078 000-0001'), '+250780000001'));
    test('the country code', () => expect(normalizeRwandanPhone('250780000001'), '+250780000001'));
    test('the + country code', () => expect(normalizeRwandanPhone('+250 78 000 0001'), '+250780000001'));
    test('other networks (072, 073, 079)', () {
      expect(normalizeRwandanPhone('0721234567'), '+250721234567');
      expect(normalizeRwandanPhone('0731234567'), '+250731234567');
      expect(normalizeRwandanPhone('0791234567'), '+250791234567');
    });
  });

  group('normalizeRwandanPhone rejects', () {
    test('empty input', () => expect(normalizeRwandanPhone(''), isNull));
    test('too short', () => expect(normalizeRwandanPhone('07800001'), isNull));
    test('too long', () => expect(normalizeRwandanPhone('07800000011'), isNull));
    test('not starting with 7', () => expect(normalizeRwandanPhone('0680000001'), isNull));
    test('letters', () => expect(normalizeRwandanPhone('07800000a1'), isNull));
    test('another country code', () => expect(normalizeRwandanPhone('+254780000001'), isNull));
  });

  test('formatRwandanPhone groups the digits', () {
    expect(formatRwandanPhone('+250780000001'), '+250 780 000 001');
  });
}
