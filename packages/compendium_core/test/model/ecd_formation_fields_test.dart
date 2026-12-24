import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

final _at = DateTime.utc(2026, 1, 2);

Dance _dance(Formation formation, {DanceForm form = DanceForm.ecd}) => Dance(
  id: 'd1',
  title: 'A Test Dance',
  form: form,
  formation: formation,
  createdAt: _at,
  updatedAt: _at,
);

/// Three couples in longways, the second improper: more than the shape says.
final _secondImproper = EcdFormationFields(
  shape: EcdSetShape.longways,
  setSize: EcdSetSize.of(3),
  unit: EcdSetUnit.couple,
  minorSet: EcdMinorSet.none,
  improperCouples: const [2],
);

void main() {
  group('read from a shape', () {
    test('every shape English offers reads back to itself, proper and '
        'improper, and stores no fields', () {
      for (final shape in ecdFormationShapes) {
        for (final improper in [false, true]) {
          for (final detail in [null, 'Becket', 'Becket CCW; a note', 'x']) {
            final formation = Formation(
              shape,
              improper: improper,
              detail: detail,
            );
            final fields = formation.fields;
            expect(fields.derivedShape, shape, reason: '$formation');
            expect(fields.improper, improper, reason: '$formation');
            expect(fields.agreesWith(formation), isTrue, reason: '$formation');
            expect(
              Formation(
                shape,
                improper: improper,
                detail: detail,
                fieldsJson: fields.encode(),
              ).normalizedEcd(),
              formation,
              reason: 'fields that add nothing are not kept: $formation',
            );
          }
        }
      }
    });

    test('states no more than the shape does (ADR-009 D7)', () {
      final duple = const Formation(
        FormationShape.dupleMinor,
        improper: true,
      ).fields;
      expect(duple.improperCouples, [1]);
      expect(duple.improperUnstated, isFalse);
      expect(duple.minorSet, EcdMinorSet.two);

      final triplet = const Formation(
        FormationShape.threeCoupleLongways,
        improper: true,
      ).fields;
      expect(triplet.improperCouples, isEmpty);
      expect(triplet.improperUnstated, isTrue);

      final becket = const Formation(
        FormationShape.longways,
        detail: 'Becket CCW; a note',
      ).fields;
      expect(becket.becket, EcdBecket.counterclockwise);
      expect(becket.minorSet, EcdMinorSet.unspecified);

      final contra = const Formation(FormationShape.fourFaceFour).fields;
      expect(contra, EcdFormationFields());
    });
  });

  group('the shape derived from fields (ADR-009 D6)', () {
    EcdFormationFields longways(EcdSetSize size, EcdMinorSet minor) =>
        EcdFormationFields(
          shape: EcdSetShape.longways,
          setSize: size,
          unit: EcdSetUnit.couple,
          minorSet: minor,
        );

    test('a set no shape names', () {
      expect(
        longways(EcdSetSize.of(8), EcdMinorSet.none).derivedShape,
        FormationShape.longways,
      );
      expect(
        longways(EcdSetSize.many, EcdMinorSet.four).derivedShape,
        FormationShape.longways,
      );
      expect(
        EcdFormationFields(
          shape: EcdSetShape.circle,
          unit: EcdSetUnit.trio,
          sicilian: true,
        ).derivedShape,
        FormationShape.other,
      );
    });

    test('a blank minor set reads as a duple minor and stays recorded as '
        'blank; an unstated one does not (D8)', () {
      final blank = longways(EcdSetSize.many, EcdMinorSet.none);
      expect(blank.derivedShape, FormationShape.dupleMinor);
      expect(_dance(blank.toFormation()).formation.fields, blank);
      expect(
        longways(EcdSetSize.many, EcdMinorSet.unspecified).derivedShape,
        FormationShape.longways,
      );
    });
  });

  group('a dance', () {
    test('keeps fields that say more; the improper flag is English only', () {
      final formation = _secondImproper.toFormation(detail: 'a note');
      expect(formation.shape, FormationShape.threeCoupleLongways);
      expect(formation.improper, isTrue);
      expect(_dance(formation).formation.ecdFields, _secondImproper);
      expect(
        _dance(formation, form: DanceForm.contra).formation.improper,
        isFalse,
      );
    });

    test('goes by its shape when a build without the fields has changed it, '
        'and the next edit here drops them', () {
      for (final (shape, improper) in [
        (FormationShape.square, true),
        (FormationShape.threeCoupleLongways, false),
      ]) {
        final stale = _dance(
          Formation(
            shape,
            improper: improper,
            fieldsJson: _secondImproper.encode(),
          ),
        ).formation;
        // Kept as received, so this device still holds the sender's body.
        expect(stale.ecdFields, _secondImproper);
        final plain = Formation(shape, improper: improper);
        expect(stale.fields, plain.fields);
        expect(stale.normalizedEcd(), plain);
      }
    });

    test('a Becket keeps its words for a build without the fields, and a '
        'change of them wins', () {
      final fields = EcdFormationFields(
        shape: EcdSetShape.longways,
        setSize: EcdSetSize.of(4),
        unit: EcdSetUnit.couple,
        minorSet: EcdMinorSet.none,
        becket: EcdBecket.counterclockwise,
      );
      final formation = fields.toFormation(detail: 'a note');
      expect(formation.detail, 'Becket CCW; a note');
      expect(ecdDetailBeyondFields(formation.detail), 'a note');
      expect(_dance(formation).formation.ecdFields, fields);
      for (final detail in ['Becket; a note', 'a note', null]) {
        final changed = Formation(
          formation.shape,
          detail: detail,
          fieldsJson: fields.encode(),
        );
        expect(changed.fields, isNot(fields), reason: '$detail');
        expect(changed.normalizedEcd().ecdFields, isNull, reason: '$detail');
      }
      // The rest of the detail is the caller's own to change.
      expect(
        Formation(
          formation.shape,
          detail: 'Becket CCW; another',
          fieldsJson: fields.encode(),
        ).normalizedEcd().ecdFields,
        fields,
      );
    });

    test('a Becket on a shape other than a longways is kept', () {
      final fields = EcdFormationFields(
        shape: EcdSetShape.circle,
        unit: EcdSetUnit.couple,
        becket: EcdBecket.unspecified,
      );
      expect(_dance(fields.toFormation()).formation.ecdFields, fields);
    });
  });

  group('an edit', () {
    test('of proper or improper names the 1s of a duple minor only', () {
      final duple = EcdFormationFields.ofFormation(
        const Formation(FormationShape.dupleMinor),
      );
      expect(duple.withImproper(true).improperCouples, [1]);
      final three = _secondImproper.withImproper(false);
      expect(three.improper, isFalse);
      expect(three.withImproper(true).improperUnstated, isTrue);
      expect(three.withImproper(true).improperCouples, isEmpty);
      expect(_secondImproper.withImproper(true), _secondImproper);
    });

    test('of the Becket words is read where the words speak', () {
      final eight = EcdFormationFields(
        shape: EcdSetShape.longways,
        setSize: EcdSetSize.of(8),
      );
      expect(
        eight.withBecketOf('Becket CCW').becket,
        EcdBecket.counterclockwise,
      );
      expect(eight.withBecketOf('Becket CCW').withBecketOf('x').becket, isNull);
      // A direction the words cannot say is not taken from them.
      final unstated = eight.copyWith(becket: () => EcdBecket.unspecified);
      expect(unstated.withBecketOf('Becket').becket, EcdBecket.unspecified);
      // On a numbered set's own shape they are only words.
      expect(_secondImproper.withBecketOf('Becket').becket, isNull);
    });

    test('of the Becket replaces the words and keeps the rest', () {
      expect(
        ecdDetailWithBecket('a note', EcdBecket.clockwise),
        'Becket; a note',
      );
      expect(
        ecdDetailWithBecket('Becket; a note', EcdBecket.counterclockwise),
        'Becket CCW; a note',
      );
      expect(ecdDetailWithBecket('Becket CCW', null), isNull);
      expect(ecdDetailWithBecket(null, EcdBecket.unspecified), 'Becket');
    });
  });

  test('a set of trios or single dancers is named by its set', () {
    FormationShape named(
      EcdSetShape shape,
      EcdSetUnit unit, {
      bool s = false,
    }) => EcdFormationFields(shape: shape, unit: unit, sicilian: s).namedShape;
    expect(named(EcdSetShape.circle, EcdSetUnit.trio), FormationShape.circle);
    expect(
      named(EcdSetShape.circle, EcdSetUnit.trio, s: true),
      FormationShape.sicilianCircle,
    );
    expect(
      named(EcdSetShape.longways, EcdSetUnit.person),
      FormationShape.longways,
    );
    expect(_secondImproper.namedShape, FormationShape.threeCoupleLongways);
  });

  group('a source that says less (D9)', () {
    final existing = _secondImproper.toFormation(detail: 'a note');

    test('leaves what the dance states, where the shape still agrees', () {
      const plain = Formation(
        FormationShape.threeCoupleLongways,
        improper: true,
      );
      final kept = plain.keepingFieldsOf(existing);
      expect(kept.ecdFields, _secondImproper);
      expect(kept.detail, isNull, reason: 'the rest is the source\'s');
      const proper = Formation(FormationShape.threeCoupleLongways);
      expect(proper.keepingFieldsOf(existing), proper);
      const square = Formation(FormationShape.square, improper: true);
      expect(square.keepingFieldsOf(existing), square);
    });

    test('does not bring back fields the dance was ignoring', () {
      final stale = Formation(
        FormationShape.square,
        improper: true,
        fieldsJson: _secondImproper.encode(),
      );
      const triplet = Formation(
        FormationShape.threeCoupleLongways,
        improper: true,
      );
      expect(triplet.keepingFieldsOf(stale), triplet);
    });

    test('keeps fields only a newer build can read, while the formation is '
        'otherwise the same', () {
      const newer = Formation(
        FormationShape.other,
        fieldsJson: '{"shape":"hexagon"}',
      );
      const noted = Formation(FormationShape.other, detail: 'a note');
      expect(noted.keepingFieldsOf(newer).fieldsJson, newer.fieldsJson);
      const square = Formation(FormationShape.square);
      expect(square.keepingFieldsOf(newer), square);
    });

    test('changes only what the source states beyond its shape', () {
      final was = EcdFormationFields(
        shape: EcdSetShape.longways,
        setSize: EcdSetSize.of(8),
        unit: EcdSetUnit.couple,
        minorSet: EcdMinorSet.none,
        becket: EcdBecket.counterclockwise,
        permutation: '21',
      );
      final becket = EcdFormationFields(
        shape: EcdSetShape.longways,
        setSize: EcdSetSize.many,
        unit: EcdSetUnit.couple,
        minorSet: EcdMinorSet.two,
        becket: EcdBecket.counterclockwise,
      );
      final kept = becket.toFormation().keepingFieldsOf(was.toFormation());
      expect(kept.ecdFields, was.copyWith(minorSet: EcdMinorSet.two));
      expect(kept.detail, 'Becket CCW');
    });

    test('an unstated Becket direction does not replace a stated one', () {
      EcdFormationFields becket(EcdBecket direction, EcdMinorSet minor) =>
          EcdFormationFields(
            shape: EcdSetShape.longways,
            setSize: EcdSetSize.many,
            unit: EcdSetUnit.couple,
            minorSet: minor,
            becket: direction,
          );
      final was = becket(EcdBecket.clockwise, EcdMinorSet.three);
      final source = becket(EcdBecket.unspecified, EcdMinorSet.two);
      expect(
        source.toFormation().keepingFieldsOf(was.toFormation()).ecdFields,
        becket(EcdBecket.clockwise, EcdMinorSet.two),
      );
    });

    test('a Becket of no stated direction takes none from a set of another '
        'shape', () {
      EcdFormationFields becket(EcdSetShape shape, EcdBecket way) =>
          EcdFormationFields(
            shape: shape,
            unit: EcdSetUnit.couple,
            minorSet: EcdMinorSet.two,
            becket: way,
          );
      final source = becket(
        EcdSetShape.longways,
        EcdBecket.unspecified,
      ).toFormation();
      final circle = becket(
        EcdSetShape.circle,
        EcdBecket.counterclockwise,
      ).toFormation();
      expect(source.keepingFieldsOf(circle), source);
    });

    test('a source with fields of its own does not replace ones only a newer '
        'build can read', () {
      const newer = Formation(
        FormationShape.longways,
        fieldsJson: '{"shape":"zigzag"}',
      );
      final own = EcdFormationFields(
        shape: EcdSetShape.longways,
        setSize: EcdSetSize.of(8),
      ).toFormation();
      expect(own.keepingFieldsOf(newer).fieldsJson, newer.fieldsJson);
    });

    test('fields a source states against its own shape count for nothing', () {
      final stale = Formation(
        FormationShape.threeCoupleLongways,
        improper: true,
        fieldsJson: EcdFormationFields(shape: EcdSetShape.circle).encode(),
      );
      expect(stale.keepingFieldsOf(existing).ecdFields, _secondImproper);
    });

    test('a circle of trios becoming lines is no longer Sicilian', () {
      EcdFormationFields trios(EcdSetShape shape, {bool sicilian = false}) =>
          EcdFormationFields(
            shape: shape,
            unit: EcdSetUnit.trio,
            sicilian: sicilian,
            permutation: '21',
          );
      final merged = trios(EcdSetShape.longways).toFormation().keepingFieldsOf(
        trios(EcdSetShape.circle, sicilian: true).toFormation(),
      );
      expect(merged.ecdFields, trios(EcdSetShape.longways));
    });

    test('couples a source names replace the ones the dance named', () {
      final own = EcdFormationFields(
        shape: EcdSetShape.longways,
        setSize: EcdSetSize.of(3),
        unit: EcdSetUnit.couple,
        minorSet: EcdMinorSet.none,
        improperCouples: const [3],
      ).toFormation();
      expect(own.keepingFieldsOf(existing), own);
    });
  });

  test('the couples a numbered set is too small to have', () {
    EcdFormationFields set(EcdSetSize size) => EcdFormationFields(
      setSize: size,
      improperCouples: const [2, 5, 6],
      permutation: '51432',
    );
    expect(set(EcdSetSize.of(4)).improperCouplesBeyondSet, [5, 6]);
    expect(set(EcdSetSize.of(3)).finishingCouplesBeyondSet, [4, 5]);
    expect(set(EcdSetSize.of(6)).improperCouplesBeyondSet, isEmpty);
    expect(set(EcdSetSize.of(5)).finishingCouplesBeyondSet, isEmpty);
    for (final size in [EcdSetSize.many, EcdSetSize.unspecified]) {
      expect(set(size).improperCouplesBeyondSet, isEmpty);
      expect(set(size).finishingCouplesBeyondSet, isEmpty);
    }
  });

  group('JSON', () {
    test('round-trips every field', () {
      final all = EcdFormationFields(
        shape: EcdSetShape.longways,
        setSize: EcdSetSize.of(4),
        unit: EcdSetUnit.couple,
        minorSet: EcdMinorSet.none,
        improperCouples: const [3, 1, 3],
        becket: EcdBecket.unspecified,
        sicilian: true,
        permutation: '3142',
      );
      expect(all.improperCouples, [1, 3]);
      expect(EcdFormationFields.tryDecode(all.encode()), all);
      expect(EcdFormationFields().toJson(), isEmpty);
      expect(
        EcdFormationFields.tryFromJson(const <String, Object?>{}),
        EcdFormationFields(),
      );
    });

    test('a value this build cannot read is no fields at all', () {
      for (final raw in <Object?>[
        null,
        'longways',
        {'shape': 'hexagon'},
        {'setSize': 0},
        {'setSize': 100},
        {'minorSet': '5'},
        {'becket': 'sideways'},
        {
          'improperCouples': [0],
        },
        {
          'improperCouples': ['1'],
        },
        {'permutation': '1123'},
        {'sicilian': 'yes'},
        {'shape': 'longways', 'someNewerField': 1},
      ]) {
        expect(EcdFormationFields.tryFromJson(raw), isNull, reason: '$raw');
      }
      expect(EcdFormationFields.tryDecode('{not json'), isNull);
    });

    test('a value that cannot be stored costs the fields, not the dance or '
        'the file', () {
      Object? nested = 1;
      for (var i = 0; i < 5000; i++) {
        nested = {'n': nested};
      }
      for (final raw in <Object?>[
        nested,
        {'n': double.infinity},
        'text',
        [1],
      ]) {
        expect(storedEcdFields(raw), isNull);
      }
      // Text is normalised as synced text is.
      expect(storedEcdFields({'n': 'e\u0301'}), '{"n":"\u00e9"}');
      expect(storedEcdFields({'b': 1, 'a': 2}), '{"a":2,"b":1}');
    });

    test('an archive carries them, stamped v10 only when a dance has them', () {
      CompendiumArchive archive(Formation formation) =>
          CompendiumArchive(exportedAt: _at, dances: [_dance(formation)]);
      final without = archive(const Formation(FormationShape.dupleMinor));
      expect(requiredSchemaVersion(without), lessThan(10));
      expect(encodeArchive(without), isNot(contains('"fields"')));

      final carried = archive(_secondImproper.toFormation());
      expect(requiredSchemaVersion(carried), 10);
      final read = decodeArchive(encodeArchive(carried));
      expect(read.errors, isEmpty);
      expect(read.archive.dances.single.formation.ecdFields, _secondImproper);
    });
  });
}
