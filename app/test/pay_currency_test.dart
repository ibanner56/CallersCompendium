import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/editor/pay_currency.dart';
import 'package:compendium_core/compendium_core.dart'
    show parseDanceOrganiserFee;

void main() {
  const none = Locale('xx', 'ZZ');
  test('region wins', () {
    expect(
      defaultPayCurrency(const Locale('en', 'GB'), platformLocale: none),
      'GBP',
    );
    expect(
      defaultPayCurrency(const Locale('de', 'DE'), platformLocale: none),
      'EUR',
    );
  });

  test(
    'language-only locale uses the platform region when languages agree',
    () {
      expect(
        defaultPayCurrency(
          const Locale('en'),
          platformLocale: const Locale('en', 'AU'),
        ),
        'AUD',
      );
    },
  );

  test('a platform region does not override a different app language', () {
    expect(
      defaultPayCurrency(
        const Locale('ja'),
        platformLocale: const Locale('en', 'US'),
      ),
      'JPY',
    );
  });

  test('falls back to USD', () {
    expect(defaultPayCurrency(const Locale('en'), platformLocale: none), 'USD');
  });

  test('choices add an unlisted stored currency once', () {
    expect(payCurrencyChoices('USD'), kPayCurrencyChoices);
    expect(payCurrencyChoices('KWD').last, 'KWD');
  });

  group('payLocaleTag', () {
    test('carries the region from the app locale, or else from the platform '
        'locale when its language agrees', () {
      expect(payLocaleTag(const Locale('en', 'CA')), 'en_CA');
      expect(
        payLocaleTag(
          const Locale('en'),
          platformLocale: const Locale('en', 'US'),
        ),
        'en_US',
      );
      // A French app on an English phone is not in that phone's region.
      expect(
        payLocaleTag(
          const Locale('fr'),
          platformLocale: const Locale('en', 'US'),
        ),
        'fr',
      );
      expect(
        payLocaleTag(const Locale('de'), platformLocale: const Locale('de')),
        'de',
      );
    });

    test('lets a \$ fee read as the region\'s dollar in the app', () {
      final tag = payLocaleTag(
        const Locale('en'),
        platformLocale: const Locale('en', 'US'),
      );
      expect(parseDanceOrganiserFee(r'$100', locale: tag), (
        minorUnits: 10000,
        currency: 'USD',
      ));
    });
  });
}
