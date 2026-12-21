import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// Perform's "planned N min (…)" readout sits beside the Program and Slot
/// clocks, which read `m:ss`. A split written `(3:5)` read as a clock, and
/// `(5:0)` as five minutes past nothing. In no language may it hold a
/// digit-colon-digit pair, and a readout the footer already scales down on a
/// phone must not grow without bound.
const _maxLength = 28;

void main() {
  test(
    'the planned split is not readable as a clock, in any language',
    () async {
      for (final locale in AppLocalizations.supportedLocales) {
        final l10n = await AppLocalizations.delegate.load(locale);
        for (final (planned, walkthrough, dance) in [(8, 3, 5), (5, 5, 0)]) {
          final text = l10n.performPlannedSplit(planned, walkthrough, dance);
          expect(
            text,
            isNot(matches(RegExp(r'\d\s*[:：]\s*\d'))),
            reason: '$locale: "$text"',
          );
          // Each figure the readout states is still in it.
          for (final n in {planned, walkthrough, dance}) {
            expect(text, contains('$n'), reason: '$locale: "$text"');
          }
          expect(
            text.length,
            lessThanOrEqualTo(_maxLength),
            reason: '$locale: "$text"',
          );
        }
      }
    },
  );
}
