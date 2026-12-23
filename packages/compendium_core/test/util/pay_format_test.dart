import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

void main() {
  group('parsePayMinorUnits', () {
    test('two-decimal currencies', () {
      expect(parsePayMinorUnits('250', 'USD'), 25000);
      expect(parsePayMinorUnits('250.5', 'USD'), 25050);
      expect(parsePayMinorUnits('250.05', 'USD'), 25005);
      expect(parsePayMinorUnits('1,250.00', 'EUR'), 125000);
      expect(parsePayMinorUnits('  .5 ', 'USD'), 50);
      expect(parsePayMinorUnits('0', 'USD'), 0);
      expect(parsePayMinorUnits('7.', 'USD'), 700);
    });

    test('currency exponent decides the fraction length', () {
      expect(parsePayMinorUnits('5000', 'JPY'), 5000);
      expect(parsePayMinorUnits('5000.5', 'JPY'), isNull);
      expect(parsePayMinorUnits('1.234', 'KWD'), 1234);
      expect(parsePayMinorUnits('1.234', 'USD'), isNull);
      expect(parsePayMinorUnits('1.5', 'ZZZ'), 150);
    });

    test('rejects empty, negative and non-numeric input', () {
      for (final bad in ['', '  ', '.', '-5', '+5', '12abc', '1.2.3', 'ten']) {
        expect(parsePayMinorUnits(bad, 'USD'), isNull, reason: bad);
      }
    });

    test('rejects decimal-comma and malformed thousands grouping', () {
      for (final bad in [
        '250,50',
        '1,,250.00',
        '1,25',
        ',250',
        '1,2500',
        '1250,000,0',
        '1,250,',
        '250.5,0',
        '1.250,00',
      ]) {
        expect(parsePayMinorUnits(bad, 'USD'), isNull, reason: bad);
      }
      expect(parsePayMinorUnits('1,250.00', 'USD'), 125000);
      expect(parsePayMinorUnits('12,345,678', 'USD'), 1234567800);
      expect(parsePayMinorUnits('250', 'USD'), 25000);
    });

    group('with acceptDecimalComma', () {
      int? parse(String input, String currency) =>
          parsePayMinorUnits(input, currency, acceptDecimalComma: true);

      test('reads a decimal comma, grouped with points or not', () {
        expect(parse('250,50', 'EUR'), 25050);
        expect(parse('250,5', 'EUR'), 25050);
        expect(parse(' 1.250,50 ', 'EUR'), 125050);
        expect(parse('1.234.567,00', 'EUR'), 123456700);
        expect(parse('1250,5', 'EUR'), 125050);
        expect(parse(',5', 'EUR'), 50);
        expect(parse('7,', 'EUR'), 700);
        expect(parse('1250,500', 'KWD'), 1250500);
      });

      test('keeps the value of every amount read without it', () {
        for (final (input, currency) in [
          ('250', 'EUR'),
          ('250.50', 'EUR'),
          ('1,250', 'EUR'),
          ('1,250.00', 'EUR'),
          ('12,345,678', 'EUR'),
          ('5,000', 'JPY'),
          ('1.234', 'KWD'),
          ('1,234', 'KWD'),
        ]) {
          final plain = parsePayMinorUnits(input, currency);
          expect(plain, isNotNull, reason: input);
          expect(parse(input, currency), plain, reason: '$input $currency');
        }
      });

      test('still rejects malformed amounts', () {
        for (final bad in [
          '',
          ',',
          '-5,50',
          '1,2500',
          '1,,250.00',
          '1.25,50',
          '1.2500,00',
          '1.250',
          '1250.000,00',
          '1,250,',
          '250.5,0',
          '250,5.0',
          '1,2,3',
        ]) {
          expect(parse(bad, 'EUR'), isNull, reason: bad);
        }
        expect(parse('5000,5', 'JPY'), isNull);
        expect(parse('99999999999999999999,00', 'EUR'), isNull);
      });
    });

    test('rejects an amount beyond exact integer range', () {
      expect(parsePayMinorUnits('99999999999999999999', 'USD'), isNull);
    });
  });

  group('formatPayMinorUnits', () {
    test('pads and places the decimal point', () {
      expect(formatPayMinorUnits(25050, 'USD'), '250.50');
      expect(formatPayMinorUnits(5, 'USD'), '0.05');
      expect(formatPayMinorUnits(0, 'USD'), '0.00');
      expect(formatPayMinorUnits(5000, 'JPY'), '5000');
      expect(formatPayMinorUnits(1234, 'KWD'), '1.234');
      expect(formatPayMinorUnits(1, 'KWD'), '0.001');
    });

    test('round-trips through parse', () {
      for (final c in ['USD', 'JPY', 'KWD']) {
        for (final n in [0, 1, 99, 100, 123456]) {
          expect(parsePayMinorUnits(formatPayMinorUnits(n, c), c), n);
        }
      }
    });
  });
}
