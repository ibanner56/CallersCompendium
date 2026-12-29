import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// The Baby Rose, verbatim in the upstream dance-record format.
///
/// Kept byte-for-byte as it arrives from the library rather than trimmed to
/// the fields the compiler reads — the point of this fixture is to prove the
/// parser tolerates the whole envelope, so removing the parts it ignores would
/// remove the thing under test.
const String _babyRoseJson = '''
{
  "id": "seed-baby-rose-0002",
  "title": "The Baby Rose",
  "authorIds": ["seed-baby-rose-0001"],
  "form": "contra",
  "formation": { "shape": "dupleImproper", "detail": "improper" },
  "progression": "single",
  "phraseStructure": "",
  "figures": [
    { "schemaVersion": 1, "move": "swing",
      "params": { "who": "neighbors", "prefix": "balance", "beats": 16 } },
    { "schemaVersion": 1, "move": "circle",
      "params": { "turn": "left", "places": 3, "beats": 8 } },
    { "schemaVersion": 1, "move": "do_si_do",
      "params": { "who": "partners", "turn": 1, "beats": 8 } },
    { "schemaVersion": 1, "move": "swing",
      "params": { "who": "partners", "prefix": "balance", "beats": 16 } },
    { "schemaVersion": 1, "move": "chain",
      "params": { "who": "role2s", "hand": "right", "beats": 8 } },
    { "schemaVersion": 1, "move": "star",
      "params": { "hand": "left", "places": 4, "beats": 8 },
      "note": "to new neighbors", "progression": true }
  ],
  "hook": "", "callingNotes": "Imported from ContraDB.", "walkthrough": "",
  "status": "active", "mixedLevel": false, "mixer": false,
  "tunes": [], "customFields": [], "tagIds": [], "links": [],
  "sourceCitations": [],
  "provenance": { "source": "contradb", "externalId": "8",
                  "importedAt": "2020-01-01T00:00:00.000Z",
                  "sourceVersion": "contradb-html" },
  "createdAt": "2020-01-01T00:00:00.000Z",
  "updatedAt": "2020-01-01T00:00:00.000Z"
}
''';

/// Poetry in Motion — a real record using three figures not yet built.
const String _poetryInMotionJson = '''
{
  "id": "fa0c4e49-3067-4c9e-8a9b-63a8314844c5",
  "title": "Poetry in Motion",
  "form": "contra",
  "formation": { "shape": "dupleImproper", "detail": "improper" },
  "progression": "single",
  "figures": [
    { "schemaVersion": 1, "move": "star",
      "params": { "hand": "right", "places": 4, "beats": 8 } },
    { "schemaVersion": 1, "move": "allemande",
      "params": { "who": "neighbors", "hand": "right", "turn": 1.5,
                  "beats": 8 } },
    { "schemaVersion": 1, "move": "shoulder_round",
      "params": { "who": "nextNeighbors", "shoulder": "left", "turn": 1,
                  "beats": 8 } },
    { "schemaVersion": 1, "move": "swing",
      "params": { "who": "neighbors", "beats": 8 },
      "note": "original neighbor" },
    { "schemaVersion": 1, "move": "give_and_take",
      "params": { "who": "role1s", "give": true, "whom": "partners",
                  "beats": 8 } },
    { "schemaVersion": 1, "move": "swing",
      "params": { "who": "partners", "beats": 8 } },
    { "schemaVersion": 1, "move": "chain",
      "params": { "who": "role2s", "hand": "right", "beats": 8 },
      "note": "to neighbor" },
    { "schemaVersion": 1, "move": "star",
      "params": { "hand": "left", "places": 4, "beats": 8 },
      "progression": true }
  ]
}
''';

Dance _parseOk(String json) {
  final result = parseDanceJson(json);
  switch (result) {
    case Ok(:final value):
      return value;
    case Err(:final error):
      fail('expected a parse, got: $error');
  }
}

DanceParseError _parseErr(String json) {
  final result = parseDanceJson(json);
  switch (result) {
    case Ok():
      fail('expected a parse failure');
    case Err(:final error):
      return error;
  }
}

/// Wraps [figures] in a minimal but well-formed record.
String _record(String figures, {String progression = 'single'}) =>
    '''
{
  "title": "T",
  "form": "contra",
  "formation": { "shape": "dupleImproper", "detail": "improper" },
  "progression": "$progression",
  "figures": [$figures]
}
''';

void main() {
  group('parseDanceJson — real records', () {
    test('reads the four fields the compiler needs from a full envelope', () {
      final dance = _parseOk(_babyRoseJson);

      expect(dance.name, 'The Baby Rose');
      expect(dance.formation, FormationType.dupleImproper);
      expect(dance.success, const ProgressionCriterion(count: 1));
      expect(dance.figures, hasLength(6));
    });

    test('carries the progression flag from the figure that holds it', () {
      final dance = _parseOk(_babyRoseJson);

      expect(dance.figures.map((f) => f.progression), [
        false,
        false,
        false,
        false,
        false,
        true,
      ]);
    });

    test('builds the right figures in order', () {
      final dance = _parseOk(_babyRoseJson);

      expect(dance.figures.map((f) => f.name), [
        'swing',
        'circle',
        'do_si_do',
        'swing',
        'chain',
        'star',
      ]);
    });

    test('resolves `turn` per move rather than by a single global rule', () {
      final dance = _parseOk(_babyRoseJson);

      // Same key, two unrelated meanings: a direction on `circle` and a
      // rotation amount on `do_si_do`.
      expect((dance.figures[1].operation as Circle).turn, CircleDirection.left);
      expect((dance.figures[2].operation as DoSiDo).circling, 1);
    });

    test('the parsed dance compiles to its claimed progression', () {
      // The end-to-end proof: an untouched library record goes in, and the
      // oracle agrees the dance achieves the single progression it claims.
      expect(compile(_parseOk(_babyRoseJson)), isA<Compiled>());
    });

    test('names an unbuilt figure instead of skipping it', () {
      // Silently dropping a figure would change the dance and then compare the
      // result against the oracle anyway, reporting a confident wrong answer.
      // `hey_for_three` is a figure this compiler has not built.
      final error = _parseErr('''
{
  "title": "T",
  "form": "contra",
  "formation": { "shape": "dupleImproper", "detail": "improper" },
  "progression": "single",
  "figures": [ { "move": "hey_for_three", "params": {} } ]
}
''');

      expect(error.path, 'figures[0].move');
      expect(error.message, contains('hey_for_three'));
    });

    test('Poetry in Motion parses now that its figures are built', () {
      final dance = _parseOk(_poetryInMotionJson);

      expect(dance.figures.map((f) => f.name), [
        'star',
        'allemande',
        'shoulder_round',
        'swing',
        'give_and_take',
        'swing',
        'chain',
        'star',
      ]);
      expect(dance.figures.last.progression, isTrue);
    });

    test('its corrected 1.5 allemande trades the neighbours', () {
      // The imported record carried `turn: 1.25` here, which is a notation
      // fault in the source rather than a real figure -- user-ruled to 1.5, so
      // the half turn swaps the pair and the dance compiles end to end.
      final result = compile(_parseOk(_poetryInMotionJson));

      expect(result, isA<Compiled>());
    });

    test('its nextNeighbors shoulder round needs them already in position', () {
      // The figure reaches one grouping on, which is only danceable once the
      // couples it names are standing beside each other. Straight off the
      // start they are not, so it is refused rather than quietly resolving to
      // no pairs and being compared against the oracle anyway.
      final dance = _parseOk(_poetryInMotionJson);
      final figure = dance.figures[2].operation;

      expect(figure.name, 'shoulder_round');
      final result = figure.apply(dance.instantiate());
      expect(result, isA<Err<Formation, OpError>>());
      expect(
        (result as Err<Formation, OpError>).error.kind,
        ErrorKind.whoMismatch,
      );
    });
  });

  test('the right-hand-high enders name who raises the hand (#3191)', () {
    HallFigure hall(String ender) =>
        _parseOk(
              _record(
                '{ "move": "up_the_hall", "params": { "ender": "$ender" }, '
                '"progression": true }',
              ),
            ).figures.single.operation
            as HallFigure;

    expect(hall('rightHandHigh').ender.raisedBy, Role.lark);
    expect(hall('rightHandHighRole2').ender.raisedBy, Role.robin);
    expect(hall('turnAlone').ender.raisedBy, isNull);
  });

  group('parseDanceJson — forward compatibility', () {
    test('ignores unknown top-level and per-figure fields', () {
      final json = '''
{
  "title": "T",
  "form": "contra",
  "formation": { "shape": "dupleImproper", "detail": "improper" },
  "progression": "single",
  "somethingAddedLater": { "nested": [1, 2, 3] },
  "figures": [
    { "move": "stand_still", "params": { "beats": 8 },
      "note": "free text", "aFutureFigureField": true }
  ]
}
''';

      expect(_parseOk(json).figures, hasLength(1));
    });

    test('ignores an unmodelled parameter without dropping the figure', () {
      final dance = _parseOk(
        _record('{"move": "star", "params": {"hand": "left", "styling": "x"}}'),
      );

      expect((dance.figures.single.operation as Star).hand, Hand.left);
    });
  });

  group('parseDanceJson — defaults', () {
    test('omitted parameters take their documented defaults', () {
      // Records omit anything left at its default, so the defaults are load
      // bearing: getting one wrong silently compiles a different dance.
      final dance = _parseOk(_record('{"move": "swing", "params": {}}'));
      final swing = dance.figures.single.operation as Swing;

      expect(swing.who, WhoSet.partners);
      expect(swing.face, FaceDirection.towardSet);
      expect(swing.prefix, 'none');
    });

    test('a bare figure with no params object at all still parses', () {
      final dance = _parseOk(_record('{"move": "circle"}'));
      final circle = dance.figures.single.operation as Circle;

      expect(circle.turn, CircleDirection.left);
      expect(circle.places, 3);
    });

    test('the `unspecified` sentinel is treated as absent', () {
      // Upstream defaults `chain.hand` to this sentinel rather than the
      // role-implied side, so it arrives unstated on ordinary records.
      final dance = _parseOk(
        _record('{"move": "chain", "params": {"hand": "unspecified"}}'),
      );

      expect((dance.figures.single.operation as Chain).hand, Hand.right);
    });

    test('an unstated chain hand is the one the role implies', () {
      // The hand sets the side the courtesy turn ends on, so larks with no
      // stated hand chain by the left, as the core import reads them.
      Hand hand(String params) =>
          (_parseOk(
                    _record('{"move": "chain", "params": $params}'),
                  ).figures.single.operation
                  as Chain)
              .hand;

      expect(hand('{"who": "role1s"}'), Hand.left);
      expect(hand('{"who": "role1s", "hand": "unspecified"}'), Hand.left);
      expect(hand('{"who": "role2s"}'), Hand.right);
      expect(hand('{"who": "role1s", "hand": "right"}'), Hand.right);
    });

    test('star grip `none` is carried as no stated grip', () {
      final dance = _parseOk(
        _record(
          '{"move": "star", "params": {"hand": "right", '
          '"grip": "none"}}',
        ),
      );

      expect((dance.figures.single.operation as Star).grip, isNull);
    });
  });

  group('parseDanceJson — vocabulary', () {
    test('accepts the upstream camelCase direction spelling', () {
      final dance = _parseOk(
        _record('{"move": "chain", "params": {"dir": "rightDiagonal"}}'),
      );

      expect(
        (dance.figures.single.operation as Chain).dir,
        ChainDirection.rightDiagonal,
      );
    });

    test('accepts the legacy snake_case direction spelling as an alias', () {
      final dance = _parseOk(
        _record('{"move": "chain", "params": {"dir": "right_diagonal"}}'),
      );

      expect(
        (dance.figures.single.operation as Chain).dir,
        ChainDirection.rightDiagonal,
      );
    });

    test('accepts legacy `who` spellings as aliases', () {
      final dance = _parseOk(
        _record('{"move": "chain", "params": {"who": "robins"}}'),
      );

      expect((dance.figures.single.operation as Chain).who, WhoSet.role2s);
    });

    test('reads `endFacing`, the upstream spelling of the swing facing', () {
      final dance = _parseOk(
        _record('{"move": "swing", "params": {"endFacing": "down"}}'),
      );

      expect(
        (dance.figures.single.operation as Swing).face,
        FaceDirection.down,
      );
    });

    test('prefers the upstream spelling when a record carries both', () {
      // Unreachable from real data -- the second spelling in each pair is ours,
      // so no imported record has one -- but it is a rule rather than an
      // accident, and the doc states it, so it is worth pinning down. The
      // parser takes the first key present with the canonical name listed
      // first, which means upstream's spelling wins.
      final dance = _parseOk(
        _record(
          '{"move": "swing", "params": {"endFacing": "down", "face": "up"}}',
        ),
      );

      expect(
        (dance.figures.single.operation as Swing).face,
        FaceDirection.down,
      );
    });

    test('and does the same for the do si do rotation amount', () {
      final dance = _parseOk(
        _record('{"move": "do_si_do", "params": {"turn": 0.5, "circling": 2}}'),
      );

      expect((dance.figures.single.operation as DoSiDo).circling, 0.5);
    });

    test('resolves `endFacing` per move, as it does `turn`', () {
      // The same key, two unrelated domains: a compass direction on a swing
      // and a *person* on a courtesy turn. Unlike `turn`, a global rule here
      // would not silently mis-resolve -- no value is valid for both, so it
      // would fail outright -- but the key still tells you nothing until you
      // know the move.
      final swing = _parseOk(
        _record('{"move": "swing", "params": {"endFacing": "down"}}'),
      );
      final courtesy = _parseOk(
        _record(
          '{"move": "courtesy_turn", "params": {"endFacing": "partners"}}',
        ),
      );

      expect(
        (swing.figures.single.operation as Swing).face,
        FaceDirection.down,
      );
      expect(
        (courtesy.figures.single.operation as CourtesyTurn).endFacing,
        WhoSet.partners,
      );
    });

    test('and refuses the other move\'s value rather than guessing', () {
      // What makes the polymorphism safe to live with. Neither domain is a
      // subset of the other, so naming across them is an unrecognized value,
      // which is a malformed record rather than something to interpret.
      expect(
        _parseErr(
          _record('{"move": "swing", "params": {"endFacing": "partners"}}'),
        ).path,
        'figures[0].params.endFacing',
      );
      expect(
        _parseErr(
          _record('{"move": "courtesy_turn", "params": {"endFacing": "down"}}'),
        ).path,
        'figures[0].params.endFacing',
      );
    });

    test('and `face` likewise, where only one value tells them apart', () {
      // The subtler of the two, because these domains *overlap*: up, down, in
      // and out mean the same on both moves, so three cases in four would work
      // by coincidence under a wrong global rule. Only `along` separates them.
      final gate = _parseOk(
        _record('{"move": "gate", "params": {"face": "along"}}'),
      );

      expect((gate.figures.single.operation as Gate).face, GateFace.along);
      // The refusal names `face`, which is the key on the page - `swing`
      // accepts it as an alias for `endFacing`, and pointing the reader at a
      // key their record does not contain is worse than not pointing at all.
      // The refusal names `face`, which is the key on the page - `swing`
      // accepts it as an alias for `endFacing`, and pointing the reader at a
      // key their record does not contain is worse than not pointing at all.
      expect(
        _parseErr(
          _record('{"move": "swing", "params": {"face": "along"}}'),
        ).path,
        'figures[0].params.face',
      );
    });

    test('a refusal names the alias the author wrote, not the one we prefer', () {
      // The other polymorphic pair, and the case that shows the rule is about
      // the record rather than about `swing`: `do_si_do` reads `turn` first and
      // `circling` second, so each spelling has to blame itself.
      expect(
        _parseErr(
          _record('{"move": "do_si_do", "params": {"circling": "sideways"}}'),
        ).path,
        'figures[0].params.circling',
      );
      expect(
        _parseErr(
          _record('{"move": "do_si_do", "params": {"turn": "sideways"}}'),
        ).path,
        'figures[0].params.turn',
      );
    });

    test('a canonical unspecified value suppresses a legacy spelling', () {
      final dance = _parseOk(
        _record(
          '{"move": "gate", "params": '
          '{"travel": "unspecified", "turn": 0.5}}',
        ),
      );

      expect((dance.figures.single.operation as Gate).turn, isNull);
    });

    test('a legacy pull-by refusal names dir, not its v35 replacement', () {
      expect(
        _parseErr(
          _record(
            '{"move": "pull_by_direction", '
            '"params": {"dir": "sideways"}}',
          ),
        ).path,
        'figures[0].params.dir',
      );
    });

    test("a Rory O'More's twoPlaces names who slides two places", () {
      final dance = _parseOk(
        _record(
          '{"move": "rory_o_more", '
          '"params": {"slide": "left", "twoPlaces": "role2s"}}',
        ),
      );
      expect(
        dance.figures.single.operation,
        const RoryOMore(slide: Hand.left, twoPlaces: WhoSet.role2s),
      );
    });

    for (final key in ['ends', 'ones', 'shadows']) {
      test("a Rory O'More whose $key slide two places is deferred", () {
        final error = _parseErr(
          _record('{"move": "rory_o_more", "params": {"twoPlaces": "$key"}}'),
        );
        expect(error.deferred, isTrue);
        expect(error.path, 'figures[0].params.twoPlaces');
      });
    }

    test("a role's Rory O'More with an unread twoPlaces is deferred, not "
        "read as the role's pass alone", () {
      final error = _parseErr(
        _record(
          '{"move": "rory_o_more", '
          '"params": {"who": "role1s", "twoPlaces": "ends"}}',
        ),
      );
      expect(error.deferred, isTrue);
      expect(error.path, 'figures[0].params.twoPlaces');
    });

    // Taxonomy v41 (#3022): a circle or star may name who does it. The
    // compiler turns the whole ring, so any other set is deferred rather than
    // compiled as the whole ring's.
    for (final move in ['circle', 'star']) {
      for (final who in ['role1s', 'ones', 'partners']) {
        test('a $move by $who is deferred, not read as the whole ring', () {
          final error = _parseErr(
            _record('{"move": "$move", "params": {"who": "$who"}}'),
          );
          expect(error.deferred, isTrue);
          expect(error.path, 'figures[0].params.who');
        });
      }

      test('a $move by everyone is the plain $move', () {
        final plain = _parseOk(
          _record('{"move": "$move", "params": {}}'),
        ).figures.single.operation;
        final stated = _parseOk(
          _record('{"move": "$move", "params": {"who": "everyone"}}'),
        ).figures.single.operation;
        expect(stated, plain);
      });
    }

    test('a bare canonical pull-by is deferred rather than guessed', () {
      final error = _parseErr(_record('{"move": "pull_by", "params": {}}'));

      expect(error.deferred, isTrue);
      expect(error.message, contains('who or where'));
    });

    test('an ambiguous pull-by refusal names its authored selector', () {
      final error = _parseErr(
        _record('{"move": "pull_by", "params": {"where": "unspecified"}}'),
      );

      expect(error.deferred, isTrue);
      expect(error.path, 'figures[0].params.where');
    });

    test('a key that is absent falls back to the spelling we document', () {
      // Nothing is written under either alias, so there is no authored
      // spelling to name and the parameter simply takes its default.
      final plain = _parseOk(_record('{"move": "do_si_do", "params": {}}'));
      expect((plain.figures.single.operation as DoSiDo).circling, 1.0);
    });

    test('maps the progression word to a criterion', () {
      expect(
        _parseOk(_record('', progression: 'double')).success,
        const ProgressionCriterion(count: 2),
      );
    });
  });

  group('parseDanceJson — malformed input', () {
    test('reports invalid JSON rather than throwing', () {
      expect(_parseErr('{not json').message, contains('not valid JSON'));
    });

    test('reports a non-object root', () {
      expect(_parseErr('[]').message, contains('object at the root'));
    });

    test('refuses a form this compiler cannot model', () {
      // A square dance has a different geometry; running it through contra
      // hands four would produce a confident, meaningless answer.
      final error = _parseErr(
        '{"form": "square", "formation": {"shape": "dupleImproper"}, '
        '"progression": "single", "figures": []}',
      );

      expect(error.path, 'form');
      expect(error.message, contains('contra-only'));
    });

    test('requires a progression to check against', () {
      final error = _parseErr(
        '{"form": "contra", "formation": {"shape": "dupleImproper"}, '
        '"figures": []}',
      );

      expect(error.path, 'progression');
    });

    test('rejects an unrecognized progression word', () {
      expect(
        _parseErr(_record('', progression: 'sideways')).path,
        'progression',
      );
    });

    test('reads a progressed improper record as its own start, unwarned', () {
      // Caller's Box's "Duple Minor - Progressed improper" arrives through the
      // core import as `progressedImproper`. *(User-ruled 2026-11-24: the 1s
      // start below the 2s.)*
      final dance = _parseOk(
        '{"form": "contra", "formation": {"shape": "progressedImproper"}, '
        '"progression": "single", "figures": []}',
      );

      expect(dance.formation, FormationType.progressedImproper);
      expect(dance.warnings, isEmpty);
    });

    test('reads an indecent record as its own start, unwarned', () {
      // Caller's Box's "Duple Minor - Indecent" arrives through the core
      // import as `dupleIndecent`.
      final dance = _parseOk(
        '{"form": "contra", "formation": {"shape": "dupleIndecent"}, '
        '"progression": "single", "figures": []}',
      );

      expect(dance.formation, FormationType.dupleIndecent);
      expect(dance.warnings, isEmpty);
    });

    test('reads a duple proper record as its own start, unwarned', () {
      // Caller's Box's "Duple Minor - Proper" arrives through the core import
      // as `dupleProper`. *(User-ruled 2026-11-24: the dance is proper.)*
      final dance = _parseOk(
        '{"form": "contra", "formation": {"shape": "dupleProper"}, '
        '"progression": "single", "figures": []}',
      );

      expect(dance.formation, FormationType.dupleProper);
      expect(dance.warnings, isEmpty);
    });

    test('warns on an unrecognized formation and reads it as the base', () {
      // Not a refusal: the shape vocabulary is owned upstream and grows, and a
      // dance whose own figures establish the arrangement it dances in is
      // fully determined from the base formation whatever the record called
      // it. The warning is what keeps the substitution from being silent.
      final dance = _parseOk(
        '{"form": "contra", "formation": {"shape": "hexagon"}, '
        '"progression": "single", "figures": []}',
      );

      expect(dance.formation, FormationType.dupleImproper);
      expect(dance.warnings, hasLength(1));
      expect(dance.warnings.single.kind, WarningKind.unrecognizedFormation);
      expect(dance.warnings.single.message, contains('hexagon'));
    });

    test('and that warning survives into the compile result', () {
      // A parse-time diagnostic nobody reports is a diagnostic that does not
      // exist, so the channel from the record to the result is what is under
      // test here rather than the reading itself.
      final dance = _parseOk(
        '{"form": "contra", "formation": {"shape": "hexagon"}, '
        '"progression": "single", "figures": '
        '[{"move": "star", "params": {"hand": "left", "places": 4}, '
        '"progression": true}]}',
      );
      final result = compile(dance);

      expect(
        result.warnings.map((warning) => warning.kind),
        contains(WarningKind.unrecognizedFormation),
      );
    });

    test('but a missing formation shape is still refused', () {
      // The fallback is for a shape this compiler does not *model*. A record
      // with no shape at all has not made a claim to fall back from, and
      // guessing one would invent the dance's starting matrix outright.
      final error = _parseErr(
        '{"form": "contra", "formation": {}, '
        '"progression": "single", "figures": []}',
      );

      expect(error.path, 'formation.shape');
    });

    test('rejects a parameter of the wrong type', () {
      final error = _parseErr(
        _record('{"move": "circle", "params": {"places": "many"}}'),
      );

      expect(error.path, 'figures[0].params.places');
      expect(error.message, contains('whole number'));
    });

    test('rejects an out-of-vocabulary parameter value', () {
      final error = _parseErr(
        _record('{"move": "circle", "params": {"turn": "sideways"}}'),
      );

      expect(error.path, 'figures[0].params.turn');
      expect(error.message, contains('unrecognized'));
    });

    test('locates the failing figure by index', () {
      final error = _parseErr(
        _record('{"move": "stand_still"}, {"move": "nope"}'),
      );

      expect(error.path, 'figures[1].move');
    });

    test('reports a missing figure list', () {
      expect(
        _parseErr(
          '{"form": "contra", "formation": {"shape": "dupleImproper"}, '
          '"progression": "single"}',
        ).path,
        'figures',
      );
    });
  });

  group('parseDanceJson — what counts as deferred', () {
    // The `deferred` flag is what separates the backlog from the defects in a
    // corpus report (`CorpusReport.inScope`). It means "the record is fine and
    // this compiler is the thing missing", so it is set only where the reason
    // is that something is not modelled yet -- never where the record is
    // malformed, because no amount of implementation work would fix that.

    test('an unimplemented move is deferred', () {
      final error = _parseErr(_record('{"move": "hey_for_three"}'));

      expect(error.path, 'figures[0].move');
      expect(error.deferred, isTrue);
    });

    test('a vocabulary value with no reading here is deferred', () {
      // `sameRoles` is a real dancer set this compiler does not model, on a
      // figure it otherwise implements.
      final error = _parseErr(
        _record('{"move": "swing", "params": {"who": "sameRoles"}}'),
      );

      expect(error.path, 'figures[0].params.who');
      expect(error.deferred, isTrue);
    });

    test('shadows is read as a dancer set where it picks who dances', () {
      final dance = _parseOk(
        _record('{"move": "swing", "params": {"who": "shadows"}}'),
      );

      expect(dance.figures.single.operation, const Swing(who: WhoSet.shadows));
    });

    test('a half or full hey does not read whom it ends facing (v42)', () {
      // Every pass is danced and the dancers land the same whoever they end
      // facing, so a set this compiler does not have stops nothing.
      for (final length in ['half', 'full']) {
        for (final target in ['nextNeighbors', 'shadows', 'fifthNeighbors']) {
          final params = '{"length": "$length", "meetTarget": "$target"}';
          final dance = _parseOk(_record('{"move": "hey", "params": $params}'));
          expect(
            (dance.figures.single.operation as HeyForFour).meetTarget,
            isNull,
            reason: params,
          );
        }
      }
    });

    group('shadows in a slot that does not pick the band phase', () {
      // These slots are resolved outside the band phase a figure naming
      // shadows is danced in, or (endFacing) name whom you face afterwards.
      for (final (move, key) in [
        ('hey', 'pass2'),
        ('hey', 'meetTarget'),
        ('courtesy_turn', 'endFacing'),
        ('form_long_waves', 'who'),
        ('form_long_waves', 'whom'),
      ]) {
        test('$move.$key: shadows is deferred', () {
          // A half hey does not read its `meetTarget` at all (below).
          final length = key == 'meetTarget'
              ? '"length": "lessThanHalf", '
              : '';
          final error = _parseErr(
            _record('{"move": "$move", "params": {$length"$key": "shadows"}}'),
          );

          expect(error.path, 'figures[0].params.$key');
          expect(error.deferred, isTrue);
          expect(error.message, contains('does not choose the band phase'));
        });
      }
    });

    test('a diagonal hey reads shadows as its second pass', () {
      // A diagonal hey walks no passes (user-ruled 2026-12-05), so its
      // anchor chooses nothing and is read rather than deferred.
      final dance = _parseOk(
        _record(
          '{"move": "hey", '
          '"params": {"where": "leftDiagonal", "pass2": "shadows"}}',
        ),
      );

      expect(
        dance.figures.single.operation,
        const HeyForFour(dir: Direction.leftDiagonal, pass2: WhoSet.shadows),
      );
    });

    group('taxonomy v39 parameters this compiler does not model', () {
      // Each is a value an unknown-key-tolerant reader would otherwise drop or
      // read as the default, compiling a different dance than the record says.
      test('going forward without going back, outside long lines, is '
          'deferred', () {
        final error = _parseErr(
          _record(
            '{"move": "forward_and_back", '
            '"params": {"formation": "inARing", "goBack": false}}',
          ),
        );

        expect(error.path, 'figures[0].params.goBack');
        expect(error.deferred, isTrue);
      });

      test('a forward and back in long lines is long lines', () {
        final dance = _parseOk(
          _record(
            '{"move": "forward_and_back", '
            '"params": {"formation": "longLines", "goBack": false}}',
          ),
        );

        expect(dance.figures.single.operation, const LongLines(goBack: false));
      });

      test('a double figure 8 is deferred, not danced single', () {
        final error = _parseErr(
          _record('{"move": "figure_8", "params": {"double": true}}'),
        );

        expect(error.path, 'figures[0].params.double');
        expect(error.deferred, isTrue);
      });

      test('a half contra corners is deferred, not danced full', () {
        // Taxonomy v41 (#2847): the ruled landing is a full one's.
        final error = _parseErr(
          _record('{"move": "contra_corners", "params": {"fraction": "half"}}'),
        );

        expect(error.path, 'figures[0].params.fraction');
        expect(error.deferred, isTrue);
      });

      test('a full contra corners stated outright dances as before', () {
        final dance = _parseOk(
          _record('{"move": "contra_corners", "params": {"fraction": "full"}}'),
        );

        expect(dance.figures.single.operation, const ContraCorners());
      });

      // Contra v41: [Petronella] dances the whole ring, whatever the
      // distance and direction (`test/ops/in_place_and_ring_values_test.dart`).
      for (final (key, value) in [('twoPerson', 'true'), ('who', '"ones"')]) {
        test('a petronella with $key $value is deferred', () {
          final error = _parseErr(
            _record('{"move": "petronella", "params": {"$key": $value}}'),
          );

          expect(error.path, 'figures[0].params.$key');
          expect(error.deferred, isTrue);
        });
      }

      test('a plain petronella stated outright dances as before', () {
        final dance = _parseOk(
          _record(
            '{"move": "petronella", "params": {"twoPerson": false, '
            '"who": "everyone", "places": 1, "direction": "right"}}',
          ),
        );

        expect(dance.figures.single.operation, isA<Petronella>());
      });

      // Taxonomy v41 (#2705): ZigZag performs one place, or two as the
      // progression (Hudson's note on Weaving Together, 2026-12-21).
      test('a zig_zag of two places that is not the progression is deferred, '
          'not danced as one', () {
        final error = _parseErr(
          _record('{"move": "zig_zag", "params": {"places": 2}}'),
        );

        expect(error.path, 'figures[0].params.places');
        expect(error.deferred, isTrue);
      });

      test(
        'a zig_zag of two places as the progression is two progressions',
        () {
          final dance = _parseOk(
            _record(
              '{"move": "zig_zag", "progression": true, '
              '"params": {"places": 2}}',
              progression: 'double',
            ),
          );

          final weave = dance.figures.single.operation as ZigZag;
          expect(weave.places, 2);
          expect(weave.progressionsSpent, 2);
          expect(weave.progressionSteps, hasLength(2));
        },
      );

      test('a zig_zag of two places in a dance that progresses once is '
          'deferred, not a mismatch', () {
        final error = _parseErr(
          _record(
            '{"move": "zig_zag", "progression": true, '
            '"params": {"places": 2}}',
          ),
        );

        expect(error.path, 'figures[0].params.places');
        expect(error.deferred, isTrue);
        expect(error.message, contains('progresses once'));
      });

      test(
        'a zig_zag of no places or three, or two with an ender, is deferred',
        () {
          for (final params in [
            '{"places": 0}',
            '{"places": 3}',
            '{"places": 2, "ender": "allemande"}',
          ]) {
            final error = _parseErr(
              _record(
                '{"move": "zig_zag", "progression": true, "params": $params}',
                progression: 'double',
              ),
            );

            expect(error.path, 'figures[0].params.places', reason: params);
            expect(error.deferred, isTrue, reason: params);
          }
        },
      );

      // #2919: half a place, a veer, is one slide and no zag, which ZigZag
      // does not perform either. Deferred, not rejected as malformed.
      test('a zig_zag of half a place (a veer) is deferred', () {
        final error = _parseErr(
          _record('{"move": "zig_zag", "params": {"places": 0.5}}'),
        );

        expect(error.path, 'figures[0].params.places');
        expect(error.deferred, isTrue);
        expect(error.message, contains('veer'));
      });

      test('a zig_zag of one place, with a destination, compiles', () {
        final dance = _parseOk(
          _record(
            '{"move": "zig_zag", "params": '
            '{"places": 1, "destination": "nextNeighbors"}}',
          ),
        );

        expect(dance.figures.single.operation, const ZigZag());
      });

      for (final move in ['circle', 'star']) {
        test('a $move with its places stated unspecified is deferred', () {
          // Omitting `places` means the default; stating `unspecified` means
          // the source gave no count, and v39 keeps the two apart.
          final error = _parseErr(
            _record('{"move": "$move", "params": {"places": "unspecified"}}'),
          );

          expect(error.path, 'figures[0].params.places');
          expect(error.deferred, isTrue);
        });
      }
    });

    group('promenade', () {
      test('a rotation with no stated where is a promenade across', () {
        // The taxonomy's default `where`, which ContraDB's "partners promenade
        // on the left" relies on. Caller's Box's where-less promenades are
        // stopped on its own path, before they reach this parser.
        final dance = _parseOk(
          _record(
            '{"move": "promenade", "params": {"direction": "clockwise"}}',
          ),
        );

        expect(
          dance.figures.single.operation,
          const Promenade(direction: SpinDirection.clockwise),
        );
      });

      test('the legacy turn and dir spellings are read too', () {
        final dance = _parseOk(
          _record(
            '{"move": "promenade", '
            '"params": {"dir": "in", "turn": "clockwise"}}',
          ),
        );

        expect(
          dance.figures.single.operation,
          const Promenade(where: 'in', direction: SpinDirection.clockwise),
        );
      });

      test('a rotation stated unspecified is deferred', () {
        final error = _parseErr(
          _record(
            '{"move": "promenade", '
            '"params": {"where": "across", "direction": "unspecified"}}',
          ),
        );

        expect(error.path, 'figures[0].params.direction');
        expect(error.deferred, isTrue);
      });
    });

    test('a malformed value is NOT deferred, however it fails', () {
      // The boundary that keeps the flag meaningful. Both of these refuse at a
      // figure, and neither is waiting on implementation work.
      expect(
        _parseErr(
          _record('{"move": "circle", "params": {"places": "many"}}'),
        ).deferred,
        isFalse,
      );
      expect(_parseErr(_record('{"move": 7}')).deferred, isFalse);
    });

    test('an unmodelled progression tier is NOT deferred', () {
      // Deliberate, and the reason the flag is per-figure rather than
      // per-dance: this compiler does not model a `none` or `other`
      // progression, but that is a property of the dance rather than of any
      // figure in it. Counting it here would widen "deferred" past the scope
      // the user set, and would quietly shrink the denominator.
      final error = _parseErr(_record('', progression: 'sideways'));

      expect(error.path, 'progression');
      expect(error.deferred, isFalse);
    });
  });
}
