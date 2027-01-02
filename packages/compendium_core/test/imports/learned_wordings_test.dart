import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/imports/counted_figures.dart'
    show maxCountedFigures;
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// The app's own reader for typed contra lines.
List<Figure> _builtIn(String line) =>
    parseFreeTextFigureEntry(line, danceForm: DanceForm.contra);

/// A figure as the editor makes it: each of [values] picked in turn.
Figure _picked(String move, [Map<String, Object?> values = const {}]) {
  final params = contraTaxonomy.entryParams(move);
  var picked = move;
  for (final MapEntry(:key, :value) in values.entries) {
    picked = applyParamChange(
      contraTaxonomy,
      move: picked,
      params: params,
      key: key,
      value: value,
      beatsTouched: false,
      aggressiveBeats: false,
    );
  }
  return testFigure(move: picked, params: params);
}

LearnedWordings _taught(
  Map<String, List<Figure>> lessons, {
  bool exactOnly = false,
  Taxonomy? taxonomy,
}) => LearnedWordings([
  for (final MapEntry(:key, :value) in lessons.entries)
    _lesson(key, value, exactOnly: exactOnly),
], taxonomy: taxonomy ?? contraTaxonomy);

WordingLesson _lesson(
  String text,
  List<Figure> figures, {
  bool exactOnly = false,
}) =>
    WordingLesson(id: text, text: text, figures: figures, exactOnly: exactOnly);

Figure _swing(String who, [Map<String, Object?> values = const {}]) =>
    _picked('swing', {'who': who, ...values});

Figure _allemande(String who, String hand, [double travel = 1.5]) =>
    _picked('allemande', {'who': who, 'hand': hand, 'travel': travel});

final _balanceTheWave = _picked('balance', {
  'who': 'everyone',
  'formation': 'custom',
  'formationText': 'wave',
});

final _halfHey = _picked('hey', {
  'pass1': 'role2s',
  'length': 'half',
  'shoulder': 'right',
});

final _hey = _taught({
  'robins half hey right': [_halfHey],
});

extension on LearnedWordings {
  ResolvedLine read(String line, {Dialect? dialect}) =>
      resolve(line, builtIn: _builtIn, dialect: dialect);

  /// The one figure a lesson reads [line] as.
  Figure figure(String line) {
    final read = this.read(line);
    expect(read.learned, isNotNull, reason: '"$line" is not read');
    return read.figures.single;
  }

  void leaves(String line) {
    final read = this.read(line);
    expect(read.learned, isNull, reason: '$line: ${read.learned?.pieces}');
    expect(leavesLineUnread(read.figures), isTrue, reason: line);
  }
}

void main() {
  test('the lines below need a lesson: the app does not read them', () {
    for (final line in [
      'robins half hey right',
      'larks full hey left',
      'nbr alle L 1x',
      'partner right-shoulder and swing',
      'neighbor zig left, zag right',
      'pass the ocean waves (robins in)',
      'make the long ones',
      'N alle R 1.5 to wavy line',
      'zwing',
    ]) {
      expect(leavesLineUnread(_builtIn(line)), isTrue, reason: line);
    }
  });

  group('a taught line', () {
    test('is read back as taught, however it is cased or punctuated', () {
      for (final line in [
        'robins half hey right',
        'Robins, half hey: RIGHT.',
      ]) {
        final read = _hey.read(line);
        expect(read.figures, [_halfHey]);
        expect(read.learned!.kind, LearnedReadingKind.exact);
        expect(read.learned!.lessonIds, ['robins half hey right']);
      }
    });

    test('is read in the words of another dialect', () {
      final read = _hey.read(
        'follows half hey right',
        dialect: Dialect.leadsFollows,
      );
      expect(read.figures, [_halfHey]);
    });

    test('takes a count written on the line', () {
      for (final line in [
        '(12) robins half hey right',
        '[12] robins half hey right',
        '12 robins half hey right',
        'robins half hey right (12)',
        'robins half hey right (12 beats)',
        '(12) robins half hey right (12)',
      ]) {
        expect(_hey.figure(line).params['beats'], 12, reason: line);
        expect(_hey.figure(line.replaceFirst('robins', 'larks')).params, {
          ..._halfHey.params,
          'pass1': 'role1s',
          'beats': 12,
        }, reason: line);
      }
    });

    test('is not read with a count that is none, or with two', () {
      for (final count in ['(8) ', '(1234) ', '4 bars ', '8 ', '(0) ']) {
        _hey.leaves('${count}robins half hey right (12)');
        if (count != '(8) ') _hey.leaves('${count}robins half hey right');
      }
    });

    test('may start with a number that is no count', () {
      final learned = _taught({
        '2 hand turn partner': [
          _picked('two_hand_turn', {'who': 'partners'}),
        ],
        '4 in line down the hall, turn as cpls': [_picked('down_the_hall')],
      });
      expect(learned.figure('2 hand turn partner').params['beats'], 8);
      expect(learned.figure('2 hand turn neighbor').params['beats'], 8);
      expect(
        learned.figure('4 in line down the hall, turn as cpls').params['beats'],
        8,
      );
      expect(
        learned
            .figure('4 in line down the hall, turn as cpls (6)')
            .params['beats'],
        6,
      );
      final bars = _taught({
        '16 bars zonk': [
          _picked('california_twirl', {'who': 'neighbors'}),
        ],
      });
      expect(bars.figure('16 bars zonk').params['beats'], 4);
      bars.leaves('12 bars zonk');
    });

    test('is not read with more beats than a figure may have', () {
      for (final who in ['robins', 'larks']) {
        expect(_hey.figure('$who half hey right (64)').params['beats'], 64);
        expect(_hey.read('$who half hey right (65)').learned, isNull);
      }
    });

    test('keeps the beats of its own count for that count', () {
      final learned = _taught({
        'neighbor zwing (12)': [
          _swing('neighbors', {'beats': 12}),
        ],
      });
      Object? beats(String line) => learned.figure(line).params['beats'];
      expect(beats('neighbor zwing (12)'), 12);
      expect(beats('neighbor zwing'), 8);
      expect(beats('neighbor zwing (10)'), 10);
      expect(beats('partner zwing'), 8);
    });

    test('is not read with a count that may say another value', () {
      // A swing of 16 beats has a balance in it, and a hey of 16 is a full one.
      final zwing = _taught({
        'neighbor zwing': [_swing('neighbors')],
        'robins weave': [_halfHey],
      });
      for (final who in ['neighbor', 'partner']) {
        expect(zwing.figure('$who zwing (12)').params['beats'], 12);
        zwing.leaves('$who zwing (16)');
        expect(zwing.candidates('$who zwing (16)').single.unstated, [
          (figure: 0, param: 'prefix'),
        ]);
      }
      zwing
        ..leaves('robins weave (16)')
        ..leaves('robins weave (14)');
      expect(zwing.figure('robins weave (8)'), _halfHey);
    });

    test('is not read without a count that may have said a value', () {
      final learned = _taught({
        'robins weave (8)': [_halfHey],
        'robins wind (10)': [
          _halfHey.copyWith(params: {..._halfHey.params, 'beats': 10}),
        ],
        // The app reads one of 4 beats, and one without a count, as no balance.
        'N gnat time (8)': [
          _picked('box_the_gnat', {'who': 'neighbors'}),
        ],
        // This one has a balance unless it says otherwise.
        'spin zork (8)': [_picked('petronella')],
        'N zork (16)': [
          _swing('neighbors', {'prefix': 'balance'}),
        ],
        'N zwing (8)': [_swing('neighbors')],
        '(16) zonk thru 2': [
          _picked('square_through', {'places': 2, 'beats': 16}),
        ],
      });
      learned
        ..leaves('robins weave')
        ..leaves('larks weave')
        ..leaves('robins wind')
        ..leaves('N zork')
        ..leaves('P zork')
        ..leaves('zonk thru 2');
      // A plain swing is what one says without a count.
      expect(learned.figure('N zwing').params['prefix'], 'none');
      expect(learned.figure('P zwing').params['prefix'], 'none');
      learned.leaves('P gnat time');
      expect(learned.figure('spin zork').params['balance'], isTrue);
      // An amount may be less where the count is.
      final around = _taught({
        'circ L zork': [
          _picked('circle', {'places': 4}),
        ],
        'circ L zink 4': [
          _picked('circle', {'places': 4}),
        ],
      });
      around.leaves('circ L zork (6)');
      expect(around.candidates('circ L zork (6)').single.unstated, [
        (figure: 0, param: 'places'),
      ]);
      expect(around.figure('circ L zink 3 (6)').params['places'], 3);
      expect(around.figure('circ L zork (8)').params['places'], 4);
      // One the figure does not say cannot be wrong.
      final gate = _taught({
        '1s gait 2s': [
          _picked('gate', {'who': 'ones', 'whom': 'twos'}),
        ],
      });
      expect(gate.figure('1s gait 2s (6)').params['beats'], 6);
      // Half of these take 4 beats, all of them 8, and the app has 8 for both.
      final half = _taught({
        'RH star (4)': [
          _picked('star', {'hand': 'right', 'places': 2, 'beats': 4}),
        ],
        'circ L (6)': [
          _picked('circle', {'direction': 'left', 'places': 3}),
        ],
        'circ L, LH zork (8)': [
          _picked('circle', {'direction': 'left', 'places': 2, 'beats': 4}),
          _picked('star', {'hand': 'left', 'places': 2, 'beats': 4}),
        ],
      });
      half
        ..leaves('RH star (8)')
        ..leaves('RH star')
        ..leaves('LH star (8)')
        ..leaves('circ L, LH zork (16)')
        ..leaves('circ R, RH zork (16)')
        ..leaves('circ L, LH zork');
      expect(half.figure('circ R (6)').params['places'], 3);
      // What isn't an amount goes with the usual count: no balance here.
      final swg = _taught({
        'P swg (10)': [
          _swing('partners', {'beats': 10}),
        ],
      });
      expect(swg.figure('N swg (8)').params['prefix'], 'none');
      // The app reads this once `circ` is spelled out, and not as the lesson.
      expect(half.read('circ R (8)').learned!.kind, LearnedReadingKind.words);
      expect(half.figure('circ R (8)').params, isNot(contains('places')));
      learned.leaves('robins wind (8)');
    });

    test('is not read with a count that its two lessons read otherwise', () {
      final learned = _taught({
        'zork (8)': [_swing('neighbors')],
        'zork (4)': [_picked('california_twirl')],
      });
      expect(learned.figure('zork (4)').move, 'california_twirl');
      learned
        ..leaves('zork')
        ..leaves('zork (6)');
    });

    test('takes any count that its own words leave no doubt about', () {
      // For its line only, so that no pattern can read it.
      final learned = _taught({
        'robins half hey right': [_halfHey],
      }, exactOnly: true);
      expect(learned.figure('robins half hey right (16)').params, {
        ..._halfHey.params,
        'beats': 16,
      });
      final counted = _taught({
        'N zwing (14)': [
          _swing('neighbors', {'beats': 14}),
        ],
      });
      // As long as the lesson's own, though nearer to a balance and swing.
      expect(counted.figure('P zwing (14)').params, {
        ...counted.figure('N zwing (14)').params,
        'who': 'partners',
      });
      counted.leaves('P zwing (15)');
    });

    test(
      'means what its own count says, though its words are taught twice',
      () {
        final full = _picked('hey', {'pass1': 'role2s', 'length': 'full'});
        final learned = _taught({
          'robins hey right (8)': [_halfHey],
          'robins hey right (16)': [full],
        });
        expect(learned.figure('robins hey right (8)'), _halfHey);
        expect(learned.figure('(16) robins hey right'), full);
        expect(learned.figure('larks hey right (8)').params['length'], 'half');
        learned
          ..leaves('robins hey right')
          ..leaves('robins hey right (12)');
      },
    );

    test('of several figures is divided where the lesson divides it', () {
      final half = _picked('hey', {'pass1': 'role2s', 'length': 'half'});
      final learned = _taught({
        'N alle L 1, 1/2 hey robins right': [
          _allemande('neighbors', 'left', 1),
          half,
        ],
        'star, L alle 1x N': [
          _picked('star', {'hand': 'right'}),
          _allemande('neighbors', 'left', 1),
        ],
        'P alle L, 1/2 zork': [
          _allemande('partners', 'left'),
          _picked('california_twirl'),
        ],
      });
      List<Object?> travels(String line) => [
        for (final f in learned.read(line).figures) f.params['travel'],
      ];
      expect(travels('N alle L 1; 1/2 hey robins right.'), [1, null]);
      expect(travels('P alle L 1, 1/2 hey robins right'), [1, null]);
      for (final line in [
        'star (L alle 1x N)',
        '(star) L alle 1x N',
        '"star", L "alle" 1x N',
      ]) {
        expect(travels(line), [null, 1], reason: line);
      }
      learned
        ..leaves('N alle L 1 1/2, hey robins right')
        ..leaves('N alle L 1 1/2 hey robins right')
        ..leaves('N alle L, 1, 1/2 hey robins right')
        ..leaves('star L, alle 1x N')
        ..leaves('P alle L 1/2, zork');
      // One figure is one figure, however it is punctuated.
      expect(_hey.figure('robins, half: hey (right)'), _halfHey);
      expect(_hey.figure('robins, full: hey (right)').params['length'], 'full');
      // A count divides a line too.
      final counted = _taught({
        'N zwing (8), P prom': [_swing('neighbors'), _picked('promenade')],
      });
      for (final line in [
        'N zwing (8) P prom',
        'N zwing, (8) P prom',
        'N zwing (8) , P prom',
      ]) {
        final read = counted.read(line).learned!;
        expect(read.kind, LearnedReadingKind.exact, reason: line);
      }
      final pieces = learned
          .read('P alle L 1, 1/2 hey robins right')
          .learned!
          .pieces
          .map((p) => p.words);
      expect(pieces.join(' '), 'p alle l 1 1/2 hey role2s right');
    });

    test('replaces a line that it says otherwise however that is divided', () {
      final swing = [_swing('neighbors')];
      final two = [_swing('neighbors'), _picked('california_twirl')];
      List<Figure> read(List<(String, List<Figure>)> lessons, String line) =>
          LearnedWordings([
            for (final (text, figures) in lessons) _lesson(text, figures),
          ], taxonomy: contraTaxonomy).read(line).figures;
      const divided = 'N zork, zonk';
      const whole = 'N zork zonk';
      expect(read([(divided, two), (whole, swing)], divided), swing);
      expect(read([(whole, swing), (divided, two)], divided), two);
      expect(
        leavesLineUnread(read([(whole, swing), (divided, two)], whole)),
        isTrue,
      );
    });

    test('may have a figure of another form, which only it is read as', () {
      // The app's own reader borrows this one for a contra.
      const line = 'partner turn left 3/4';
      final borrowed = _builtIn(line).single;
      expect(contraTaxonomy.resolve(borrowed.move), isNull);
      final learned = _taught({
        'partner zork': [borrowed],
      });
      expect(learned.figure('partner zork'), borrowed);
      learned
        ..leaves('neighbor zork')
        ..leaves('partner zork (6)')
        ..leaves('partner zork (neighbors)');
    });

    test('of several figures takes only a count of them all', () {
      final learned = _taught({
        'roll away and zwing yr partner': [
          _picked('roll_away', {'whom': 'partners'}),
          _swing('partners'),
        ],
      });
      List<Object?> beats(String line) => [
        for (final f in learned.read(line).figures) f.params['beats'],
      ];
      expect(beats('roll away and zwing yr partner'), [4, 8]);
      expect(beats('roll away and zwing yr partner (12)'), [4, 8]);
      learned.leaves('roll away and zwing yr partner (16)');
      learned.leaves('(24) roll away and zwing yr partner');
      // The beats that the caller set by hand are the ones to count.
      final own = _taught({
        'whirl and prom N': [
          _swing('neighbors', {'beats': 12}),
          _picked('promenade', {'who': 'neighbors'}),
        ],
        'zork and prom N (20)': [
          _swing('neighbors', {'beats': 12}),
          _picked('promenade', {'who': 'neighbors'}),
        ],
      });
      expect(own.read('whirl and prom N (20)').learned, isNotNull);
      expect(own.read('(20) zork and prom N').learned, isNotNull);
      own
        ..leaves('whirl and prom N (18)')
        ..leaves('zork and prom N');
      // Or the figures' usual ones, by the pattern.
      expect(
        own.read('whirl and prom N (16)').learned!.kind,
        LearnedReadingKind.pattern,
      );
    });

    test('means what the later of two lessons says', () {
      final learned = LearnedWordings([
        WordingLesson(id: '1', text: 'twirl thing', figures: [_halfHey]),
        WordingLesson(
          id: '2',
          text: 'Twirl thing',
          figures: [_picked('california_twirl')],
        ),
      ], taxonomy: contraTaxonomy);
      expect(learned.figure('twirl thing').move, 'california_twirl');
      expect(learned.read('twirl thing').learned!.lessonIds, ['2']);
    });

    test('teaches nothing without figures the taxonomy takes', () {
      final learned = _taught({
        'mystery one': const [],
        // invalid-fixture: a move of no taxonomy, as a newer app could sync.
        'mystery two': [Figure(move: 'no_such_move')],
      });
      expect(learned.isEmpty, isTrue);
      learned
        ..leaves('mystery one')
        ..leaves('mystery two');
    });

    test('is not read from the lesson a later one replaced, though the later '
        'one is for a newer app', () {
      final learned = LearnedWordings([
        _lesson('robins twirl thing', [_picked('california_twirl')]),
        // invalid-fixture: a move of no taxonomy, as a newer app could sync.
        _lesson('robins twirl thing', [Figure(move: 'no_such_move')]),
      ], taxonomy: contraTaxonomy);
      learned.leaves('robins twirl thing');
    });

    test('may be figures danced at once, which it reads for itself only', () {
      final both = Figure.meanwhile(
        figures: [_swing('ones'), _swing('twos')],
        beats: 8,
      );
      final learned = _taught({
        'ones zonk the lot': [both],
      });
      expect(learned.figure('ones zonk the lot'), both);
      learned
        ..leaves('twos zonk the lot')
        ..leaves('ones zonk the lot (12)');
      // Its beats are its own: it has no usual ones.
      final counted = _taught({
        '(8) ones zonk the lot': [both],
      });
      expect(counted.figure('ones zonk the lot'), both);
    });
  });

  group('a line like a taught one', () {
    test('is read with its own values', () {
      final read = _hey.read('larks full hey left');
      expect(read.learned!.kind, LearnedReadingKind.pattern);
      expect(read.learned!.lessonIds, ['robins half hey right']);
      final hey = read.figures.single;
      expect(hey.move, 'hey');
      expect(hey.params, containsPair('pass1', 'role1s'));
      expect(hey.params, containsPair('length', 'full'));
      expect(hey.params, containsPair('shoulder', 'left'));
    });

    test('names every lesson that reads it so', () {
      final learned = _taught({
        'robins half hey right': [_halfHey],
        'larks full hey right': [
          _picked('hey', {'pass1': 'role1s', 'length': 'full'}),
        ],
        'larks weave': [
          _picked('hey', {'pass1': 'role1s'}),
        ],
      });
      expect(
        learned.read('ones half hey left').learned!.lessonIds,
        unorderedEquals(['robins half hey right', 'larks full hey right']),
      );
    });

    test('has the beats and hands that follow from its values', () {
      expect(_halfHey.params['beats'], 8);
      expect(_hey.figure('larks full hey left').params['beats'], 16);
      final chain = _taught({
        'robins chain over': [
          _picked('chain', {'who': 'role2s'}),
        ],
      });
      expect(chain.figure('larks chain over').params['hand'], 'left');
    });

    test('has its usual beats, whatever the lesson set by hand', () {
      final learned = _taught({
        'robins half hey right': [
          _halfHey.copyWith(params: {..._halfHey.params, 'beats': 10}),
        ],
      });
      expect(learned.figure('robins half hey right').params['beats'], 10);
      expect(learned.figure('larks half hey right').params['beats'], 8);
      expect(learned.figure('larks full hey left').params['beats'], 16);
    });

    test('has the beats the editor gives a balance', () {
      final learned = _taught({
        'N gnat time': [
          _picked('box_the_gnat', {'who': 'neighbors'}),
        ],
        for (final (who, dancers) in [('P', 'partners'), ('shadow', 'shadows')])
          '$who plain gnat': [
            _picked('box_the_gnat', {'who': dancers, 'balance': false}),
          ],
        'square bit 2 hands': [_picked('square_through')],
      });
      Object? beats(String line) => learned.figure(line).params['beats'];
      expect(beats('P gnat time'), 8);
      expect(beats('N plain gnat'), 4);
      expect(beats('square bit 2 hands'), 8);
    });

    test('has no progression and no marks of a step in it', () {
      final learned = _taught({
        'nbr zwing on': [
          _swing('neighbors')
              .copyWith(progression: true)
              .withStepMarks(uncounted: true, phraseLabel: 'A1'),
        ],
      });
      for (final line in ['nbr zwing on', 'partner zwing on']) {
        final figure = learned.figure(line);
        expect(figure.progression, isFalse);
        expect(figure.hasStepMarks, isFalse);
      }
    });

    test('states no beats when the lesson states none', () {
      final params = {..._halfHey.params}..remove('beats');
      final learned = _taught({
        'robins half hey right': [_halfHey.copyWith(params: params)],
      });
      final read = learned.figure('robins full hey right');
      expect(read.params, {...params, 'length': 'full'});
    });

    test('is only a suggestion when the lesson has a note of its own', () {
      final learned = _taught({
        'nbr zwing nicely': [
          _swing('neighbors').copyWith(note: 'watch the new dancers'),
        ],
        'shadow twirl (nicely)': [
          _picked('california_twirl', {
            'who': 'shadows',
          }).copyWith(note: 'nicely'),
        ],
      });
      learned.leaves('partner zwing nicely');
      final suggestion = learned.candidates('partner zwing nicely').single;
      expect(suggestion.unstated, [(figure: 0, param: 'note')]);
      expect(suggestion.figures.single.params['who'], 'partners');
      // The line itself has this one.
      final twirl = learned.figure('partner twirl (nicely)');
      expect(twirl.params['who'], 'partners');
      expect(twirl.note, 'nicely');
    });

    test('takes whom it is danced with for stated once the line says so', () {
      final learned = _taught({
        'nbr zwing': [_swing('neighbors').copyWith(assumedSubject: true)],
      });
      expect(learned.figure('partner zwing').assumedSubject, isFalse);
    });

    test('says what each of its words was taken for', () {
      final pieces = _hey.read('larks full hey left').learned!.pieces;
      expect(
        [for (final p in pieces) (p.words, p.param, p.value)],
        [
          ('role1s', 'pass1', 'role1s'),
          ('full', 'length', 'full'),
          ('hey', null, null),
          ('left', 'shoulder', 'left'),
        ],
      );
    });

    test('is read when a figure it does not change is danced by everyone', () {
      final learned = _taught({
        'balance the wave and neighbor whirl': [
          _balanceTheWave,
          _swing('neighbors'),
        ],
      });
      expect(learned.read('balance the wave and partner whirl').figures, [
        _balanceTheWave,
        _swing('partners'),
      ]);
    });

    test('takes a value that is also part of a name of the move', () {
      final cast = _picked('cast', {'who': 'ones', 'direction': 'down'});
      final learned = _taught({
        'ones cast down zonk': [cast],
      });
      expect(
        learned.figure('twos cast up zonk'),
        _picked('cast', {'who': 'twos', 'direction': 'up'}),
      );
    });

    test('is not read in another order', () {
      _hey
        ..leaves('full hey left larks')
        ..leaves('larks hey full left');
      final balance = _taught({
        'balance N zwing': [
          _swing('neighbors', {'prefix': 'balance'}),
        ],
      });
      expect(balance.figure('balance P zwing').params['prefix'], 'balance');
      balance.leaves('P zwing, balance');
      // A lesson that tells its figures out of order shows no more than that.
      final after = _taught({
        'partner zonk neighbor': [
          _swing('neighbors'),
          _allemande('partners', 'left'),
        ],
      });
      expect(after.candidates('partner zonk shadow'), isEmpty);
    });

    test('is not read when its values could change places', () {
      final learned = _taught({
        'robins whirl larks': [
          _picked('roll_away', {'who': 'role2s', 'whom': 'role1s'}),
        ],
      });
      expect(learned.figure('ones whirl twos').params, {
        ...learned.figure('robins whirl larks').params,
        'who': 'ones',
        'whom': 'twos',
      });
      learned.leaves('ones twos whirl');
      // With one of two left out it is the second, for a suggestion.
      final together = _taught({
        'robins larks whirl': [
          _picked('roll_away', {'who': 'role2s', 'whom': 'role1s'}),
        ],
      });
      final read = together.candidates('ones whirl').single;
      expect(read.figures.single.params['who'], 'ones');
      expect(read.unstated, [(figure: 0, param: 'whom')]);
    });

    test('is not read when a word of it is left over', () {
      _hey
        ..leaves('larks full hey left twice')
        ..leaves('larks hey partners left')
        ..leaves('larks full hey left again and again');
    });

    test('is not read when it lacks a word of the pattern', () {
      _hey.leaves('larks full left');
      final twice = _taught({
        'robins zoom right zoom': [
          _picked('cast', {'who': 'role2s', 'direction': 'right'}),
        ],
      });
      expect(twice.figure('larks zoom left zoom').params['direction'], 'left');
      twice.leaves('larks zoom left');
    });

    test('is not read when it leaves out a value, but gives a suggestion', () {
      // `hey` alone is as likely a full hey as the usual half.
      _hey.leaves('larks hey left');
      final suggestion = _hey.candidates('role1s hey left').single;
      expect(suggestion.unstated, [(figure: 0, param: 'length')]);
      expect(suggestion.figures.single.params['pass1'], 'role1s');
    });

    test('takes a word that would do for two of its values for the first', () {
      final learned = _taught({
        'N zonk left right yo': [
          _picked('allemande', {'who': 'neighbors', 'hand': 'left'}),
          _picked('star', {'hand': 'right'}),
        ],
      });
      final offered = learned.candidates('N zonk right yo').single;
      expect(offered.figures.first.params['hand'], 'right');
      expect(offered.unstated, contains((figure: 1, param: 'hand')));
    });

    test('says of dancers it leaves out that they are assumed', () {
      final learned = _taught({
        'neighbors whirl': [_swing('neighbors')],
      });
      final read = learned.candidates('whirl').single;
      expect(read.unstated, [(figure: 0, param: 'who')]);
      expect(read.figures.single.assumedSubject, isTrue);
      expect(learned.figure('partners whirl').assumedSubject, isFalse);
    });

    test('gives no suggestion without a value its move requires', () {
      final learned = _taught({
        'neighbors zoom across': [
          _picked('pass_through', {'who': 'neighbors', 'where': 'across'}),
        ],
      });
      expect(learned.read('partners zoom across').learned, isNotNull);
      expect(learned.candidates('zoom across'), isEmpty);
      expect(learned.candidates('neighbors zoom'), isEmpty);
      // Nor where the word for it is another figure's too.
      final both = _taught({
        for (final (word, who) in [('N', 'neighbors'), ('P', 'partners')])
          '$word zonk and yo': [
            _swing(who),
            _picked('pass_through', {'who': who}),
          ],
      });
      final read = both.read('shadow zonk and yo').figures;
      expect(read.map((f) => f.params['who']), ['shadows', 'shadows']);
      expect(both.candidates('zonk and yo'), isEmpty);
    });

    test('gives suggestions only when no lesson says all of it', () {
      final learned = _taught({
        'neighbors whirl': [_swing('neighbors')],
        'neighbors whirl balance': [
          _swing('neighbors', {'prefix': 'balance'}),
        ],
      });
      final read = learned.candidates('partners whirl').single;
      expect(read.unstated, isEmpty);
      expect(read.lessonIds, ['neighbors whirl']);
    });

    test('is not read when the lesson has no words but its values', () {
      final learned = _taught({
        'robins half right': [_halfHey],
      });
      expect(learned.read('robins half right').learned, isNotNull);
      learned.leaves('larks full left');
      final two = _taught({
        'N left, P right': [
          _allemande('neighbors', 'left'),
          _allemande('partners', 'right'),
        ],
      });
      expect(two.read('N left, P right').learned, isNotNull);
      two.leaves('P right, N left');
    });

    test('is not read from a lesson for its line only', () {
      final learned = _taught({
        'robins half hey right': [_halfHey],
      }, exactOnly: true);
      expect(learned.figure('robins half hey right'), _halfHey);
      learned.leaves('larks full hey left');
      final word = {
        'nbr swing round': [
          _picked('swing', {'who': 'neighbors'}),
        ],
      };
      expect(_taught(word).words, isNotEmpty);
      expect(_taught(word, exactOnly: true).words, isEmpty);
    });

    test('is not read from a figure with wording of its own', () {
      for (final figure in [
        _halfHey.copyWith(wordingOverride: 'robins weave'),
        _halfHey.copyWith(walkthroughOverride: 'robins start by the right'),
      ]) {
        final learned = _taught({
          'robins half hey right': [figure],
        });
        expect(learned.read('robins half hey right').learned, isNotNull);
        learned.leaves('larks full hey left');
      }
    });

    test('does not change a value the figure repeats in its note', () {
      final learned = _taught({
        'mad robin cw (larks in front)': [
          _picked('mad_robin', {
            'who': 'role1s',
            'direction': 'clockwise',
          }).copyWith(note: 'larks in front'),
        ],
      });
      expect(
        learned.figure('mad robin ccw (larks in front)').params['direction'],
        'counterclockwise',
      );
      learned.leaves('mad robin cw (robins in front)');
    });

    test('does not take an everyday word for a usual value', () {
      // A swing ends facing in anyway: this line does not say so.
      final learned = _taught({
        'ones spin in the corner': [
          _picked('swing', {'who': 'ones'}),
        ],
      });
      expect(learned.figure('twos spin in the corner').params['who'], 'twos');
      learned.leaves('ones spin out the corner');
    });
  });

  group("the app's own reading", () {
    test('is kept for a line the caller has corrected none like', () {
      final learned = _taught({
        'robins allemande left 1.5 zoom': [
          _picked('allemande', {'who': 'role2s', 'hand': 'left'}),
        ],
      });
      final read = learned.read('larks allemande left 1.5');
      expect(read.learned, isNull);
      expect(read.figures, _builtIn('larks allemande left 1.5'));
    });

    test('is kept beside a lesson for a line it does not read', () {
      final swing = _swing('partners');
      final learned = _taught({
        'neighbors whirl': [_swing('neighbors')],
      });
      final read = learned.resolve(
        'partners whirl',
        builtIn: (line) => line == 'partners whirl'
            ? [_allemande('partners', 'left')]
            : _builtIn(line),
      );
      expect(read.learned, isNull);
      expect(read.figures, [_allemande('partners', 'left')]);
      expect(learned.read('partners whirl').figures, [swing]);
    });

    test('gives way to a correction, there and in lines like it', () {
      const line = 'partner california twirl';
      expect(_builtIn(line).single.move, 'california_twirl');
      final learned = _taught({
        line: [
          _picked('box_the_gnat', {'who': 'partners'}),
        ],
      });
      expect(learned.figure(line).move, 'box_the_gnat');
      final neighbor = learned.figure('neighbor california twirl');
      expect(neighbor.move, 'box_the_gnat');
      expect(neighbor.params['who'], 'neighbors');
      expect(learned.read('partner swing').learned, isNull);
    });

    test('stands in lines like a correction that may be its line only', () {
      const line = 'robins chain to partner';
      final learned = _taught({
        line: [
          _picked('chain', {'who': 'role2s', 'where': 'leftDiagonal'}),
        ],
      });
      expect(learned.figure(line).params['where'], 'leftDiagonal');
      const larks = 'larks chain to partner';
      expect(learned.read(larks).learned, isNull);
      expect(learned.read(larks).figures, _builtIn(larks));
      expect(learned.candidates(larks).single.unstated, [
        (figure: 0, param: 'where'),
      ]);
    });

    test('is not displaced by a lesson that agrees with it', () {
      const line = 'robins chain to partner';
      final learned = _taught({line: _builtIn(line)});
      expect(learned.read('larks chain to partner').learned, isNull);
    });
  });

  group('a word that could state two things', () {
    test('is kept to a line that names its figures out of order', () {
      final star = _picked('star', {'hand': 'left'});
      final learned = _taught({
        'star L after N alle L': [_allemande('neighbors', 'left'), star],
        'zork L after N zonk L': [_allemande('neighbors', 'left'), star],
        'N alle L after P alle L': [
          _allemande('partners', 'left'),
          _allemande('neighbors', 'left'),
        ],
        'N alle L zink star L': [_allemande('neighbors', 'left'), star],
        'star L following N alle L': [_allemande('neighbors', 'left'), star],
        'P swg after': [_swing('partners')],
      });
      // Which `L` is whose would be a guess.
      for (final line in [
        'star R after N alle L',
        'star L after N alle R',
        'zork R after N zonk L',
        'N alle R after P alle L',
        'star R following N alle L',
      ]) {
        learned.leaves(line);
        expect(learned.candidates(line), isEmpty, reason: line);
      }
      expect(learned.read('star L after N alle L').learned, isNotNull);
      expect(learned.read('P alle R zink star L').learned, isNotNull);
      expect(learned.read('N swg after').learned, isNotNull);
    });

    final partner = [
      _picked('shoulder_round', {'who': 'partners'}),
      _picked('swing', {'who': 'partners'}),
    ];
    final neighbor = [
      _picked('shoulder_round', {'who': 'neighbors'}),
      _picked('swing', {'who': 'neighbors'}),
    ];

    test('is kept to its lesson: one line does not show which', () {
      _taught({
        'partner right-shoulder and swing': partner,
      }).leaves('neighbor right-shoulder and swing');
    });

    test('is settled by a second lesson, for every line', () {
      final read = _taught({
        'partner right-shoulder and swing': partner,
        'neighbor right-shoulder and swing': neighbor,
      }).read('shadow right-shoulder and swing');
      expect(
        [
          for (final figure in read.figures)
            (figure.move, figure.params['who']),
        ],
        [('shoulder_round', 'shadows'), ('swing', 'shadows')],
      );
    });

    test('is not settled by a lesson for its line only', () {
      const line = 'shadow right-shoulder and swing';
      LearnedWordings of({required bool only}) => LearnedWordings([
        _lesson('partner right-shoulder and swing', partner),
        _lesson('neighbor right-shoulder and swing', neighbor, exactOnly: only),
      ], taxonomy: contraTaxonomy);
      expect(of(only: false).read(line).learned, isNotNull);
      of(only: true).leaves(line);
    });

    test('is settled the other way when the lessons say so', () {
      // The second figure is always with partners.
      final learned = _taught({
        'partner right-shoulder and swing': partner,
        'neighbor right-shoulder and swing': [neighbor.first, partner.last],
      });
      final read = learned.read('shadow right-shoulder and swing');
      expect(
        [for (final figure in read.figures) figure.params['who']],
        ['shadows', 'partners'],
      );
      // Or the first one is.
      final other = _taught({
        'partner right-shoulder and swing': partner,
        'neighbor right-shoulder and swing': [partner.first, neighbor.last],
      });
      expect(
        other
            .read('shadow right-shoulder and swing')
            .figures
            .map((f) => f.params['who']),
        ['partners', 'shadows'],
      );
    });

    test('includes a lone R or L while the role goes unsaid', () {
      // R is the robins here, and would be taken for a right hand.
      _taught({
        'R ch': [
          _picked('chain', {'who': 'role2s'}),
        ],
      }).leaves('L ch');
      // Whichever robins it is.
      final next = _taught({
        'next L alle L': [_allemande('nextRole1s', 'left')],
      });
      for (final line in ['next R alle L', 'next L alle R', 'next R alle R']) {
        next.leaves(line);
      }
      // With no role in the figure it can only be the hand.
      final neighbors = _taught({
        'N whirl L': [_allemande('neighbors', 'left')],
      });
      expect(neighbors.figure('N whirl R').params['hand'], 'right');
    });

    test('is kept when the line states it once more', () {
      // Whom to swing and whom to circle to: the lesson has them the same.
      final learned = _taught({
        'circ L 3/4 to P, P whirl': [
          _picked('circle', {'direction': 'left', 'places': 3}),
          _swing('partners'),
        ],
        'P bal, P twirl': [
          _swing('partners', {'prefix': 'balance'}),
        ],
      });
      learned
        ..leaves('circ L 3/4 to N, P whirl')
        ..leaves('circ L 3/4 to P, N whirl')
        ..leaves('N bal, P twirl')
        ..leaves('P bal, N twirl');
      final circle = learned.read('circ R 3/4 to P, P whirl').figures.first;
      expect(circle.params['direction'], 'right');
    });

    test('is not read from the end of a longer name', () {
      final learned = _taught({
        'new partner twizzle': [_swing('partners')],
      });
      expect(learned.figure('new shadow twizzle').params['who'], 'shadows');
      learned.leaves('new neighbor twizzle');
    });

    test('is kept where two values of one figure are the same', () {
      const line = 'zork around larks, larks in front';
      Figure robin(String who, String whom) =>
          _picked('mad_robin', {'who': who, 'whom': whom});
      // Which of the larks go in front, and which do they go around?
      final same = _taught({
        line: [robin('role1s', 'role1s')],
      });
      expect(same.figure(line), robin('role1s', 'role1s'));
      same
        ..leaves('zork around robins, larks in front')
        ..leaves('zork around larks, robins in front');
      final both = _taught({
        line: [robin('role1s', 'role1s')],
        'zork around robins, larks in front': [robin('role1s', 'role2s')],
      });
      expect(
        both.figure('zork around larks, robins in front'),
        robin('role2s', 'role1s'),
      );
      // Two figures are told in order.
      final two = _taught({
        'N alle L, star L': [
          _allemande('neighbors', 'left'),
          _picked('star', {'hand': 'left'}),
        ],
      });
      final hands = two.read('N alle R, star L').figures;
      expect(hands.map((f) => f.params['hand']), ['right', 'left']);
    });

    test('in one figure is kept to its lesson too', () {
      final learned = _taught({
        'larks star prom w/ L hands': [
          _picked('star_promenade', {
            'who': 'role1s',
            'center': 'role1s',
            'centerHand': 'left',
          }),
        ],
      });
      learned.leaves('robins star prom w/ L hands');
    });
  });

  group('a value that no word of the lesson states', () {
    final toWave = _taught({
      'N alle left 3/4 to a wave, robins in the middle': [
        _allemande('neighbors', 'left', 0.75),
        _picked('form_short_waves', {
          'center': 'role2s',
          'centerHand': 'right',
        }),
      ],
    });

    test('is a suggestion where it may follow from what differs', () {
      // The hand in the middle of the wave is the one that did not turn.
      const line = 'N alle right 3/4 to a wave, robins in the middle';
      toWave.leaves(line);
      final suggestion = toWave.candidates(line).single;
      expect(suggestion.unstated, contains((figure: 1, param: 'centerHand')));
      expect(suggestion.figures.first.params['hand'], 'right');
    });

    test('is a suggestion in a position, though it is the usual one', () {
      final learned = _taught({
        'N alle R 1.5 to wavy line': [
          _allemande('neighbors', 'right'),
          _picked('form_short_waves'),
        ],
      });
      learned.leaves('N alle R 1x to wavy line');
      expect(
        learned.candidates('N alle R 1x to wavy line').single.unstated,
        contains((figure: 1, param: 'center')),
      );
    });

    test('is read once a second lesson has it with another value', () {
      final waves = _picked('form_short_waves');
      final learned = _taught({
        'N alle R 1.5 to wavy line': [_allemande('neighbors', 'right'), waves],
        'P alle R 1.5 to wavy line': [_allemande('partners', 'right'), waves],
      });
      final read = learned.read('shadow alle R 1.5 to wavy line');
      expect(read.learned!.lessonIds, hasLength(2));
      expect(read.figures.first.params['who'], 'shadows');
      // Another turn is still in doubt, and so are dancers of another kind:
      // the larks do not turn into the wave that neighbors do.
      learned
        ..leaves('shadow alle R 1x to wavy line')
        ..leaves('larks alle R 1.5 to wavy line')
        ..leaves('ones alle R 1.5 to wavy line');
      final roles = _taught({
        'robins alle R 1.5 to wavy line': [
          _allemande('role2s', 'right'),
          waves,
        ],
        'P alle R 1.5 to wavy line': [_allemande('partners', 'right'), waves],
      });
      for (final who in ['larks', 'shadow']) {
        final line = '$who alle R 1.5 to wavy line';
        expect(roles.read(line).learned, isNotNull, reason: line);
      }
      roles
        ..leaves('ones alle R 1.5 to wavy line')
        // One lark is not the larks.
        ..leaves('first role1 alle R 1.5 to wavy line');
      final couples = _taught({
        for (final who in ['ones', 'twos'])
          '$who alle R 1.5 to wavy line': [_allemande(who, 'right'), waves],
      });
      expect(couples.read('threes alle R 1.5 to wavy line').learned, isNotNull);
      // Nor do these say anything of the whole set, or of its corners.
      learned
        ..leaves('everyone alle R 1.5 to wavy line')
        ..leaves('centers alle R 1.5 to wavy line')
        ..leaves('first corners alle R 1.5 to wavy line');
      // An amount settles nothing but itself: half a turn more puts the other
      // ones in the middle.
      final amounts = _taught({
        'N alle R 3/4 to wavy line': [
          _allemande('neighbors', 'right', 0.75),
          waves,
        ],
        'N alle R 1 3/4 to wavy line': [
          _allemande('neighbors', 'right', 1.75),
          waves,
        ],
      });
      for (final amount in ['1/4', '1/2', '1', '1 1/4', '1 1/2']) {
        amounts.leaves('N alle R $amount to wavy line');
      }
    });

    test('is a suggestion when it is who else is in the figure', () {
      // The usual ones for the lesson, but nobody rolls away from themselves.
      final learned = _taught({
        'larks roll zork': [
          _picked('roll_away', {'who': 'role1s'}),
        ],
        'P zonk thru 4': [
          _picked('square_through', {'who': 'partners', 'places': 4}),
        ],
      });
      for (final (line, param) in [
        ('partners roll zork', 'whom'),
        ('N zonk thru 4', 'who2'),
      ]) {
        learned.leaves(line);
        expect(learned.candidates(line).single.unstated, [
          (figure: 0, param: param),
        ]);
      }
      // Not when it is something else that differs.
      expect(learned.figure('P zonk thru 3').params['who2'], 'neighbors');
    });

    test('is a suggestion though the app reads the words spelled out', () {
      // Once around is the lesson's; the app would say once and a half.
      final learned = _taught({
        'nbr alle L': [_allemande('neighbors', 'left', 1)],
      });
      learned.leaves('nbr alle R');
      expect(
        learned.candidates('nbr alle R').single.figures.single.params['travel'],
        1,
      );
      // A value that the lesson's line states and this one does not is no such
      // doubt: here is a reader that has another usual one.
      final stated = _taught({
        'nbr alle L 1x': [_allemande('neighbors', 'left', 1)],
      });
      final read = stated.resolve(
        'nbr alle R',
        builtIn: (line) => line == 'neighbors allemande R'
            ? [_allemande('neighbors', 'right', 2)]
            : _builtIn(line),
      );
      expect(read.learned?.kind, LearnedReadingKind.words);
      expect(read.figures.single.params['travel'], 2);
      // Nor is a note, which stays with the lesson's line.
      final noted = _taught({
        'nbr allemande left': [
          _allemande('neighbors', 'left').copyWith(note: 'gently'),
        ],
      });
      expect(
        noted.figure('nbr allemande right'),
        _builtIn('neighbors allemande right').single,
      );
    });

    test('is a suggestion when no word is there to say it', () {
      const line = 'partner swing';
      final down = {'endFacing': 'down'};
      final one = _taught({
        line: [_swing('partners', down)],
      });
      expect(one.figure(line).params['endFacing'], 'down');
      expect(one.read('neighbor swing').learned, isNull);
      expect(one.read('neighbor swing').figures, _builtIn('neighbor swing'));
      expect(one.candidates('neighbor swing').single.unstated, [
        (figure: 0, param: 'endFacing'),
      ]);
      // A second lesson shows that the caller means it of every swing.
      final two = _taught({
        line: [_swing('partners', down)],
        'neighbor swing': [_swing('neighbors', down)],
      });
      expect(two.figure('shadow swing').params['endFacing'], 'down');
      // The word for the move does not say it, however short.
      final short = _taught({
        'partner S': [_swing('partners', down)],
      });
      expect(short.candidates('neighbor S').single.unstated, [
        (figure: 0, param: 'endFacing'),
      ]);
      // Other words may say it, or may not.
      final words = _taught({
        'partner swing in a line': [_swing('partners', down)],
      });
      words.leaves('shadow swing in a line');
      expect(words.candidates('shadow swing in a line'), hasLength(1));
    });

    test('is read when the editor fills it in from those stated', () {
      final chain = _picked('chain', {'who': 'role1s'});
      expect(chain.params['hand'], 'left');
      final learned = _taught({
        'larks chain over': [chain],
      });
      expect(learned.figure('robins chain over').params['hand'], 'right');
    });
  });

  group('a number', () {
    final circle = _taught({
      'circ L 3': [
        _picked('circle', {'direction': 'left', 'places': 3}),
      ],
      'nbr alle L 1.5': [_allemande('neighbors', 'left')],
    });

    test('states places or turns, with or without its zero', () {
      expect(circle.figure('circ R 4').params['places'], 4);
      expect(circle.figure('circ R 8 places').params['places'], 8);
      final zonk = _taught({
        'zonk L 3 places': [
          _picked('circle', {'direction': 'left', 'places': 3}),
        ],
      });
      expect(zonk.figure('zonk R 8 places').params['places'], 8);
      expect(zonk.figure('zonk R 1 place').params['places'], 1);
      zonk
        ..leaves('zonk R 4')
        ..leaves('zonk R 1');
      expect(circle.figure('nbr alle R .5').params['travel'], 0.5);
      expect(circle.figure('nbr alle R 1').params['travel'], 1);
    });

    test('that could be something else is not taken for either', () {
      for (final line in [
        'circ R .5', // half a place
        'circ R 8', // as likely the beats
        'nbr alle R 3', // as likely three places
        'nbr alle R 8',
        'circ R 2', // two places, or twice around
      ]) {
        circle.leaves(line);
      }
      // Once around, which is not the lesson's kind of number: the app's own
      // reader knows it.
      final once = circle.read('circ R 1');
      expect(once.learned!.kind, LearnedReadingKind.words);
      expect(once.figures.single.params['places'], 4);
      final both = _taught({
        'zonk L 3': [
          _picked('circle', {'direction': 'left', 'places': 3}),
        ],
        'zonk L 1': [
          _picked('circle', {'direction': 'left', 'places': 4}),
        ],
        'zork L 2': [
          _picked('circle', {'direction': 'left', 'places': 2}),
        ],
      });
      expect(both.figure('zonk R 1').params['places'], 4);
      expect(both.figure('zonk R 3').params['places'], 3);
      expect(both.figure('zork R 2').params['places'], 2);
      both
        ..leaves('zonk L 2')
        ..leaves('zork L 3');
    });

    test('in brackets is a count and never a value', () {
      final learned = _taught({
        'circ L 3 nbr zwing': [
          _picked('circle', {'direction': 'left', 'places': 3}),
          _swing('neighbors'),
        ],
        'bal ring zonk': [_picked('balance_the_ring')],
        'circ L 3': [
          _picked('circle', {'direction': 'left', 'places': 3}),
        ],
      });
      learned
        ..leaves('circ L (4) nbr zwing')
        ..leaves('circ L (4) nbr zwing (4)');
      final parts = learned.read('bal ring zonk (8) circ L 4 (6)').figures;
      expect([for (final f in parts) f.params['beats']], [8, 6]);
      expect(parts.last.params['places'], 4);
    });
  });

  test('a line whose values rule each other out is not read', () {
    // Everyone has no one hand to balance by.
    final learned = _taught({
      'N zonk R hand yo': [
        _picked('balance', {'who': 'neighbors', 'hand': 'right'}),
      ],
    });
    expect(learned.figure('P zonk L hand yo').params['hand'], 'left');
    learned.leaves('everyone zonk R hand yo');
    // Nor when the hand is one that lines like it do not change.
    final twice = _taught({
      'N zonk right hand, right': [
        _picked('balance', {'who': 'neighbors', 'hand': 'right'}),
      ],
    });
    expect(twice.figure('P zonk right hand, right').params['hand'], 'right');
    twice.leaves('everyone zonk right hand, right');
    expect(twice.candidates('everyone zonk right hand, right'), isEmpty);
    // Nor does a lesson for it say anything of the lines that can be read.
    final both = _taught({
      'N zonk R hand yo': [
        _picked('balance', {'who': 'neighbors', 'hand': 'right'}),
      ],
      'everyone zonk R hand yo': [_picked('balance_the_ring')],
    });
    expect(both.figure('P zonk L hand yo').params['hand'], 'left');
    // And it settles no doubt about them: here, who is in the wave.
    final wave = _picked('form_short_waves', {
      'sides': 'shadows',
      'centerHand': 'right',
    });
    final doubt = _taught({
      'N bal left hand, zork': [
        _picked('balance', {'who': 'neighbors', 'hand': 'left'}),
        wave,
      ],
      'everyone bal left hand, zork': [_picked('balance_the_ring'), wave],
    });
    doubt.leaves('P bal left hand, zork');
    expect(doubt.candidates('P bal left hand, zork'), isNotEmpty);
  });

  group('lessons that disagree', () {
    test('do not disagree over a note, which stays with its line', () {
      final learned = _taught({
        'robins half hey right': [_halfHey],
        'larks half hey right': [
          _picked('hey', {
            'pass1': 'role1s',
            'length': 'half',
          }).copyWith(note: 'mine'),
        ],
      });
      expect(learned.figure('ones half hey right').params['pass1'], 'ones');
    });

    test('narrow the pattern to what they agree on', () {
      final cross = _picked('pass_by', {'who': 'role2s', 'shoulder': 'left'});
      final loop = _picked('box_circulate', {'who': 'role1s'});
      final one = _taught({
        'robins go across L-shoulder': [cross],
      });
      expect(one.figure('ones go across L-shoulder').params['who'], 'ones');
      final both = _taught({
        'robins go across L-shoulder': [cross],
        'larks go across L-shoulder': [loop],
      });
      expect(both.figure('robins go across L-shoulder'), cross);
      expect(both.figure('larks go across L-shoulder'), loop);
      both.leaves('ones go across L-shoulder');
      expect(
        both.figure('robins go across R-shoulder').params['shoulder'],
        'right',
      );
    });

    test('do not disagree over beats, which stay with their line', () {
      Figure swing(String who, int beats) {
        final figure = _swing(who);
        return figure.copyWith(params: {...figure.params, 'beats': beats});
      }

      final learned = _taught({
        'robins whirl': [swing('role2s', 10)],
        'larks whirl': [swing('role1s', 12)],
      });
      expect(learned.read('larks whirl').figures.single.params['beats'], 12);
      expect(learned.figure('ones whirl'), _swing('ones'));
    });

    test('hold a pattern to its order, when that is what differs', () {
      final learned = _taught({
        'robins whirl 1.5': [
          _picked('two_hand_turn', {'who': 'role2s', 'travel': 1.5}),
        ],
        '1.5 whirl robins': [
          _picked('shoulder_round', {'who': 'role2s', 'travel': 1.5}),
        ],
      });
      expect(learned.figure('larks whirl 1').move, 'two_hand_turn');
      expect(learned.figure('1 whirl larks').move, 'shoulder_round');
    });

    test('narrow a pattern by a lesson for its line only', () {
      final cross = _picked('pass_by', {'who': 'role2s', 'shoulder': 'left'});
      WordingLesson lesson(String text, Figure figure, {bool only = false}) =>
          WordingLesson(
            id: text,
            text: text,
            figures: [figure],
            exactOnly: only,
          );
      final robins = lesson('robins go across L-shoulder', cross);
      final larks = lesson(
        'larks go across L-shoulder',
        _picked('box_circulate', {'who': 'role1s'}),
        only: true,
      );
      LearnedWordings of(List<WordingLesson> lessons) =>
          LearnedWordings(lessons, taxonomy: contraTaxonomy);
      const line = 'ones go across L-shoulder';
      expect(of([robins]).figure(line).params['who'], 'ones');
      // Who it is turns out to matter, so another who is not read.
      of([robins, larks]).leaves(line);
      of([larks, robins]).leaves(line);
    });

    test('about a line give suggestions, not a reading', () {
      // Each holds the values its own note repeats, and takes any other, so
      // neither shows that the other is wrong. One is closer to the line.
      final learned = _taught({
        'robins half dizzy right (robins first)': [
          _halfHey.copyWith(note: 'robins first'),
        ],
        'larks full dizzy left (robins first)': [
          _picked('hey', {
            'pass1': 'role1s',
            'length': 'full',
            'shoulder': 'left',
          }).copyWith(note: 'left robins'),
        ],
      });
      const line = 'robins half dizzy left (robins first)';
      learned.leaves(line);
      expect(
        learned.candidates(line).map((reading) => reading.figures.single.note),
        ['robins first', 'left robins'],
      );
    });
  });

  group('an abbreviation', () {
    final learned = _taught({
      'nbr alle L 1x': [
        _picked('allemande', {
          'who': 'neighbors',
          'hand': 'left',
          'travel': 1.0,
        }),
      ],
    });

    test('is learned from the figure it was taught with', () {
      expect(
        {for (final word in learned.words) word.word: word.meaning},
        {'alle': 'allemande', 'nbr': 'neighbors'},
      );
      expect(learned.words.last.lessonIds, ['nbr alle L 1x']);
    });

    test('of a role stays in its pattern', () {
      // `lds` is short for the leads here, and as well for the ladies.
      final learned = _taught({
        'lds roll fls away': [
          _picked('roll_away', {'who': 'role1s', 'whom': 'role2s'}),
        ],
        'rbns zwing': [_swing('role2s')],
        'chayn w/ roles swapped': [
          _picked('chain', {'who': 'role1s'}),
        ],
        'mad rob': [_picked('mad_robin')],
        'LL': [_picked('long_lines')],
      });
      expect([for (final word in learned.words) word.word], ['ll']);
      learned
        ..leaves('roles swing')
        ..leaves('rob do si do')
        ..leaves('lds do si do')
        ..leaves('rbns chain');
      expect(learned.figure('rbns zwing').params['who'], 'role2s');
    });

    test('is no word that states a value', () {
      // This `one` is whom they go around, not short for the ones.
      final learned = LearnedWordings([
        WordingLesson(
          id: 'around',
          text: 'sprt around one',
          figures: [
            Figure(
              move: 'sq_separate',
              params: {'who': 'ones', 'around': 'aroundOne'},
            ),
          ],
        ),
      ], taxonomy: squareTaxonomy);
      expect([for (final word in learned.words) word.word], ['sprt']);
    });

    test('goes for numbered couples written short', () {
      final learned = _taught({
        'robins zwing': [_swing('role2s')],
      });
      expect(learned.figure('1s zwing').params['who'], 'ones');
      expect(learned.figure('2s zwing').params['who'], 'twos');
    });

    test(
      'of one letter, or two that fit other words, stays in its pattern',
      () {
        final learned = _taught({
          'C L 3/4': [
            _picked('circle', {'direction': 'left', 'places': 3}),
          ],
          'P S': [_swing('partners')],
          // `ch` would do for a chase as well.
          'robins ch over': [
            _picked('chain', {'who': 'role2s'}),
          ],
          'nb zwing': [_swing('neighbors')],
        });
        expect([for (final word in learned.words) word.word], ['nb']);
        expect(learned.figure('C R 1/2').params['direction'], 'right');
        expect(learned.figure('N S').params['who'], 'neighbors');
        // The robins' chain, and a star.
        learned
          ..leaves('robins C')
          ..leaves('S L 1x')
          ..leaves('ch the neighbors');
      },
    );

    test('is given up when a lesson for its line only says otherwise', () {
      final shadows = _lesson('shd zwing', [_swing('shadows')]);
      Iterable<String> words(List<WordingLesson> lessons) => LearnedWordings(
        lessons,
        taxonomy: contraTaxonomy,
      ).words.map((w) => w.word);
      expect(words([shadows]), ['shd']);
      expect(
        words([
          shadows,
          _lesson('partner shd round', [
            _picked('shoulder_round', {'who': 'partners'}),
          ], exactOnly: true),
        ]),
        isNot(contains('shd')),
      );
    });

    test('is read in other lines, by the app and by patterns', () {
      final swing = learned.read('nbr swing');
      expect(swing.learned!.kind, LearnedReadingKind.words);
      expect(swing.figures, _builtIn('neighbors swing'));
      expect(swing.learned!.pieces.single.spelledOut, 'neighbors');
      final turn = learned.figure('nbr alle R 1 1/2');
      expect(turn.params, containsPair('hand', 'right'));
      expect(turn.params, containsPair('travel', 1.5));
    });

    test('says which lessons taught it, beside those of the pattern', () {
      final both = _taught({
        'nbr zwing': [_swing('neighbors')],
        'robins half hey right': [_halfHey],
      });
      expect(
        both.read('nbr half hey left').learned!.lessonIds,
        unorderedEquals(['nbr zwing', 'robins half hey right']),
      );
    });

    test('is read by the app where a pattern would leave out a value', () {
      final learned = _taught({
        'nbr swing balance': [
          _picked('swing', {'who': 'neighbors', 'prefix': 'balance'}),
        ],
      });
      expect(learned.candidates('nbr swing').single.unstated, [
        (figure: 0, param: 'prefix'),
      ]);
      expect(learned.read('nbr swing').figures, _builtIn('neighbors swing'));
    });

    test("gives way to a word of the caller's dialect", () {
      final own = Dialect(
        name: 'own',
        roles: const {
          'role1': RoleTerm('lark'),
          'role2': RoleTerm('nb', plural: 'nbr'),
        },
      );
      expect(learned.read('nbr swing').learned, isNotNull);
      expect(learned.read('nbr swing', dialect: own).learned, isNull);
    });

    test('is not used when words of the line would be left over', () {
      // The app would read `neighbors swing` and keep `zonk` as a note.
      expect(_builtIn('neighbors swing zonk').single.note, 'zonk');
      learned.leaves('nbr swing zonk');
    });

    test('with two meanings is not learned', () {
      final shadow = {
        'shd zwing': [_swing('shadows')],
      };
      expect(_taught(shadow).words.single.word, 'shd');
      final split = _taught({
        ...shadow,
        'partner shd round': [
          _picked('shoulder_round', {'who': 'partners'}),
        ],
      });
      expect(split.words, isEmpty);
      expect(split.figure('shd zwing').params['who'], 'shadows');
    });

    test('never gives a word the app knows another meaning', () {
      final learned = _taught({
        // A move's name, dancers, and an everyday word.
        'star thing': [_picked('starburst')],
        'all thing': [_allemande('partners', 'left')],
        'start thing': [_picked('starburst')],
      });
      expect(learned.words, isEmpty);
    });

    test('is never a single letter', () {
      // The app has one word it would do for.
      final learned = _taught({
        'whirl u': [
          _picked('cast', {'direction': 'up'}),
        ],
      });
      expect(learned.words, isEmpty);
    });

    test('is not read by the app where two lessons disagree', () {
      final learned = _taught({
        'bal zonk': [_balanceTheWave],
        'robins half balance right (robins first)': [
          _halfHey.copyWith(note: 'robins first'),
        ],
        'larks full balance left (robins first)': [
          _picked('hey', {
            'pass1': 'role1s',
            'length': 'full',
            'shoulder': 'left',
          }).copyWith(note: 'left robins'),
        ],
      });
      const line = 'robins half bal left (robins first)';
      expect(learned.words.single.word, 'bal');
      expect(learned.candidates(line), hasLength(2));
      final read = learned.resolve(
        line,
        builtIn: (line) =>
            line.contains('balance') ? [_swing('neighbors')] : _builtIn(line),
      );
      expect(read.learned, isNull);
    });
  });

  group('a line of several figures', () {
    final learned = _taught({
      'balance the wave': [_balanceTheWave],
    });
    List<(String, Object?)> read(LearnedWordings learned, String line) {
      final read = learned.read(line);
      expect(read.learned?.kind, LearnedReadingKind.parts, reason: line);
      return [
        for (final f in read.figures)
          (
            f.move,
            f.params['beats'] ??
                canonicalBeatsFor(contraTaxonomy, f.move, f.params),
          ),
      ];
    }

    test('is read a figure at a time by the counts between them', () {
      final read = learned.read(
        'balance the wave (4) neighbors allemande right 3/4 (6)',
      );
      expect(read.learned!.kind, LearnedReadingKind.parts);
      expect(read.learned!.lessonIds, ['balance the wave']);
      expect(
        [for (final figure in read.figures) figure.move],
        ['balance', 'allemande'],
      );
      expect(read.learned!.pieces.last.figure, 1);
    });

    test('gives each count to the figure before it', () {
      expect(read(learned, 'balance the wave (2) neighbors swing (6)'), [
        ('balance', 2),
        ('swing', 6),
      ]);
      expect(read(learned, 'balance the wave [4], neighbors swing (12).'), [
        ('balance', 4),
        ('swing', 12),
      ]);
      expect(read(_hey, 'neighbors swing (12) larks full hey left (10)'), [
        ('swing', 12),
        ('hey', 10),
      ]);
    });

    test('compares it with the usual beats of a lesson that states none', () {
      final learned = _taught({
        'zork': [
          testFigure(move: 'do_si_do', params: const {'who': 'neighbors'}),
        ],
      });
      expect(read(learned, 'zork (8) partner swing (8)'), [
        ('do_si_do', 8),
        ('swing', 8),
      ]);
      // Nothing says how long it is here.
      final uncounted = learned.read('zork; partner swing').figures.first;
      expect(uncounted.params, {'who': 'neighbors'});
    });

    test('is read when a count is inside the words of a lesson', () {
      final zork = _taught({
        'zork blit': [_picked('petronella')],
      });
      expect(read(zork, 'zork (4) blit (4) partner swing (8)'), [
        ('petronella', 8),
        ('swing', 8),
      ]);
    });

    test('is read with a lesson that starts with `and`', () {
      final fazer = _taught({
        'and fazer': [_picked('petronella')],
        'fazer': [_picked('star')],
      });
      expect(read(fazer, 'neighbors swing (8) and fazer (8)').last, (
        'petronella',
        8,
      ));
      expect(read(fazer, 'neighbors swing (8), fazer (8)').last, ('star', 8));
    });

    test('is read so by its semicolons too', () {
      for (final (line, moves) in [
        ('circle left 3/4; neighbor zwirl', ['circle', 'swing']),
        ('neighbor zwirl; circle left 3/4;', ['swing', 'circle']),
        // The app keeps the second as a note.
        ('balance the ring; neighbor zwirl', ['balance_the_ring', 'swing']),
        (
          'neighbor zwirl (8) circle left 3/4 (8); partner zwirl',
          ['swing', 'circle', 'swing'],
        ),
      ]) {
        final read = _taught({
          'partner zwirl': [_swing('partners')],
        }).read(line);
        expect(read.learned?.kind, LearnedReadingKind.parts, reason: line);
        expect([for (final f in read.figures) f.move], moves, reason: line);
        expect(read.figures.map((f) => f.note).nonNulls, isEmpty);
      }
      // Not when one of them is not read, or does not say with whom.
      _taught({
          'partner zwirl': [_swing('partners')],
          'zork': [_swing('partners')],
        })
        ..leaves('partner zwirl; robins do the thing')
        ..leaves('circle left 3/4; zork')
        // Nor when a count between two figures can be either's.
        ..leaves('neighbor zwirl (8) circle left 3/4; partner zwirl');
    });

    test('is only read whole for a caller who asks that', () {
      ResolvedLine whole(LearnedWordings learned, String line) => learned
          .resolve(line, builtIn: parseFreeTextFigureEntry, inParts: false);
      for (final line in [
        'balance the wave (4) neighbors swing (12)',
        'balance the wave; neighbors swing',
      ]) {
        expect(learned.read(line).learned, isNotNull, reason: line);
        expect(whole(learned, line).learned, isNull, reason: line);
      }
      expect(whole(learned, 'balance the wave').learned, isNotNull);
      final abbreviated = _taught({
        'nbr swing': [_swing('neighbors')],
      });
      const line = 'nbr do si do; circle left';
      expect(abbreviated.read(line).learned, isNotNull);
      expect(whole(abbreviated, line).learned, isNull);
    });

    test('is not divided at its counts for a caller who wants it whole', () {
      ResolvedLine whole(String line) => learned.resolve(
        line,
        builtIn: (line) => parseFreeTextFigureEntry(line, splitCounts: false),
        splitCounts: false,
      );
      for (final line in [
        'balance the wave (4) neighbors swing (12)',
        'circle left (8); balance the wave (4) neighbors swing (12)',
      ]) {
        expect(learned.read(line).learned, isNotNull, reason: line);
        expect(whole(line).learned, isNull, reason: line);
        expect(whole(line).figures.single.isCustom, isTrue, reason: line);
      }
      // A `;` still divides it.
      expect(
        whole('balance the wave; neighbors swing').learned?.kind,
        LearnedReadingKind.parts,
      );
    });

    test('or to the one after it, when the line starts with a count', () {
      expect(read(learned, '(2) balance the wave (12) neighbors swing'), [
        ('balance', 2),
        ('swing', 12),
      ]);
    });

    test('is not read when the counts could be either', () {
      learned
        ..leaves('(2) balance the wave (4) neighbors swing (12)')
        ..leaves('balance the wave (4) neighbors swing');
    });

    test('may state counts, which other lines are held to', () {
      final learned = _taught({
        'N zwing (8), P prom': [_swing('neighbors'), _picked('promenade')],
        'N whirl (12), P prom': [
          _swing('neighbors', {'beats': 12}),
          _picked('promenade'),
        ],
      });
      expect(learned.read('shadow zwing (8), P prom').learned, isNotNull);
      expect(learned.read('N whirl (12), P prom').learned, isNotNull);
      // Its usual beats are not those that the line says.
      learned.leaves('shadow whirl (12), P prom');
    });

    test('says which figure each of its words is for', () {
      final pieces = _hey
          .read('neighbors swing (16) larks full hey left (16)')
          .learned!
          .pieces;
      expect(
        [for (final p in pieces) (p.words, p.figure)],
        [
          ('neighbors swing', 0),
          ('role1s', 1),
          ('full', 1),
          ('hey', 1),
          ('left', 1),
        ],
      );
    });

    test('is read so when the app keeps the later ones as a note', () {
      const line = 'neighbors swing (16) larks full hey left (16)';
      expect(leavesLineUnread(_builtIn(line)), isFalse);
      expect(_builtIn(line).single.note, contains('hey left'));
      final read = _hey.read(line);
      expect([for (final f in read.figures) f.move], ['swing', 'hey']);
      expect(read.figures.map((f) => f.note), [null, null]);
    });

    test('is not read when one of them is not', () {
      learned
        ..leaves('balance the wave (4) robins do the thing')
        ..leaves('robins do the thing (8) balance the wave (4)');
    });

    test('is not read when a later one does not say with whom', () {
      final swg = _taught({
        'P swg': [_swing('partners')],
        'zork': [_swing('partners')],
        'N zonk': [
          _picked('california_twirl', {'who': 'neighbors'}),
        ],
        'circ L 3 to N': [
          _picked('circle', {'direction': 'left', 'places': 3}),
        ],
      });
      // It may be with the neighbor the line speaks of, not the usual partner,
      // whether it is a lesson that leaves it open or the app's own reader.
      swg
        ..leaves('circ L 3 to N (8) swg (8)')
        ..leaves('circ L 3 to N (8) do si do (8)')
        ..leaves('neighbor balance (4) zork (12)')
        ..leaves('neighbor balance (4) circle left 3/4 (6) zork (12)')
        ..leaves('N zonk (4) swing (12)');
      // A balance says whose the swing after it is.
      final swing = swg.read('neighbor balance (4) swg (12)');
      expect(swing.learned?.lessonIds, {'P swg'});
      expect(swing.figures.single.params, containsPair('who', 'neighbors'));
      expect(swing.figures.single.params, containsPair('prefix', 'balance'));
      expect(swing.figures.single.params, containsPair('beats', 16));
      // It is read with the lesson too where that is for the balance.
      final balance = _taught({
        'N blz': [
          _picked('balance', {'who': 'neighbors'}),
        ],
        'zork': [_swing('partners')],
      }).read('N blz (4) neighbor swing (12)');
      expect(balance.learned?.lessonIds, {'N blz'});
      expect(balance.figures.single.params, containsPair('prefix', 'balance'));
      // Nor is a figure read whose words the learner knows nothing of: the app
      // borrows this hand turn from another dance form.
      const turn = 'partner turn left 3/4';
      expect(leavesLineUnread(_builtIn(turn)), isFalse);
      expect(contraTaxonomy.resolve(_builtIn(turn).single.move), isNull);
      swg
        ..leaves('N zonk (4) $turn (8)')
        ..leaves('$turn (8) zork (12)');
      expect(swg.read('$turn (8) N zonk (4)').learned, isNotNull);
      expect(swg.read('neighbor balance (4) P swg (12)').learned, isNotNull);
      // Nor does this one, though nothing before it speaks of others.
      swg.leaves('circle left 3/4 (6) zork (12)');
      // The first is read as it is on its own, and everyone needs no words.
      expect(swg.read('zork (12) neighbor balance (4)').learned, isNotNull);
      expect(swg.read('P swg (12) circle left 3/4 (6)').learned, isNotNull);
    });

    test('is not read when a later one may be for those named before it', () {
      final star = _taught({
        'robins zork': [
          _picked('star', {'who': 'role2s', 'hand': 'right'}),
        ],
      });
      star.leaves('robins zork (8) star left (8)');
      star.leaves('robins zork (8) long lines (8)');
      expect(star.read('robins zork (8) partner swing (8)').learned, isNotNull);
    });

    test('is not settled by a reader that reads none of it', () {
      List<Figure> builtIn(String line) => [
        for (final part in line.split(';'))
          customFigure(part.trim(), origin: CustomOrigin.importGap),
      ];
      final swg = _taught({
        'N zonk': [
          _picked('california_twirl', {'who': 'neighbors'}),
        ],
        'zork': [_swing('partners')],
        'N zork': [_swing('neighbors')],
      });
      expect(swg.resolve('N zonk; zork', builtIn: builtIn).learned, isNull);
      expect(
        swg.resolve('N zonk; N zork', builtIn: builtIn).learned,
        isNotNull,
      );
    });

    test('is not read when the app left words of one over', () {
      final swg = _taught({
        'P swg': [_swing('partners')],
        'N dosie, slow': [
          _picked('do_si_do', {'who': 'neighbors'}).copyWith(note: 'slow'),
        ],
      });
      // The caller has said what this one's note is.
      final read = swg.read('N dosie, slow (8) P swg (12)');
      expect(read.learned?.kind, LearnedReadingKind.parts);
      expect(read.figures.first.note, 'slow');
      for (final part in [
        'partner promenade (half)',
        'partner swing (1/2)',
        'neighbor allemande left once (1 1/2)',
        'petronella, new neighbor',
        'pass through to new neighbor',
      ]) {
        expect(_builtIn(part).single.note, isNotNull, reason: part);
        expect(swg.read('$part (8) P swg (8)').learned, isNull, reason: part);
      }
      // An amount that the figure takes is not left over.
      final circled = swg.read('circle left (3/4) (8) P swg (8)');
      expect(circled.learned?.kind, LearnedReadingKind.parts);
      expect(circled.figures.first.params['places'], 3);
    });

    test("is left to the app's own reader without a lesson in it", () {
      const line = 'neighbors swing (8) circle left 3/4 (6)';
      expect(_builtIn(line).map((f) => f.move), ['swing', 'circle']);
      expect(learned.read(line).learned, isNull);
      expect(learned.read(line).figures, _builtIn(line));
    });

    test('is what the caller said it is, not its figures', () {
      const line = 'N zork (8) P zonk (8)';
      final both = _taught({
        'N zork': [_swing('neighbors')],
        'P zonk': [_swing('partners')],
        line: [
          _picked('circle', {'direction': 'left', 'places': 3, 'beats': 16}),
        ],
      });
      final read = both.read(line);
      expect(read.learned?.kind, LearnedReadingKind.exact);
      expect(read.figures.single.move, 'circle');
      expect(both.read('P zonk (8) N zork (8)').figures, hasLength(2));
    });

    test('is read by its counts between its `;`s too', () {
      expect(
        read(
          _hey,
          'larks full hey left (16) neighbors swing (16); '
          'petronella (4) neighbors swing (12)',
        ),
        [('hey', 16), ('swing', 16), ('petronella', 4), ('swing', 12)],
      );
    });

    test('is not read when one of them leaves its count over', () {
      // A shorthand for two figures, of 16 beats.
      List<Figure> builtIn(String line) => line.endsWith('combo')
          ? [..._builtIn('(8) petronella'), ..._builtIn('(8) partner swing')]
          : _builtIn(line);
      const line = 'combo (8) larks full hey left (16)';
      expect(_hey.resolve(line, builtIn: builtIn).learned, isNull);
      expect(
        _hey
            .resolve('combo (16) larks full hey left (16)', builtIn: builtIn)
            .learned,
        isNotNull,
      );
    });

    test('is still read by its `;`s, with abbreviations spelled out', () {
      final swg = _taught({
        'P swg': [_swing('partners')],
      });
      for (final (line, move) in [
        ('P swg (8); allemande left (8)', 'allemande'),
        ('P swg (8); do si do (8)', 'do_si_do'),
        ('P swg (8); roll away (4)', 'roll_away'),
      ]) {
        final read = swg.read(line);
        expect(read.learned, isNotNull, reason: line);
        expect(read.figures.map((f) => f.move), ['swing', move]);
      }
      // A line that is one figure, though a `;` is in it.
      final both = swg.read('ones circle left; while twos swg');
      expect(both.learned?.kind, LearnedReadingKind.words);
      expect(both.figures.single.subFigures.map((f) => f.move), [
        'circle',
        'swing',
      ]);
      // The hey would be a note of the swing.
      swg.leaves('ones circle left; while twos swg; half hey');
      // Nor is it one where the caller said otherwise of a part of it.
      for (final (direction, reads) in [('left', true), ('right', false)]) {
        final circled = _taught({
          'P swg': [_swing('partners')],
          'ones circle left': [
            _picked('circle', {'who': 'ones', 'direction': direction}),
          ],
        });
        final both = circled.read('ones circle left; while twos swg');
        expect(both.learned?.kind, reads ? LearnedReadingKind.words : null);
      }
    });

    test('is read with a lesson that corrects one of them', () {
      final corrected = _taught({
        'neighbors swing': [
          _swing('neighbors', {'prefix': 'balance'}),
        ],
      });
      const line = 'circle left 3/4 (6) neighbors swing (12)';
      expect(leavesLineUnread(_builtIn(line)), isFalse);
      final read = corrected.read(line);
      expect(read.learned?.kind, LearnedReadingKind.parts);
      expect(read.figures.last.params['prefix'], 'balance');
    });

    test('is never read past what the caller said that one of them means', () {
      final corrected = _taught({
        'neighbors swing': [
          _swing('neighbors', {'prefix': 'balance'}),
        ],
        'shadow swg': [_swing('shadows')],
      });
      expect(corrected.words.single.word, 'swg');
      for (final line in [
        'circle left; neighbors swing; shadow swg',
        '(8) circle left; (12) neighbors swing; (8) shadow swg',
        '(8) circle left; (12) neighbors swing (8) shadow swg',
        'circle left (8) neighbors swing (12); shadow swg (12)',
        // One part is counted, and not another.
        'circle left; neighbors swing (12) shadow swg (8)',
        'circle left;; neighbors swing; shadow swg;',
      ]) {
        final read = corrected.read(line);
        expect(read.learned?.kind, LearnedReadingKind.parts, reason: line);
        expect(
          [
            for (final f in read.figures)
              (f.move, f.params['prefix'] == 'balance'),
          ],
          [('circle', false), ('swing', true), ('swing', false)],
          reason: line,
        );
      }
      // An `and` between the figures is no part of either.
      for (final line in [
        'circle left (8) and neighbors swing (12)',
        'circle left (8) & neighbors swing (12)',
        'circle left (8), then neighbors swing (12)',
        '(8) circle left and (12) neighbors swing',
        'circle left (8) and shadow swg (12)',
      ]) {
        final read = corrected.read(line);
        expect(read.learned?.kind, LearnedReadingKind.parts, reason: line);
        expect(read.figures.map((f) => f.move), ['circle', 'swing']);
        expect(
          read.figures.last.params['prefix'] == 'balance',
          line.contains('neighbors'),
          reason: line,
        );
      }
      // What the app settles by itself in such a line stays so: the swing is
      // the partners'.
      for (final open in [
        'neighbors swing; swing; shadow swg',
        'neighbors swing; swing; circle left',
        'circle left (8) swing (8) partners star left (8) neighbors swing (12)',
        'swing (8) partners star left (8) neighbors swing (12) shadow swg (12)',
      ]) {
        final read = corrected.read(open);
        expect(read.learned?.kind, LearnedReadingKind.parts, reason: open);
        expect(read.figures.length, greaterThan(2), reason: open);
        expect(
          read.figures.where((f) => f.assumedSubject).single.params['who'],
          'partners',
          reason: open,
        );
        expect(
          read.figures.where((f) => f.params['prefix'] == 'balance'),
          hasLength(1),
          reason: open,
        );
      }
    });

    test('is divided at no `;` in brackets', () {
      final learned = _taught({
        'N dosie (WR;PL)': [
          _picked('do_si_do', {'who': 'neighbors'}),
        ],
      });
      final read = learned.read('circle left; N dosie (WR;PL)');
      expect(read.learned?.kind, LearnedReadingKind.parts);
      expect([for (final f in read.figures) f.move], ['circle', 'do_si_do']);
    });

    test('is not read when a number may be no count of beats', () {
      final swg = _taught({
        'P swg': [_swing('partners')],
      });
      for (final line in [
        'circle left (3) P swg (8)',
        'circle left (4) P swg (12)',
        '(4) circle left (3) P swg',
        // Of each part between `;`s by itself.
        'long lines (8); circle left (3) P swg (8)',
      ]) {
        expect(swg.read(line).learned, isNull, reason: line);
      }
      expect(swg.read('circle left 3/4 (4) P swg (12)').learned, isNotNull);
      expect(swg.read('(12) P swg (4) circle left').learned, isNotNull);
      final parts = swg.read('(4) circle left; circle left 3/4 (6) P swg (10)');
      expect(parts.learned?.kind, LearnedReadingKind.parts);
      expect([for (final f in parts.figures) f.params['beats']], [4, 6, 10]);
    });

    test('is not read when a lesson leaves its count over', () {
      final both = _taught({
        'zork': [_swing('partners'), _picked('petronella')],
      });
      expect(both.read('zork').figures, hasLength(2));
      expect(both.read('circle left (8) zork (8)').learned, isNull);
    });
  });

  group('figures danced at the same time', () {
    final zork = _taught({
      'larks zork': [_allemande('role1s', 'left')],
    });
    Figure side(Figure figure) =>
        figure.copyWith(params: {...figure.params}..remove('beats'));
    final robinsSwing = _builtIn(
      '(8) larks swing while robins swing',
    ).single.subFigures.last;

    test('have the side that the app does not read from its lesson', () {
      final read = zork.read('(8) larks zork while robins swing');
      final group = read.figures.single;
      expect(group.isMeanwhile, isTrue);
      expect(group.beats, 8);
      // The count is the group's: a side has none of its own beside it.
      expect(group.subFigures, [
        side(_allemande('role1s', 'left')),
        robinsSwing,
      ]);
      final learned = read.learned!;
      expect(learned.kind, LearnedReadingKind.parts);
      expect(learned.lessonIds, ['larks zork']);
      expect(learned.taught, isEmpty);
      expect(learned.taughtSides, {
        0: {0},
      });
      // And one like it, on the other side, with no count.
      final other = _taught({
        'larks zork': [_swing('role1s')],
      }).read('larks allemande left || robins zork');
      expect(other.figures.single.subFigures.last, _swing('role2s'));
      expect(other.learned!.taughtSides, {
        0: {1},
      });
    });

    test('may have a side left that no lesson reads', () {
      const line = '(8) larks zork || robins allemande left || ones wibble';
      final read = zork.read(line);
      final [first, _, last] = read.figures.single.subFigures;
      expect(first.move, 'allemande');
      expect(unreadLineOf(last), 'ones wibble');
      expect(unreadLinesOf(read.figures.single), ['ones wibble']);
      expect(unreadLinesOf(_builtIn(line).single), [
        'role1s zork',
        'ones wibble',
      ]);
      expect(read.learned!.lessonIds, ['larks zork']);
      // It is no part of a line of several figures while it is.
      expect(
        leavesLineUnread(zork.read('$line; partner swing').figures),
        isTrue,
      );
    });

    test('have a side of several figures in order', () {
      final several = _taught({
        'larks zork': [
          _picked('balance', {'who': 'role1s'}),
          _allemande('role1s', 'left'),
        ],
      });
      final read = several.read('larks zork while robins swing');
      final sequence = read.figures.single.subFigures.first;
      expect(sequence.isSequence, isTrue);
      expect(
        [for (final step in sequence.subFigures) step.move],
        ['balance', 'allemande'],
      );
      expect(sequence.beats, 4 + 8);
    });

    test('have no side that is a group of them itself', () {
      final nested = _taught({
        'larks zork': [
          Figure.meanwhile(
            figures: [_swing('partners'), _swing('neighbors')],
            beats: 8,
          ),
        ],
      });
      nested.leaves('larks zork while robins swing');
    });

    test('are one text where the app reads neither side', () {
      zork.leaves('larks zork while robins wibble');
    });

    test('are a figure and its modifier where the app has that rule', () {
      const line = '(8) long lines while larks zork';
      expect(
        _builtIn(line.replaceFirst('zork', 'roll away')).single.isModifier,
        isTrue,
      );
      final rolls = _taught({
        'larks zork': [
          _picked('roll_away', {'who': 'role1s'}),
        ],
      });
      final read = rolls.read(line);
      final group = read.figures.single;
      expect(group.isModifier, isTrue);
      expect(group.beats, 8);
      expect(group.subFigures.map((f) => f.move), ['long_lines', 'roll_away']);
      expect(read.learned!.taughtSides, {
        0: {1},
      });
      // Not with a `||`, the other way round, or for another figure.
      for (final other in [
        '(8) long lines || larks zork',
        '(8) larks zork while long lines',
      ]) {
        expect(rolls.read(other).figures.single.isMeanwhile, isTrue);
      }
      expect(zork.read(line).figures.single.isMeanwhile, isTrue);
    });

    test('have a side as the caller corrected it, before the app reads it', () {
      final corrects = _taught({
        'robins allemande left': [_allemande('role2s', 'right', 1)],
        'larks roll away': [_swing('role1s')],
        // It says what the app does.
        'larks swing': _builtIn('larks swing'),
        'larks zork': [_swing('role1s')],
      });
      for (final (line, at) in [
        ('(8) larks swing while robins allemande left', 1),
        ('(8) robins allemande left || larks swing', 0),
      ]) {
        final read = corrects.read(line);
        final group = read.figures.single;
        expect(group.subFigures[at].params['hand'], 'right', reason: line);
        expect(
          group.subFigures[1 - at],
          _builtIn(line).single.subFigures[1 - at],
          reason: line,
        );
        expect(group.beats, 8);
        expect(read.learned!.lessonIds, ['robins allemande left']);
        expect(read.learned!.taughtSides, {
          0: {at},
        });
      }
      // Beside one that the app can't read, each in its turn.
      final both = corrects.read('robins allemande left while larks zork');
      expect(
        both.learned!.lessonIds,
        {'robins allemande left', 'larks zork'}.toList()
          ..sort((a, b) => a.compareTo(b)),
      );
      expect(both.figures.single.subFigures.first.params['hand'], 'right');
      // The modifier goes with what made the line one.
      final swing = corrects.read('long lines while larks roll away');
      expect(swing.figures.single.isMeanwhile, isTrue);
      // A lesson that corrects nothing leaves the line to the app.
      expect(corrects.read('larks swing while robins swing').learned, isNull);
      // So does one for the whole line: it has said what the sides are.
      final whole = _taught({
        'robins allemande left': [_allemande('role2s', 'right', 1)],
        'larks swing while robins allemande left': _builtIn(
          'larks allemande right while robins allemande left',
        ),
      }).read('larks swing while robins allemande left');
      expect(whole.figures.single.subFigures.last.params['hand'], 'left');
    });

    test('have no note of what the app read on a corrected side', () {
      const line = 'larks swing while robins allemande left gently';
      final own = _builtIn('robins allemande left gently').single;
      final read = _taught({
        'robins allemande left gently': [_allemande('role2s', 'right', 1)],
      }).read(line);
      expect(own.note, isNotEmpty);
      final side = read.figures.single.subFigures.last;
      expect(side.params['hand'], 'right');
      expect(side.note ?? '', isEmpty);
    });

    test('are read beside another figure, or a shorthand', () {
      final shorthands = ShorthandMappings([
        ShorthandMapping(token: 'gm', figures: [_swing('partners')]),
      ]);
      for (final (line, at) in [
        ('larks zork while robins swing; gm', 0),
        ('gm; larks zork while robins swing', 1),
      ]) {
        final read = zork.resolve(
          line,
          builtIn: (line) => parseFreeTextFigureEntry(
            line,
            taxonomy: contraTaxonomy,
            shorthands: shorthands,
          ),
          shorthands: shorthands,
        );
        expect(read.figures, hasLength(2), reason: line);
        expect(read.figures[at].subFigures.first.move, 'allemande');
        expect(read.learned!.taughtSides, {
          at: {0},
        });
        expect(read.learned!.lessonIds, ['larks zork']);
      }
      final parts = _taught({
        'larks zork': [_allemande('role1s', 'left')],
        'partners blit': [_swing('partners')],
      }).read('larks zork while robins swing; partners blit');
      expect(parts.figures.map((f) => f.move), [meanwhileMove, 'swing']);
      expect(parts.learned!.taught, {1});
      expect(parts.learned!.taughtSides, {
        0: {0},
      });
    });

    test('have a side read as a line of its own is', () {
      // Figure by figure.
      final zork = _taught({
        'larks zork': [_swing('role1s')],
      });
      for (final line in [
        'larks zork; partners swing || robins allemande left',
        'larks zork (8) partners swing (8) || robins allemande left (16)',
      ]) {
        final side = zork.read(line).figures.single.subFigures.first;
        expect(side.subFigures.map((step) => step.params['who']), [
          'role1s',
          'partners',
        ], reason: line);
      }
      // Without a remark that the caller keeps.
      final keeps = LearnedWordings(
        [
          WordingLesson(
            id: '1',
            text: 'larks zork',
            figures: [_allemande('role1s', 'left')],
          ),
        ],
        taxonomy: contraTaxonomy,
        keepRemarks: true,
      );
      for (final (line, at) in [
        ('larks zork (at last) while robins swing', 0),
        ('robins swing while larks zork (at last)', 1),
      ]) {
        final group = keeps.resolve(line, builtIn: _builtIn).figures.single;
        expect(group.subFigures[at].move, 'allemande', reason: line);
        expect(group.subFigures[at].note, 'at last', reason: line);
        expect(group.note ?? '', isEmpty, reason: line);
      }
    });

    test('have a side that only says which way dancers face left alone', () {
      final group = Figure.meanwhile(
        figures: [
          customFigure('ones face up', origin: CustomOrigin.importGap),
          _swing('twos'),
        ],
        beats: 8,
      );
      expect(unreadSidesOf(group), isEmpty);
    });

    test('have a side that lasts as long as they do', () {
      Figure star(int beats) => _picked('star', {'beats': beats});
      Figure? side(List<Figure> figures, int beats) =>
          figureOfSide(figures, groupBeats: beats, taxonomy: contraTaxonomy);
      List<int> counts(Figure? side) => [
        side!.beats,
        for (final step in side.subFigures) step.beats,
      ];
      expect(counts(side([star(8), star(8)], 0)), [16, 8, 8]);
      expect(counts(side([star(8), star(8)], 8)), [8, 4, 4]);
      expect(counts(side([star(4), star(12)], 8)), [8, 2, 6]);
      // No whole beats.
      expect(side([star(8), star(4)], 8), isNull);
      final sequence = Figure.sequence(figures: [star(8), star(8)], beats: 16);
      expect(counts(side([sequence], 8)), [8, 4, 4]);
      expect(counts(side([sequence], 0)), [16, 8, 8]);
      // What a side can't be.
      expect(side([sequence, star(8)], 0), isNull);
      expect(
        side([
          Figure.sequence(
            figures: [
              Figure.meanwhile(figures: [star(8), star(8)], beats: 8),
              star(8),
            ],
            beats: 16,
          ),
        ], 0),
        isNull,
      );
      expect(
        side([for (var i = 0; i <= kMaxSequenceFigures; i++) star(1)], 0),
        isNull,
      );
    });

    test('have no side of a lesson for its very line only, unless it is', () {
      final exact = _taught({
        'larks zork': [_allemande('role1s', 'left')],
      }, exactOnly: true);
      expect(
        leavesLineUnread(exact.read('larks zork while robins swing').figures),
        isFalse,
      );
      exact.leaves('robins zork while larks swing');
    });

    test("keep what the caller's shorthand for the line means", () {
      const line = 'foo while robins allemande left';
      final theirs = ShorthandMappings([
        ShorthandMapping(
          token: 'foo while robins allemande left',
          figures: _builtIn('larks swing while robins swing'),
        ),
      ]);
      final learner = _taught({
        'robins allemande left': [_allemande('role2s', 'right', 1)],
      });
      for (final typed in [line, '(8) $line']) {
        List<Figure> own(String line) => parseFreeTextFigureEntry(
          line,
          danceForm: DanceForm.contra,
          shorthands: theirs,
        );
        expect(own(typed).single.isMeanwhile, isTrue, reason: typed);
        final read = learner.resolve(typed, builtIn: own, shorthands: theirs);
        expect(read.learned, isNull, reason: typed);
        expect(read.figures, own(typed), reason: typed);
      }
    });

    test("are corrected where the caller's abbreviation is spelled out", () {
      final read = _taught({
        'nbr swing': [_swing('neighbors')],
        'robins allemande left': [_allemande('role2s', 'right', 1)],
      }).read('nbr swing while robins allemande left');
      final sides = read.figures.single.subFigures;
      expect(sides.first.params['who'], 'neighbors');
      expect(sides.last.params['hand'], 'right');
      expect(
        read.learned!.lessonIds,
        unorderedEquals(['nbr swing', 'robins allemande left']),
      );
      expect(read.learned!.taughtSides, {
        0: {1},
      });
    });

    test('last as long as their own count says', () {
      for (final (words, line) in [
        (
          'robins allemande left',
          'robins allemande left (16) || larks swing (8)',
        ),
        ('robins zork', 'robins zork (16) || larks swing (8)'),
      ]) {
        final side = _taught({
          words: [_swing('partners'), _swing('neighbors')],
        }).read(line).figures.single.subFigures.first;
        expect(side.isSequence, isTrue, reason: line);
        expect(side.beats, 16, reason: line);
        expect(side.subFigures.map((f) => f.beats), [8, 8], reason: line);
      }
    });

    test("have no side of one of the caller's shorthands", () {
      final read = zork.resolve(
        'larks zork while robins swing',
        builtIn: _builtIn,
        shorthands: ShorthandMappings([
          ShorthandMapping(token: 'role1s zork', figures: [_swing('partners')]),
        ]),
      );
      expect(read.learned, isNull);
    });
  });

  group("a shorthand of the caller's", () {
    final shorthands = ShorthandMappings([
      ShorthandMapping(token: 'zork', figures: _builtIn('petronella')),
      ShorthandMapping(token: 'blit (4)', figures: _builtIn('star left')),
      ShorthandMapping(
        token: 'women frob; men frob',
        figures: _builtIn('ladies chain'),
      ),
    ]);
    final learned = _taught({
      'zork': [_swing('partners')],
      'blit': [_swing('partners')],
      'blit (4)': [_swing('neighbors')],
      'neighbors frob': [_swing('neighbors')],
    });
    List<String> read(String line, {bool isTheirs = true}) => [
      for (final figure
          in learned
              .resolve(
                line,
                shorthands: isTheirs ? shorthands : null,
                builtIn: (line) => parseFreeTextFigureEntry(
                  line,
                  danceForm: DanceForm.contra,
                  shorthands: shorthands,
                ),
              )
              .figures)
        figure.move,
    ];

    test('comes before what they said a line means', () {
      for (final line in ['zork', ' Zork ', 'zork (8)', '(8) zork']) {
        expect(read(line), ['petronella'], reason: line);
        expect(read(line, isTheirs: false), ['swing'], reason: line);
      }
      expect(read('blit (4)'), ['star']);
      // Not another line that has the word in it.
      expect(read('blit'), ['swing']);
      // Nor is it read in parts.
      expect(read('women frob; men frob'), ['chain']);
      expect(read('women frob; men frob', isTheirs: false), ['swing', 'swing']);
    });

    test('does so as one figure of a line too', () {
      for (final line in [
        'zork; neighbors frob',
        'zork (8) neighbors frob (8)',
      ]) {
        expect(read(line), ['petronella', 'swing'], reason: line);
        expect(read(line, isTheirs: false), ['swing', 'swing'], reason: line);
      }
    });

    test('but not with a count that no figure can have', () {
      expect(read('zork (64)'), ['petronella']);
      final explained = _taught({
        'zork (99)': [_swing('neighbors')],
      });
      ResolvedLine read99(String line) => explained.resolve(
        line,
        shorthands: shorthands,
        builtIn: (line) =>
            parseFreeTextFigureEntry(line, shorthands: shorthands),
      );
      expect(read99('zork (99)').learned?.kind, LearnedReadingKind.exact);
      expect(read99('zork (8)').learned, isNull);
    });

    test('and where a lesson\'s own line has several figures', () {
      final two = _taught({
        'robins wibble; partner swing': [_swing('role2s'), _swing('partners')],
        'larks wobble; zork': [_swing('partners'), _swing('neighbors')],
      });
      ResolvedLine read(
        String line, {
        ShorthandMappings? shorthands,
        bool inParts = true,
      }) => two.resolve(
        line,
        shorthands: shorthands,
        inParts: inParts,
        builtIn: (line) => parseFreeTextFigureEntry(
          line,
          danceForm: DanceForm.contra,
          shorthands: shorthands,
        ),
      );
      final theirs = ShorthandMappings([
        ShorthandMapping(
          token: 'neighbor swing',
          figures: _builtIn('petronella'),
        ),
        ShorthandMapping(token: 'zork', figures: _builtIn('petronella')),
      ]);
      for (final line in [
        'robins wibble; neighbor swing',
        'larks wibble; neighbor swing',
      ]) {
        expect(read(line).learned, isNotNull, reason: line);
        expect(read(line, shorthands: theirs).learned, isNull, reason: line);
        expect(read(line, inParts: false).learned, isNull, reason: line);
      }
      // But the very line they explained means what they said of all of it.
      for (final read in [
        read('larks wobble; zork', shorthands: theirs),
        read('larks wobble; zork', inParts: false),
      ]) {
        expect(read.learned?.kind, LearnedReadingKind.exact);
        expect(read.figures.map((f) => f.move), ['swing', 'swing']);
      }
    });
  });

  group('a count that only the app\'s own reader knows', () {
    // In bars of three beats, unless they are given.
    ResolvedLine read(
      LearnedWordings learned,
      String line, {
      int beatsPerBar = 3,
    }) => learned.resolve(
      line,
      builtIn: (line) => parseFreeTextFigureEntry(
        line,
        taxonomy: ecdTaxonomy,
        danceForm: DanceForm.ecd,
        timing: BarTiming.fixed(beatsPerBar),
      ),
      barsOf: (line) => ecdBarBeats(line, timing: BarTiming.fixed(beatsPerBar)),
    );
    LearnedWordings taughtEnglish(Map<String, List<Figure>> lessons) =>
        _taught(lessons, taxonomy: shippedTaxonomies.forForm(DanceForm.ecd));
    Figure turnSingle(int beats) => testFigure(
      move: 'ecd_turn_single',
      params: {
        ...ecdTaxonomy.effectiveParams(Figure(move: 'ecd_turn_single')),
        'beats': beats,
      },
    );
    Figure swing(String who, int beats) => _swing(who, {'beats': beats});

    test('of bars is what the figure lasts', () {
      final learned = taughtEnglish({
        '1-4 partners blorp': [swing('partners', 12)],
      });
      final like = read(learned, '1-4 neighbors blorp');
      expect(like.learned?.kind, LearnedReadingKind.pattern);
      expect(like.figures.single.params['who'], 'neighbors');
      expect(like.figures.single.beats, 12);
      // The bars of another tune.
      for (final line in ['1-4 partners blorp', '1-4 neighbors blorp']) {
        expect(read(learned, line, beatsPerBar: 2).figures.single.beats, 8);
      }
    });

    test('of bars is known however they are written', () {
      for (final bars in [
        '1 - 4',
        '1 – 4',
        '13 - 16',
        // As many beats as its first number, in bars of three.
        '12 - 15',
        '(1-4)',
        'A1 1-4',
      ]) {
        final learned = taughtEnglish({
          '$bars partners blorp': [swing('partners', 8)],
        });
        for (final who in ['partners', 'neighbors']) {
          final resolved = read(learned, '$bars $who blorp');
          expect(resolved.figures.single.beats, 12, reason: '$bars $who');
        }
      }
    });

    test('of bars outranks the beats beside it', () {
      final learned = taughtEnglish({
        '1-4 partners blorp (8)': [swing('partners', 8)],
      });
      for (final who in ['partners', 'neighbors']) {
        final resolved = read(learned, '1-4 $who blorp (8)');
        expect(resolved.figures.single.beats, 12, reason: who);
      }
    });

    test('of bars is that of all the figures of a line', () {
      final learned = taughtEnglish({
        'zork': [turnSingle(4)],
        '5-8 blorp': [turnSingle(8)],
      });
      ResolvedLine inTwos(String line) => read(learned, line, beatsPerBar: 2);
      // Too long for the bars, and just as long.
      expect(inTwos('1-4 circle left; zork').learned, isNull);
      expect(inTwos('1-4 circle left; 5-8 blorp').learned, isNotNull);
      // Without bars there is nothing for them to come to.
      expect(inTwos('circle left; zork').learned, isNotNull);
    });

    test('of bars is not shared in the usual way for other shares', () {
      final learned = taughtEnglish({
        '1-8 partners blorp': [swing('partners', 4), turnSingle(12)],
      });
      List<int> beats(int beatsPerBar) => [
        for (final figure in read(
          learned,
          '1-8 partners blorp',
          beatsPerBar: beatsPerBar,
        ).figures)
          figure.beats,
      ];
      expect(beats(2), [4, 12]);
      expect(beats(3), [6, 18]);
      for (final beatsPerBar in [2, 3]) {
        final like = read(
          learned,
          '1-8 neighbors blorp',
          beatsPerBar: beatsPerBar,
        );
        expect(like.learned, isNull, reason: '$beatsPerBar');
      }
      expect(learned.candidates('1-8 neighbors blorp'), hasLength(1));
    });

    test('of more bars than a line can have leaves it as saved', () {
      final learned = taughtEnglish({
        '1-16 flim 17-24 flam': [swing('partners', 48), swing('partners', 24)],
        '17-24 zork': [turnSingle(24)],
      });
      final saved = read(learned, '1-16 flim 17-24 flam').figures;
      expect([for (final figure in saved) figure.beats], [48, 24]);
      final parts = read(learned, '1-16 circle left; 17-24 zork').figures;
      expect([for (final figure in parts) figure.beats], [48, 24]);
    });

    test('of bars is what a line that the app reads itself lasts too', () {
      final learned = taughtEnglish({
        '1-4 circle left': [turnSingle(8)],
      });
      final figure = read(learned, '1-4 circle left').figures.single;
      expect(figure.move, 'ecd_turn_single');
      expect(figure.beats, 12);
    });

    test('is none for bars that the reader does not take', () {
      ReaderCount? count(String line) => countInReading(
        line,
        parseFreeTextFigureEntry(
          line,
          taxonomy: ecdTaxonomy,
          danceForm: DanceForm.ecd,
          timing: const BarTiming.fixed(3),
        ),
        bars: ecdBarBeats(line, timing: const BarTiming.fixed(3)),
      );
      for (final line in [
        '1 - 24 blorp',
        // Its first number is as many beats as it has bars, or more.
        '25 - 48 blorp',
        // The reader has the beats of the first range for it.
        '1-16 blorp 17-24 zork',
      ]) {
        expect(count(line), isNull, reason: line);
      }
      expect(count('1 - 4 blorp'), (beats: 12, inBars: true));
      expect(count('4 blorp'), (beats: 4, inBars: false));
      expect(count('blorp (4)'), isNull);
    });

    test('of bars is none where the form has no bars', () {
      for (final bars in ['1 - 8', '13 - 16']) {
        final learned = _taught({
          '$bars partners blorp': [swing('partners', 8)],
        });
        for (final who in ['partners', 'neighbors']) {
          final figure = learned.figure('$bars $who blorp');
          expect(figure.beats, 8, reason: '$bars $who');
        }
      }
      expect(countOfLine('13 - 16 zork'), isNull);
    });

    test('of bars is shared by several figures and by a group\'s parts', () {
      final learned = taughtEnglish({
        '1-8 partners blorp': [swing('partners', 8), swing('partners', 8)],
        '1-4 zonk': [
          Figure.sequence(
            figures: [swing('partners', 4), swing('neighbors', 4)],
            beats: 8,
          ),
        ],
        '1-4 grump': [swing('partners', 3), swing('neighbors', 5)],
      });
      List<int> beats(String line) => [
        for (final figure in read(learned, line).figures) figure.beats,
      ];
      expect(beats('1-8 partners blorp'), [12, 12]);
      final group = read(learned, '1-4 zonk').figures.single;
      expect([for (final part in group.subFigures) part.beats], [6, 6]);
      // Not whole in bars of three.
      expect(beats('1-4 grump'), [3, 5]);
    });

    test('of a bare number is one if the lesson\'s figure lasts it', () {
      final learned = taughtEnglish({
        '4 partners blorp': [swing('partners', 4)],
        '4 partners wibble': [swing('partners', 8)],
      });
      for (final who in ['partners', 'neighbors']) {
        for (final MapEntry(key: word, value: beats) in {
          'blorp': 4,
          'wibble': 8,
        }.entries) {
          final figure = read(learned, '4 $who $word').figures.single;
          expect(figure.params['who'], who, reason: word);
          expect(figure.beats, beats, reason: '$who $word');
        }
      }
    });

    test('leaves a figure of another usual length in doubt', () {
      final learned = taughtEnglish({
        '8 robins half hey right': [_halfHey],
        '1-4 robins half zork right': [_halfHey],
      });
      for (final (alike, unlike) in [
        ('8 larks half hey left', '8 larks full hey left'),
        ('1-4 larks half zork left', '1-4 larks full zork left'),
      ]) {
        expect(read(learned, alike, beatsPerBar: 2).learned, isNotNull);
        expect(read(learned, unlike, beatsPerBar: 2).learned, isNull);
        expect(learned.candidates(unlike), hasLength(1));
      }
    });
  });

  test('figureOfLesson leaves out a progression at any depth', () {
    final marked = _swing('partners').copyWith(progression: true);
    final figure = Figure.meanwhile(
      figures: [
        marked,
        Figure.sequence(figures: [marked, _swing('neighbors')], beats: 16),
      ],
      beats: 16,
      progression: true,
    );
    final kept = figureOfLesson(figure);
    expect(kept.progression, isFalse);
    expect(kept.subFigures.first, _swing('partners'));
    expect(kept.subFigures.last.subFigures.first, _swing('partners'));
    expect(kept.beats, 16);
  });

  test('says which figures of a reading are a lesson\'s', () {
    final learned = _taught({
      'zork': [_swing('partners')],
      'partner zwirl': [_swing('partners')],
      'nbr swing': [_swing('neighbors')],
      'robins wibble; partner swing': [_swing('role2s'), _swing('partners')],
    });
    for (final (line, kind, figures) in [
      ('zork', LearnedReadingKind.exact, {0}),
      ('robins wibble; partner swing', LearnedReadingKind.exact, {0, 1}),
      ('larks wibble; neighbor swing', LearnedReadingKind.pattern, {0, 1}),
      ('nbr do si do', LearnedReadingKind.words, <int>{}),
      ('circle left 3/4; partner zwirl', LearnedReadingKind.parts, {1}),
      (
        'zork; circle left 3/4; partner zwirl',
        LearnedReadingKind.parts,
        {0, 2},
      ),
    ]) {
      final reading = learned.read(line).learned;
      expect(reading?.kind, kind, reason: line);
      expect(reading?.taught, figures, reason: line);
    }
  });

  test('countOfLine gives the one count at an edge of a line', () {
    for (final (line, count) in [
      ('robins zork (12)', 12),
      ('[6] robins zork', 6),
      ('robins zork 12 beats.', 12),
      ('(8) robins zork (8)', 8),
      ('robins zork', null),
      ('robins zork 3/4', null),
      ('robins (4) zork', null),
      ('robins zork (4) blit (12)', null),
      ('(4) robins zork (12)', null),
      ('robins zork 4 beats, blit (12)', null),
    ]) {
      expect(countOfLine(line), count, reason: line);
    }
  });

  group('with remarks kept as notes', () {
    LearnedWordings keeping(
      Map<String, List<Figure>> lessons, {
      Set<String> exactOnly = const {},
    }) => LearnedWordings(
      [
        for (final MapEntry(:key, :value) in lessons.entries)
          _lesson(key, value, exactOnly: exactOnly.contains(key)),
      ],
      taxonomy: contraTaxonomy,
      keepRemarks: true,
    );
    final swing = _swing('partners');
    final toNew = {
      'partner zork (to N2)': [swing.copyWith(note: 'to N2')],
    };

    test('a line reads without its remark, which is its note', () {
      final wordings = keeping({
        'robins half hey right': [_halfHey],
      });
      final read = wordings.read('larks full hey left (to new N) (12)');
      final figure = read.figures.single;
      expect(figure.note, 'to new N');
      expect(figure.params['pass1'], 'role1s');
      expect(figure.params['beats'], 12);
      expect(read.learned!.unstated, isEmpty);
      expect(read.learned!.lessonIds, ['robins half hey right']);
      // Nothing about one that a lesson leaves open, or that no lesson reads.
      wordings.leaves('half hey left (to new N)');
      const unread = 'blit (to new N)';
      expect(wordings.read(unread).figures, _builtIn(unread));
    });

    test('a lesson whose note is its remark is learned without it', () {
      final wordings = keeping(toNew);
      expect(wordings.figure('neighbor zork (and smile)').note, 'and smile');
      expect(wordings.figure('neighbor zork').note, isNull);
      expect(
        wordings.figure('partner zork (to N2)'),
        toNew.values.single.single,
      );
      // Of another line than the lesson's own.
      expect(
        wordings.read('partner zork').learned!.kind,
        LearnedReadingKind.pattern,
      );
      // Only if they are kept.
      _taught(toNew).leaves('partner zork (to N3)');
    });

    test('but not where the remark may say something of the figure', () {
      for (final figure in [swing, swing.copyWith(note: 'smile')]) {
        final wordings = keeping({
          'partner zork (to N2)': [figure],
        });
        wordings.leaves('partner zork (to N3)');
        wordings.leaves('partner zork');
      }
    });

    test('an amount is not a remark, but part of what the line says', () {
      final wordings = keeping(toNew);
      const amounts = [
        ...['3 places', '1x', '1 1/2x', '¾ round', 'x2', 'X 3', 'twice'],
        ...['half', 'once and a half', 'all the way around', '3/4'],
        ...['two times', '2nd time', 'only 3 places', '4 bars', '1–4'],
        ...['4 changes', '3 passes', 'repeat 3 times', 'x3 total', '8 cts'],
        ...['nine times', '3 times through', '2 to 3 places', '4 measures'],
        // Whatever it is that there are so many of.
        ...['2 zorks', 'two whole zorks', '12ct', '1/2way', '¾way'],
        ...['fifteen beats', 'a few times', 'on count 4', 'full circle'],
        ...[
          'left 1 1/2',
          'left 1½',
          'go once and a half',
          'just the first half',
        ],
        ...['robins pass right, 1/2', 'ring 3', 'by right .75', 'half as slow'],
        ...[
          'full hey',
          'whole hey',
          'go full',
          'left three',
          'go x2',
          'go two',
        ],
        ...['left all the way', 'left a third', 'around seven eighths'],
      ];
      expect([
        for (final amount in amounts) ?remarkOf('zork ($amount)'),
      ], isEmpty);
      for (final amount in amounts) {
        wordings.leaves('partner zork ($amount)');
      }
      // Nor of a line that the app's own reader leaves for its amount.
      for (final line in [
        'partner allemande left (3 places)',
        'robins chain (twice)',
        'petronella (x3)',
        'long lines forward and back (¾ round)',
      ]) {
        expect(leavesLineUnread(_builtIn(line)), isTrue, reason: line);
        wordings.leaves(line);
      }
      expect(remarkOf('zork (all of it)'), 'all of it');
      expect(remarkOf('zork (to N2)'), 'to N2');
      expect(remarkOf('zork (2nd neighbor)'), '2nd neighbor');
      expect(remarkOf('zork (1s cross)'), '1s cross');
      expect(remarkOf('zork (third neighbor)'), 'third neighbor');
      expect(remarkOf('zork (four ladies pass)'), 'four ladies pass');
      expect(remarkOf('zork (step back, turn away)'), 'step back, turn away');
    });

    test('a count beside a remark, or in the place of one, is the count', () {
      final wordings = keeping(toNew);
      for (final (line, note) in [
        ('partner zork (12 beats)', null),
        ('partner zork (12beats)', null),
        ('partner zork (to N3) (12 beats)', 'to N3'),
        ('partner zork (to N3) 12 beats', 'to N3'),
        ('partner zork 12 beats', null),
      ]) {
        final figure = wordings.figure(line);
        expect((figure.beats, figure.note), (12, note), reason: line);
      }
    });

    test('they are kept for a suggestion too', () {
      final wordings = keeping({
        'half zork right (to N2)': [_halfHey.copyWith(note: 'to N2')],
      });
      final guess = wordings.candidates('half zork (and smile)').single;
      expect(guess.figures.single.note, 'and smile');
    });

    test('nor for a lesson for its own line only', () {
      keeping(toNew, exactOnly: {toNew.keys.single}).leaves('partner zork');
    });

    test('nor where two such lessons disagree', () {
      final wordings = keeping({
        ...toNew,
        'partner zork (slowly)': [
          _allemande('partners', 'left').copyWith(note: 'slowly'),
        ],
      });
      wordings.leaves('partner zork (to N3)');
      wordings.leaves('partner zork');
    });

    test('and a lesson for the line itself comes first', () {
      final wordings = keeping({
        'partner zork': [_allemande('partners', 'left')],
        ...toNew,
      });
      expect(wordings.figure('partner zork (to N3)').move, 'allemande');
    });

    test('a count or an amount in brackets is no remark', () {
      final wordings = keeping(toNew);
      wordings.leaves('partner zork (3/4)');
      expect(withoutRemark('zork (8)'), isNull);
      expect(withoutRemark('zork (to N2) (8)'), 'zork (8)');
      expect(withoutRemark('zork (to N2).'), 'zork');
      expect(withoutRemark('(to N2)'), isNull);
      expect(remarkOf('zork (to N2) (8)'), 'to N2');
    });

    test('a line that the caller or the app reads whole keeps its reading', () {
      final wordings = keeping({
        'robins half hey right': [_halfHey],
        'robins half hey right (zork)': [swing],
      });
      expect(wordings.figure('robins half hey right (zork)').move, 'swing');
      const own = 'partner swing (to new neighbor)';
      expect(wordings.read(own).figures, _builtIn(own));
    });

    test('a line with a shorthand that this reader can\'t tell stays', () {
      final read =
          keeping({
            'robins half hey right': [_halfHey],
          }).resolve(
            'robins half hey right (to new N)',
            builtIn: _builtIn,
            inParts: false,
          );
      expect(read.learned, isNull);
    });
  });

  group('a remark in brackets that ends a line', () {
    test('is never passed over, but gives a suggestion with it', () {
      // It could say anything, in words the app has no meaning for.
      for (final remark in [
        'whole',
        'no L sh',
        'WR;PL',
        '3/4',
        'all the way home',
      ]) {
        _hey.leaves('larks full hey left ($remark)');
        final offered = _hey.candidates('role1s full hey left ($remark)');
        expect(offered.single.figures.single.note, remark);
        expect(offered.single.figures.single.params['length'], 'full');
        expect(offered.single.unstated, [(figure: 0, param: 'note')]);
        expect(offered.single.pieces.last.isNote, isTrue);
        expect(offered.single.lessonIds, ['robins half hey right']);
      }
    });

    test('is one doubt more', () {
      final offered = _hey.candidates('role1s hey left (slowly)').single;
      expect(
        offered.unstated,
        unorderedEquals([
          (figure: 0, param: 'length'),
          (figure: 0, param: 'note'),
        ]),
      );
    });

    test('is read when the caller explained it', () {
      final learned = _taught({
        'robins half hey right': [_halfHey],
        'robins half hey right (to the wave)': [
          _halfHey.copyWith(note: 'to the wave'),
        ],
      });
      expect(
        learned.figure('robins half hey right (to the wave)').note,
        'to the wave',
      );
      learned.leaves('robins half hey right (to the ring)');
    });

    test('is suggested with the role words as other notes have them', () {
      final offered = _hey.candidates(
        'robins full hey left (larks loop)',
        dialect: Dialect.larksRobins,
      );
      expect(offered.single.figures.single.note, 'role1s loop');
    });

    test('takes the place of a note that is the lesson\'s own', () {
      final learned = _taught({
        'robins half hey right': [_halfHey.copyWith(note: 'slowly')],
      });
      final offered = learned.candidates('role2s half hey right (big smile)');
      expect(offered.single.figures.single.note, 'big smile');
    });

    test('may stand beside the count', () {
      for (final line in [
        'role1s full hey left (all the way home) (12)',
        'role1s full hey left (12) (all the way home)',
      ]) {
        _hey.leaves(line);
        final figure = _hey.candidates(line).single.figures.single;
        expect(figure.note, 'all the way home');
        expect(figure.params['beats'], 12);
      }
      expect(
        _hey.candidates('(4) role1s full hey left (all the way home) (12)'),
        isEmpty,
      );
    });

    test('gives none when it is not the only one, or holds another', () {
      for (final line in [
        'role1s full hey left (all the way home) (slowly)',
        'role1s full hey left (a (big) smile)',
        'role1s full hey left (all the way home) slowly',
      ]) {
        expect(_hey.candidates(line), isEmpty, reason: line);
      }
      // Nor is there one between these.
      final zork = _taught({
        'zork': [_swing('partners')],
      });
      expect(zork.candidates('zork (4) ()'), isEmpty);
    });

    test("leaves the app's own readings to it", () {
      const line = 'neighbors swing (all the way home)';
      final read = _hey.read(line);
      expect(read.learned, isNull);
      expect(read.figures, _builtIn(line));
      expect(_hey.candidates(line), isEmpty);
    });
  });

  test('lines are counted, the commonest first', () {
    expect(
      commonestLines([
        'zork the wibble',
        'role1s blit (8)',
        'Zork, the wibble!',
        '(8)',
        'role1s blit (16)',
        '(8) role1s blit',
        'role2s blit (8)',
        'zork wibble',
      ]),
      [
        (line: 'zork the wibble', times: 3),
        (line: 'role1s blit (8)', times: 2),
        (line: 'role1s blit (16)', times: 1),
        (line: 'role2s blit (8)', times: 1),
      ],
    );
    // More than [List.sort] keeps in order by itself.
    final many = [for (var i = 0; i < 100; i++) 'blit ${'z' * (i + 1)}'];
    expect([for (final (:line, times: _) in commonestLines(many)) line], many);
  });

  test('of two lessons for the same line, the later one is in force', () {
    WordingLesson lesson(String id, String text, [List<Figure>? figures]) =>
        WordingLesson(id: id, text: text, figures: figures ?? [_halfHey]);
    List<String> inForce(List<WordingLesson> lessons) => [
      for (final lesson in lessonsInForce(lessons)) lesson.id,
    ];
    final two = [_swing('neighbors'), _swing('partners')];
    expect(
      inForce([
        lesson('a', 'zork'),
        lesson('b', 'zonk'),
        lesson('c', 'Zork!'),
        // With another count, it is another line.
        lesson('d', 'zork (8)'),
        // So it is where it has several figures and is divided elsewhere.
        lesson('e', 'zork, zonk quux', two),
        lesson('f', 'zork zonk, quux', two),
        // One this version can't use replaces one all the same.
        // invalid-fixture: a move that only a newer version has.
        lesson('g', 'zonk', [Figure(move: 'no_such_move')]),
        // One with no words to know it by is for no other's line.
        lesson('h', '(8)'),
        lesson('i', '(8)'),
      ]),
      ['c', 'd', 'e', 'f', 'g', 'h', 'i'],
    );
  });

  group('explaining a reading', () {
    List<Object?> explained(LearnedWordings learned, String line) => [
      for (final p in learned.explain(line, learned.read(line).figures))
        (p.words, p.figure, p.isName ? 'name' : p.param, p.value),
    ];

    test("says what the words of the app's own reading set", () {
      expect(explained(_taught({}), 'larks allemande left 1 1/2'), [
        ('role1s', 0, 'who', 'role1s'),
        ('allemande', 0, 'name', null),
        ('left', 0, 'hand', 'left'),
        ('1 1/2', 0, 'travel', 1.5),
      ]);
    });

    test('names the move of each of two figures alike', () {
      final learned = _taught({
        'neighbors swing, partner swing': [
          _swing('neighbors'),
          _swing('partners'),
        ],
      });
      expect(explained(learned, 'neighbors swing, partner swing'), [
        ('neighbors', 0, 'who', 'neighbors'),
        ('swing', 0, 'name', null),
        ('partner', 1, 'who', 'partners'),
        ('swing', 1, 'name', null),
      ]);
    });

    test('tells a value from the name it is part of', () {
      final pieces = LearnedWordings(const [], taxonomy: contraTaxonomy)
          .explain('ones cast down', [
            _picked('cast', {'who': 'ones', 'direction': 'down'}),
          ]);
      expect(pieces.map((p) => (p.words, p.isName, p.param, p.value)), [
        ('ones', false, 'who', 'ones'),
        ('cast', true, null, null),
        ('down', false, 'direction', 'down'),
      ]);
    });

    test('shows the words that the figure does not account for', () {
      expect(explained(_taught({}), 'neighbors swing very slowly'), [
        ('neighbors', 0, 'who', 'neighbors'),
        ('swing', 0, 'name', null),
        ('very slowly', 0, null, null),
      ]);
    });

    test('reads amounts of several words', () {
      final amounts = _taught({
        'star L zonk': [
          _picked('star', {'hand': 'left', 'places': 4}),
        ],
      });
      expect(explained(amounts, 'circle left all the way').last, (
        'all way',
        0,
        'places',
        4,
      ));
      expect(explained(amounts, 'neighbors do-si-do once and a half').last, (
        'once and half',
        0,
        'travel',
        1.5,
      ));
    });

    test('tells the figures of a line apart', () {
      const line = 'partner right-shoulder and swing';
      final learned = _taught({
        line: [
          _picked('shoulder_round', {'who': 'partners'}),
          _picked('swing', {'who': 'partners'}),
        ],
      });
      expect(explained(learned, line).last, ('swing', 1, 'name', null));
      // One word for both is given for the first.
      final both = LearnedWordings(const [], taxonomy: contraTaxonomy).explain(
        'partner zonk',
        [_swing('partners'), _allemande('partners', 'left')],
      );
      expect((both.first.param, both.first.figure), ('who', 0));
    });

    test('has nothing to say of a count or of an `and` between figures', () {
      final figures = [_swing('neighbors'), _swing('partners')];
      for (final line in [
        'neighbors swing (8) and partner swing (8)',
        '(8) neighbors swing, then (8) partner swing',
      ]) {
        final pieces = _hey.explain(line, figures);
        expect(pieces.map((p) => p.words), [
          'neighbors',
          'swing',
          'partner',
          'swing',
        ], reason: line);
      }
      // Beside other words, it is part of what they say.
      expect(
        _hey.explain('neighbors swing and then rest', [figures.first]).last,
        isA<LearnedPiece>().having((p) => p.words, 'words', 'and then rest'),
      );
    });

    test('has nothing to say of a line that is not read', () {
      expect(_hey.explain('do the thing', _builtIn('do the thing')), isEmpty);
    });
  });

  group('what a lesson lets other lines say', () {
    // The words of the lesson [id], those that can change in brackets.
    String changing(LearnedWordings learned, String id) => learned
        .learnedFrom(id)
        .map((p) => p.param == null ? p.words : '[${p.words}]')
        .join(' ');

    test('is its values, in the order of the line', () {
      const line = 'robins half hey right';
      expect(changing(_hey, line), '[role2s] [half] hey [right]');
      final pieces = _hey.learnedFrom(line);
      expect(pieces.first.param, 'pass1');
      expect(pieces.last.value, 'right');
      expect(_hey.figure('larks full hey left').params['shoulder'], 'left');
    });

    test('is not a value in doubt, until another lesson settles it', () {
      const line = 'partner right-shoulder and swing';
      final figures = [
        _picked('shoulder_round', {'who': 'partners', 'shoulder': 'right'}),
        _swing('partners'),
      ];
      expect(
        changing(_taught({line: figures}), line),
        isNot(contains('[partner')),
      );
      final settled = _taught({
        line: figures,
        'neighbor right-shoulder and swing': [
          _picked('shoulder_round', {'who': 'neighbors', 'shoulder': 'right'}),
          _swing('neighbors'),
        ],
      });
      expect(changing(settled, line), contains('[partner'));
    });

    test('is nothing where the lesson is read back only', () {
      final figures = {
        'robins half hey right': [_halfHey],
      };
      expect(
        _taught(figures, exactOnly: true).learnedFrom(figures.keys.single),
        isEmpty,
      );
      // No value in the line, or no such lesson.
      expect(
        _taught({
          'zwing': [_swing('partners')],
        }).learnedFrom('zwing'),
        isEmpty,
      );
      expect(_hey.learnedFrom('another'), isEmpty);
    });
  });

  group('reading many lines', () {
    final lessons = {
      'zork robins': [_swing('partners')],
      'robins half hey right': [_halfHey],
      'nbr swing the la': [_swing('neighbors')],
      'frump (8)': [_picked('petronella')],
      'right and left crump': [_picked('petronella')],
      'blam (smile)': [_picked('petronella').copyWith(note: 'smile')],
    };

    test('mayRead says no only where the lessons have no part', () {
      const lines = [
        'zork larks',
        'zork robins',
        'ZORK ROBINS',
        'robins half hey right',
        'larks half hey right, robins ricochet',
        'robins half hey right (larks ricochet)',
        'nbr allemande left',
        'nbr',
        'frump (16)',
        'frump (8) swing (8)',
        'swing; zork robins',
        'petronella; robins half hey right, larks ricochet',
        'blam',
        'blam (grin)',
        'petronella (grin)',
        'vump (grin)',
        'partner swing',
        'vump zork',
        'vump',
        'circle left 3/4 (8) vump (8)',
        // A count or a sign right against the words.
        'blam(8); partner swing',
        'BLAM.[8];partner swing',
        'zork robins(8 beats); partner swing',
        'zork robins+ (8) partner swing (8)',
        '(8) zork robins– (8) partner swing',
        '+zork larks (8); pass through+ (4)',
        'balance and (12) +partner swing (12)',
        'right & left crump',
        'right&left crump (8) vump (8)',
      ];
      for (final keepRemarks in [false, true]) {
        final learned = LearnedWordings(
          [for (final l in lessons.entries) _lesson(l.key, l.value)],
          taxonomy: contraTaxonomy,
          keepRemarks: keepRemarks,
        );
        final no = <String>[];
        for (final line in lines) {
          if (learned.mayRead(line)) continue;
          no.add(line);
          final read = learned.resolve(line, builtIn: _builtIn);
          expect(read.learned, isNull, reason: line);
          expect(read.figures, _builtIn(line), reason: line);
        }
        expect(no, containsAll(['partner swing', 'vump']));
        expect(no.length, lessThan(lines.length));
      }
    });

    test('lessons built from the ones before read as if built anew', () {
      final zork = _lesson('zork robins', [_swing('role2s')]);
      final wibble = _lesson('wibble partner 1 1/2', [
        _allemande('partners', 'right'),
      ]);
      // It doesn't say what `nbr` is.
      final wug = _lesson('nbr wug', [_picked('petronella')]);
      final short = _lesson('nbr swing the la', [_swing('neighbors')]);
      final steps = <String, List<WordingLesson>>{
        'the first': [zork, wibble, wug],
        // It makes `zork`'s dancers no value.
        'one that disagrees': [
          zork,
          wibble,
          _lesson('zork larks', [_picked('petronella')]),
        ],
        'without it': [zork, wibble],
        'an abbreviation that another has': [zork, wibble, wug, short],
        'without what explained it': [zork, wibble, wug],
        'another abbreviation': [
          zork,
          wibble,
          short,
          _lesson('nbr frump', [_swing('neighbors')]),
        ],
        'without one that explained it': [
          zork,
          wibble,
          _lesson('nbr frump', [_swing('neighbors')]),
        ],
        'another meaning': [
          _lesson('zork robins', [_picked('petronella')]),
          wibble,
          _lesson('nbr frump', [_swing('neighbors')]),
        ],
        'another order': [
          _lesson('nbr frump', [_swing('neighbors')]),
          wibble,
          zork,
        ],
        'a remark': [
          _lesson('nbr frump', [_swing('neighbors')]),
          wibble,
          zork,
          _lesson('blam (smile)', [
            _picked('petronella').copyWith(note: 'smile'),
          ]),
        ],
        'another remark': [
          _lesson('nbr frump', [_swing('neighbors')]),
          wibble,
          zork,
          _lesson('blam (smile)', [_swing('partners').copyWith(note: 'smile')]),
        ],
        'none': [],
        'one again': [zork],
      };
      const lines = [
        'zork larks',
        'zork robins',
        'zork partners',
        'wibble neighbor 2',
        'nbr allemande left',
        'nbr frump',
        'neighbor frump',
        'neighbor wug',
        'neighbors wug',
        'blam',
        'blam (grin)',
        'zork partners (grin)',
      ];
      final own = <String, List<Figure>>{};
      // With so few steps the work runs out on the way.
      for (final buildSteps in [
        5000000,
        for (var few = 20; few < 900; few += 20) few,
      ]) {
        LearnedWordings? now;
        final all = <String>{};
        for (final MapEntry(key: step, value: taught) in steps.entries) {
          LearnedWordings build([LearnedWordings? previous]) => LearnedWordings(
            taught,
            taxonomy: contraTaxonomy,
            keepRemarks: true,
            previous: previous,
            buildSteps: buildSteps,
          );
          String readings(LearnedWordings learned) => [
            for (final word in learned.words) '${word.word} ${word.meaning}',
            for (final lesson in taught) learned.learnedFrom(lesson.id),
            for (final line in lines)
              () {
                final read = learned.resolve(
                  line,
                  builtIn: (line) => own[line] ??= _builtIn(line),
                );
                return [read.figures, read.learned?.lessonIds].join(' by ');
              }(),
          ].join('\n');
          final anew = readings(build());
          now = build(now);
          expect(readings(now), anew, reason: '$step, $buildSteps');
          all.add(anew);
        }
        if (buildSteps == 5000000) expect(all.length, greaterThan(7));
      }
    });

    test('a small change of many lessons reads as if built anew', () {
      final others = [
        for (final word in ['blit', 'frob', 'glorp', 'quux', 'splat', 'twerp'])
          _lesson('$word robins', [_swing('role2s')]),
      ];
      LearnedWordings build(
        List<WordingLesson> taught, [
        LearnedWordings? previous,
      ]) => LearnedWordings(
        [...others, ...taught],
        taxonomy: contraTaxonomy,
        previous: previous,
      );
      final partners = _lesson('partner allemande wibble left', [
        _allemande('partners', 'left'),
      ]);
      final neighbors = _lesson('neighbor alle wibble right', [
        _picked('petronella'),
      ]);
      final shadows = _lesson('shadow alle left', [
        _allemande('shadows', 'left'),
      ]);
      final larksRight = _lesson('larks alle wibble right', [
        _allemande('role1s', 'left'),
      ]);
      final robinsLeft = _lesson('robins allem wibble left', [
        _allemande('role2s', 'left'),
      ]);
      final larksLeft = _lesson('larks allem wibble left', [_swing('role1s')]);
      for (final (change, before, after, line, isRead) in [
        (
          'for that line only',
          [
            _lesson('zork robins', [_swing('role2s')]),
          ],
          [
            _lesson('zork robins', [_swing('role2s')], exactOnly: true),
          ],
          'zork larks',
          (before: true, after: false),
        ),
        (
          'without the one that says what `alle` is',
          [partners, neighbors, shadows],
          [partners, neighbors],
          'shadow allemande wibble right',
          (before: false, after: true),
        ),
        (
          'in another order, which settles what `alle` is',
          [larksRight, robinsLeft, larksLeft],
          [larksLeft, robinsLeft, larksRight],
          'robins alle wibble right',
          (before: true, after: false),
        ),
      ]) {
        ({List<Figure> figures, bool isRead}) read(LearnedWordings learned) {
          final reading = learned.resolve(line, builtIn: _builtIn);
          return (figures: reading.figures, isRead: reading.learned != null);
        }

        final earlier = build(before);
        expect(read(earlier).isRead, isRead.before, reason: change);
        final anew = read(build(after));
        expect(anew.isRead, isRead.after, reason: change);
        final again = read(build(after, earlier));
        expect(again.figures, anew.figures, reason: change);
        expect(again.isRead, anew.isRead, reason: change);
      }
    });

    test('the app\'s own reader is asked for each text once a line', () {
      final learned = _taught(lessons);
      for (final line in [
        'zork larks (8); zork robins (8)',
        'nbr allemande left (8) larks half hey right, robins ricochet (8)',
      ]) {
        final asked = <String>[];
        learned.resolve(
          line,
          builtIn: (text) {
            asked.add(text);
            return _builtIn(text);
          },
        );
        expect(asked, isNotEmpty);
        expect(asked, unorderedEquals(asked.toSet()), reason: line);
      }
    });
  });

  group('bounds', () {
    test('a longer line than patterns take is only read back exactly', () {
      final long = 'robins ${'la ' * maxLearnedWords}hey right';
      final learned = _taught({
        long: [_halfHey],
      });
      expect(learned.figure(long), _halfHey);
      learned.leaves(long.replaceFirst('robins', 'larks'));
    });

    test('a line of more clauses than typed entry takes is not divided', () {
      final learned = _taught({
        'zork': [_picked('petronella')],
      });
      String line(int clauses) => List.filled(clauses, 'zork').join(';');
      expect(learned.read(line(64)).figures, hasLength(64));
      learned.leaves(line(65));
    });

    test('neither the lesson nor the line may be longer', () {
      // `once and half` is two words more than `once`.
      String line(int others, String travel) =>
          'N ${'very ' * others}zwirl L $travel';
      Figure turn(double travel) => _allemande('neighbors', 'left', travel);
      const most = maxLearnedWords - 4;
      final learned = _taught({
        line(most, 'once'): [turn(1)],
        line(most - 1, 'once and half'): [turn(1.5)],
      });
      learned
        ..leaves(line(most, 'once and half'))
        ..leaves(line(most - 1, 'once'));
      final shorter = _taught({
        line(most - 2, 'once'): [turn(1)],
      });
      expect(
        shorter.figure(line(most - 2, 'once and half')).params['travel'],
        1.5,
      );
    });

    test('a lesson with too many ways to read it is only read exactly', () {
      final turn = _picked('allemande', {
        'who': 'neighbors',
        'hand': 'right',
        'travel': 0.5,
      });
      String line(String who, int times) =>
          '$who whirl ${'half right ' * times}'.trim();
      final learned = _taught({
        line('neighbors', 11): List.filled(6, turn),
        line('neighbors', 1): [turn],
      });
      expect(learned.read(line('neighbors', 11)).learned, isNotNull);
      learned.leaves(line('partners', 11));
      expect(
        learned.explain(line('neighbors', 11), List.filled(6, turn)),
        isEmpty,
      );
      expect(learned.explain(line('neighbors', 2), [turn, turn]), isNotEmpty);
      expect(learned.read(line('partners', 1)).learned, isNotNull);
    });

    test('a line of six figures with the same dancers is not one of those', () {
      String line(String who) =>
          [for (final word in 'abcdef'.split('')) '$who z$word left'].join(' ');
      final learned = _taught({
        line('partner'): List.filled(6, _allemande('partners', 'left')),
      });
      final read = learned.read(
        line('partner').replaceFirst('partner', 'shadow'),
      );
      expect(read.learned, isNotNull);
      expect(
        [for (final figure in read.figures) figure.params['who']],
        ['shadows', for (var i = 1; i < 6; i++) 'partners'],
      );
    });

    test('a long line is not matched at all', () {
      final line = 'larks full hey left (${'x' * maxFreeTextEntryLength})';
      expect(_hey.read(line.substring(0, 60)).learned, isNull);
      expect(_hey.candidates('${line.substring(0, 60)})'), isNotEmpty);
      expect(_hey.read(line).learned, isNull);
      // Whatever the app's own reader makes of it.
      final zonk = _builtIn('zonk');
      final read = _hey.resolve(line, builtIn: (_) => zonk);
      expect(read.learned, isNull);
      expect(read.figures, zonk);
      expect(_hey.candidates(line), isEmpty);
      expect(_hey.explain(line, [_halfHey]), isEmpty);
      // Nor is one of too many short parts.
      for (final count in [maxCountedFigures, maxCountedFigures + 1]) {
        final read = _hey.resolve(
          List.filled(count, 'robins half hey right (8)').join(' '),
          builtIn: (_) => zonk,
        );
        expect(read.learned, count > maxCountedFigures ? isNull : isNotNull);
      }
    });

    test('more figures than patterns take are only read back exactly', () {
      List<Figure> list(int length) => [
        _allemande('neighbors', 'right'),
        for (var i = 1; i < length; i++) _picked('balance_the_ring'),
      ];
      final learned = _taught({
        'neighbors whirl a lot': list(7),
        'neighbors whirl a bit': list(6),
      });
      expect(learned.read('neighbors whirl a lot').figures, list(7));
      expect(learned.read('partners whirl a bit').figures, hasLength(6));
      learned.leaves('partners whirl a lot');
    });

    test('lessons there is no time to compare read no other lines', () {
      final robins = _lesson('robins go across L-shoulder', [
        _picked('pass_by', {'who': 'role2s', 'shoulder': 'left'}),
      ]);
      final larks = _lesson('larks go across L-shoulder', [
        _picked('box_circulate', {'who': 'role1s'}),
      ]);
      const line = 'ones go across L-shoulder';
      LearnedWordings of(List<WordingLesson> lessons, int steps) =>
          LearnedWordings(lessons, taxonomy: contraTaxonomy, buildSteps: steps);
      var read = 0;
      for (var steps = 0; steps <= 1000; steps += 10) {
        final alone = of([robins], steps);
        if (alone.read(line).learned != null) read++;
        expect(
          alone.read('robins go across L-shoulder').learned,
          isNotNull,
          reason: '$steps steps',
        );
        // The two disagree about it.
        of([larks, robins], steps).leaves(line);
        of([robins, larks], steps).leaves(line);
      }
      expect(read, inExclusiveRange(0, 100));
    });

    test('a word there is no time to compare is not learned', () {
      final shadows = _lesson('shd zwing', [_swing('shadows')]);
      final shoulder = _lesson('partner shd round', [
        _picked('shoulder_round', {'who': 'partners'}),
      ]);
      List<LearnedWord> words(List<WordingLesson> lessons, int steps) =>
          LearnedWordings(
            lessons,
            taxonomy: contraTaxonomy,
            buildSteps: steps,
          ).words;
      var learned = 0;
      for (var steps = 0; steps <= 200; steps++) {
        if (words([shadows], steps).isNotEmpty) learned++;
        expect(words([shadows, shoulder], steps), isEmpty, reason: '$steps');
        expect(words([shoulder, shadows], steps), isEmpty, reason: '$steps');
      }
      expect(learned, inExclusiveRange(0, 200));
    });

    test('the newest lessons are compared first', () {
      final lessons = [
        _lesson('robins half zonk right', [_halfHey]),
        _lesson('neighbors zonk', [_swing('neighbors')]),
      ];
      final read = <String>{};
      for (var steps = 0; steps <= 400; steps++) {
        final learned = LearnedWordings(
          lessons,
          taxonomy: contraTaxonomy,
          buildSteps: steps,
        );
        read.add(
          [
            for (final line in ['larks full zonk left', 'partners zonk'])
              learned.read(line).learned == null ? 'no' : 'yes',
          ].join(' '),
        );
      }
      expect(read, {'no no', 'no yes', 'yes yes'});
    });

    test('text of any shape is read without throwing', () {
      for (final line in [
        '',
        '   ',
        '()',
        '(((',
        '(4)',
        '(4) (4) (4)',
        '1/2',
        '½ hey (½)',
        'hey\u202Eright\u0000',
        '🦆 half hey 🦆',
        'robins half hey right (${'x' * 5000})',
      ]) {
        expect(() => _hey.read(line), returnsNormally, reason: line);
        expect(() => _hey.candidates(line), returnsNormally, reason: line);
        expect(
          () => _taught({
            line: [_halfHey],
          }).read('larks full hey left'),
          returnsNormally,
          reason: line,
        );
      }
    });
  });

  test('removing a lesson leaves nothing of it', () {
    final lessons = {
      'robins half hey right': [_halfHey],
      'nbr swing round': [
        _picked('swing', {'who': 'neighbors'}),
      ],
    };
    final before = _taught(lessons);
    expect(before.read('larks full hey left').learned, isNotNull);
    expect(before.words, isNotEmpty);
    final after = _taught({...lessons}..remove('robins half hey right'));
    after.leaves('larks full hey left');
    expect(_taught({}).words, isEmpty);
  });

  test('a line with a right and left through that says with whom is read', () {
    final learned = _taught({
      'wobble': [Figure(move: 'long_lines')],
    });
    for (final (line, moves) in [
      (
        'wobble; right and left through with neighbor',
        ['long_lines', 'right_left_through'],
      ),
      (
        'right and left through with neighbor; wobble',
        ['right_left_through', 'long_lines'],
      ),
      (
        '(8) wobble (8) right and left through with partner',
        ['long_lines', 'right_left_through'],
      ),
    ]) {
      expect(
        [for (final figure in learned.read(line).figures) figure.move],
        moves,
        reason: line,
      );
    }
  });

  group('what deleting a lesson changes', () {
    RemovalEffect without(String id, Map<String, List<Figure>> lessons) =>
        _taught(lessons).effectOfRemoving({id}, builtIn: _builtIn);

    test('is nothing where only lines like it go', () {
      final lessons = {
        'robins half hey right': [_halfHey],
        'zork neighbor': [_swing('neighbors')],
      };
      for (final id in [...lessons.keys, 'not a lesson']) {
        expect(without(id, lessons).isEmpty, isTrue, reason: id);
      }
      // Nor where another lesson reads the line alike.
      expect(
        without('zork partner', {
          'zork neighbor': [_swing('neighbors')],
          'zork partner': [_swing('partners')],
        }).isEmpty,
        isTrue,
      );
    });

    test('is what its line is read as then', () {
      final lessons = {
        'zork neighbor': [_swing('neighbors')],
        'zork partner': [_allemande('partners', 'left')],
      };
      final effect = without('zork partner', lessons);
      expect(effect.readAs.values.single.single.move, 'swing');
      expect(effect.readAs.values.single.single.params['who'], 'partners');
      // The other lesson was held to its own dancers by this one.
      expect(effect.lessonIds, ['zork neighbor']);
      // The app's own reading counts too.
      final own = without('partner swing', {
        'partner swing': [_allemande('partners', 'left')],
      });
      expect(own.readAs.values.single.single.move, 'swing');
    });

    test('is the rules it helped to understand', () {
      final lessons = {
        for (final who in ['partner', 'neighbor'])
          '$who shoulder round and swing': [
            _picked('shoulder_round', {'who': '${who}s'}),
            _swing('${who}s'),
          ],
      };
      final effect = without('neighbor shoulder round and swing', lessons);
      expect(effect.lessonIds, ['partner shoulder round and swing']);
      expect(effect.readAs, isEmpty);
    });

    test('is the abbreviations that only it explains', () {
      final lessons = {
        'nbr zork': [_swing('neighbors')],
      };
      expect(without('nbr zork', lessons).words.single.word, 'nbr');
      expect(
        without('nbr zork', {
          ...lessons,
          'nbr wobble': [_allemande('neighbors', 'left')],
        }).words,
        isEmpty,
      );
    });
  });
}
