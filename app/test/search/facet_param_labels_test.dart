import 'dart:ui' show Locale;

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/search/facet_labels.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';

/// Unit coverage for the figure-param LABELLING helpers (issue #741).
///
/// Deliberately separate from `facet_param_choices_test.dart`, which covers
/// which values a param admits. That is a domain question settled by the
/// taxonomy; this is a presentation question settled by the active dialect.
/// Conflating them is what let the search facet render raw canonical tokens
/// (`role1s`, "Any meetTarget") while the dance editor rendered the very same
/// spec as "larks" / "meet target".
///
/// The widget-level proof that these reach the UI lives in
/// `test/widgets/advanced_query_builder_test.dart` and
/// `test/widgets/figure_param_editors_test.dart`; these are the cheap, exact
/// checks of the functions themselves.
void main() {
  late AppLocalizations l10n;

  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  final larksRobins = Dialect.larksRobins;
  final gentsLadies = Dialect(
    name: 'Gents/Ladies',
    roles: const {
      'role1': RoleTerm('gent'),
      'role2': RoleTerm('lady', plural: 'ladies'),
    },
  );

  const dancerSpec = ParamSpec(
    ParamKind.dancerSet,
    defaultValue: ParamVocab.unspecified,
    choices: ['role1s', 'role2s', 'neighbors', ParamVocab.unspecified],
  );

  group('figureParamKeyLabel', () {
    test('splits camelCase so no internal identifier reaches the UI', () {
      expect(figureParamKeyLabel(l10n, 'meetTarget'), 'meet target');
      expect(figureParamKeyLabel(l10n, 'endFacing'), 'end facing');
    });

    test('leaves a single-word key alone', () {
      expect(figureParamKeyLabel(l10n, 'who'), 'who');
      expect(figureParamKeyLabel(l10n, 'who', moveId: 'swing'), 'who');
      expect(
        figureParamKeyLabel(l10n, 'who', moveId: 'facing_star'),
        'backing up',
      );
      expect(
        figureParamKeyLabel(l10n, 'shoulder', moveId: 'facing_star'),
        'shoulder',
      );
    });
  });

  group('the hey family (#3120 F29)', () {
    test('no hey param is labelled by its storage key', () {
      // A key that humanizes to a word run into a number or into another
      // word (`pass1`, `rico3`, `who2`) is a storage name, not a caller's.
      final heys = shippedTaxonomies.anyForm.moves.values.where(
        (m) => m.id.contains('hey'),
      );
      expect(heys, isNotEmpty);
      for (final move in heys) {
        for (final key in move.params.keys) {
          final label = figureParamKeyLabel(l10n, key, moveId: move.id);
          expect(label, isNot(matches(RegExp(r'[a-z]\d'))), reason: move.id);
          expect(label, isNot(matches(RegExp('[a-z][A-Z]'))), reason: move.id);
        }
      }
    });

    test('words the contra hey\'s params as a caller would', () {
      String label(String key) => figureParamKeyLabel(l10n, key, moveId: 'hey');
      // The order of the passes, not where they happen: the first pass is in
      // the center only when a pair such as the robins or the ones makes it
      // (#3199).
      expect(label('pass1'), 'first pass');
      expect(label('pass2'), 'second pass');
      expect(label('meetTarget'), 'until meeting');
      // Danced whole, a half or full hey ends facing its target (v42). A
      // search row with no length picked is about heys of any length.
      String target(Map<String, Object?> params) => figureParamKeyLabel(
        l10n,
        'meetTarget',
        moveId: 'hey',
        params: params,
      );
      expect(target({}), 'until meeting');
      expect(target({'length': 'half'}), 'ends facing');
      expect(target({'length': 'full'}), 'ends facing');
      expect(target({'length': 'lessThanHalf'}), 'until meeting');
      expect(target({'length': 'betweenHalfAndFull'}), 'until meeting');
      expect(label('shoulder'), 'shoulder to start');
      // A key with nothing to add keeps its own word.
      expect(label('length'), 'length');
      expect(label('where'), 'where');
    });

    test('words who starts and who is passed in the other heys', () {
      expect(
        figureParamKeyLabel(l10n, 'who', moveId: 'circular_hey'),
        'first pass',
      );
      expect(
        figureParamKeyLabel(l10n, 'who2', moveId: 'circular_hey'),
        'second pass',
      );
      expect(figureParamKeyLabel(l10n, 'who', moveId: 'dolphin_hey'), 'starts');
      expect(
        figureParamKeyLabel(l10n, 'whom', moveId: 'dolphin_hey'),
        'dolphin',
      );
      expect(
        figureParamKeyLabel(l10n, 'whom', moveId: 'hey_for_three'),
        'passed first',
      );
      // Only the heys: another move's `who` keeps its word.
      expect(figureParamKeyLabel(l10n, 'who', moveId: 'swing'), 'who');
    });

    test('is localized', () async {
      final de = await AppLocalizations.delegate.load(const Locale('de'));
      expect(
        figureParamKeyLabel(de, 'pass1', moveId: 'hey'),
        isNot(figureParamKeyLabel(l10n, 'pass1', moveId: 'hey')),
      );
    });
  });

  group('the contra hey\'s ricochet switches (#3199)', () {
    const flags = ['rico1', 'rico2', 'rico3', 'rico4'];
    final renderer = FigureRenderer(contraTaxonomy);

    List<String> labels(
      Map<String, Object?>? params, {
      required Dialect? dialect,
    }) => [
      for (final flag in flags)
        figureParamKeyLabel(
          l10n,
          flag,
          moveId: 'hey',
          params: params,
          dialect: dialect,
        ),
    ];

    List<String> named(String starting, String other) => [
      '$starting ricochet, 1st time',
      '$other ricochet, 1st time',
      '$starting ricochet, 2nd time',
      '$other ricochet, 2nd time',
    ];

    const fallback = [
      'first pair ricochets, 1st time',
      'second pair ricochets, 1st time',
      'first pair ricochets, 2nd time',
      'second pair ricochets, 2nd time',
    ];

    test('name the pair that passes first, then the other pair', () {
      expect(
        labels({'pass1': 'role2s'}, dialect: larksRobins),
        named('robins', 'larks'),
      );
      expect(
        labels({'pass1': 'role1s'}, dialect: larksRobins),
        named('larks', 'robins'),
      );
      expect(
        labels({'pass1': 'ones'}, dialect: larksRobins),
        named('ones', 'twos'),
      );
    });

    test('name the pair in the second pass when the first is no pair', () {
      expect(
        labels({'pass1': 'partners', 'pass2': 'role1s'}, dialect: larksRobins),
        named('larks', 'robins'),
      );
    });

    test('name the first passers and the others when neither is a pair', () {
      expect(
        labels({
          'pass1': 'neighbors',
          'pass2': ParamVocab.unspecified,
        }, dialect: larksRobins),
        named('neighbors', 'others'),
      );
    });

    test('follow the active dialect', () {
      expect(
        labels({'pass1': 'role2s'}, dialect: gentsLadies),
        named('ladies', 'gents'),
      );
    });

    test('name the pairs by order with no figure to name them', () {
      expect(labels(null, dialect: larksRobins), fallback);
      expect(labels({}, dialect: larksRobins), fallback);
      expect(labels({'pass1': 'role2s'}, dialect: null), fallback);
      // Who ricochets turns on a second pass that was not given.
      expect(labels({'pass1': 'partners'}, dialect: larksRobins), fallback);
    });

    test('name the dancers the figure\'s line names', () {
      final spec = contraTaxonomy.moves['hey']!.params;
      final firsts = spec['pass1']!.choices ?? ParamVocab.dancerSets;
      final seconds = spec['pass2']!.choices!;
      expect(firsts, containsAll(['role1s', 'ones', 'partners']));
      expect(seconds, containsAll(['role1s', ParamVocab.unspecified]));
      final renamed = Dialect(
        name: 'Renamed',
        roles: {'role1': RoleTerm('lead'), 'role2': RoleTerm('follow')},
        dancers: {'neighbors': 'corners', 'ones': 'actives'},
      );
      for (final dialect in [
        larksRobins,
        gentsLadies,
        renamed,
        Dialect.canonical,
      ]) {
        for (final pass1 in firsts) {
          for (final pass2 in seconds) {
            final params = {'pass1': pass1, 'pass2': pass2, 'length': 'full'};
            final shown = labels(params, dialect: dialect);
            for (final (i, flag) in flags.indexed) {
              final line = renderer.render(
                testFigure(move: 'hey', params: {...params, flag: true}),
                dialect,
              );
              final time = i < 2 ? 'first' : 'second';
              final dancers = RegExp(
                ' - ([^-]+) ricochet $time time\$',
              ).firstMatch(line)?[1];
              expect(dancers, isNotNull, reason: line);
              expect(
                shown[i],
                '$dancers ricochet, ${i < 2 ? '1st' : '2nd'} time',
                reason: line,
              );
            }
          }
        }
      }
    });

    test(
      'read first pass, second pass and the dancers in every locale',
      () async {
        // Each locale's own words, pinned so a label cannot go back to saying
        // where a pass happens.
        const passes = {
          'en': ('first pass', 'second pass'),
          'da': ('første passage', 'anden passage'),
          'de': ('erstes Passieren', 'zweites Passieren'),
          'fr': ('premier croisement', 'second croisement'),
          'ja': ('1回目のすれ違い', '2回目のすれ違い'),
          'nl': ('eerste passage', 'tweede passage'),
        };
        expect({
          for (final l in AppLocalizations.supportedLocales) l.toLanguageTag(),
        }, passes.keys.toSet());
        for (final MapEntry(key: tag, value: (first, second))
            in passes.entries) {
          final words = await AppLocalizations.delegate.load(Locale(tag));
          String label(String key, String move) =>
              figureParamKeyLabel(words, key, moveId: move);
          expect(label('pass1', 'hey'), first);
          expect(label('pass2', 'hey'), second);
          expect(label('who', 'circular_hey'), first);
          expect(label('who2', 'circular_hey'), second);
          final shown = [
            for (final flag in flags)
              figureParamKeyLabel(
                words,
                flag,
                moveId: 'hey',
                params: const {'pass1': 'role2s'},
                dialect: larksRobins,
              ),
          ];
          expect(shown.toSet(), hasLength(4), reason: tag);
          for (final (i, label) in shown.indexed) {
            expect(label, contains(i.isEven ? 'robins' : 'larks'), reason: tag);
          }
        }
      },
    );
  });

  group('an English set\'s both-sides switch (#2850)', () {
    String label(Map<String, Object?>? params) => figureParamKeyLabel(
      l10n,
      ecdSetBothSidesParam,
      moveId: 'ecd_set',
      params: params,
    );

    test('names the side after the one the set starts on', () {
      expect(label({'direction': 'left'}), 'and right');
      expect(label({'direction': 'right'}), 'and left');
    });

    test('says both sides with no side chosen, or no figure given', () {
      expect(label({'direction': ParamVocab.unspecified}), 'both sides');
      expect(label({}), 'both sides');
      expect(label(null), 'both sides');
    });

    test('is only the set\'s', () {
      expect(
        figureParamKeyLabel(
          l10n,
          ecdSetBothSidesParam,
          moveId: 'ecd_turn_single',
          params: const {'direction': 'left'},
        ),
        'both sides',
      );
    });
  });

  group('figureParamChoiceLabel', () {
    test('renders role tokens in the active dialect', () {
      expect(
        figureParamChoiceLabel(l10n, dancerSpec, larksRobins, 'role1s'),
        'larks',
      );
      expect(
        figureParamChoiceLabel(l10n, dancerSpec, gentsLadies, 'role1s'),
        'gents',
      );
      expect(
        figureParamChoiceLabel(l10n, dancerSpec, gentsLadies, 'role2s'),
        'ladies',
      );
    });

    test('renders the canonical token under the canonical dialect', () {
      expect(
        figureParamChoiceLabel(l10n, dancerSpec, Dialect.canonical, 'role1s'),
        'role1s',
      );
    });

    test('humanizes non-role dancer tokens', () {
      expect(
        figureParamChoiceLabel(l10n, dancerSpec, larksRobins, 'prevNeighbors'),
        'prev neighbors',
      );
    });

    test('words a turn single\'s side relative to the partner (#2829)', () {
      // ECD taxonomy v2: the figure editor offers these beside right, left
      // and cloverleaf, from the spec's own choices.
      final spec = shippedTaxonomies
          .forForm(DanceForm.ecd)
          .moves['ecd_turn_single']!
          .params['shoulder']!;
      expect(
        figureParamSelectableChoices(spec.choices!),
        containsAll([ecdTowardPartner, ecdAwayFromPartner]),
      );
      expect(
        figureParamChoiceLabel(l10n, spec, larksRobins, ecdTowardPartner),
        'toward partner',
      );
      expect(
        figureParamChoiceLabel(l10n, spec, larksRobins, ecdAwayFromPartner),
        'away from partner',
      );
    });

    test('offers a mirror on ECD siding, back to back, hand and arm turns, '
        'worded as contra\'s', () {
      // ECD taxonomy v2 (after #2829): the figure editor offers the mirror
      // from the spec's own choices, with the label contra's allemande and
      // do-si-do give it.
      final ecd = shippedTaxonomies.forForm(DanceForm.ecd);
      final contra = shippedTaxonomies.forForm(DanceForm.contra);
      for (final (move, side, twin) in [
        ('ecd_siding', 'shoulder', 'do_si_do'),
        ('ecd_back_to_back', 'shoulder', 'do_si_do'),
        ('ecd_hand_turn', 'hand', 'allemande'),
        ('ecd_arm_turn', 'hand', 'allemande'),
      ]) {
        final spec = ecd.moves[move]!.params[side]!;
        expect(
          figureParamSelectableChoices(spec.choices!),
          contains(mirrorSide),
          reason: move,
        );
        final contraSpec = contra.moves[twin]!.params[side]!;
        expect(
          figureParamChoiceLabel(l10n, spec, larksRobins, mirrorSide),
          figureParamChoiceLabel(l10n, contraSpec, larksRobins, mirrorSide),
          reason: move,
        );
      }
    });

    test('names the next neighbors as the second neighbors', () {
      // The stored token stays `nextNeighbors`; the picker words it as the
      // display does, after `neighbors` and before the third and fourth.
      expect(
        figureParamChoiceLabel(l10n, dancerSpec, larksRobins, 'nextNeighbors'),
        'second neighbors',
      );
    });

    // Issue #832: the people picker showed `twos role2`. The identities are
    // COMPOUND tokens, so the renderer's whole-token role check never matched
    // them and they fell through to camelCase humanization. This is the exact
    // path the picker labels its options with.
    test('renders single-dancer identities in the active dialect', () {
      const expected = {
        'onesRole1': ['first lark', 'first gent', 'first role1'],
        'onesRole2': ['first robin', 'first lady', 'first role2'],
        'twosRole1': ['second lark', 'second gent', 'second role1'],
        'twosRole2': ['second robin', 'second lady', 'second role2'],
        'threesRole1': ['third lark', 'third gent', 'third role1'],
        'threesRole2': ['third robin', 'third lady', 'third role2'],
        'foursRole1': ['fourth lark', 'fourth gent', 'fourth role1'],
        'foursRole2': ['fourth robin', 'fourth lady', 'fourth role2'],
      };
      // The full domain, under every dialect shape: pinning only the reported
      // `twosRole2` would pass while the general bug survived.
      for (final token in ParamVocab.singleDancers) {
        final want = expected[token]!;
        for (final (i, dialect) in [
          larksRobins,
          gentsLadies,
          Dialect.canonical,
        ].indexed) {
          expect(
            figureParamChoiceLabel(l10n, dancerSpec, dialect, token),
            want[i],
            reason: '$token under ${dialect.name}',
          );
        }
      }
    });

    test('a dialect substitution rewords a single-dancer identity', () {
      // The reporter asked for "robin two"; the ordinal-first construction is
      // the DEFAULT, and the dialect owns the wording (issue #832).
      final reworded = Dialect(
        name: 'Reworded',
        roles: larksRobins.roles,
        dancers: const {'twosRole2': 'robin two'},
      );
      expect(
        figureParamChoiceLabel(l10n, dancerSpec, reworded, 'twosRole2'),
        'robin two',
      );
      expect(
        figureParamChoiceLabel(l10n, dancerSpec, reworded, 'twosRole1'),
        'second lark',
      );
    });

    test('humanizes structural vocabulary and ignores the dialect', () {
      const directionSpec = ParamSpec(ParamKind.direction, defaultValue: 'in');
      for (final dialect in [larksRobins, gentsLadies, Dialect.canonical]) {
        expect(
          figureParamChoiceLabel(l10n, directionSpec, dialect, 'rightDiagonal'),
          'right diagonal',
        );
      }
    });

    test('a structural value that names a role reads in the dialect', () {
      // The hall ender (#3191) and a square's destination.
      final ender = contraTaxonomy.resolve('down_the_hall')!.params['ender']!;
      final place = squareTaxonomy
          .resolve('sq_promenade')!
          .params['destination']!;
      for (final (dialect, role1, term) in [
        (larksRobins, 'lark', 'robin'),
        (gentsLadies, 'gent', 'lady'),
      ]) {
        expect(
          figureParamChoiceLabel(l10n, ender, dialect, 'rightHandHigh'),
          '$role1 right hand high',
        );
        expect(
          figureParamChoiceLabel(l10n, ender, dialect, 'rightHandHighRole2'),
          '$term right hand high',
        );
        expect(
          figureParamChoiceLabel(l10n, place, dialect, 'role2Place'),
          "$term's place",
        );
      }
    });

    test('labels the sentinel as the unstated state, never as its token', () {
      // Only reachable when labelling a param's CURRENT state — the sentinel is
      // filtered out of every pickable list. Shown as prose because the raw
      // token means nothing to a caller.
      final label = figureParamChoiceLabel(
        l10n,
        dancerSpec,
        larksRobins,
        ParamVocab.unspecified,
      );
      expect(label, l10n.danceEditorParamNotStated);
      expect(label, isNot(ParamVocab.unspecified));
    });

    test('a spec that does NOT admit the sentinel shows the word verbatim', () {
      // A free-`text` param whose value happens to be the word "unspecified" is
      // real user content, not the sentinel, and must not be relabelled.
      const textSpec = ParamSpec(ParamKind.text, defaultValue: '');
      expect(
        figureParamChoiceLabel(
          l10n,
          textSpec,
          larksRobins,
          ParamVocab.unspecified,
        ),
        ParamVocab.unspecified,
      );
    });
  });

  group('figureParamSelectableChoices', () {
    test('drops the sentinel and keeps order', () {
      expect(figureParamSelectableChoices(dancerSpec.choices!), [
        'role1s',
        'role2s',
        'neighbors',
      ]);
    });

    test('leaves a domain without the sentinel untouched', () {
      // Compared against `ParamVocab.sides` itself, not a literal
      // `['right', 'left']`. The property under test is PASS-THROUGH — a domain
      // carrying no sentinel comes back unchanged — and only this form states
      // it. A literal would pin today's contents of shared vocabulary this test
      // does not own, so adding a third side would fail here for a reason that
      // has nothing to do with the filter.
      //
      // Not in tension with the domain-CONTENT assertions elsewhere in the
      // suite, which spell their vocabularies out on purpose: those exist to
      // notice when a param's declared domain changes. Assert the property you
      // actually mean.
      expect(figureParamSelectableChoices(ParamVocab.sides), ParamVocab.sides);
    });

    test('can empty a domain that is nothing but the sentinel', () {
      // The facet renders no dropdown at all in this case: "Any <param>" alone
      // cannot constrain anything.
      expect(
        figureParamSelectableChoices(const [ParamVocab.unspecified]),
        isEmpty,
      );
    });

    test('does NOT narrow the domain the other consumers see', () {
      // The boundary of the #741 fix. `figureParamChoices` and
      // `ParamSpec.validate` are two of the three consumers of one domain
      // contract (#726 / #746); only the presentation edge filters. If this
      // ever inverts, the editor loses its ability to represent "not stated"
      // and starts fabricating values over it.
      expect(figureParamChoices(dancerSpec), contains(ParamVocab.unspecified));
      expect(dancerSpec.validate(ParamVocab.unspecified), isTrue);
      expect(paramAdmitsUnspecified(dancerSpec), isTrue);
    });

    test('paramAdmitsUnspecified is false without an explicit opt-in', () {
      const noChoices = ParamSpec(
        ParamKind.dancerSet,
        defaultValue: 'partners',
      );
      expect(paramAdmitsUnspecified(noChoices), isFalse);
      const narrowed = ParamSpec(
        ParamKind.dancerSet,
        defaultValue: 'partners',
        choices: ['partners', 'neighbors'],
      );
      expect(paramAdmitsUnspecified(narrowed), isFalse);
    });
  });
}
