import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/l10n/app_localizations.dart';

// gen-l10n compiles an ARB `=1{...}` branch to intl's `one:`, which French also
// uses for 0. `arb_translate.py validate` refuses a French singular branch that
// spells out "1" with no `=0` branch; this pins the behaviour that rule rests
// on, through the generated code.
void main() {
  final fr = lookupAppLocalizations(const Locale('fr'));

  test('a French count of 0 prints 0, not the 1 of its singular branch', () {
    expect(fr.collectionDanceCount(0), '0 danse');
    expect(fr.collectionDanceCount(1), '1 danse');
    expect(fr.collectionDanceCount(2), '2 danses');
  });

  test('an =0 branch keeps a worded singular for exactly one', () {
    expect(fr.repertoireDanceCalls(0), 'appelée 0 fois');
    expect(fr.repertoireDanceCalls(1), 'appelée une fois');
    expect(fr.suggestionReasonNewMoves(0), '0 nouveaux mouvements ce soir');
    expect(fr.suggestionReasonNewMoves(1), 'Un nouveau mouvement ce soir');
  });
}
