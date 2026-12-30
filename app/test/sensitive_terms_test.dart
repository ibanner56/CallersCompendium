import 'package:compendium_app/src/diagnostics/sensitive_terms.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_repositories.dart';

/// Repository-backed tests for [collectSensitiveTerms] (issue #458). These pin
/// down the security-critical contract for the *scrubbed* export: every promised
/// user-content source is collected, and — crucially — collection is
/// fail-closed so a read error can never silently leave content un-redacted.
void main() {
  test('collects the words of a diagram, whole and by row, and a step\'s own '
      'wording and label', () async {
    final repos = openTestRepositories();
    await repos.dances.create(
      Dance(
        id: 'd1',
        title: 'Lantern Reel',
        figures: [
          testFigure(
            move: customMove,
            params: const {
              'text': 'Where Marigold stands',
              lineKindParam: 'diagram',
              drawingParam: '  Marigold   x\n  x   Peregrine  ',
            },
          ),
          testFigure(move: 'swing')
              .copyWith(
                wordingOverride: 'Swing like Clementine',
                walkthroughOverride: 'Ask Barnaby to show it',
              )
              .withStepMarks(uncounted: false, phraseLabel: "Tamarind's tag"),
        ],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );
    final terms = await collectSensitiveTerms(repos);
    expect(terms, contains('Where Marigold stands'));
    expect(terms, contains("Tamarind's tag"));
    expect(terms, contains('Swing like Clementine'));
    expect(terms, contains('Ask Barnaby to show it'));
    expect(terms, contains('Marigold   x\n  x   Peregrine'));
    // As a failed statement echoes it, with the line break escaped.
    expect(terms, contains('Marigold   x'));
    expect(terms, contains('x   Peregrine'));
  });

  test('collects every promised user-content source', () async {
    final repos = openTestRepositories();

    // ignore: unused_result
    await repos.customFieldDefs.upsert(
      CustomFieldDef(
        id: 'cf1',
        key: 'commission',
        label: 'Commission Notes',
        type: CustomFieldType.text,
      ),
    );
    // ignore: unused_result
    await repos.customFieldDefs.upsert(
      CustomFieldDef(
        id: 'cf2',
        key: 'tier',
        label: 'Skill Tier Label',
        type: CustomFieldType.choice,
        choices: const ['bespoke tier choice'],
      ),
    );

    await repos.dances.create(
      Dance(
        id: 'd1',
        title: 'Chinquapin Reel',
        hook: 'a swingy delight',
        callingNotes: 'watch the timing on B2',
        tunes: const ['Whiskey Before Breakfast'],
        figures: [
          testFigure(
            move: customMove,
            params: const {'text': 'gypsy meltdown with Robin', 'beats': 8},
          ),
          Figure.modifier(
            figures: [
              Figure(move: 'swing'),
              testFigure(
                move: customMove,
                params: const {'text': 'nested modifier custom text'},
                note: 'nested modifier note',
              ),
            ],
            beats: 16,
            title: 'Hollow Valley Spin',
          ),
          Figure.meanwhile(
            figures: [
              testFigure(
                move: customMove,
                params: const {'text': 'nested meanwhile custom text'},
                note: 'nested meanwhile note',
              ),
              Figure(move: 'swing'),
            ],
            beats: 8,
          ),
          Figure.meanwhile(
            figures: [
              Figure.sequence(
                figures: [
                  Figure(move: 'balance'),
                  Figure(move: 'swing'),
                ],
                beats: 8,
                title: 'Twin Rivers Shuffle',
              ),
              Figure(move: 'swing'),
            ],
            beats: 8,
          ),
          Figure(move: 'swing', note: 'scoop them up gently'),
          testFigure(
            move: 'forward_and_back',
            params: const {
              'formation': 'custom',
              'formationText': 'Jane and Bob',
            },
          ),
          // A custom ECD destination's words, on a movement (#2860) and on
          // a group (#2875).
          testFigure(
            move: 'ecd_lead',
            params: const {
              'who': ['ones'],
              'destination': 'custom',
              'destinationText': "Priya's corner",
            },
          ),
          Figure.sequence(
            figures: [
              Figure(move: 'balance'),
              Figure(move: 'swing'),
            ],
            beats: 8,
            extraParams: const {
              'destination': 'custom',
              'destinationText': "Omar's end of the hall",
            },
          ),
        ],
        customFields: [
          CustomFieldValue(fieldId: 'cf1', value: 'commissioned for Sam'),
        ],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );

    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Autumn Gathering 2025',
        notes: 'remember the raffle at the break',
        band: 'The Syncopaths',
        caller: 'Nils Fredland',
        venue: 'Guiding Star Grange',
        dancerLevel: 'welcoming beginners',
        slots: [
          ProgramSlot(
            id: 's1',
            position: 0,
            text: 'waltz to send them home',
            guestCaller: 'Mary Wesley',
          ),
        ],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );

    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'Newcomer Friendly'));

    final terms = await collectSensitiveTerms(repos);

    for (final expected in const [
      // Dance free text.
      'Chinquapin Reel',
      'a swingy delight',
      'watch the timing on B2',
      'Whiskey Before Breakfast',
      'gypsy meltdown with Robin', // custom figure params['text']
      'nested modifier custom text', // nested custom figure params['text']
      'nested modifier note', // nested figure note
      'nested meanwhile custom text', // nested custom figure params['text']
      'nested meanwhile note', // nested figure note
      'Hollow Valley Spin', // container title
      'Twin Rivers Shuffle', // nested container title
      'scoop them up gently', // figure note
      'Jane and Bob', // forward and back custom formation words (#2808)
      "Priya's corner", // a movement's custom destination words (#2860)
      "Omar's end of the hall", // a group's custom destination words (#2875)
      'commissioned for Sam', // custom-field value
      // Custom-field definitions.
      'Commission Notes',
      'Skill Tier Label',
      'bespoke tier choice',
      // Program free text.
      'Autumn Gathering 2025',
      'remember the raffle at the break',
      'The Syncopaths',
      'Nils Fredland',
      'Guiding Star Grange',
      'welcoming beginners',
      'waltz to send them home', // slot text
      'Mary Wesley', // slot guest caller
      // Tag.
      'Newcomer Friendly',
    ]) {
      expect(terms, contains(expected), reason: 'missing source: $expected');
    }
  });

  // The two branches below are the security-relevant half of #1347. Everywhere
  // else in the app "we could not read it" is allowed to render as "there is
  // nothing there"; here it must not, because the redaction set is what keeps
  // user content out of a scrubbed diagnostic export. Dropping the raw text
  // under-redacts, which fails open. Both branches were reachable but
  // unasserted: replacing either with `break` left the whole suite green.
  group('an undecodable stored list still contributes its raw text', () {
    test('malformed tunes_json is collected verbatim', () async {
      const raw = '["Whiskey Before Breakfast", 42]';
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Corrupt',
          tunes: const ['placeholder'],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      // A list whose element is not a string: the failure is lazy, so the row
      // loads as `UnreadableTunes` holding this text byte for byte.
      await repos.db.customStatement(
        'UPDATE dances SET tunes_json = ? WHERE id = ?',
        [raw, 'd1'],
      );

      expect(await collectSensitiveTerms(repos), contains(raw));
    });

    test('malformed figures_json is collected verbatim', () async {
      const raw = '[{"move":"swing","note":"scoop them up gently"';
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Corrupt',
          figures: [Figure(move: 'swing')],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      await repos.db.customStatement(
        'UPDATE dances SET figures_json = ? WHERE id = ?',
        [raw, 'd1'],
      );

      expect(await collectSensitiveTerms(repos), contains(raw));
    });
  });

  test('collects the words of a figure of your own and of its uses '
      '(#1023)', () async {
    final repos = openTestRepositories();
    await repos.userGlossary.upsert(
      UserGlossaryEntry(
        id: 'zoom-id',
        kindName: UserGlossaryEntryKind.customFigure.name,
        name: 'zoomies',
        definition: 'A zoom.',
        description: 'Fast.',
        payload: const {
          'form': 'contra',
          'template': 'secret template wording {move} {where}',
          'defaultBeats': 8,
          'params': [
            {'key': 'where', 'kind': 'text', 'default': 'secret default'},
            {'key': 'loud', 'kind': 'flag', 'label': 'secret flag label'},
            {
              'key': 'style',
              'kind': 'choice',
              'choices': [
                {'id': 'a', 'label': 'secret choice label'},
              ],
            },
          ],
        },
        createdAt: DateTime.utc(2026, 10, 15),
      ),
    );
    await repos.dances.create(
      Dance(
        id: 'd1',
        title: 'Zoom Reel',
        figures: [
          userFigureUseFigure(
            id: 'zoom-id',
            args: const {'where': 'secret argument'},
            text: 'zoomies',
          ),
        ],
        createdAt: DateTime.utc(2026, 10, 15),
        updatedAt: DateTime.utc(2026, 10, 15),
      ),
    );

    final terms = await collectSensitiveTerms(repos);
    expect(
      terms,
      containsAll([
        'secret template wording {move} {where}',
        'secret default',
        'secret flag label',
        'secret choice label',
        'secret argument',
      ]),
    );
  });

  test('is fail-closed: a source read error propagates', () async {
    final repos = openTestRepositories();
    // Drop the first source table so its read throws a real SQLite error. The
    // gather MUST fail rather than return a partial set (which the export would
    // then treat as a complete "scrubbed" term list and leak the rest).
    await repos.db.customStatement('DROP TABLE dances');

    await expectLater(collectSensitiveTerms(repos), throwsA(anything));
  });
}
