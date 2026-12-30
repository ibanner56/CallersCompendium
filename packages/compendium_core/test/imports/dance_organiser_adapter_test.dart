import 'dart:typed_data';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../storage/test_database.dart';

String Function() _ids() {
  var n = 0;
  return () => 'id-${n++}';
}

/// A Dance Organiser row with the shape the `Dances` table gives, and
/// synthetic values only (#2806 rules out any real file's data).
Map<String, Object?> _row({
  String title = 'Example Reel',
  String? author = 'Ann Example',
  String? format = 'Longways duple',
  String? style = 'American',
  String? rhythm = 'Reel',
  int? lvl = 5,
  String? collection,
  String? keySig,
  String? music,
  String? notes,
  String? instructions,
  String? footer,
  int? called = 0,
  Object? tempo,
  String? timing,
  String? barnes,
}) => {
  'Title': title,
  'Author': author,
  'Format': format,
  'Style': style,
  'Rhythm': rhythm,
  'Lvl': lvl,
  'Collection': collection,
  'KeySig': keySig,
  'Music': music,
  'Notes': notes,
  'Instructions': instructions,
  'Footer': footer,
  'Called': called,
  'Tempo': tempo,
  'Timing': timing,
  'Barnes': barnes,
  // Columns the import does not read.
  'Callit': true,
  'Popular': 'Y',
};

/// Instructions as Dance Organiser saves them: RTF with a heading line, then
/// phrase-labelled lines ending each phrase with a full stop.
const String _becketRtf =
    r'{\rtf1\ansi\ansicpg1252\deff0{\fonttbl{\f0\fnil\fcharset0 Arial;}}'
    r'\viewkind4\uc1\pard\b\fs24 Becket\b0\tab Own tune\par\par '
    r'\b A1\b0 :\tab Circle left three places. Pass through.\par '
    r'\b A2\b0 :\tab Neighbour balance and swing.\par '
    r'\b B1\b0 :\tab Long lines forward and back.\par '
    r'\b B2\b0 :\tab Partner balance and swing.\par }';

DanceOrganiserDanceMapping _map(Map<String, Object?> row) =>
    mapDanceOrganiserDance(row, newId: _ids());

List<Figure> _figures(Dance d) => (d.figuresSource as DecodedFigures).figures;

void main() {
  group('mapDanceOrganiserDance, one test per mapped column', () {
    test('Title: a trailing article is fronted', () {
      expect(_map(_row(title: 'Phoenix, The')).dance.title, 'The Phoenix');
      expect(_map(_row(title: 'Plain Title')).dance.title, 'Plain Title');
    });

    test('a row with no title is refused, never drafted untitled', () {
      expect(() => _map(_row(title: '  ')), throwsFormatException);
    });

    test('Author: names for the resolve-or-create seam', () {
      expect(_map(_row(author: 'Ann Example & Bob Sample')).authorNames, [
        'Ann Example',
        'Bob Sample',
      ]);
      expect(_map(_row(author: null)).authorNames, isEmpty);
    });

    group('Style and Format: the form', () {
      test('American + Longways duple is a contra', () {
        final m = _map(_row(style: 'American', format: 'Longways duple'));
        expect(m.formDecided, isTrue);
        expect(m.dance.form, DanceForm.contra);
        expect(m.dance.formation.shape, FormationShape.dupleImproper);
      });

      test('American + Square is a square', () {
        final m = _map(_row(style: 'American', format: 'Square'));
        expect(m.dance.form, DanceForm.square);
        expect(m.dance.formation.shape, FormationShape.square);
      });

      test('Playford is English', () {
        final m = _map(_row(style: 'Playford', format: 'Longways duple'));
        expect(m.formDecided, isTrue);
        expect(m.dance.form, DanceForm.ecd);
        expect(m.dance.formation.shape, FormationShape.dupleMinor);
        // "Longways duple" says nothing about improper: not guessed.
        expect(m.dance.formation.improper, isFalse);
        expect(
          _map(_row(style: 'Playford', format: '3 Couples')).dance.formation,
          const Formation(FormationShape.threeCoupleLongways),
        );
      });

      test('any other style leaves the form undecided, never guessed', () {
        for (final style in ['General', 'Scottish', 'Patter, Phrased', '']) {
          final m = _map(_row(style: style, format: 'Sicilian Circle'));
          expect(m.formDecided, isFalse, reason: style);
          expect(m.dance.form, DanceForm.contra, reason: style);
          expect(
            m.issues.map((i) => i.code),
            contains(DanceOrganiserIssueCodes.formUndecided),
            reason: style,
          );
          if (style.isNotEmpty) {
            expect(m.dance.callingNotes, contains('Style: $style'));
          }
          expect(m.dance.callingNotes, contains('Format: Sicilian Circle'));
        }
      });

      test('style is compared ignoring case and space', () {
        expect(
          danceOrganiserFormOf(format: 'longways duple', style: ' american '),
          DanceForm.contra,
        );
        expect(
          danceOrganiserFormOf(format: '', style: 'PLAYFORD'),
          DanceForm.ecd,
        );
      });
    });

    test('Format: an unknown format is the formation detail, with a note', () {
      final m = _map(_row(format: 'Big Star'));
      expect(m.dance.formation.shape, FormationShape.other);
      expect(m.dance.formation.detail, 'Big Star');
      expect(
        m.issues.map((i) => i.code),
        contains(DanceOrganiserIssueCodes.unmappedFormation),
      );
      // A Becket names its shape.
      expect(
        _map(_row(format: 'Becket')).dance.formation.shape,
        FormationShape.becketCw,
      );
    });

    test('Rhythm: the meter, as written', () {
      expect(_map(_row(rhythm: 'Jig')).dance.meter, 'Jig');
    });

    test('Lvl: a placeholder for the level custom field', () {
      final values = _map(_row(lvl: 7)).dance.customFields;
      expect(values, hasLength(1));
      expect(values.single.fieldId, kDanceOrganiserLevelPlaceholder);
      expect(values.single.value, 7);
      expect(_map(_row(lvl: null)).dance.customFields, isEmpty);
      // Never the caller's difficulty levels.
      expect(_map(_row(lvl: 7)).dance.difficultyLevelId, isNull);
    });

    test('Collection: a cited source, resolved at commit', () {
      final citations = _map(
        _row(collection: 'Sample Book, 1983'),
      ).dance.sourceCitations;
      expect(citations, hasLength(1));
      expect(
        danceOrganiserSourceTitleOf(citations.single.sourceId),
        'Sample Book, 1983',
      );
    });

    test('KeySig: the key', () {
      expect(_map(_row(keySig: 'G')).dance.musicalKey, 'G');
    });

    test('Music: tunes, a line each', () {
      expect(
        (_map(_row(music: 'First Tune\r\nSecond Tune\r\n')).dance.tunesSource
                as DecodedTunes)
            .tunes,
        ['First Tune', 'Second Tune'],
      );
    });

    test('Notes: URLs become source links, the rest a note', () {
      final m = _map(
        _row(
          notes:
              'Link="https://example.com/dance.htm" Teach slowly.\n'
              'See https://example.org/more too.',
        ),
      );
      expect(m.dance.links.map((l) => (l.kind, l.url)), [
        (LinkKind.source, 'https://example.com/dance.htm'),
        (LinkKind.source, 'https://example.org/more'),
      ]);
      expect(m.dance.callingNotes, contains('Teach slowly.'));
      expect(m.dance.callingNotes, isNot(contains('https://')));
      // A sentence's closing punctuation is not part of a bare URL.
      final punctuated = _map(
        _row(
          notes: 'See https://example.com/a.htm. Or (https://example.com/b)',
        ),
      );
      expect(punctuated.dance.links.map((l) => l.url), [
        'https://example.com/a.htm',
        'https://example.com/b',
      ]);
      expect(punctuated.dance.callingNotes, 'See . Or ()');
      // A bare URL alone is only a link.
      final bare = _map(_row(notes: 'https://example.com/x.htm'));
      expect(bare.dance.links, hasLength(1));
      expect(bare.dance.callingNotes, isEmpty);
      // A link Dance Organiser keeps to a local file is not one: it stays.
      final local = _map(_row(notes: r'Link="C:\Notes\x.doc"'));
      expect(local.dance.links, isEmpty);
      expect(local.dance.callingNotes, contains(r'C:\Notes\x.doc'));
    });

    test('Instructions: a trail buddy reads by the Format (#2907)', () {
      // Mutation caught: reading the file's lines as the app's own wording,
      // where "trail buddy" is always the trail buddies, or in the duple
      // improper assumed for an empty Format.
      const rtf =
          r'{\rtf1\ansi\deff0{\fonttbl{\f0\fnil\fcharset0 Arial;}}'
          r'\pard\b A1\b0 :\tab Trail buddy swing.\par }';
      Object? who(String? format) => _figures(
        _map(_row(format: format, instructions: rtf)).dance,
      ).single.params['who'];
      expect(who('4 facing 4'), 'trailBuddies');
      expect(who('3 facing 3'), 'trailBuddies');
      expect(who('Longways duple'), 'shadows');
      expect(who(''), isNull, reason: 'no Format: the line stays as written');
    });

    test('Instructions: RTF to figures through the free-text parser', () {
      final m = _map(_row(instructions: _becketRtf, format: 'Becket'));
      final figures = _figures(m.dance);
      // The heading line goes to the notes, not the figures.
      expect(m.dance.callingNotes, contains('Becket Own tune'));
      expect(figures, isNotEmpty);
      // Every sentence is a figure, and the parser reads each of these.
      expect(figures.map((f) => f.move), [
        'circle',
        'pass_through',
        'swing',
        'long_lines',
        'swing',
      ]);
      expect(figures.where((f) => f.isCustom), isEmpty);
    });

    test('Instructions: a line the parser cannot read stays custom', () {
      final m = _map(
        _row(instructions: r'{\rtf1 A1: Zigzag the flibbertigibbet.\par }'),
      );
      final figures = _figures(m.dance);
      expect(figures, hasLength(1));
      expect(figures.single.isCustom, isTrue);
      expect(figures.single.params['text'], 'Zigzag the flibbertigibbet');
    });

    test('Instructions: a line with a count for each figure is those', () {
      final m = _map(
        _row(
          instructions:
              r'{\rtf1 A1: Partner do si do (8) partner swing (8).\par }',
        ),
      );
      expect(
        [for (final f in _figures(m.dance)) (f.move, f.params['beats'])],
        [('do_si_do', 8), ('swing', 8)],
      );
    });

    // The maintainer, 27 December 2026, of facing lines in the imports: "Align
    // on a single import behavior". The words are The Caller's Box's, since no
    // Dance Organiser file is held.
    group('Instructions: a line that only says which way the dancers face', () {
      List<Figure> read(
        String a1, {
        String? style,
        String format = 'Longways duple',
      }) => _figures(
        _map(
          _row(
            format: format,
            style: style,
            instructions: '{\\rtf1 A1:\\tab $a1\\par }',
          ),
        ).dance,
      );

      test('joins the figure above it', () {
        final swing = read('Neighbor swing. Face down.').single;
        expect(swing.move, 'swing');
        expect(swing.params['endFacing'], 'down');
        // Dance 19455's.
        final noted = read(
          'Neighbor promenade counterclockwise. Face neighbor.',
        ).single;
        expect(noted.move, 'promenade');
        expect(noted.note, 'face neighbor');
      });

      test('stays text with no figure above it', () {
        final alone = read('Face down.').single;
        expect(alone.isCustom, isTrue);
        expect(alone.params['text'], 'Face down');
      });

      test("is still English's face in an English dance", () {
        final figures = read('Partners set. Face down.', style: 'Playford');
        expect(figures.map((f) => f.move), ['ecd_set', 'ecd_face']);
      });

      test('is still a line of its own in a square', () {
        final figures = read(
          'Star through. Face partner.',
          style: 'American',
          format: 'Square',
        );
        expect(figures.map((f) => f.move), ['star_through', 'custom']);
      });
    });

    test('Instructions: \\\'be reads as three quarters', () {
      final m = _map(
        _row(instructions: r"{\rtf1 A1:\tab Circle left \'be.\par }"),
      );
      final figure = _figures(m.dance).single;
      expect(figure.isCustom, isFalse);
      expect(figure.move, 'circle');
    });

    test('Instructions: a Caller\'s Box balance-wave line keeps its old reading '
        '(#3023)', () {
      // Typed entry reads `(NR,WL)` as a wave of four now; this import has no
      // ruling for it, and no figure-before-it check, so it reads as before.
      final m = _map(
        _row(
          instructions:
              r'{\rtf1 A1:\tab Pass the ocean. Balance wave of four (NR,WL).\par }',
        ),
      );
      final figures = _figures(m.dance);
      expect(
        figures.where(
          (f) => f.move == 'form_short_waves' || f.move == 'form_long_waves',
        ),
        isEmpty,
        reason: figures.map((f) => f.move).join(', '),
      );
    });

    test('Instructions: damaged RTF keeps what it read, with a warning', () {
      final m = _map(_row(instructions: r'{\rtf1 A1: Circle left{\b'));
      expect(
        m.issues.map((i) => i.code),
        contains(DanceOrganiserIssueCodes.instructionsIncomplete),
      );
      expect(_figures(m.dance), isNotEmpty);
    });

    test('Footer: kept in the notes', () {
      expect(
        _map(_row(footer: 'By Ann Example, 1990')).dance.callingNotes,
        contains('By Ann Example, 1990'),
      );
    });

    test('Called is not imported', () {
      final m = _map(_row(called: 42));
      expect(m.dance.callingNotes, isNot(contains('42')));
      expect(m.dance.customFields.map((v) => v.value), isNot(contains(42)));
    });

    test('Barnes: an English dance\'s reference; another form\'s a note', () {
      final ecd = _map(_row(style: 'Playford', barnes: 'Barnes 2'));
      expect(ecd.dance.barnesReference, 'Barnes 2');
      final contra = _map(_row(barnes: 'Barnes 2'));
      expect(contra.dance.barnesReference, isEmpty);
      expect(contra.dance.callingNotes, contains('Barnes: Barnes 2'));
    });

    test('Tempo and Timing: notes', () {
      final m = _map(_row(tempo: 120, timing: '12'));
      expect(m.dance.tempo, isNull, reason: 'a contra dance has no tempo');
      expect(m.dance.callingNotes, contains('Tempo: 120'));
      expect(m.dance.callingNotes, contains('Timing: 12'));
    });

    group('Tempo on an English dance (#2969)', () {
      for (final (raw, bpm) in <(Object, int)>[
        (112, 112),
        // A whole number in a floating-point column.
        (112.0, 112),
        (' 112 ', 112),
        ('112', 112),
        (30, 30),
        (300, 300),
      ]) {
        test('${raw.runtimeType} $raw: the dance\'s tempo, and not also a '
            'note', () {
          final m = _map(_row(style: 'Playford', tempo: raw));
          expect(m.dance.form, DanceForm.ecd);
          expect(m.dance.tempo, bpm);
          expect(m.dance.callingNotes, isNot(contains('Tempo')));
        });
      }

      for (final (raw, note) in <(Object, String)>[
        (29, 'Tempo: 29'),
        (301, 'Tempo: 301'),
        ('400', 'Tempo: 400'),
        // Not digits only, but the number it states is kept as before.
        ('+112', 'Tempo: 112'),
      ]) {
        test('$raw: kept in the notes as before, no tempo', () {
          final m = _map(_row(style: 'Playford', tempo: raw));
          expect(m.dance.tempo, isNull);
          expect(m.dance.callingNotes, contains(note));
        });
      }

      test('a value with no number in it stays where it went before (nowhere: '
          'the mapper never kept one)', () {
        final m = _map(_row(style: 'Playford', tempo: 'brisk'));
        final before = _map(_row(style: 'Playford'));
        expect(m.dance.tempo, isNull);
        expect(m.dance.callingNotes, before.dance.callingNotes);
      });
    });

    test(
      'a yes/no or text value where a column is expected reads sensibly',
      () {
        // A yes/no cell is not text: never "Barnes: false" in the notes.
        final m = _map({..._row(), 'Barnes': false, 'Timing': false});
        expect(m.dance.callingNotes, isNot(contains('false')));
        // A level stored as text still lands in the level field.
        expect(
          _map({..._row(), 'Lvl': ' 6 '}).dance.customFields.single.value,
          6,
        );
      },
    );

    test('flag columns are not read', () {
      final a = _map(_row());
      final b = _map({..._row(), 'Callit': false, 'Popular': 'N'});
      expect(a.dance.callingNotes, b.dance.callingNotes);
    });

    test('over-long text is cut, not refused', () {
      final m = _map(_row(notes: 'x' * 50000));
      expect(
        m.dance.callingNotes.length,
        lessThanOrEqualTo(kDanceOrganiserMaxMemoLength),
      );
    });
  });

  group('review filters', () {
    const rows = [
      DanceOrganiserRowFacts(
        hasInstructions: true,
        called: 0,
        format: 'Longways duple',
        style: 'American',
      ),
      DanceOrganiserRowFacts(
        hasInstructions: false,
        called: 12,
        format: 'Square',
        style: 'American',
      ),
      DanceOrganiserRowFacts(
        hasInstructions: true,
        called: 3,
        format: 'Longways duple',
        style: 'Playford',
      ),
      null,
    ];

    test('an empty filter selects nothing', () {
      expect(
        danceOrganiserRowsMatching(rows, const DanceOrganiserFilter()),
        isEmpty,
      );
    });

    test('has instructions', () {
      expect(
        danceOrganiserRowsMatching(
          rows,
          const DanceOrganiserFilter(hasInstructions: true),
        ),
        {0, 2},
      );
    });

    test('called at least N times', () {
      expect(
        danceOrganiserRowsMatching(
          rows,
          const DanceOrganiserFilter(minCalled: 3),
        ),
        {1, 2},
      );
    });

    test('format and style', () {
      expect(
        danceOrganiserRowsMatching(
          rows,
          const DanceOrganiserFilter(formats: {'Longways duple'}),
        ),
        {0, 2},
      );
      expect(
        danceOrganiserRowsMatching(
          rows,
          const DanceOrganiserFilter(styles: {'Playford'}),
        ),
        {2},
      );
    });

    test('filters combine', () {
      expect(
        danceOrganiserRowsMatching(
          rows,
          const DanceOrganiserFilter(
            hasInstructions: true,
            formats: {'Longways duple'},
            styles: {'American'},
          ),
        ),
        {0},
      );
    });
  });

  group('DanceOrganiserAdapter', () {
    Future<DanceOrganiserDatabase> Function(Uint8List) reader(
      List<Map<String, Object?>> dances,
    ) =>
        (_) async => DanceOrganiserDatabase(dances: dances);

    ImportRequest request() => ImportRequest(
      options: {
        'bytes': Uint8List.fromList([1, 2, 3]),
      },
    );

    test('records record no provenance and carry their filter facts', () async {
      final adapter = DanceOrganiserAdapter(
        reader: reader([_row(called: 9, instructions: _becketRtf)]),
      );
      final found = await adapter.discover(request());
      final raw = await adapter.fetch(found.single);
      expect(raw.recordsProvenance, isFalse);
      expect(raw.externalId, isNull);
      final facts = danceOrganiserFactsOf(raw)!;
      expect(facts.called, 9);
      expect(facts.hasInstructions, isTrue);
      expect(facts.format, 'Longways duple');
      expect(facts.style, 'American');
      expect(adapter.parse(raw).dance.title, 'Example Reel');
    });

    test('an RTF document with no text has no instructions', () {
      final facts = DanceOrganiserRowFacts.ofRow(
        _row(instructions: r'{\rtf1{\fonttbl{\f0 Arial;}}\par }'),
      );
      expect(facts.hasInstructions, isFalse);
    });

    for (final (failure, code) in [
      (
        DanceOrganiserReadFailure.notAccessDatabase,
        ImportErrorCode.notAccessDatabase,
      ),
      (DanceOrganiserReadFailure.encrypted, ImportErrorCode.encryptedDatabase),
      (
        DanceOrganiserReadFailure.noDancesTable,
        ImportErrorCode.notDanceOrganiserDatabase,
      ),
      (DanceOrganiserReadFailure.tooLarge, ImportErrorCode.fileTooLarge),
    ]) {
      test('a ${failure.name} file is refused with $code', () async {
        final adapter = DanceOrganiserAdapter(
          reader: (_) async => throw DanceOrganiserReadException(failure),
        );
        final pipeline = ImportPipeline(_NoDances(), _NoChoreographers());
        final batch = await pipeline.plan(
          adapter,
          request(),
          index: DedupeIndex(const []),
        );
        expect(batch.records, isEmpty);
        expect(batch.errors.single.code, code);
        expect(adapter.discoveredDatabase, isNull);
      });
    }

    test('events left out or unreadable are whole-file warnings; the dances '
        'are still read', () async {
      final adapter = DanceOrganiserAdapter(
        reader: (_) async => DanceOrganiserDatabase(
          dances: [_row()],
          eventsLeftOut: 7,
          eventsUnreadable: true,
        ),
      );
      final found = await adapter.discover(request());
      expect(found, hasLength(1));
      expect(adapter.batchWarnings.map((w) => w.code), [
        DanceOrganiserIssueCodes.eventsSkipped,
        DanceOrganiserIssueCodes.eventsUnreadable,
      ]);
      // A clean file raises none, and a later discover clears the last.
      final clean = DanceOrganiserAdapter(reader: reader([_row()]));
      await clean.discover(request());
      expect(clean.batchWarnings, isEmpty);
    });

    test('no bytes is an empty file', () async {
      final adapter = DanceOrganiserAdapter(reader: reader([]));
      expect(
        () => adapter.discover(const ImportRequest()),
        throwsA(
          isA<ImportError>().having(
            (e) => e.code,
            'code',
            ImportErrorCode.emptyFile,
          ),
        ),
      );
    });
  });

  group('DanceOrganiserImporter', () {
    late CompendiumDatabase db;
    late DanceRepository dances;
    late CustomFieldDefRepository fields;
    late PublishedSourceRepository sources;
    late ImportPipeline pipeline;
    final now = DateTime.utc(2026, 12, 9);

    setUp(() {
      db = openTestDatabase();
      dances = DanceRepository(db, contraTaxonomy);
      fields = CustomFieldDefRepository(db);
      sources = PublishedSourceRepository(db);
      pipeline = ImportPipeline(dances, ChoreographerRepository(db));
    });
    tearDown(() => db.close());

    DanceOrganiserImporter importer(List<Map<String, Object?>> rows) =>
        DanceOrganiserImporter(
          pipeline,
          fields,
          sources,
          adapter: DanceOrganiserAdapter(
            reader: (_) async => DanceOrganiserDatabase(dances: rows),
          ),
        );

    final bytes = Uint8List.fromList([1]);

    test('planning writes nothing', () async {
      final batch = await importer([
        _row(collection: 'Sample Book'),
      ]).plan(bytes);
      expect(batch.records, hasLength(1));
      expect(await dances.listAll(), isEmpty);
      expect(await fields.listAll(), isEmpty);
      expect(await sources.listAll(), isEmpty);
    });

    test('Lvl lands in a level field created once and reused on re-import, '
        'with no provenance', () async {
      final first = importer([_row(title: 'One', lvl: 4)]);
      final r1 = await first.commit(
        await first.plan(bytes),
        now: now,
        newId: _ids(),
      );
      final defs = await fields.listAll();
      expect(defs, hasLength(1));
      expect(defs.single.key, kDanceOrganiserLevelFieldKey);
      expect(defs.single.type, CustomFieldType.number);
      expect(r1.createdFieldId, defs.single.id);
      final one = (await dances.listAll()).single;
      expect(one.customFields.single.fieldId, defs.single.id);
      expect(one.customFields.single.value, 4);
      expect(one.provenance, isNull);
      expect(one.difficultyLevelId, isNull);

      var n = 100;
      final second = importer([_row(title: 'Two', lvl: 9)]);
      final r2 = await second.commit(
        await second.plan(bytes),
        now: now,
        newId: () => 'second-${n++}',
      );
      expect(r2.createdFieldId, isNull);
      expect(await fields.listAll(), hasLength(1));
      final two = (await dances.listAll()).firstWhere((d) => d.title == 'Two');
      expect(two.customFields.single.fieldId, defs.single.id);
    });

    test('a level key held by a text field is created beside it', () async {
      final _ = await fields.upsert(
        CustomFieldDef(
          id: 'mine',
          key: kDanceOrganiserLevelFieldKey,
          label: 'Mine',
          type: CustomFieldType.text,
        ),
        at: now,
      );
      final imp = importer([_row(lvl: 2)]);
      final r = await imp.commit(
        await imp.plan(bytes),
        now: now,
        newId: _ids(),
      );
      final created = await fields.getById(r.createdFieldId!);
      expect(created!.key, '${kDanceOrganiserLevelFieldKey}_2');
    });

    test('a collection is matched to a published source or created', () async {
      await sources.upsert(
        PublishedSource(id: 'book', title: 'Sample Book'),
        at: now,
      );
      final imp = importer([
        _row(title: 'A', collection: 'sample book'),
        _row(title: 'B', collection: 'Other Book'),
      ]);
      final r = await imp.commit(
        await imp.plan(bytes),
        now: now,
        newId: _ids(),
      );
      final all = await dances.listAll();
      final a = all.firstWhere((d) => d.title == 'A');
      final b = all.firstWhere((d) => d.title == 'B');
      expect(a.sourceCitations.single.sourceId, 'book');
      expect(r.insertedSourceIds, [b.sourceCitations.single.sourceId]);
    });

    test('undo removes the dances and what the commit created', () async {
      final imp = importer([_row(collection: 'New Book', lvl: 3)]);
      final r = await imp.commit(
        await imp.plan(bytes),
        now: now,
        newId: _ids(),
      );
      expect(await dances.listAll(), hasLength(1));
      await imp.undo(r);
      expect(await dances.listAll(), isEmpty);
      expect(await fields.listAll(), isEmpty);
      expect(await sources.listAll(), isEmpty);
    });
  });
}

class _NoDances implements DanceRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoChoreographers implements ChoreographerRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
