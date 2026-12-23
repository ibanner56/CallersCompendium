import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// An ECD double figure eight's `crosses` and `casts` (ECD taxonomy v2,
/// #2863): who starts by crossing and who by casting.
void main() {
  final taxonomy = shippedTaxonomies.forForm(DanceForm.ecd);
  final renderer = FigureRenderer(taxonomy);
  const move = ecdFigureEightMoveId;

  String line(Map<String, Object?> params) => renderer.render(
    testFigure(move: move, params: params),
    Dialect.canonical,
  );

  ({String move, Map<String, Object?> params}) change(
    Map<String, Object?> params,
    String key,
    Object? value,
  ) {
    final next = Map<String, Object?>.of(params);
    final resolved = applyParamChange(
      taxonomy,
      move: move,
      params: next,
      key: key,
      value: value,
      beatsTouched: false,
      aggressiveBeats: false,
    );
    return (move: resolved, params: next);
  }

  group('display', () {
    test('a double figure eight names who crosses and who casts', () {
      expect(
        line({
          'who': ['ones', 'twos'],
          'double': true,
          'crosses': 'ones',
          'casts': 'twos',
        }),
        'ones and twos double figure eight, ones cross and twos cast to start',
      );
    });

    test('one named alone reads alone', () {
      expect(
        line({'double': true, 'crosses': 'ones'}),
        'double figure eight, ones cross to start',
      );
      expect(
        line({
          'double': true,
          'casts': 'twos',
          'fraction': 'half',
          'destination': 'place',
        }),
        'half double figure eight, twos cast to start, back to place',
      );
    });

    test('a figure eight that is not double says neither', () {
      expect(
        line({
          'who': ['ones'],
          'crosses': 'ones',
          'casts': 'twos',
        }),
        'ones figure eight',
      );
    });

    test('a figure eight stored before v2 reads as it did', () {
      final before = testFigure(
        move: move,
        params: {
          'who': ['ones', 'twos'],
          'double': true,
          'whom': 'twos',
        },
      );
      expect(
        renderer.renderCanonical(before),
        'ones and twos double figure eight through twos',
      );
    });

    test('the seeded wording with a word added reads as the default line', () {
      // Saved unedited it is no wording at all (#2996), which would pass
      // whatever the template said.
      final stored = checkWording(
        renderer.moveWordingTemplate(move)!,
        renderer.moveWordingVocabulary(move, Dialect.larksRobins),
      ).stored!;
      final dialect = Dialect.larksRobins.copyWith(
        moveWordings: {move: '$stored indeed'},
      );
      for (final params in <Map<String, Object?>>[
        {'double': true, 'crosses': 'ones', 'casts': 'twos'},
        {'double': true, 'crosses': 'ones'},
        {'double': true, 'casts': 'twos'},
        {'double': true},
        {'crosses': 'ones', 'casts': 'twos'},
        {
          'who': ['ones', 'twos'],
          'double': true,
          'crosses': 'twos',
          'casts': 'ones',
          'destination': 'place',
        },
      ]) {
        final figure = testFigure(move: move, params: params);
        expect(
          renderer.render(figure, dialect),
          '${renderer.render(figure, Dialect.larksRobins)} indeed',
          reason: '$params',
        );
      }
    });
  });

  group('stored only while stated', () {
    test('a new figure eight seeds neither', () {
      final entry = taxonomy.entryParams(move);
      expect(entry.keys, isNot(contains('crosses')));
      expect(entry.keys, isNot(contains('casts')));
    });

    test('dropUnstatedParams drops an unstated one and keeps a stated one', () {
      final params = <String, Object?>{
        'double': true,
        'crosses': ParamVocab.unspecified,
        'casts': 'twos',
      };
      taxonomy.dropUnstatedParams(move, params);
      expect(params, {'double': true, 'casts': 'twos'});
    });

    test('dropUnstatedParams drops both from one that is not double', () {
      final params = <String, Object?>{
        'double': false,
        'crosses': 'ones',
        'casts': 'twos',
      };
      taxonomy.dropUnstatedParams(move, params);
      expect(params, {'double': false});
    });

    test('clearing one removes its key', () {
      final cleared = change(
        {'double': true, 'crosses': 'ones', 'casts': 'twos'},
        'crosses',
        ParamVocab.unspecified,
      );
      expect(cleared.params.containsKey('crosses'), isFalse);
      expect(cleared.params['casts'], 'twos');
    });

    test('turning double off clears both, and stores the flag', () {
      final off = change(
        {'double': true, 'crosses': 'ones', 'casts': 'twos', 'beats': 8},
        'double',
        false,
      );
      expect(off.move, move);
      expect(off.params, {'double': false, 'beats': 8});
    });

    test('turning double on, or another change, keeps them', () {
      final params = {'double': true, 'crosses': 'ones', 'casts': 'twos'};
      expect(
        change(params, 'double', true).params,
        containsPair('crosses', 'ones'),
      );
      expect(
        change(params, 'fraction', 'half').params,
        containsPair('casts', 'twos'),
      );
    });

    test('a side or child edit applies the same rule', () {
      final params = <String, Object?>{
        'double': true,
        'crosses': 'ones',
        'casts': 'twos',
      };
      expect(
        applyFigureEightStartChange(
          move: move,
          params: params,
          key: 'double',
          value: false,
        ),
        isFalse,
        reason: 'the caller stores double',
      );
      expect(params, {'double': true});
      params['casts'] = 'twos';
      expect(
        applyFigureEightStartChange(
          move: move,
          params: params,
          key: 'casts',
          value: ParamVocab.unspecified,
        ),
        isTrue,
      );
      expect(params, {'double': true});
      // Contra's figure 8 has no such params; nothing is touched.
      final contra = <String, Object?>{'double': true, 'crosses': 'x'};
      expect(
        applyFigureEightStartChange(
          move: 'figure_8',
          params: contra,
          key: 'double',
          value: false,
        ),
        isFalse,
      );
      expect(contra, {'double': true, 'crosses': 'x'});
    });

    test('the editor shows them only for a double figure eight', () {
      expect(hidesFigureEightStart(move, 'crosses', const {}), isTrue);
      expect(
        hidesFigureEightStart(move, 'casts', const {'double': false}),
        isTrue,
      );
      expect(
        hidesFigureEightStart(move, 'crosses', const {'double': true}),
        isFalse,
      );
      expect(hidesFigureEightStart(move, 'who', const {}), isFalse);
      expect(hidesFigureEightStart('figure_8', 'crosses', const {}), isFalse);
    });
  });

  group('snippet key', () {
    // The key every ECD figure eight stored before v2 had: neither param is
    // in it, so no signature version bump is owed.
    test('one that states neither keeps its v1 key', () {
      expect(
        figureSnippetSignature(
          testFigure(
            move: move,
            params: {
              'who': ['ones', 'twos'],
              'double': true,
            },
          ),
          taxonomy,
        ),
        _v1Key,
      );
    });

    test('a stated one joins the key', () {
      final key = figureSnippetSignature(
        testFigure(
          move: move,
          params: {
            'who': ['ones', 'twos'],
            'double': true,
            'crosses': 'ones',
          },
        ),
        taxonomy,
      );
      expect(key, contains('crosses=ones'));
      expect(key, isNot(contains('casts=')));
    });

    test('one that is not double keys as if it named neither', () {
      // Not a state the editor or the parser makes, but a synced or
      // hand-edited figure could hold it, and it renders as neither.
      final figure = testFigure(
        move: move,
        params: {
          'who': ['ones', 'twos'],
          'double': false,
          'crosses': 'ones',
        },
      );
      final plain = testFigure(
        move: move,
        params: {
          'who': ['ones', 'twos'],
          'double': false,
        },
      );
      expect(
        figureSnippetSignature(figure, taxonomy),
        figureSnippetSignature(plain, taxonomy),
      );
    });
  });
}

/// [figureSnippetSignature] of `{who: [ones, twos], double: true}` at ECD
/// taxonomy v1 (commit 2a246b04), before `crosses` and `casts` existed.
const _v1Key =
    'ecd_figure_eight(destination=unspecified,double=true,fraction=unspecified,'
    'lead=unspecified,where=unspecified,who=ones+twos,whom=unspecified)';
