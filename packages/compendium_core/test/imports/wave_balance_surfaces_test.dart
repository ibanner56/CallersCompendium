import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/imports/callersbox_wave_balance.dart'
    show tcbWaveBalanceFrontEnd;
import 'package:test/test.dart';

import '../figures_support.dart';
import 'wave_balance_lines.dart';

/// One reading of a Caller's Box balance-wave line on all three surfaces
/// (#3023): the import, typed entry and Re-check. Before it, import read
/// `Balance wave of four (NR,WL)` as a wave figure while typed entry and
/// Re-check read it as a balance of everyone with the line's words as the note.
/// The lines are the ones `callersbox_wave_balance_codes_test.dart` pins, plus
/// the codes that already decoded.
Future<List<Figure>> _imported(String line) async {
  final payload = jsonEncode({
    'ID': '42',
    'Name': 'Test Dance',
    'Permission': 'full',
    'phrases': [
      {
        'name': 'A1',
        'figures': ['(4) $line'],
      },
    ],
  });
  final adapter = CallersBoxAdapter();
  final discovered = await adapter.discover(ImportRequest(payload: payload));
  final raw = await adapter.fetch(discovered.single);
  return figuresOf(adapter.parse(raw).dance);
}

List<Figure> _typed(String line) => parseFreeTextFigureEntry('(4) $line');

/// Re-check of the line as an import stores it when it stays text.
List<Figure> _rechecked(String line, {ProvenanceSource? source}) =>
    reparseImportGapFigures(
      [customFigure(line, beats: 4, origin: CustomOrigin.importGap)],
      taxonomy: contraTaxonomy,
      source: source ?? ProvenanceSource.callersbox,
    ).figures;

/// What a surface made of a line, comparable: move, params and note.
String _shape(List<Figure> figures) => jsonEncode([
  for (final f in figures)
    {
      'move': f.move,
      // A custom line keeps its text as typed (with the beats prefix) or as
      // stored; that it is custom is the comparison.
      'params': {
        for (final k in f.params.keys.toList()..sort())
          if (!(f.isCustom && k == 'text')) k: f.params[k],
      },
      'note': f.note,
    },
]);

String _describe(List<Figure> fs) => fs
    .map(
      (f) => f.isCustom
          ? 'custom ${f.params['text']}'
          : '${f.move} ${f.params} ${f.note}',
    )
    .join(' | ');

void main() {
  // Codes that decoded before #3023 are held to the same rule: they were the
  // lines the surfaces already disagreed on.
  const earlierLines = <String>[
    'Balance wave of four (NR,WL)',
    'Balance wave of four (NL,MR)',
    'Balance wave of four (N2R,WL)',
    'Balance wave of four (PR,WL) [with N2]',
    'Balance long wave (NL, role2s face in)',
    'Balance long wave (SR, role1s face in)',
    'Balance long wave (N2R,N1L, role2s face in)',
    'Role1s balance wave of two (L;R)',
    'Ones balance wave of two (1R)',
  ];
  final readLines = <String>[
    for (final (line, _) in shortWaveLines) line,
    for (final (line, _) in longWaveLines) line,
    for (final (line, _, _, _) in waveOfTwoLines) line,
    ...earlierLines,
  ];

  group('import, typed entry and Re-check read a balance-wave line alike', () {
    for (final line in readLines) {
      test('"$line"', () async {
        final imported = await _imported(line);
        expect(imported, hasLength(1), reason: line);
        expect(imported.single.isCustom, isFalse, reason: 'import reads it');
        final typed = _typed(line);
        final rechecked = _rechecked(line);
        expect(
          _shape(typed),
          _shape(imported),
          reason: 'typed: ${_describe(typed)}; import: ${_describe(imported)}',
        );
        expect(
          _shape(rechecked),
          _shape(imported),
          reason:
              'Re-check: ${_describe(rechecked)}; import: ${_describe(imported)}',
        );
      });
    }

    test('Re-check reads the line whatever the source', () {
      for (final source in [
        ProvenanceSource.callersbox,
        ProvenanceSource.contradb,
        ProvenanceSource.callersCompanion,
        ProvenanceSource.json,
        null,
      ]) {
        final read = _rechecked(
          'Balance wave of four (SRNL,1R)',
          source: source,
        );
        expect(read.single.move, 'form_short_waves', reason: '$source');
      }
    });
  });

  group(
    'a line no reading holds is read alike by typed entry and Re-check',
    () {
      for (final line in waveBalanceTextLines) {
        test('"$line"', () async {
          final imported = await _imported(line);
          expect(imported.single.isCustom, isTrue, reason: 'import keeps text');
          // Neither later surface may structure a code the import left as text:
          // a wave figure here would be a reading the maintainer did not rule.
          for (final read in [_typed(line), _rechecked(line)]) {
            expect(
              read.any(
                (f) =>
                    (f.move == 'form_short_waves' ||
                        f.move == 'form_long_waves') &&
                    f.params['balance'] == true,
              ),
              isFalse,
              reason: _describe(read),
            );
          }
          expect(_shape(_typed(line)), _shape(_rechecked(line)));
        });
      }
    },
  );

  group('the fan-out the other consumers read through is unchanged', () {
    // CSV, Caller's Companion and export read through the shared list, which
    // did not ask for the reading (#3023): the front end is not in it, so a
    // line read there is the balance of everyone with the line's words as the
    // note, as it was.
    test('the shared list does not hold the front end', () {
      expect(figureFanOutFrontEnds, isNot(contains(tcbWaveBalanceFrontEnd)));
      expect(typedFigureFrontEnds.first, same(tcbWaveBalanceFrontEnd));
      expect(
        typedFigureFrontEnds.skip(1).toList(),
        orderedEquals(figureFanOutFrontEnds),
      );
    });

    for (final line in const [
      'Balance wave of four (SRNL,1R)',
      'Balance long wave (twos face in)',
      'Balance wave of two (PR)',
    ]) {
      test('"$line" reads through the shared list as it did', () {
        final read = parseFigureLineFanOut(line, beats: 4);
        expect(read?.move, isNot(anyOf('form_short_waves', 'form_long_waves')));
        expect(read?.params['who'], isNot('partners'));
      });
    }
  });

  group('lines the front end does not claim read as before', () {
    for (final (line, who) in const [
      ('Balance wave of four', null),
      ('Balance long wave', null),
      ('Partner balance', 'partners'),
      ('Balance', 'everyone'),
    ]) {
      test('"$line" is not a wave figure', () {
        final read = _typed(line);
        expect(
          read.any(
            (f) => f.move == 'form_short_waves' || f.move == 'form_long_waves',
          ),
          isFalse,
          reason: _describe(read),
        );
        if (who != null) expect(read.single.params['who'], who);
      });
    }
  });
}
