import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// User compound figures' core semantics (#709).
void main() {
  final taxonomy = contraTaxonomy;
  const u = ParamVocab.unspecified;

  Figure pullBy({String hand = 'right'}) => testFigure(
    move: 'pull_by',
    params: {'who': 'neighbors', 'hand': hand, 'beats': 2},
  );

  /// The maintainer's worked example: grand right and left, four pull-bys
  /// alternating hands, taking a `who` and a starting `hand`.
  CompoundDefinition grandRightAndLeft() => CompoundDefinition(
    params: const [
      CompoundParam(key: 'who', kind: ParamKind.dancerSet),
      CompoundParam(key: 'hand', kind: ParamKind.handedness),
    ],
    figures: [pullBy(), pullBy(), pullBy(), pullBy()],
    bindings: [
      for (var i = 0; i < 4; i++) ...[
        CompoundSlotBinding(figureIndex: i, slotKey: 'who', paramKey: 'who'),
        CompoundSlotBinding(
          figureIndex: i,
          slotKey: 'hand',
          paramKey: 'hand',
          source: i.isEven
              ? CompoundBindingSource.declared
              : CompoundBindingSource.opposite,
        ),
      ],
    ],
  );

  List<ValidationIssue> errors(CompoundDefinition d) => [
    for (final issue in validateCompound(d, taxonomy))
      if (issue.severity == ValidationSeverity.error) issue,
  ];

  group('expansion', () {
    test('grand right and left writes the raw opposite on alternate parts', () {
      final expanded = expandCompound(grandRightAndLeft(), {
        'who': 'neighbors',
        'hand': 'right',
      }, taxonomy)!;
      expect([for (final f in expanded) f.move], List.filled(4, 'pull_by'));
      expect(
        [for (final f in expanded) f.params['hand']],
        ['right', 'left', 'right', 'left'],
      );
      expect([
        for (final f in expanded) f.params['who'],
      ], List.filled(4, 'neighbors'));
      expect(CompoundDefinition.beatsOf(expanded, taxonomy), 8);
    });

    test('a bound balance carries the editor\'s 4 beats', () {
      final definition = CompoundDefinition(
        params: const [CompoundParam(key: 'bal', kind: ParamKind.flag)],
        figures: [pullBy()],
        bindings: const [
          CompoundSlotBinding(
            figureIndex: 0,
            slotKey: 'balance',
            paramKey: 'bal',
          ),
        ],
      );
      final on = expandCompound(definition, {'bal': true}, taxonomy)!;
      expect(on.single.params['balance'], isTrue);
      expect(on.single.params['beats'], 6);
      final off = expandCompound(definition, {'bal': false}, taxonomy)!;
      expect(off.single.params['beats'], 2);
    });

    test('a bound other fraction expands with no invented amount (#2120)', () {
      final definition = CompoundDefinition(
        params: const [CompoundParam(key: 'frac', kind: ParamKind.fraction)],
        figures: [Figure(move: 'figure_8')],
        bindings: const [
          CompoundSlotBinding(
            figureIndex: 0,
            slotKey: 'fraction',
            paramKey: 'frac',
          ),
        ],
      );
      final other = expandCompound(definition, {'frac': 'other'}, taxonomy)!;
      expect(other.single.params['fraction'], 'other');
      expect(other.single.params.containsKey('amount'), isFalse);
      expect(other.single.params['beats'], 8);
      final full = expandCompound(definition, {'frac': 'full'}, taxonomy)!;
      expect(full.single.params['beats'], 16);
    });

    test('a bound chain role carries its role-implied hand', () {
      final definition = CompoundDefinition(
        params: const [CompoundParam(key: 'who', kind: ParamKind.dancerSet)],
        figures: [
          Figure(move: 'chain', params: {'who': 'role2s', 'hand': 'right'}),
        ],
        bindings: const [
          CompoundSlotBinding(figureIndex: 0, slotKey: 'who', paramKey: 'who'),
        ],
      );
      final expanded = expandCompound(definition, {'who': 'role1s'}, taxonomy)!;
      expect(expanded.single.params['hand'], 'left');
    });

    test('slots are set in the order the move declares them, whatever order '
        'the bindings were saved in', () {
      // chain's `who` re-seeds `hand`: set after it, a bound hand wins.
      const who = CompoundSlotBinding(
        figureIndex: 0,
        slotKey: 'who',
        paramKey: 'who',
      );
      const hand = CompoundSlotBinding(
        figureIndex: 0,
        slotKey: 'hand',
        paramKey: 'hand',
      );
      for (final bindings in [
        [who, hand],
        [hand, who],
      ]) {
        final definition = CompoundDefinition(
          params: const [
            CompoundParam(key: 'who', kind: ParamKind.dancerSet),
            CompoundParam(key: 'hand', kind: ParamKind.handedness),
          ],
          figures: [
            Figure(move: 'chain', params: {'who': 'role2s', 'hand': 'right'}),
          ],
          bindings: bindings,
        );
        final expanded = expandCompound(definition, {
          'who': 'role1s',
          'hand': 'right',
        }, taxonomy)!;
        expect(
          expanded.single.params,
          containsPair('hand', 'right'),
          reason: '${bindings.map((b) => b.slotKey)}',
        );
        expect(expanded.single.params, containsPair('who', 'role1s'));
      }
    });

    test('a template that states its beats keeps them when a bound value '
        'moves the canonical default; one that does not snaps to it', () {
      CompoundDefinition swing({required bool statedBeats}) =>
          CompoundDefinition(
            params: const [CompoundParam(key: 'pre', kind: ParamKind.choice)],
            figures: [
              testFigure(
                move: 'swing',
                params: {'who': 'partners', if (statedBeats) 'beats': 8},
              ),
            ],
            bindings: const [
              CompoundSlotBinding(
                figureIndex: 0,
                slotKey: 'prefix',
                paramKey: 'pre',
              ),
            ],
          );
      final stated = expandCompound(swing(statedBeats: true), {
        'pre': 'balance',
      }, taxonomy)!;
      expect(stated.single.params['beats'], 8);
      final unstated = expandCompound(swing(statedBeats: false), {
        'pre': 'balance',
      }, taxonomy)!;
      expect(unstated.single.params['beats'], 16);
    });

    test('an inverse pair reroutes on a bound value', () {
      final definition = CompoundDefinition(
        params: const [CompoundParam(key: 's', kind: ParamKind.shoulder)],
        figures: [
          Figure(move: 'do_si_do', params: {'who': 'partners'}),
        ],
        bindings: const [
          CompoundSlotBinding(
            figureIndex: 0,
            slotKey: 'shoulder',
            paramKey: 's',
          ),
        ],
      );
      expect(
        expandCompound(definition, {'s': 'left'}, taxonomy)!.single.move,
        'see_saw',
      );
    });

    test('a template keeps its note and progression; a bound figure loses '
        'its fixed-text overrides, and a bound who its assumed subject', () {
      final withOverrides = testFigure(
        move: 'pull_by',
        params: {'who': 'neighbors', 'hand': 'right', 'beats': 2},
        note: 'look up',
        progression: true,
        walkthroughOverride: 'Pull by your neighbor, right hand.',
        assumedSubject: true,
      ).copyWith(wordingOverride: 'neighbors pull by right');
      final definition = CompoundDefinition(
        params: const [
          CompoundParam(key: 'who', kind: ParamKind.dancerSet),
          CompoundParam(key: 'hand', kind: ParamKind.handedness),
        ],
        figures: [
          withOverrides,
          testFigure(
            move: 'pull_by',
            params: {'who': 'neighbors', 'hand': 'right', 'beats': 2},
            assumedSubject: true,
          ),
          withOverrides,
        ],
        bindings: const [
          CompoundSlotBinding(figureIndex: 0, slotKey: 'who', paramKey: 'who'),
          CompoundSlotBinding(
            figureIndex: 1,
            slotKey: 'hand',
            paramKey: 'hand',
          ),
        ],
      );
      final expanded = expandCompound(definition, {
        'who': 'partners',
        'hand': 'left',
      }, taxonomy)!;
      final [bound, handBound, unbound] = expanded;
      expect(bound.note, 'look up');
      expect(bound.progression, isTrue);
      // Fixed text cannot follow the argument, so it would misstate it.
      expect(bound.wordingOverride, isNull);
      expect(bound.walkthroughOverride, isNull);
      expect(bound.assumedSubject, isFalse, reason: 'who was bound');
      expect(handBound.assumedSubject, isTrue, reason: 'who was not');
      // Unbound, it expands exactly as authored, overrides and all.
      expect(unbound.wordingOverride, 'neighbors pull by right');
      expect(unbound.walkthroughOverride, 'Pull by your neighbor, right hand.');
    });

    test('declines rather than fabricate', () {
      final d = grandRightAndLeft();
      expect(expandCompound(d, {'who': 'neighbors'}, taxonomy), isNull);
      expect(
        expandCompound(d, {'who': 'neighbors', 'hand': 'sideways'}, taxonomy),
        isNull,
      );
      expect(
        expandCompound(d, {'who': 'nobody', 'hand': 'right'}, taxonomy),
        isNull,
      );
    });
  });

  group('allowed values', () {
    test('an unbound parameter takes its kind\'s vocabulary; free text is '
        'null; an undeclared key is empty', () {
      final definition = CompoundDefinition(
        params: const [
          CompoundParam(key: 'hand', kind: ParamKind.handedness),
          CompoundParam(key: 'slide', kind: ParamKind.choice),
          CompoundParam(key: 'words', kind: ParamKind.text),
        ],
        figures: [pullBy()],
        bindings: const [],
      );
      expect(allowedValues(definition, 'hand', taxonomy), {
        ...ParamVocab.sides,
        u,
      });
      expect(allowedValues(definition, 'slide', taxonomy), isEmpty);
      expect(allowedValues(definition, 'words', taxonomy), isNull);
      expect(allowedValues(definition, 'nope', taxonomy), isEmpty);
    });

    group('a group of dancers follows the combination\'s form (#2294)', () {
      final ecd = shippedTaxonomies.forForm(DanceForm.ecd);

      CompoundDefinition unbound(String form, ParamKind kind) =>
          CompoundDefinition(
            params: [CompoundParam(key: 'who', kind: kind)],
            figures: [pullBy()],
            bindings: const [],
            form: form,
          );

      test('an English parameter that fills no slot takes English\'s groups', () {
        final allowed = allowedValues(
          unbound('ecd', ParamKind.dancerSet),
          'who',
          taxonomy,
        );
        expect(allowed, {...ecdSelectors, u});
        // Groups only English has are offered, and ones only contra has are not.
        expect(allowed, containsAll(['ends', 'top', 'couples']));
        expect(allowed, isNot(contains('thirdCorners')));
        expect(allowed, isNot(contains('opposites')));
      });

      test('a pair of dancers does too', () {
        expect(
          allowedValues(unbound('ecd', ParamKind.dancerPair), 'who', taxonomy),
          {...ecdSelectors, u},
        );
      });

      test('contra, and a form this build does not know, keep contra\'s', () {
        for (final form in ['contra', 'future', 'square']) {
          final allowed = allowedValues(
            unbound(form, ParamKind.dancerSet),
            'who',
            taxonomy,
          );
          expect(allowed, {...ParamVocab.dancerSets, u}, reason: form);
          expect(allowed, isNot(contains('ends')), reason: form);
        }
      });

      test('a parameter filling an English slot takes that slot\'s groups', () {
        final definition = CompoundDefinition(
          params: const [CompoundParam(key: 'who', kind: ParamKind.dancerSet)],
          figures: [Figure(move: 'ecd_honor')],
          bindings: const [
            CompoundSlotBinding(
              figureIndex: 0,
              slotKey: 'whom',
              paramKey: 'who',
            ),
          ],
          form: 'ecd',
        );
        expect(allowedValues(definition, 'who', ecd), {...ecdSelectors});
      });

      // The universe is English's groups, so the groups of English's own that
      // have an opposite (the four pairs, `ParamOpposites`) are allowed, and
      // the ones that have none are not: only the former can be used through
      // an opposite.
      test(
        'through an opposite, English\'s groups that have one are allowed',
        () {
          final definition = CompoundDefinition(
            params: const [
              CompoundParam(key: 'who', kind: ParamKind.dancerSet),
            ],
            figures: [
              Figure(move: 'ecd_honor'),
              Figure(move: 'ecd_honor'),
            ],
            bindings: const [
              CompoundSlotBinding(
                figureIndex: 0,
                slotKey: 'whom',
                paramKey: 'who',
              ),
              CompoundSlotBinding(
                figureIndex: 1,
                slotKey: 'whom',
                paramKey: 'who',
                source: CompoundBindingSource.opposite,
              ),
            ],
            form: 'ecd',
          );
          final allowed = allowedValues(definition, 'who', ecd)!;
          expect(allowed, containsAll(['role1s', 'role2s', 'partners', u]));
          expect(
            allowed,
            containsAll([
              'top',
              'bottom',
              'ends',
              'middles',
              'leftFile',
              'rightFile',
              'firstDiagonals',
              'secondDiagonals',
            ]),
          );
          expect(allowed, isNot(contains('couples')));
          expect(allowed.every(ecdSelectors.contains), isTrue);
          expect(allowed, isNot(contains('thirdCorners')));
          expect(allowed, isNot(contains('opposites')));
        },
      );
    });

    test('are the overlap of every slot a parameter fills', () {
      final definition = CompoundDefinition(
        params: const [CompoundParam(key: 'who', kind: ParamKind.dancerSet)],
        figures: [
          pullBy(),
          Figure(move: 'chain'),
        ],
        bindings: const [
          CompoundSlotBinding(figureIndex: 0, slotKey: 'who', paramKey: 'who'),
          CompoundSlotBinding(figureIndex: 1, slotKey: 'who', paramKey: 'who'),
        ],
      );
      // Chain takes a role, or (v40) a role among the previous or next
      // neighbours; pull by takes those and more.
      expect(allowedValues(definition, 'who', taxonomy), {
        'role1s',
        'role2s',
        'prevRole1s',
        'prevRole2s',
        'nextRole1s',
        'nextRole2s',
      });
    });

    test('a declared-only parameter keeps every value its slots take', () {
      expect(allowedValues(grandRightAndLeft(), 'who', taxonomy), {
        ...ParamVocab.dancerSets,
        u,
      });
    });

    test('using a partial opposite keeps only values that have one', () {
      final definition = CompoundDefinition(
        params: const [CompoundParam(key: 'who', kind: ParamKind.dancerSet)],
        figures: [pullBy(), pullBy()],
        bindings: const [
          CompoundSlotBinding(figureIndex: 0, slotKey: 'who', paramKey: 'who'),
          CompoundSlotBinding(
            figureIndex: 1,
            slotKey: 'who',
            paramKey: 'who',
            source: CompoundBindingSource.opposite,
          ),
        ],
      );
      expect(allowedValues(definition, 'who', taxonomy), {
        'role1s',
        'role2s',
        'ones',
        'twos',
        'firstCorners',
        'secondCorners',
        'partners',
        'neighbors',
        'prevNeighbors',
        'nextNeighbors',
        'thirdNeighbors',
        'fourthNeighbors',
        'fifthNeighbors',
        'oppositeNeighbors',
        u,
      });
      expect(
        expandCompound(definition, {'who': 'everyone'}, taxonomy),
        isNull,
        reason: 'everyone has no other pair',
      );
      expect(
        expandCompound(definition, {
          'who': 'partners',
        }, taxonomy)!.map((f) => f.params['who']),
        ['partners', 'neighbors'],
      );
      expect(
        expandCompound(definition, {
          'who': 'thirdNeighbors',
        }, taxonomy)!.map((f) => f.params['who']),
        ['thirdNeighbors', 'partners'],
      );
      expect(
        expandCompound(definition, {
          'who': 'ones',
        }, taxonomy)!.map((f) => f.params['who']),
        ['ones', 'twos'],
      );
    });
  });

  group('validation', () {
    test('the worked example is valid with no warnings', () {
      expect(validateCompound(grandRightAndLeft(), taxonomy), isEmpty);
    });

    test('an unused declared parameter warns; an unused opposite does not', () {
      final definition = CompoundDefinition(
        params: const [
          CompoundParam(key: 'who', kind: ParamKind.dancerSet),
          CompoundParam(key: 'hand', kind: ParamKind.handedness),
        ],
        figures: [pullBy()],
        bindings: const [
          CompoundSlotBinding(
            figureIndex: 0,
            slotKey: 'hand',
            paramKey: 'hand',
          ),
        ],
      );
      final issues = validateCompound(definition, taxonomy);
      expect(issues.map((i) => (i.severity, i.code)), [
        (ValidationSeverity.warning, CompoundIssueCodes.unusedParam),
      ]);
      expect(issues.single.data['param'], 'who');
    });

    test("a figure can't have a mark of a step in a dance (ADR-014 §5)", () {
      CompoundDefinition holding(Figure figure) => CompoundDefinition(
        params: const [],
        figures: [figure],
        bindings: const [],
      );
      expect(errors(holding(pullBy())), isEmpty);
      for (final marked in [
        pullBy().withStepMarks(uncounted: true),
        pullBy().withStepMarks(uncounted: false, phraseLabel: 'A3'),
      ]) {
        expect(errors(holding(marked)).map((i) => i.code), [
          CompoundIssueCodes.badTemplate,
        ]);
      }
    });

    test('a slot of another kind is a type mismatch', () {
      final definition = CompoundDefinition(
        params: const [CompoundParam(key: 'hand', kind: ParamKind.handedness)],
        figures: [pullBy()],
        bindings: const [
          CompoundSlotBinding(figureIndex: 0, slotKey: 'who', paramKey: 'hand'),
        ],
      );
      expect(errors(definition).map((i) => i.code), [
        CompoundIssueCodes.typeMismatch,
      ]);
    });

    test('a choice-kind left/right has no opposite', () {
      final definition = CompoundDefinition(
        params: const [CompoundParam(key: 'd', kind: ParamKind.choice)],
        figures: [Figure(move: 'circle')],
        bindings: const [
          CompoundSlotBinding(
            figureIndex: 0,
            slotKey: 'direction',
            paramKey: 'd',
            source: CompoundBindingSource.opposite,
          ),
        ],
      );
      expect(
        errors(definition).map((i) => i.code),
        contains(CompoundIssueCodes.noOpposite),
      );
    });

    test('no value fitting every slot is an error', () {
      final definition = CompoundDefinition(
        params: const [CompoundParam(key: 'who', kind: ParamKind.dancerSet)],
        figures: [
          Figure(move: 'chain'),
          Figure(move: 'figure_8'),
        ],
        bindings: const [
          CompoundSlotBinding(figureIndex: 0, slotKey: 'who', paramKey: 'who'),
          CompoundSlotBinding(figureIndex: 1, slotKey: 'lead', paramKey: 'who'),
        ],
      );
      expect(errors(definition).map((i) => i.code), [
        CompoundIssueCodes.emptyDomain,
      ]);
    });

    test('custom, container and nested-compound templates are refused', () {
      for (final figure in [
        testFigure(move: customMove, params: {'text': 'x', 'beats': 8}),
        Figure.meanwhile(
          figures: [
            Figure(move: 'allemande'),
            Figure(move: 'orbit'),
          ],
          beats: 8,
        ),
        Figure.modifier(
          figures: [
            Figure(move: 'balance'),
            Figure(move: 'swing'),
          ],
          beats: 16,
        ),
        // invalid-fixture: an id the taxonomy lacks stands in for a compound nested in a compound
        Figure(move: 'some_user_compound'),
      ]) {
        final definition = CompoundDefinition(
          params: const [],
          figures: [figure],
          bindings: const [],
        );
        expect(
          errors(definition).map((i) => i.code),
          contains(CompoundIssueCodes.badTemplate),
          reason: figure.move,
        );
      }
    });

    test('a slot an alias pins is refused unless the alias has an inverse '
        'pair to reroute to', () {
      CompoundDefinition bound(String move, String slot, ParamKind kind) =>
          CompoundDefinition(
            params: [CompoundParam(key: 'p', kind: kind)],
            figures: [testFigure(move: move)],
            bindings: [
              CompoundSlotBinding(figureIndex: 0, slotKey: slot, paramKey: 'p'),
            ],
          );
      expect(
        errors(
          bound('meltdown_swing', 'prefix', ParamKind.choice),
        ).map((i) => i.code),
        contains(CompoundIssueCodes.pinnedSlot),
      );
      expect(
        errors(
          bound('see_saw', 'shoulder', ParamKind.shoulder),
        ).map((i) => i.code),
        isNot(contains(CompoundIssueCodes.pinnedSlot)),
      );
    });

    test('bound beats, a double binding and a dangling one are errors', () {
      final definition = CompoundDefinition(
        params: const [
          CompoundParam(key: 'b', kind: ParamKind.beats),
          CompoundParam(key: 'who', kind: ParamKind.dancerSet),
        ],
        figures: [pullBy()],
        bindings: const [
          CompoundSlotBinding(figureIndex: 0, slotKey: 'beats', paramKey: 'b'),
          CompoundSlotBinding(figureIndex: 0, slotKey: 'who', paramKey: 'who'),
          CompoundSlotBinding(figureIndex: 0, slotKey: 'who', paramKey: 'who'),
          CompoundSlotBinding(figureIndex: 3, slotKey: 'who', paramKey: 'who'),
        ],
      );
      expect(errors(definition).map((i) => i.code).toSet(), {
        CompoundIssueCodes.beatsBinding,
        CompoundIssueCodes.doubleBinding,
        CompoundIssueCodes.danglingBinding,
      });
    });
  });

  group('codec', () {
    test('a contra compound\'s payload names no form; another form is kept, '
        'and so are keys this build does not know (#1023)', () {
      final json = grandRightAndLeft().toJson();
      expect(json.containsKey('form'), isFalse);
      final decoded = decodeCompoundDefinition(json, taxonomy)!;
      expect(decoded.form, 'contra');

      final later = {
        ...json,
        'form': 'ecd',
        'later': [1, 2],
      };
      final read = decodeCompoundDefinition(later, taxonomy)!;
      expect(read.form, 'ecd');
      expect(read.extra, {
        'later': [1, 2],
      });
      expect(read.toJson(), later);
      expect(compoundPayloadExtra(later), {
        'later': [1, 2],
      });
    });

    test('round-trips', () {
      final json = grandRightAndLeft().toJson();
      final decoded = decodeCompoundDefinition(json, taxonomy)!;
      expect(decoded.toJson(), json);
    });

    test('brings legacy template ids up to date as it reads them', () {
      final json = grandRightAndLeft().toJson();
      final figures = [
        for (final f in json['figures']! as List)
          {...(f as Map<String, Object?>), 'move': 'pull_by_dancers'},
      ];
      final decoded = decodeCompoundDefinition({
        ...json,
        'figures': figures,
      }, taxonomy)!;
      expect(decoded.figures.map((f) => f.move), List.filled(4, 'pull_by'));
    });

    test('anything it cannot use is null, never a throw', () {
      final good = grandRightAndLeft().toJson();
      final bad = <Object?>[
        null,
        'text',
        42,
        <String, Object?>{},
        {...good, 'params': 'x'},
        {
          ...good,
          'params': [
            {'key': 'who', 'kind': 'notAKind'},
          ],
        },
        {
          ...good,
          'figures': [
            {'move': 'not_a_move'},
          ],
        },
        {
          ...good,
          'bindings': [
            {'figure': 'zero', 'slot': 'who', 'param': 'who', 'source': 'x'},
          ],
        },
        {
          ...good,
          'figures': List.filled(
            maxCompoundFigures + 1,
            figureToJson(pullBy()),
          ),
        },
        {
          ...good,
          'bindings': [
            {'figure': -1, 'slot': 'who', 'param': 'who', 'source': 'declared'},
          ],
        },
      ];
      for (final raw in bad) {
        expect(
          () => decodeCompoundDefinition(raw, taxonomy),
          returnsNormally,
          reason: '$raw',
        );
        expect(decodeCompoundDefinition(raw, taxonomy), isNull, reason: '$raw');
      }
    });

    test('a definition with only warnings still decodes', () {
      final definition = CompoundDefinition(
        params: const [CompoundParam(key: 'who', kind: ParamKind.dancerSet)],
        figures: [pullBy()],
        bindings: const [],
      );
      expect(
        decodeCompoundDefinition(definition.toJson(), taxonomy),
        isNotNull,
      );
    });
  });
}
