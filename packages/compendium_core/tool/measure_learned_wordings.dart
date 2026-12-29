// Measures what learning from a caller's explanations (ADR-015,
// `LearnedWordings`) saves them, and what it gets wrong. Not shipped. Run from
// `packages/compendium_core/`:
//
//     dart run tool/measure_learned_wordings.dart [--lines 600] [--runs 5]
//         [--seed 101] [--show] [--agreement]
//
// **Simulated callers** type one figure after another. The figures come from
// the readings of the import corpus (`test/imports/fixtures/`), so moves and
// values turn up about as often as they do in real text. Each caller writes
// them in their own way. The ways are made up here, so the numbers compare the
// learner with remembering lines exactly; they do not say how often a real
// caller would be asked. A simulated line always says all its figure means and
// holds no count, so it cannot show what the learner does with a line that
// leaves something out: that is what `--agreement` is for.
//
// Whenever a line is not read, the caller explains it; whenever it is read
// wrongly, by the app's own reader or from a lesson, they correct it. Reported
// for each caller, over all runs, for remembering lines exactly and for the
// learner:
// - the lines the caller had to explain, in each quarter of a run;
// - the lines read wrongly from a lesson without asking, the number that has
//   to stay at or near zero (`--show` prints each).
//
// **Real lines**: a few unread lines of the same corpus are explained by hand
// ([_realLessons]), and every other line of it that is then read from them is
// printed, to be checked by eye.
//
// **Agreement** (`--agreement`, about a minute): each corpus line that the
// app's own reader reads is taught alone, and every other such line that is
// then read from it is compared with the app's own reading. The two may differ
// without the learner being wrong, so `--show` prints each difference.
//
// **Speed**: building from, and reading with, a few hundred lessons.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:collection/collection.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/imports/borrowed_figure_reading.dart'
    show leavesLineUnread;

const _corpus = 'test/imports/fixtures/figure_text_corpus_golden.jsonl';
final _taxonomy = contraTaxonomy;
final _dialect = Dialect.larksRobins;

/// The parameters each simulated caller writes down, by move. A corpus figure
/// is cut down to these, so that a line always says all its figure means.
const _written = <String, Set<String>>{
  'swing': {'who', 'prefix'},
  'allemande': {'who', 'hand', 'travel'},
  'circle': {'direction', 'places'},
  'hey': {'pass1', 'length', 'shoulder'},
  'chain': {'who'},
  'pass_through': {'where'},
  'do_si_do': {'who', 'travel'},
  'star': {'hand', 'places'},
  'shoulder_round': {'who', 'shoulder', 'travel'},
  'long_lines': {},
  'right_left_through': {},
  'petronella': {},
  'roll_away': {'who', 'whom'},
  'box_the_gnat': {'who'},
  'california_twirl': {'who'},
};

/// How one caller writes figures: a template for each move, and their words for
/// the values that go in its places.
class _Style {
  const _Style(this.name, this.templates, this.words);
  final String name;
  final Map<String, String> templates;
  final Map<String, String> words;
}

const _plain = _Style(
  'full words, own order',
  {
    'swing': '{prefix} swing {who}',
    'allemande': 'allemande {hand} {who} {travel}',
    'circle': 'circle {direction} {places}',
    'hey': '{pass1} {length} hey {shoulder}',
    'chain': 'chain {who}',
    'pass_through': 'pass through {where}',
    'do_si_do': 'do si do {who} {travel}',
    'star': 'star {hand} {places}',
    'shoulder_round': '{shoulder} shoulder {who} {travel}',
    'long_lines': 'long lines',
    'right_left_through': 'right and left through',
    'petronella': 'petronella turn',
    'roll_away': '{who} roll {whom} away',
    'box_the_gnat': 'box the gnat {who}',
    'california_twirl': 'california twirl {who}',
  },
  {
    'role1s': 'larks',
    'role2s': 'robins',
    'partners': 'partner',
    'neighbors': 'neighbor',
    'nextNeighbors': 'next neighbor',
    'balance': 'balance and',
    '0.5': '1/2',
    '0.75': '3/4',
    '1.0': '1',
    '1.5': '1 1/2',
    '1': '1/4',
    '2': '1/2',
    '3': '3/4',
    '4': 'once around',
  },
);

const _terse = _Style(
  'abbreviations',
  {
    'swing': '{who} {prefix} sw',
    'allemande': '{who} alle {hand} {travel}',
    'circle': 'circ {direction} {places}',
    'hey': '{length} hey {pass1} {shoulder}',
    'chain': '{who} ch',
    'pass_through': 'pass thru {where}',
    'do_si_do': '{who} dsd {travel}',
    'star': 'st {hand} {places}',
    'shoulder_round': '{who} {shoulder} sh rnd {travel}',
    'long_lines': 'LL f&b',
    'right_left_through': 'r&l thru',
    'petronella': 'pet turn',
    'roll_away': '{who} roll {whom}',
    'box_the_gnat': '{who} btg',
    'california_twirl': '{who} cal twirl',
  },
  {
    'partners': 'ptr',
    'neighbors': 'nbr',
    'nextNeighbors': 'next nbr',
    'shadows': 'sh',
    'role1s': 'L',
    'role2s': 'R',
    'balance': 'bal &',
    'left': 'L',
    'right': 'R',
    'half': '1/2',
    'full': 'full',
    '0.5': '1/2',
    '0.75': '3/4',
    '1.0': '1x',
    '1.5': '1.5',
    '1': '1/4',
    '2': '1/2',
    '3': '3/4',
    '4': '1x',
  },
);

/// Cuts words to one letter, so that `S` is a swing or a star, `C` a circle or
/// a chain, and `R` a side. The hardest to learn from.
const _letters = _Style(
  'single letters',
  {
    'swing': '{who} {prefix} S',
    'allemande': '{who} al {hand} {travel}',
    'circle': 'C {direction} {places}',
    'hey': '{length} H {pass1} {shoulder}',
    'chain': '{who} C',
    'pass_through': 'PT {where}',
    'do_si_do': '{who} D {travel}',
    'star': 'S {hand} {places}',
    'shoulder_round': '{who} G {shoulder} {travel}',
    'long_lines': 'LL',
    'right_left_through': 'RLT',
    'petronella': 'pet',
    'roll_away': '{who} roll {whom}',
    'box_the_gnat': '{who} BTG',
    'california_twirl': '{who} CT',
  },
  {
    'partners': 'P',
    'neighbors': 'N',
    'nextNeighbors': 'N2',
    'shadows': 'Sh',
    'role1s': 'larks',
    'role2s': 'robins',
    'balance': 'B &',
    'left': 'L',
    'right': 'R',
    'half': '1/2',
    'full': 'full',
    '0.5': '1/2',
    '0.75': '3/4',
    '1.0': '1x',
    '1.5': '1.5',
    '1': '1/4',
    '2': '1/2',
    '3': '3/4',
    '4': '1x',
  },
);

const _wordy = _Style(
  'whole phrases',
  {
    'swing': '{prefix} swing your {who}',
    'allemande': '{who} allemande by the {hand} hand {travel}',
    'circle': 'everyone circle to the {direction} {places}',
    'hey': '{pass1} start a {length} hey passing {shoulder}',
    'chain': '{who} chain over to your partner',
    'pass_through': 'everyone pass through {where} the set',
    'do_si_do': '{who} do si do {travel} around',
    'star': 'hands across star by the {hand} {places}',
    'shoulder_round': '{who} walk around by the {shoulder} shoulder {travel}',
    'long_lines': 'long lines go forward and back',
    'right_left_through': 'right and left through with a courtesy turn',
    'petronella': 'balance and spin to the right',
    'roll_away': '{who} roll your {whom} away with a half sashay',
    'box_the_gnat': 'box the gnat with your {who}',
    'california_twirl': 'california twirl with your {who}',
  },
  {
    'role1s': 'larks',
    'role2s': 'robins',
    'partners': 'partner',
    'neighbors': 'neighbor',
    'nextNeighbors': 'next neighbor',
    'balance': 'balance and',
    '0.5': 'halfway',
    '0.75': 'three quarters',
    '1.0': 'once',
    '1.5': 'once and a half',
    '1': 'one place',
    '2': 'halfway',
    '3': 'three places',
    '4': 'all the way',
  },
);

String _write(_Style style, Figure figure) {
  return style.templates[figure.move]!
      .replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) {
        final value = figure.params[m[1]];
        if (value == null || value == ParamVocab.unspecified) return '';
        if (m[1] == 'prefix' && value == 'none') return '';
        final word = style.words['$value'] ?? '$value';
        return word.toLowerCase() == word && word.length > 1
            ? word.replaceAllMapped(RegExp('(?<=[a-z])(?=[A-Z])'), (_) => ' ')
            : word;
      })
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// The corpus figures the callers write, cut down to [_written].
List<Figure> _figures() {
  final figures = <Figure>[];
  for (final line in File(_corpus).readAsLinesSync()) {
    final row = jsonDecode(line) as Map<String, Object?>;
    for (final read in decodeFigures(row['fanOut']! as String)) {
      final written = _written[read.move];
      if (written == null || read.isContainer) continue;
      final params = _taxonomy.entryParams(read.move);
      var move = read.move;
      for (final param in written) {
        final value =
            read.params[param] ?? _taxonomy.defaultParamValue(move, param);
        move = applyParamChange(
          _taxonomy,
          move: move,
          params: params,
          key: param,
          value: value,
          beatsTouched: false,
          aggressiveBeats: false,
        );
      }
      final figure = Figure(move: move, params: params);
      if (_taxonomy
          .validateFigure(figure)
          .any((issue) => issue.severity == ValidationSeverity.error)) {
        continue;
      }
      figures.add(figure);
    }
  }
  return figures;
}

const _equal = DeepCollectionEquality();

bool _means(List<Figure> read, Figure meant) {
  if (read.length != 1) return false;
  final params = [
    for (final figure in [read.single, meant])
      {..._taxonomy.effectiveParams(figure)}..remove('beats'),
  ];
  return _taxonomy.resolvedMoveId(read.single) ==
          _taxonomy.resolvedMoveId(meant) &&
      (read.single.note ?? '').isEmpty &&
      _equal.equals(params[0], params[1]);
}

List<Figure> _ownReading(String line) => parseFreeTextFigureEntry(
  line,
  danceForm: DanceForm.contra,
  dialect: _dialect,
);

class _Run {
  final explained = List.filled(4, 0);
  final kinds = <String, int>{};
  final wrong = <String>[];
}

_Run _simulate(List<(String, Figure)> stream, {required bool exactOnly}) {
  final run = _Run();
  final lessons = <WordingLesson>[];
  var learned = LearnedWordings(lessons, taxonomy: _taxonomy);
  for (final (i, (line, meant)) in stream.indexed) {
    final read = learned.resolve(line, builtIn: _ownReading, dialect: _dialect);
    final unread = leavesLineUnread(read.figures);
    final right = !unread && _means(read.figures, meant);
    final kind = unread ? 'asked' : (read.learned?.kind.name ?? 'own');
    run.kinds[kind] = (run.kinds[kind] ?? 0) + 1;
    if (right) continue;
    if (unread) {
      run.explained[i * 4 ~/ stream.length]++;
    } else if (read.learned != null) {
      run.wrong.add(
        '$line\n      read ${read.figures.map(_show).join(' | ')}'
        '\n      meant ${_show(meant)}'
        '\n      $kind from ${[for (final id in read.learned!.lessonIds) lessons[int.parse(id)].text]}',
      );
    }
    lessons.add(
      WordingLesson(
        id: '${lessons.length}',
        text: canonicalizeText(line, _dialect),
        figures: [meant],
        exactOnly: exactOnly,
      ),
    );
    learned = LearnedWordings(lessons, taxonomy: _taxonomy);
  }
  return run;
}

String _show(Figure figure) =>
    '${figure.move} ${{for (final MapEntry(:key, :value) in figure.params.entries)
      if (value != _taxonomy.defaultParamValue(figure.move, key)) key: value}}'
    '${figure.note == null ? '' : ' note: ${figure.note}'}';

Figure _picked(String move, Map<String, Object?> values, {String? note}) {
  final params = _taxonomy.entryParams(move);
  var picked = move;
  for (final MapEntry(:key, :value) in values.entries) {
    picked = applyParamChange(
      _taxonomy,
      move: picked,
      params: params,
      key: key,
      value: value,
      beatsTouched: false,
      aggressiveBeats: false,
    );
  }
  return Figure(move: picked, params: params, note: note);
}

/// Unread lines of the corpus and what they mean, explained by hand.
Map<String, List<Figure>> _realLessons() => {
  'Right-hands-across star 1.0': [
    _picked('star', {'hand': 'right', 'grip': 'handsAcross', 'places': 4}),
  ],
  'Slide L, Circle Left 3/4': [
    _picked('slide_along_set', {'slide': 'left'}),
    _picked('circle', {'direction': 'left', 'places': 3}),
  ],
  'Neighbor Right hand balance, box the gnat': [
    _picked('box_the_gnat', {'who': 'neighbors', 'balance': true}),
  ],
  'Mad Robin CW (Larks in front)': [
    _picked('mad_robin', {'who': 'role1s', 'direction': 'clockwise'}),
  ],
  'Partner Right-shoulder and swing': [
    _picked('shoulder_round', {'who': 'partners'}),
    _picked('swing', {'who': 'partners'}),
  ],
  'Robins Right-shoulder round 1.5': [
    _picked('shoulder_round', {'who': 'role2s', 'travel': 1.5}),
  ],
  'Neighbor Promenade across the Set': [
    _picked('promenade', {'who': 'neighbors'}),
  ],
  'Robins cross Left': [
    _picked('pass_by', {
      'who': 'role2s',
      'where': 'across',
      'shoulder': 'left',
      'passType': 'by',
    }),
  ],
  'Ring balance, spin to the right': [_picked('petronella', {})],
  'N1 pull by R, N2 pull by L': [
    _picked('pull_by', {'who': 'neighbors', 'hand': 'right'}),
    _picked('pull_by', {'who': 'nextNeighbors', 'hand': 'left'}),
  ],
  'Neighbor allemande Right 1.5, make long waves': [
    _picked('allemande', {'who': 'neighbors', 'hand': 'right', 'travel': 1.5}),
    _picked('form_long_waves', {}),
  ],
  '1s turn Contra corners': [
    _picked('contra_corners', {'who': 'ones'}),
  ],
  'Circle Left 1.0, face New Neighbors': [
    _picked('circle', {'places': 4}, note: 'face new neighbors'),
  ],
  'Partner swing, face down': [
    _picked('swing', {'who': 'partners', 'endFacing': 'down'}),
  ],
  'Partner Zig Left, Zag Right': [
    _picked('zig_zag', {'who': 'partners', 'slide': 'left'}),
  ],
  'Give and take to Larks side': [
    _picked('give_and_take', {'who': 'role1s'}),
  ],
  'Lines of 4 forward and back': [_picked('long_lines', {})],
  'Left-hand star 1.0': [
    _picked('star', {'hand': 'left', 'places': 4}),
  ],
  'Neighbor Do-si-do to short wave': [
    _picked('do_si_do', {'who': 'neighbors'}),
    _picked('form_short_waves', {}),
  ],
  'Robins allemande Left 3/4, make wave of 4': [
    _picked('allemande', {'who': 'role2s', 'hand': 'left', 'travel': 0.75}),
    _picked('form_short_waves', {'center': 'role2s', 'centerHand': 'left'}),
  ],
};

void _measureRealLines() {
  final taught = _realLessons();
  final learned = LearnedWordings([
    for (final (i, MapEntry(:key, :value)) in taught.entries.indexed)
      WordingLesson(
        id: '$i',
        text: canonicalizeText(key, _dialect),
        figures: value,
      ),
  ], taxonomy: _taxonomy);
  final lines = {
    for (final line in File(
      _corpus.replaceFirst('_golden.jsonl', '.txt'),
    ).readAsLinesSync())
      line.toLowerCase(): line,
  }..removeWhere((line, _) => taught.keys.any((t) => t.toLowerCase() == line));
  final read = <String>[];
  for (final line in lines.values) {
    final reading = learned.resolve(
      line,
      builtIn: _ownReading,
      dialect: _dialect,
    );
    if (reading.learned == null) continue;
    read.add('  $line\n      ${reading.figures.map(_show).join(' | ')}');
  }
  stdout.writeln(
    '\nReal lines: ${taught.length} explained, '
    '${read.length} other distinct lines read from them:',
  );
  read.forEach(stdout.writeln);
}

/// What the app's own reader gives for a line it does not read.
List<Figure> _unread(String line) => [
  Figure(
    move: customMove,
    params: {'text': line},
    customOrigin: CustomOrigin.importGap,
  ),
];

void _measureAgreement({required bool show}) {
  final own = <String, List<Figure>>{};
  for (final typed in File(
    _corpus.replaceFirst('_golden.jsonl', '.txt'),
  ).readAsLinesSync()) {
    final line = canonicalizeText(typed, _dialect);
    final figures = _ownReading(line);
    if (figures.isNotEmpty &&
        !leavesLineUnread(figures) &&
        figures.every((f) => _taxonomy.resolve(f.move) != null)) {
      own[line] = figures;
    }
  }
  // Two notes are the same however they are cased and punctuated.
  Object meaning(List<Figure> figures) => [
    for (final figure in figures)
      [
        _taxonomy.resolvedMoveId(figure),
        {..._taxonomy.effectiveParams(figure)}..remove('beats'),
        (figure.note ?? '').toLowerCase().replaceAll(RegExp('[^a-z0-9]'), ''),
      ],
  ];
  var read = 0;
  final differ = <String>[];
  for (final MapEntry(key: taught, value: figures) in own.entries) {
    final learned = LearnedWordings([
      WordingLesson(id: taught, text: taught, figures: figures),
    ], taxonomy: _taxonomy);
    for (final MapEntry(key: line, value: expected) in own.entries) {
      if (line == taught) continue;
      final reading = learned.resolve(line, builtIn: _unread);
      if (reading.learned == null) continue;
      read++;
      if (_equal.equals(meaning(reading.figures), meaning(expected))) continue;
      differ.add(
        '  $line\n      learned ${reading.figures.map(_show).join(' | ')} '
        '(from $taught)'
        '\n      own     ${expected.map(_show).join(' | ')}',
      );
    }
  }
  stdout.writeln(
    '\nAgreement: ${own.length} lines taught alone read $read others; '
    '${differ.length} differ from the app',
  );
  if (show) differ.forEach(stdout.writeln);
}

void _measureSpeed(List<Figure> figures, int seed) {
  final random = Random(seed);
  final lines = <String, Figure>{};
  for (var i = 0; i < 20000 && lines.length < 500; i++) {
    final figure = figures[random.nextInt(figures.length)];
    final style = [_plain, _terse, _wordy][random.nextInt(3)];
    lines[_write(style, figure)] ??= figure;
  }
  final clock = Stopwatch()..start();
  final learned = LearnedWordings([
    for (final MapEntry(:key, :value) in lines.entries)
      WordingLesson(id: key, text: key, figures: [value]),
  ], taxonomy: _taxonomy);
  final built = clock.elapsedMilliseconds;
  clock.reset();
  for (var i = 0; i < 200; i++) {
    learned.candidates('neighbors do something the app has never read $i');
  }
  stdout.writeln(
    '\nSpeed: ${lines.length} lessons built in $built ms, '
    '${(clock.elapsedMicroseconds / 200 / 1000).toStringAsFixed(2)} ms a line',
  );
}

void main(List<String> arguments) {
  int option(String name, int usual) {
    final index = arguments.indexOf('--$name');
    return index < 0 ? usual : int.parse(arguments[index + 1]);
  }

  final lines = option('lines', 600);
  final runs = option('runs', 5);
  final seed = option('seed', 101);
  final show = arguments.contains('--show');
  final figures = _figures();
  stdout.writeln(
    'Simulated callers: ${figures.length} corpus figures to draw from, '
    '$runs runs of $lines lines each',
  );
  for (final style in [_plain, _terse, _letters, _wordy, null]) {
    stdout.writeln('\n  ${style?.name ?? 'all three mixed'}');
    for (final exactOnly in [true, false]) {
      final explained = List.filled(4, 0);
      final wrong = <String>[];
      final kinds = <String, int>{};
      for (var n = 0; n < runs; n++) {
        final random = Random(seed + n);
        final run = _simulate([
          for (var i = 0; i < lines; i++)
            () {
              final figure = figures[random.nextInt(figures.length)];
              final way = style ?? [_plain, _terse, _wordy][random.nextInt(3)];
              return (_write(way, figure), figure);
            }(),
        ], exactOnly: exactOnly);
        for (var q = 0; q < 4; q++) {
          explained[q] += run.explained[q];
        }
        wrong.addAll(run.wrong);
        run.kinds.forEach((k, v) => kinds[k] = (kinds[k] ?? 0) + v);
      }
      String each(int total) => (total / runs).toStringAsFixed(1);
      stdout.writeln(
        '    ${exactOnly ? 'exact lines' : 'learner    '}  '
        'explained a run: ${each(explained.sum)} '
        '(${explained.map(each).join(', ')}); '
        'read wrongly from a lesson, all runs: ${wrong.length}; '
        'read by: $kinds',
      );
      if (show) {
        for (final line in wrong) {
          stdout.writeln('      $line');
        }
      }
    }
  }
  _measureRealLines();
  if (arguments.contains('--agreement')) _measureAgreement(show: show);
  _measureSpeed(figures, seed);
}
