import 'dart:convert';
import 'dart:math';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// Figures of your own (#1023): the payload codec and its validation.
void main() {
  Map<String, Object?> zoom({
    Object? template = '{who} zoom around [{hand} hand] {style}',
    Object? params,
    Object? defaultBeats = 8,
  }) => {
    'form': 'contra',
    'template': template,
    'defaultBeats': defaultBeats,
    'params':
        params ??
        [
          {'key': 'who', 'kind': 'dancerSet', 'default': 'neighbors'},
          {'key': 'hand', 'kind': 'handedness'},
          {
            'key': 'style',
            'kind': 'choice',
            'choices': [
              {'id': 'f', 'label': 'fast'},
              {'id': 's', 'label': 'slow'},
            ],
          },
        ],
  };

  Set<String> codes(UserFigureDefinition definition) => {
    for (final issue in validateUserFigure(definition)) issue.code,
  };

  UserFigureDefinition definitionWith(
    List<UserFigureParam> params, {
    String template = '{move}',
  }) =>
      UserFigureDefinition(template: template, defaultBeats: 8, params: params);

  group('decodeUserFigureDefinition', () {
    test('reads a definition and writes the same payload back', () {
      final definition = decodeUserFigureDefinition(zoom())!;
      expect(definition.form, 'contra');
      expect(definition.danceForm, DanceForm.contra);
      expect(definition.defaultBeats, 8);
      expect(definition.params.map((p) => p.key), ['who', 'hand', 'style']);
      expect(definition.param('style')!.choiceLabel('s'), 'slow');
      expect(definition.toJson(), zoom());
    });

    test('keeps keys it does not know, so an edit here cannot drop what a '
        'later build stored', () {
      final raw = {
        ...zoom(),
        'later': {'x': 1},
      };
      final definition = decodeUserFigureDefinition(raw)!;
      expect(definition.extra, {
        'later': {'x': 1},
      });
      expect(definition.toJson()['later'], {'x': 1});
    });

    test(
      'a missing form is contra; a form this build does not know is kept',
      () {
        final noForm = Map<String, Object?>.of(zoom())..remove('form');
        expect(decodeUserFigureDefinition(noForm)!.form, 'contra');
        final later = decodeUserFigureDefinition({...zoom(), 'form': 'mwsd'})!;
        expect(later.form, 'mwsd');
        expect(later.danceForm, isNull);
      },
    );

    test('strips control and bidi characters from the template and labels', () {
      final definition = decodeUserFigureDefinition(
        zoom(
          template: '{who} zoom\u202e around',
          params: [
            {'key': 'who', 'kind': 'dancerSet'},
            {'key': 'flourish', 'kind': 'flag', 'label': 'with\u200b flair'},
          ],
        ),
      )!;
      expect(definition.template, '{who} zoom around');
      expect(definition.param('flourish')!.label, 'with flair');
    });

    test('never throws on hostile input, and reads it as unusable', () {
      final deep = <String, Object?>{};
      var cursor = deep;
      for (var i = 0; i < 200; i++) {
        final next = <String, Object?>{};
        cursor['params'] = next;
        cursor = next;
      }
      final hostile = <Object?>[
        null,
        'text',
        42,
        deep,
        zoom(template: 7),
        zoom(defaultBeats: '8'),
        zoom(params: 'nope'),
        zoom(params: [null]),
        zoom(
          params: [
            {'key': 'who', 'kind': 'notAKind'},
          ],
        ),
        zoom(
          params: [
            {'key': 3, 'kind': 'dancerSet'},
          ],
        ),
        zoom(params: List.filled(17, {'key': 'x', 'kind': 'flag'})),
        zoom(
          params: [
            {
              'key': 'style',
              'kind': 'choice',
              'choices': List.filled(33, {'id': 'a', 'label': 'a'}),
            },
          ],
        ),
        zoom(
          params: [
            {'key': 'who', 'kind': 'flag', 'default': double.nan},
          ],
        ),
        zoom(template: '{who'),
        zoom(template: '{unknown}'),
        {...zoom(), 'copiedFrom': 4},
        {...zoom(), 'copiedFrom': 'x' * 65},
        {...zoom(), 'form': 'x' * 33},
        zoom(
          params: [
            {'key': 'where', 'kind': 'text', 'default': 'x' * 1001},
          ],
        ),
      ];
      for (final raw in hostile) {
        expect(
          decodeUserFigureDefinition(raw),
          isNull,
          reason: jsonEncode(raw, toEncodable: (o) => o.toString()),
        );
      }
    });
  });

  group('validateUserFigure', () {
    test('a well-formed figure has no issues', () {
      expect(codes(decodeUserFigureDefinition(zoom())!), isEmpty);
    });

    test('offers the opposite of each parameter whose kind has one, and '
        'nothing for the rest', () {
      final definition = decodeUserFigureDefinition(zoom())!;
      expect(definition.slots, {
        'move',
        'beats',
        'who',
        'otherWho',
        'hand',
        'otherHand',
        'style',
      });
    });

    test('a parameter only its opposite fills counts as used', () {
      final definition = definitionWith([
        UserFigureParam(key: 'hand', kind: ParamKind.handedness),
      ], template: '{move} {otherHand}');
      expect(definition.unusedParams, isEmpty);
      expect(codes(definition), isEmpty);
    });

    test('an unused parameter is only a warning', () {
      final definition = definitionWith([
        UserFigureParam(key: 'hand', kind: ParamKind.handedness),
      ]);
      final issues = validateUserFigure(definition);
      expect(issues.single.code, UserFigureIssueCodes.unusedParam);
      expect(issues.single.severity, ValidationSeverity.warning);
    });

    test('refuses a template slot the figure does not offer', () {
      expect(
        codes(definitionWith([], template: '{move} {hand}')),
        contains(UserFigureIssueCodes.unknownSlot),
      );
    });

    test('refuses reserved, role-token, repeated and opposite-shaped keys', () {
      for (final params in [
        [UserFigureParam(key: 'move', kind: ParamKind.text)],
        [UserFigureParam(key: 'beats', kind: ParamKind.text)],
        [UserFigureParam(key: 'text', kind: ParamKind.text)],
        [UserFigureParam(key: 'role1s', kind: ParamKind.text)],
        [UserFigureParam(key: 'Role1', kind: ParamKind.text)],
        [UserFigureParam(key: '9lives', kind: ParamKind.text)],
        [UserFigureParam(key: 'a b', kind: ParamKind.text)],
        [UserFigureParam(key: 'x' * 65, kind: ParamKind.text)],
        [
          UserFigureParam(key: 'hand', kind: ParamKind.handedness),
          UserFigureParam(key: 'hand', kind: ParamKind.shoulder),
        ],
        [
          UserFigureParam(key: 'hand', kind: ParamKind.handedness),
          UserFigureParam(key: 'otherHand', kind: ParamKind.text),
        ],
      ]) {
        expect(
          codes(definitionWith(params)),
          contains(UserFigureIssueCodes.badParamKey),
          reason: params.map((p) => p.key).join(', '),
        );
      }
    });

    test('a bad key is reported with its index: of a key taken twice, the '
        'later one', () {
      List<Object?> reported(List<UserFigureParam> params) => [
        for (final issue in validateUserFigure(definitionWith(params)))
          if (issue.code == UserFigureIssueCodes.badParamKey)
            issue.data['index'],
      ];
      expect(
        reported([
          UserFigureParam(key: 'center', kind: ParamKind.dancerSet),
          UserFigureParam(key: 'center hand', kind: ParamKind.handedness),
        ]),
        [1],
      );
      expect(
        reported([
          UserFigureParam(key: 'who', kind: ParamKind.dancerSet),
          UserFigureParam(key: 'hand', kind: ParamKind.handedness),
          UserFigureParam(key: 'Who', kind: ParamKind.text),
        ]),
        [2],
      );
    });

    test('an empty key is refused, and never throws', () {
      final definition = definitionWith([
        UserFigureParam(key: '', kind: ParamKind.handedness),
        UserFigureParam(key: '', kind: ParamKind.flag),
      ]);
      expect(() => definition.slots, returnsNormally);
      expect(() => definition.unusedParams, returnsNormally);
      expect(codes(definition), contains(UserFigureIssueCodes.badParamKey));
    });

    test('keys differing only in case are one key: they would share an '
        'opposite slot', () {
      expect(
        codes(
          definitionWith([
            UserFigureParam(key: 'hand', kind: ParamKind.handedness),
            UserFigureParam(key: 'Hand', kind: ParamKind.handedness),
          ], template: '{hand} {Hand}'),
        ),
        contains(UserFigureIssueCodes.badParamKey),
      );
      expect(
        codes(
          definitionWith([
            UserFigureParam(key: 'hand', kind: ParamKind.handedness),
            UserFigureParam(key: 'OtherHand', kind: ParamKind.text),
          ], template: '{hand} {OtherHand}'),
        ),
        contains(UserFigureIssueCodes.badParamKey),
      );
    });

    test('a figure may not declare beats: they are the use\'s own', () {
      expect(
        codes(
          definitionWith([UserFigureParam(key: 'n', kind: ParamKind.beats)]),
        ),
        contains(UserFigureIssueCodes.badParamKind),
      );
    });

    test('a choice needs well-formed, distinct choices, and only a choice may '
        'have them', () {
      UserFigureParam choice(List<UserFigureChoice> choices) =>
          UserFigureParam(key: 'c', kind: ParamKind.choice, choices: choices);
      for (final params in [
        [
          choice(const [
            UserFigureChoice(id: 'a', label: 'fast'),
            UserFigureChoice(id: 'b', label: ' Fast '),
          ]),
        ],
        [choice(const [])],
        [
          choice(const [
            UserFigureChoice(id: 'a', label: 'one'),
            UserFigureChoice(id: 'a', label: 'two'),
          ]),
        ],
        [
          choice(const [UserFigureChoice(id: 'A!', label: 'one')]),
        ],
        [
          choice(const [UserFigureChoice(id: 'a', label: ' ')]),
        ],
        [
          UserFigureParam(
            key: 'h',
            kind: ParamKind.handedness,
            choices: const [UserFigureChoice(id: 'a', label: 'one')],
          ),
        ],
      ]) {
        expect(
          codes(definitionWith(params)),
          contains(UserFigureIssueCodes.badChoices),
        );
      }
    });

    test('a default must be one of the parameter\'s values', () {
      expect(
        codes(
          definitionWith([
            UserFigureParam(
              key: 'hand',
              kind: ParamKind.handedness,
              defaultValue: 'sideways',
            ),
          ], template: '{hand}'),
        ),
        contains(UserFigureIssueCodes.badDefault),
      );
      expect(
        codes(
          definitionWith([
            UserFigureParam(
              key: 'c',
              kind: ParamKind.choice,
              choices: const [UserFigureChoice(id: 'a', label: 'one')],
              defaultValue: 'one',
            ),
          ], template: '{c}'),
        ),
        contains(UserFigureIssueCodes.badDefault),
        reason: 'a choice\'s default is its id, not its label',
      );
    });

    test('a number\'s default is a whole number from 0 to 99', () {
      Set<String> withDefault(Object value) => codes(
        definitionWith([
          UserFigureParam(
            key: 'n',
            kind: ParamKind.number,
            defaultValue: value,
          ),
        ], template: '{n}'),
      );
      for (final ok in [0, 7, 99]) {
        expect(
          withDefault(ok),
          isNot(contains(UserFigureIssueCodes.badDefault)),
          reason: '$ok',
        );
      }
      for (final bad in [-1, 100, 'three']) {
        expect(
          withDefault(bad),
          contains(UserFigureIssueCodes.badDefault),
          reason: '$bad',
        );
      }
    });

    test('refuses a template or a text default over its length bound', () {
      expect(
        codes(definitionWith([], template: '{move} ${'x' * 520}')),
        contains(UserFigureIssueCodes.tooLong),
      );
      expect(
        codes(
          definitionWith([
            UserFigureParam(
              key: 'where',
              kind: ParamKind.text,
              defaultValue: 'x' * 1001,
            ),
          ], template: '{where}'),
        ),
        contains(UserFigureIssueCodes.tooLong),
      );
    });

    test('refuses default beats out of range and an empty form', () {
      expect(
        codes(
          UserFigureDefinition(
            template: '{move}',
            defaultBeats: 65,
            params: [],
          ),
        ),
        contains(UserFigureIssueCodes.badBeats),
      );
      expect(
        codes(
          UserFigureDefinition(
            form: '',
            template: '{move}',
            defaultBeats: 8,
            params: [],
          ),
        ),
        contains(UserFigureIssueCodes.badForm),
      );
    });
  });

  group('editing helpers', () {
    test('a template\'s literal text is mapped and its slots kept', () {
      expect(
        mapUserFigureTemplateText(
          'Leads {leads} [{!hand} hand] leads',
          (text) => text.replaceAll('eads', 'EADS'),
        ),
        'LEADS {leads} [{!hand} hand] lEADS',
      );
    });

    test('a new choice id is well-shaped and avoids those taken', () {
      expect(newUserFigureChoiceId({}), matches(RegExp(r'^[a-z0-9]{8}$')));
      // The same seed gives the same first id: taken, it is skipped.
      final first = newUserFigureChoiceId({}, random: Random(7));
      final next = newUserFigureChoiceId({first}, random: Random(7));
      expect(next, isNot(first));
      expect(next, matches(RegExp(r'^[a-z0-9]{8}$')));
    });

    test('a payload\'s unknown keys are what an edit carries', () {
      expect(userFigurePayloadExtra({...zoom(), 'later': 1}), {'later': 1});
      expect(userFigurePayloadExtra(null), isEmpty);
    });
  });

  group('glossaryEntryForm', () {
    test('reads any kind of entry\'s form, contra when it names none', () {
      expect(glossaryEntryForm(null), 'contra');
      expect(glossaryEntryForm(const {'params': <Object?>[]}), 'contra');
      expect(glossaryEntryForm(const {'form': 'ecd'}), 'ecd');
      expect(glossaryEntryForm(const {'form': 3}), 'contra');
    });
  });

  group('glossaryTermPayload', () {
    test('writes the form, and keeps what a newer build stored beside it', () {
      expect(glossaryTermPayload('ecd'), {'form': 'ecd'});
      expect(
        glossaryTermPayload(
          'contra',
          previous: const {'form': 'ecd', 'source': 'Term 12'},
        ),
        {'source': 'Term 12', 'form': 'contra'},
      );
      expect(glossaryTermPayload('square', previous: 'not a map'), {
        'form': 'square',
      });
    });

    test('writes a source citation when given one, and keeps the one it '
        'had otherwise', () {
      expect(
        glossaryTermPayload('contra', source: 'Give and Take - Larry Jennings'),
        {'form': 'contra', 'source': 'Give and Take - Larry Jennings'},
      );
      expect(
        glossaryTermPayload(
          'contra',
          previous: const {'form': 'contra', 'source': 'Old book'},
        ),
        {'source': 'Old book', 'form': 'contra'},
      );
      expect(
        glossaryTermPayload(
          'contra',
          previous: const {'form': 'contra', 'source': 'Old book'},
          source: 'New book',
        ),
        {'source': 'New book', 'form': 'contra'},
      );
      expect(
        glossaryTermPayload(
          'contra',
          previous: const {'form': 'contra', 'source': 'Old book'},
          source: ' ',
        ),
        {'form': 'contra'},
        reason: 'a blank source removes the citation',
      );
    });
  });

  group('glossaryTermSource', () {
    test('reads the citation; anything else is none', () {
      expect(glossaryTermSource(const {'source': 'A book'}), 'A book');
      expect(glossaryTermSource(const {'source': '  '}), isNull);
      expect(glossaryTermSource(const {'source': 3}), isNull);
      expect(glossaryTermSource(const {'form': 'contra'}), isNull);
      expect(glossaryTermSource('not a map'), isNull);
    });
  });
  group('a figure\'s dancer groups follow its form (#2294)', () {
    Map<String, Object?> madeFor(
      String form, {
      Object? who = 'neighbors',
      String template = '{who} zoom',
    }) => {
      'form': form,
      'template': template,
      'defaultBeats': 8,
      'params': [
        {'key': 'who', 'kind': 'dancerSet', 'default': ?who},
      ],
    };

    // Groups only English has, and groups only contra has: the two sides of
    // the domain a form changes.
    // (`fives` was English's alone until contra v41 added it, #2907.)
    const englishOnly = ['ends', 'top', 'corners'];
    const contraOnly = ['thirdCorners', 'opposites'];

    test('an English figure takes English\'s groups', () {
      for (final group in englishOnly) {
        expect(
          decodeUserFigureDefinition(madeFor('ecd', who: group)),
          isNotNull,
          reason: group,
        );
      }
    });

    test('a figure of any other form keeps the shared groups', () {
      // `future` is a form a later build adds: it reads as contra's.
      for (final form in ['contra', 'square', 'future']) {
        for (final group in englishOnly) {
          expect(
            decodeUserFigureDefinition(madeFor(form, who: group)),
            isNull,
            reason: '$form $group',
          );
        }
        expect(
          decodeUserFigureDefinition(madeFor(form, who: 'thirdCorners')),
          isNotNull,
          reason: form,
        );
      }
    });

    test('a group both forms have reads the same in both', () {
      for (final form in ['contra', 'ecd']) {
        expect(
          decodeUserFigureDefinition(madeFor(form, who: 'neighbors')),
          isNotNull,
          reason: form,
        );
      }
    });

    test('an English figure no longer takes a group only contra has', () {
      // Maintainer decision (#2294): the domain is exactly English's, so
      // such a figure is repaired, as one holding any value its form lacks.
      for (final group in contraOnly) {
        expect(
          decodeUserFigureDefinition(madeFor('ecd', who: group)),
          isNull,
          reason: group,
        );
      }
    });

    test('"not stated" is a value of English\'s groups, not contra\'s', () {
      expect(
        decodeUserFigureDefinition(madeFor('ecd', who: 'unspecified')),
        isNotNull,
      );
      expect(
        decodeUserFigureDefinition(madeFor('contra', who: 'unspecified')),
        isNull,
      );
    });

    test('a condition on a group is checked against the form\'s groups', () {
      String testing(String group) => "[{?if who is '$group'}x{?else}y] {who}";
      expect(
        decodeUserFigureDefinition(
          madeFor('ecd', who: null, template: testing('ends')),
        ),
        isNotNull,
      );
      expect(
        decodeUserFigureDefinition(
          madeFor('ecd', who: null, template: testing('thirdCorners')),
        ),
        isNull,
        reason: 'a condition on a group English lacks does not fit',
      );
      expect(
        decodeUserFigureDefinition(
          madeFor('contra', who: null, template: testing('ends')),
        ),
        isNull,
      );
      expect(
        decodeUserFigureDefinition(
          madeFor('contra', who: null, template: testing('thirdCorners')),
        ),
        isNotNull,
      );
    });

    test('a pair of dancers takes the form\'s groups, as a set does', () {
      Map<String, Object?> pair(String form, Object who) => {
        'form': form,
        'template': '{who} zoom',
        'defaultBeats': 8,
        'params': [
          {'key': 'who', 'kind': 'dancerPair', 'default': who},
        ],
      };
      expect(decodeUserFigureDefinition(pair('ecd', 'ends')), isNotNull);
      expect(decodeUserFigureDefinition(pair('ecd', 'thirdCorners')), isNull);
      expect(decodeUserFigureDefinition(pair('contra', 'ends')), isNull);
      expect(
        decodeUserFigureDefinition(pair('contra', 'thirdCorners')),
        isNotNull,
      );
    });

    test('a parameter reads its form\'s groups through specIn', () {
      for (final kind in [ParamKind.dancerSet, ParamKind.dancerPair]) {
        final param = UserFigureParam(key: 'who', kind: kind);
        expect(param.specIn('ecd').validate('ends'), isTrue, reason: '$kind');
        expect(param.specIn('contra').validate('ends'), isFalse);
        expect(param.specIn('ecd').validate('thirdCorners'), isFalse);
        expect(param.specIn('contra').validate('thirdCorners'), isTrue);
      }
      // A kind that takes no groups is the same in every form.
      final hand = UserFigureParam(key: 'hand', kind: ParamKind.handedness);
      expect(hand.specIn('ecd').choices, isNull);
      expect(hand.specIn('contra').choices, isNull);
    });
  });

  group('glossaryEntryDanceForm (#2294)', () {
    test('is the form a payload names, else contra', () {
      expect(glossaryEntryDanceForm({'form': 'ecd'}), DanceForm.ecd);
      expect(glossaryEntryDanceForm({'form': 'square'}), DanceForm.square);
      expect(glossaryEntryDanceForm({'form': 'contra'}), DanceForm.contra);
      // None named, one a later build adds, and one that is not a payload.
      expect(glossaryEntryDanceForm(const {}), DanceForm.contra);
      expect(glossaryEntryDanceForm({'form': 'future'}), DanceForm.contra);
      expect(glossaryEntryDanceForm({'form': 3}), DanceForm.contra);
      expect(glossaryEntryDanceForm('ecd'), DanceForm.contra);
      expect(glossaryEntryDanceForm(null), DanceForm.contra);
    });
  });
}
