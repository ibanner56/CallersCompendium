import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/imports/callersbox_wave_balance.dart'
    show readsWaveBalance, tcbWaveBalanceFrontEnd, withoutWaveBalanceReading;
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
    for (final (line, _, _, _) in waveInPartLines) line,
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

    test('Re-check reads every line the same whatever the source', () {
      for (final line in readLines) {
        final expected = _shape(_rechecked(line));
        for (final source in [
          ProvenanceSource.contradb,
          ProvenanceSource.callersCompanion,
          ProvenanceSource.json,
          ProvenanceSource.manual,
          null,
        ]) {
          expect(
            _shape(_rechecked(line, source: source)),
            expected,
            reason: '"$line" from $source',
          );
        }
      }
    });
  });

  group(
    "a wave of four whose dancers don't all read is everyone's balance in the "
    'import, typed entry and Re-check alike',
    () {
      for (final line in waveBalanceNoteLines) {
        test('"$line"', () async {
          final imported = await _imported(line);
          expect(imported.single.move, 'balance');
          for (final read in [
            _typed(line),
            _rechecked(line),
            _rechecked(line, source: ProvenanceSource.callersCompanion),
          ]) {
            expect(_shape(read), _shape(imported), reason: _describe(read));
          }
        });
      }
    },
  );

  group(
    'a line no reading holds is read alike by typed entry and Re-check',
    () {
      for (final line in waveBalanceTextLines) {
        test('"$line"', () async {
          final imported = await _imported(line);
          expect(imported.single.isCustom, isTrue, reason: 'import keeps text');
          // Re-check reads a Caller's Box dance's line as that import does (the
          // maintainer, 23 December 2026).
          expect(_rechecked(line).single.isCustom, isTrue);
          // Neither other surface may read a code the import left as text: it
          // is what the shared grammar made of the line before the front end
          // existed (the balance of everyone with the line's words as the
          // note, or text), so a wave figure or a wrong pair balance here
          // would be a reading nobody ruled.
          final shared = parseFigureLineFanOut(
            line,
            beats: 4,
            demoteNoteTails: true,
          );
          final before = [
            shared == null || shared.isCustom
                ? customFigure(line, beats: 4, origin: CustomOrigin.importGap)
                : shared,
          ];
          final rechecked = _rechecked(
            line,
            source: ProvenanceSource.callersCompanion,
          );
          for (final read in [_typed(line), rechecked]) {
            expect(_shape(read), _shape(before), reason: _describe(read));
          }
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

  group(
    'a line the import keeps as text for its context is kept by Re-check',
    () {
      Future<List<Figure>> importedLines(List<String> lines) async {
        final payload = jsonEncode({
          'ID': '42',
          'Name': 'Test Dance',
          'Permission': 'full',
          'phrases': [
            {
              'name': 'A1',
              'figures': ['(4) ${lines[0]}', '(4) ${lines[1]}'],
            },
          ],
        });
        final adapter = CallersBoxAdapter();
        final discovered = await adapter.discover(
          ImportRequest(payload: payload),
        );
        final raw = await adapter.fetch(discovered.single);
        return figuresOf(adapter.parse(raw).dance);
      }

      // The import never promotes a balance straight after a forming line it
      // left whole, which would double the formation; Re-check, which sees the
      // stored figures, must not either.
      for (final (forming, balance) in const [
        ('Form long wave (NR, twos face in)', 'Balance long wave (1R)'),
        (
          'Form long wave (NR, twos face in)',
          'Balance long wave (ones face in)',
        ),
        ('Form a wave of four with zz', 'Balance wave of four (NR,WL)'),
      ]) {
        test('"$forming" then "$balance"', () async {
          final imported = await importedLines([forming, balance]);
          expect(imported, hasLength(2));
          expect(imported.last.isCustom, isTrue, reason: _describe(imported));
          // In a Caller's Box dance, which that import's reader reads, and in
          // any other.
          for (final source in [
            ProvenanceSource.callersbox,
            ProvenanceSource.callersCompanion,
          ]) {
            final rechecked = reparseImportGapFigures(
              imported,
              taxonomy: contraTaxonomy,
              source: source,
            ).figures;
            expect(
              rechecked.last.move,
              isNot(anyOf('form_short_waves', 'form_long_waves')),
              reason: '$source: ${_describe(rechecked)}',
            );
            expect(
              rechecked.where((f) => f.move == 'form_long_waves').length,
              lessThanOrEqualTo(1),
              reason: '$source: ${_describe(rechecked)}',
            );
          }
        });
      }

      // The import reads a top-level line only; a side of a meanwhile stays
      // text, and Re-check of a stored side keeps it so.
      for (final line in const [
        'Balance wave of four (NR,WL) || ones swing',
        'Balance long wave (twos face in) || ones swing',
        'Balance wave of two (PR) || ones swing',
      ]) {
        test('"$line"', () {
          for (final read in [_typed(line), _rechecked(line)]) {
            final sides = [
              for (final f in read)
                if (f.isContainer) ...f.subFigures,
            ];
            expect(
              sides.any(
                (f) =>
                    f.move == 'form_short_waves' || f.move == 'form_long_waves',
              ),
              isFalse,
              reason: _describe(read),
            );
          }
        });
      }
    },
  );

  group('typed entry reads each line on its own', () {
    // Nothing in typed entry sees the figure before a line, so a balance typed
    // straight after a wave-forming figure is read as typed, unlike Re-check
    // (documented in docs/design/imports.md).
    test('a balance after `Pass the ocean` is a wave figure', () {
      final read = _typed('Balance wave of four (NR,WL)');
      expect(read.single.move, 'form_short_waves');
    });

    test('inside withoutWaveBalanceReading it reads as it did', () {
      final line = 'Balance wave of four (NR,WL)';
      final read = withoutWaveBalanceReading(() => _typed(line));
      expect(read.any((f) => f.move == 'form_short_waves'), isFalse);
      expect(_shape(read), isNot(_shape(_typed(line))));
      expect(readsWaveBalance, isTrue, reason: 'the switch is scoped');
    });
  });

  group('only the import spelling of a balance-wave line is read', () {
    // The decoders also take a hyphenated `wave`; the import's gate does not,
    // so the surfaces keep such a line as they did.
    for (final line in const [
      'Balance-wave of four (NR,WL)',
      'Balance wave-of-four (NR,WL)',
      'Balance long-wave (twos face in)',
    ]) {
      test('"$line"', () {
        for (final read in [_typed(line), _rechecked(line)]) {
          expect(
            read.any(
              (f) =>
                  f.move == 'form_short_waves' || f.move == 'form_long_waves',
            ),
            isFalse,
            reason: _describe(read),
          );
        }
      });
    }
  });
}
