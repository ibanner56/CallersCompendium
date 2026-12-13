import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

/// #2997: a chain's bare `to opposite(s)` / `to corner(s)` target.
///
/// The shared grammar left the target over, so the Caller's Box import kept the
/// line custom, while typed entry and Re-check read it as a chain through
/// ContraDB's front end (first in the fan-out), which keeps any text after
/// `chain` as the note. The maintainer ruled (2026-12-13) that it is a chain
/// with the target as its note on every path, and that the scope is the bare
/// set a grand chain already takes (`opposite(s)`, `corner(s)`).

/// What the paths must agree on: the move, the params that carry the chain,
/// and the note. `beats` is left out because typed entry has none.
String _reading(Figure f) => f.isCustom
    ? 'custom(${f.params['text']})'
    : '${f.move} who=${f.params['who']} hand=${f.params['hand']} '
          'where=${f.params['where']} note=${f.note}';

Future<Figure> _imported(String line) async {
  final adapter = CallersBoxAdapter();
  final payload = jsonEncode({
    'ID': '9005',
    'Name': 'Bare chain target',
    'Permission': 'full',
    'phrases': [
      {
        'name': 'A1',
        'figures': [line],
      },
    ],
  });
  final found = await adapter.discover(ImportRequest(payload: payload));
  final figures = figuresOf(
    adapter.parse(await adapter.fetch(found.single)).dance,
  );
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

Figure _one(List<Figure> figures, String line) {
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

Figure _tcb(String line) => _one(
  parseFigureLines(
    line,
    beats: 8,
    frontEnd: tcbFigureFrontEnd,
    laterClausesShareLineCount: true,
  ),
  line,
);

void main() {
  for (final subject in const ['Robins', 'Ladies']) {
    for (final target in const [
      'to opposite',
      'to opposites',
      'to corner',
      'to corners',
    ]) {
      final line = '$subject chain $target';
      test(
        '"$line" reads the same on import, Re-check and typed entry',
        () async {
          final readings = <String, String>{
            "parseFigureLines (Caller's Box)": _reading(_tcb(line)),
            'CallersBoxAdapter': _reading(await _imported(line)),
            for (final source in [
              ProvenanceSource.callersbox,
              ProvenanceSource.contradb,
              null,
            ])
              'Re-check, source $source': _reading(
                reparseImportGapFigures([
                  customFigure(line, beats: 8, origin: CustomOrigin.importGap),
                ], source: source).figures.single,
              ),
            'typed entry': _reading(_one(parseFreeTextFigureEntry(line), line)),
          };
          expect(readings.values.toSet(), {
            'chain who=role2s hand=right where=null note=$target',
          }, reason: '$readings');
        },
      );
    }
  }

  group('the target is the whole of what the chain leaves over', () {
    // The naive fix takes `opposite` and ignores what follows it. Anything
    // else after the target keeps the line custom, as for every recognizer.
    for (final line in const [
      'Robins chain to opposite role',
      'Robins chain to opposite side',
      'Robins chain to corner and swing',
    ]) {
      test('"$line" stays custom', () {
        expect(_tcb(line).isCustom, isTrue, reason: line);
      });
    }
  });

  group('where the target stands in the line', () {
    // The bare target is read wherever it stands, as `to neighbor` is (my
    // call on #2997, after the review: restricting it to the word after
    // `chain` would make `across to opposite` custom while `across to
    // neighbor` reads). Pinned so the choice is deliberate.
    test('a direction before the target is the chain\'s `where`', () {
      final f = _tcb('Robins chain across to opposite');
      expect(f.move, 'chain');
      expect(f.params['where'], 'across');
      expect(f.note, 'to opposite');
    });

    test('a trailing annotation is joined to the target', () {
      final f = _tcb('Robins chain to opposite (along the set)');
      expect(f.move, 'chain');
      expect(f.note, startsWith('to opposite'));
      expect(f.note, contains('along the set'));
    });

    // Not read in the Caller's Box grammar (typed entry and Re-check read them
    // through ContraDB's note-tail): a number or a word after the target is
    // left over.
    for (final line in const [
      'Robins chain to opposite N2',
      'Robins chain to corner N2',
      'Robins chain to first corner',
    ]) {
      test('"$line" stays custom', () {
        expect(_tcb(line).isCustom, isTrue, reason: line);
      });
    }
  });

  group('the targets that already read keep reading', () {
    for (final (line, move, note) in const [
      ('Robins chain to neighbor', 'chain', 'to neighbor'),
      ('Robins chain to opposite neighbor', 'chain', 'to opposite neighbor'),
      ('Robins chain to corner C2', 'chain', 'to corner C2'),
      ('Robins grand chain to opposite', 'grand_chain', 'to opposite'),
      ('Robins grand chain to corner', 'grand_chain', 'to corner'),
    ]) {
      test('"$line"', () {
        final f = _tcb(line);
        expect(f.move, move);
        expect(f.note, note);
      });
    }
  });
}
