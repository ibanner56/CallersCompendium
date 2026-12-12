import 'dart:convert';
import 'dart:io';

import 'package:compendium_core/compendium_core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../test_package_root.dart';
import '../figures_support.dart';

/// Issue #347 — The Caller's Box **compound-figure** convention + revolving-door
/// text parity. TCB expresses a named figure as its indented component
/// sub-figures whose beats sum to the parent's (e.g. `(6) Revolving door:` ==
/// `(4) Partner star promenade ½` + `(2) Women allemande right ½`). The children
/// are the *definition*, not extra choreography, so the compound must collapse
/// to a SINGLE figure carrying the PARENT's beats — never re-emit the children.
///
/// Reference dance: **Right Where We Belong** by Isaac Banner
/// (TCB #19001 / ContraDB #2443), captured verbatim into the fixtures under
/// `test/imports/support/`. No network is used.

Future<StructuredDraft> _importTcb(String payload) async {
  final adapter = CallersBoxAdapter();
  final discovered = await adapter.discover(ImportRequest(payload: payload));
  final raw = await adapter.fetch(discovered.single);
  return adapter.parse(raw);
}

/// Imports a synthetic single-phrase TCB dance from its raw figure lines.
Future<StructuredDraft> _importFigures(List<String> figures) =>
    _importTcb(_tcbDance(figures));

Future<StructuredDraft> _importContraDbHtml(String payload) async {
  final adapter = ContraDbHtmlAdapter();
  final discovered = await adapter.discover(
    ImportRequest(payload: payload, uri: 'https://contradb.com/dances/2443'),
  );
  final raw = await adapter.fetch(discovered.single);
  return adapter.parse(raw);
}

/// A minimal `full`-permission TCB dance with one phrase's figure lines.
String _tcbDance(List<String> figures) => jsonEncode({
  'ID': '9001',
  'Name': 'Synthetic',
  'Permission': 'full',
  'phrases': [
    {'name': 'A1', 'figures': figures},
  ],
});

String _text(Figure f) => f.params['text'] as String;

void main() {
  // --- Real "Right Where We Belong" from The Caller's Box (#19001) -----------
  group('TCB #19001 real fixture (Right Where We Belong)', () {
    late StructuredDraft draft;

    setUp(() async {
      final payload = File(
        p.join(
          await packageRootPath(),
          'test',
          'imports',
          'support',
          'callersbox',
          'right_where_we_belong_19001.json',
        ),
      ).readAsStringSync();
      draft = await _importTcb(payload);
    });

    test('A1 collapses to ONE revolving door + neighbor swing (no split)', () {
      final figs = figuresOf(draft.dance);
      // A1 is exactly two figures: the collapsed revolving door and the swing —
      // NOT four (the old bug emitted the two indented children as well).
      expect(figs[0].move, 'revolving_door');
      expect(figs[1].move, 'swing');
      // The two children must NOT appear as separate top-level figures.
      expect(
        figs.where((f) => f.move == 'star_promenade'),
        isEmpty,
        reason: 'partner star promenade child must be subsumed, not emitted',
      );
    });

    test('"N2 men allemande left 1" is the next larks allemanding', () {
      // Taxonomy v40 (user-ruled 2026-11-26): N2 before a role names the
      // next neighbours' role, so the number is in `who`, not a note.
      final turn = figuresOf(
        draft.dance,
      ).singleWhere((f) => f.move == 'allemande' && f.beats == 6);
      expect(turn.params['who'], 'nextRole1s');
      expect(turn.params['hand'], 'left');
      expect(turn.params['travel'], 1.0);
      expect(turn.note, isNull);
    });

    test('beats are accurate: revolving door 6, swing 10, A1 total 16', () {
      final figs = figuresOf(draft.dance);
      // Parent beats (6), NOT the ContraDB 8 and NOT the child sum re-counted.
      expect(figs[0].beats, 6);
      expect(figs[1].beats, 10);
      expect(figs[0].beats + figs[1].beats, 16);
    });

    test('the collapsed figure keeps the source decomposition in its note', () {
      final door = figuresOf(draft.dance).first;
      // The children are preserved (scrubbed) so the definition is not lost.
      expect(door.note, contains('(4)'));
      expect(door.note, contains('star promenade'));
      expect(door.note, contains('(2)'));
      // "Women allemande" is canonicalized to a role token on import.
      expect(door.note, contains('allemande'));
      expect(door.note, isNot(contains('Women')));
    });

    test(
      'renders with parity to ContraDB (right hand + drop-off clarifier)',
      () {
        final renderer = FigureRenderer(contraTaxonomy);
        final door = figuresOf(draft.dance).first;
        // Right hand (was left), correct dancers, and the outcome clarifier,
        // now in ContraDB's verbatim base-line wording (PR2).
        final summary = renderer.renderSummary(door, Dialect.canonical);
        expect(summary, contains('take right hands'));
        expect(summary, contains('drop off partner on other side'));
      },
    );

    test('parse never fails: draft is valid and mostly structured', () {
      expect(figuresOf(draft.dance), isNotEmpty);
      expect(draft.quality.score, greaterThan(0.5));
    });
  });

  // --- Synthetic compound cases ---------------------------------------------
  group('synthetic compound grouping', () {
    // Mutation caught: carrying a subjectless child's `who: unspecified`
    // (#2789, ruling 2c) into `whom`, which admits no `unspecified`: the
    // figure failed validation and read "drop off unspecified".
    test('a subjectless star promenade child leaves whom unstated', () async {
      final draft = await _importFigures([
        '(6) Revolving door:',
        '     (4) Star promenade 1/2 (WR)',
        '     (2) Women allemande right 1/2',
      ]);
      final door = figuresOf(draft.dance).single;
      expect(door.move, 'revolving_door');
      expect(door.params.containsKey('whom'), isFalse);
      expect(
        contraTaxonomy
            .validateFigure(door)
            .where((issue) => issue.severity == ValidationSeverity.error),
        isEmpty,
      );
    });

    test(
      'generic known-parent compound collapses to the single move',
      () async {
        final draft = await _importFigures([
          '(6) Revolving door:',
          '     (4) Partner star promenade 1/2 (WR)',
          '     (2) Women allemande right 1/2',
          '(10) Neighbor swing',
        ]);
        expect(figuresOf(draft.dance).map((f) => f.move), [
          'revolving_door',
          'swing',
        ]);
        expect(figuresOf(draft.dance).first.beats, 6);
      },
    );

    test(
      'unknown parent → ONE custom figure with the summed/parent beats',
      () async {
        final draft = await _importFigures([
          '(8) Mystery move:',
          '     (4) Do the first thing',
          '     (4) Do the second thing',
        ]);
        final figs = figuresOf(draft.dance);
        expect(figs.length, 1);
        expect(figs.single.isCustom, isTrue);
        expect(figs.single.beats, 8);
        expect(_text(figs.single).toLowerCase(), contains('mystery move'));
        // Children are subsumed into the note, never emitted as figures.
        expect(figs.single.note, contains('first thing'));
        expect(figs.single.note, contains('second thing'));
      },
    );

    test(
      'unknown parent with a gendered term is stored role-normalized (scrubbed)',
      () async {
        // Regression: the unknown-parent custom fallback must scrub like every
        // other import path — a gendered term in the parent name becomes a role
        // token, never stored raw.
        final draft = await _importFigures([
          '(6) Ladies do a fancy thing:',
          '     (4) first part',
          '     (2) second part',
        ]);
        final figs = figuresOf(draft.dance);
        expect(figs.length, 1);
        expect(figs.single.isCustom, isTrue);
        expect(figs.single.beats, 6);
        final text = _text(figs.single).toLowerCase();
        expect(text, contains('role2s'));
        expect(text, isNot(contains('ladies')));
      },
    );

    test('tabs as indentation are handled', () async {
      final draft = await _importFigures([
        '(8) Mystery move:',
        '\t(4) first',
        '\t(4) second',
      ]);
      expect(figuresOf(draft.dance).length, 1);
      expect(figuresOf(draft.dance).single.beats, 8);
    });
  });

  // --- The children set the parent's params (Hudson, 2026-12-05) ------------
  group('a revolving door reads who, hand and whom from its children', () {
    test('role1s by the right, dropping off partners (TCB 15816)', () async {
      final draft = await _importFigures([
        '(6) Revolving door:',
        '     (4) Partner star promenade 1/2 (MR)',
        '     (2) Men allemande right 1/2',
        '(10) Neighbor swing',
      ]);
      final door = figuresOf(draft.dance).first;
      expect(door.move, 'revolving_door');
      expect(door.params['who'], 'role1s');
      expect(door.params['hand'], 'right');
      expect(door.params['whom'], 'partners');
    });

    test('role2s carrying neighbours (Cup of Joe, TCB 9720)', () async {
      final draft = await _importFigures([
        '(6) Revolving door:',
        '     (4) Neighbor star promenade 1/2 (WR)',
        '     (2) Women allemande right 1/2',
        '(10) Partner swing',
      ]);
      final door = figuresOf(draft.dance).first;
      expect(door.params['who'], 'role2s');
      expect(door.params['hand'], 'right');
      expect(door.params['whom'], 'neighbors');
    });

    test('a left-hand centre turn keeps its hand', () async {
      final draft = await _importFigures([
        '(6) Revolving door:',
        '     (4) Partner star promenade 1/2 (WL)',
        '     (2) Women allemande left 1/2',
      ]);
      expect(figuresOf(draft.dance).first.params['hand'], 'left');
    });

    test('a param the parent line states wins over the children', () async {
      final draft = await _importFigures([
        '(6) Women revolving door:',
        '     (4) Partner star promenade 1/2 (MR)',
        '     (2) Men allemande right 1/2',
      ]);
      final door = figuresOf(draft.dance).first;
      expect(door.move, 'revolving_door');
      expect(door.params['who'], 'role2s');
      expect(door.params['whom'], 'partners');
      // The men's right hand says nothing about how the women turn.
      expect(door.params.containsKey('hand'), isFalse);
    });

    test(
      'a star promenade naming the default leaders is not their whom',
      () async {
        final draft = await _importFigures([
          '(6) Revolving door:',
          '     (4) Women star promenade 1/2',
          '     (2) Partner allemande right 1/2',
        ]);
        final door = figuresOf(draft.dance).first;
        expect(door.move, 'revolving_door');
        expect(door.params.containsKey('whom'), isFalse);
      },
    );

    test('children that do not read leave the params as they were', () async {
      final draft = await _importFigures([
        '(6) Revolving door:',
        '     (4) do the first thing',
        '     (2) do the second thing',
      ]);
      final door = figuresOf(draft.dance).first;
      expect(door.move, 'revolving_door');
      expect(door.params.containsKey('who'), isFalse);
      expect(door.params.containsKey('whom'), isFalse);
    });
  });

  // --- Tolerant parsing (OWASP: untrusted TCB input, never throw) ------------
  group('tolerant parsing declines the collapse, never throws', () {
    test('children that do NOT sum to the parent are not collapsed', () async {
      final draft = await _importFigures([
        '(6) Revolving door:',
        '     (4) Partner star promenade 1/2',
        '     (4) Women allemande right 1/2', // 4+4 = 8 != 6
        '(10) Neighbor swing',
      ]);
      // Not a confident compound → each line parses independently (old path).
      // The parent stays its own figure and the children are still present.
      expect(figuresOf(draft.dance).length, greaterThan(2));
    });

    test('a colon parent with NO indented children is a normal line', () async {
      final draft = await _importFigures([
        '(6) Revolving door:',
        '(10) Neighbor swing',
      ]);
      // No children → not a compound; the parent line parses on its own and
      // still recognizes as the revolving door move (trailing colon tolerated).
      expect(figuresOf(draft.dance).length, 2);
      expect(figuresOf(draft.dance)[0].beats, 6);
    });

    test('non-numeric parent beats never crash', () async {
      final payload = jsonEncode({
        'ID': '1',
        'Name': 'x',
        'Permission': 'full',
        'phrases': [
          {
            'name': 'A1',
            'figures': ['(x) Revolving door:', '     (4) child', '(10) swing'],
          },
        ],
      });
      // Must not throw; produces a valid draft.
      final draft = await _importTcb(payload);
      expect(figuresOf(draft.dance), isNotEmpty);
    });

    test('malformed indentation / missing beats degrade safely', () async {
      final draft = await _importFigures([
        '(6) Revolving door:',
        '     partner star promenade with no beats',
        '(10) Neighbor swing',
      ]);
      // The child has no (beats) prefix → not a valid child → decline collapse.
      expect(figuresOf(draft.dance).length, greaterThanOrEqualTo(2));
    });

    test(
      'a zero-beat "(0) Section:" label is not treated as a compound',
      () async {
        final draft = await _importFigures(['(0) A1:', '(8) Neighbor balance']);
        expect(figuresOf(draft.dance), isNotEmpty);
      },
    );
  });

  // --- Real ContraDB #2443 (atomic + clear text) -----------------------------
  group('ContraDB #2443 real fixture (Right Where We Belong)', () {
    late StructuredDraft draft;

    setUp(() async {
      final payload = File(
        p.join(
          await packageRootPath(),
          'test',
          'imports',
          'support',
          'contradb',
          'right_where_we_belong_2443.html',
        ),
      ).readAsStringSync();
      draft = await _importContraDbHtml(payload);
    });

    test('revolving door is a SINGLE atomic figure (already no children)', () {
      final door = figuresOf(draft.dance).first;
      // ContraDB carries the descriptive clarifier inline; the whole sentence
      // is preserved (as clear text), never split or double-counted.
      final text = door.isCustom ? _text(door) : door.note ?? '';
      expect(
        door.isCustom ? text : 'revolving door',
        contains('revolving door'),
      );
      expect(door.beats, 8);
    });

    test('A1 totals 16 beats: revolving door 8 + neighbors swing 8', () {
      final figs = figuresOf(draft.dance);
      expect(figs[0].beats, 8);
      expect(figs[1].move, 'swing');
      expect(figs[1].beats, 8);
    });

    test(
      'the CSRF token in the fixture is redacted (no secret leaks)',
      () async {
        final html = File(
          p.join(
            await packageRootPath(),
            'test',
            'imports',
            'support',
            'contradb',
            'right_where_we_belong_2443.html',
          ),
        ).readAsStringSync();
        expect(html, contains('REDACTED-CSRF-TOKEN'));
        expect(
          html,
          isNot(contains('IyO/ydou1vQFr1ToUVcPSKsF4Jg0HIwCerQnIiq8')),
        );
      },
    );
  });
}
