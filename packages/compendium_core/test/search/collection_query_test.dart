import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

void main() {
  final tagField = CustomFieldDef(
    id: 'diff',
    key: 'difficulty',
    label: 'Difficulty',
    type: CustomFieldType.choice,
    choices: const ['easy', 'hard'],
  );
  final flagField = CustomFieldDef(
    id: 'teach',
    key: 'needsTeaching',
    label: 'Needs teaching',
    type: CustomFieldType.boolean,
  );
  final noteField = CustomFieldDef(
    id: 'note',
    key: 'notes',
    label: 'Notes',
    type: CustomFieldType.text,
    searchable: true,
  );
  final levelField = CustomFieldDef(
    id: 'level',
    key: 'diffLevel',
    label: 'Difficulty level',
    type: CustomFieldType.number,
    searchable: true,
  );
  final defs = [tagField, flagField, noteField, levelField];

  group('collectionSortFromName', () {
    test('round-trips every persistable sort via .name', () {
      for (final sort in CollectionSort.values) {
        if (sort == CollectionSort.relevance) continue;
        expect(collectionSortFromName(sort.name), sort);
      }
    });

    test('maps relevance to null (never a saved default)', () {
      expect(collectionSortFromName(CollectionSort.relevance.name), isNull);
    });

    test('returns null for null, non-strings, and unknown names', () {
      expect(collectionSortFromName(null), isNull);
      expect(collectionSortFromName(3), isNull);
      expect(collectionSortFromName('not-a-sort'), isNull);
    });
  });

  group('buildCollectionFilter', () {
    test('empty query matches everything (AndFilter([]))', () {
      final f = buildCollectionFilter(
        ftsText: '',
        facets: FacetSelections(),
        defs: defs,
      );
      expect(f, isA<AndFilter>());
      expect((f as AndFilter).children, isEmpty);
    });

    test('full-text only yields a bare FullTextFilter', () {
      final f = buildCollectionFilter(
        ftsText: '  petronella  ',
        facets: FacetSelections(),
        defs: defs,
      );
      expect(f, isA<FullTextFilter>());
      expect((f as FullTextFilter).query, 'petronella');
    });

    test('defaults full-text scope to Omni and preserves explicit scopes', () {
      final omni =
          buildCollectionFilter(
                ftsText: 'swing',
                facets: FacetSelections(),
                defs: defs,
              )
              as FullTextFilter;
      final title =
          buildCollectionFilter(
                ftsText: 'swing',
                facets: FacetSelections(),
                defs: defs,
                scope: FullTextScope.title,
              )
              as FullTextFilter;

      expect(omni.scope, FullTextScope.omni);
      expect(title.scope, FullTextScope.title);
      expect(
        isBareFullText(
          ftsText: 'swing',
          facets: FacetSelections(),
          scope: FullTextScope.title,
        ),
        isFalse,
      );
    });

    test('a single facet yields a single leaf', () {
      final facets = FacetSelections()..forms.add(DanceForm.contra);
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<FormFilter>());
      expect((f as FormFilter).form, DanceForm.contra);
    });

    test('different facets AND together', () {
      final facets = FacetSelections()
        ..forms.add(DanceForm.contra)
        ..tagIds.add('t1');
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<AndFilter>());
      final children = (f as AndFilter).children;
      expect(children.whereType<FormFilter>(), hasLength(1));
      expect(children.whereType<TagFilter>(), hasLength(1));
    });

    test('multiple tags AND within the tag facet by default (FIND-14)', () {
      final facets = FacetSelections()
        ..setTag('t1', selected: true)
        ..setTag('t2', selected: true);
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<AndFilter>());
      final children = (f as AndFilter).children;
      expect(children, hasLength(2));
      expect(children.whereType<TagFilter>().map((t) => t.tagId).toSet(), {
        't1',
        't2',
      });
    });

    test('multiple tags OR within the tag facet in "any" mode', () {
      final facets = FacetSelections()
        ..tagIds.addAll(['t1', 't2'])
        ..tagsMatchAll = false;
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<OrFilter>());
      final tags = (f as OrFilter).children.whereType<TagFilter>().toList();
      expect(tags.map((t) => t.tagId).toSet(), {'t1', 't2'});
    });

    test('one tag folds to the bare leaf in either mode', () {
      for (final all in [true, false]) {
        final facets = FacetSelections()
          ..tagIds.add('t1')
          ..tagsMatchAll = all;
        final f = buildCollectionFilter(
          ftsText: '',
          facets: facets,
          defs: defs,
        );
        expect(f, isA<TagFilter>(), reason: 'tagsMatchAll: $all');
      }
    });

    test('Untagged stays an OR alternative to all-of tags (FIND-14)', () {
      final facets = FacetSelections()
        ..untagged = true
        ..tagIds.addAll(['t1', 't2']);
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<OrFilter>());
      final children = (f as OrFilter).children;
      expect(children, hasLength(2));
      expect(children.whereType<UntaggedFilter>(), hasLength(1));
      final all = children.whereType<AndFilter>().single;
      expect(all.children.whereType<TagFilter>().map((t) => t.tagId).toSet(), {
        't1',
        't2',
      });
    });

    test('Untagged alone folds to the bare leaf', () {
      final facets = FacetSelections()..untagged = true;
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<UntaggedFilter>());
    });

    test('Untagged ORs with selected tags in one group (issue #1422)', () {
      final facets = FacetSelections()
        ..untagged = true
        ..tagIds.addAll(['t1', 't2'])
        ..tagsMatchAll = false;
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<OrFilter>());
      final children = (f as OrFilter).children;
      expect(children.whereType<UntaggedFilter>(), hasLength(1));
      expect(children.whereType<TagFilter>().map((t) => t.tagId).toSet(), {
        't1',
        't2',
      });
      expect(children, hasLength(3));
    });

    test('Untagged ANDs with other facets (issue #1422)', () {
      final facets = FacetSelections()
        ..untagged = true
        ..forms.add(DanceForm.contra);
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<AndFilter>());
      final children = (f as AndFilter).children;
      expect(children.whereType<FormFilter>(), hasLength(1));
      expect(children.whereType<UntaggedFilter>(), hasLength(1));
      expect(children.whereType<OrFilter>(), isEmpty);
    });

    test(
      'called-status selections are scoped and both values are unrestricted',
      () {
        final facets = FacetSelections()..callStatuses.add(true);
        final f = buildCollectionFilter(
          ftsText: '',
          facets: facets,
          defs: defs,
          callerFilter: '  Alice ',
          performedOnly: true,
          requireEventDate: true,
        );
        expect(f, isA<CalledFilter>());
        final called = f as CalledFilter;
        expect(called.called, isTrue);
        expect(called.callerFilter, '  Alice ');
        expect(called.performedOnly, isTrue);
        expect(called.requireEventDate, isTrue);

        facets.callStatuses.add(false);
        facets.forms.add(DanceForm.contra);
        facets.tagIds.add('t1');
        final both = buildCollectionFilter(
          ftsText: '',
          facets: facets,
          defs: defs,
          callerFilter: 'Alice',
          performedOnly: true,
        );
        expect(both, isA<AndFilter>());
        final bothChildren = (both as AndFilter).children;
        expect(bothChildren.whereType<FormFilter>(), hasLength(1));
        expect(bothChildren.whereType<CalledFilter>(), isEmpty);
      },
    );

    group('calling-history scopes (N1-H2)', () {
      final grange = VenueKey.typed('Grange');
      final today = DateTime.utc(2026, 10, 30);

      CalledFilter built(FacetSelections facets) =>
          buildCollectionFilter(
                ftsText: '',
                facets: facets,
                defs: defs,
                today: today,
              )
              as CalledFilter;

      test('the venue and window ride on the one chosen polarity', () {
        final facets = FacetSelections()
          ..callStatuses.add(false)
          ..setHistoryVenue(grange, label: 'Grange')
          ..setHistoryMonths(3);
        final called = built(facets);
        expect(called.called, isFalse);
        expect(called.venue, grange);
        expect(called.since, DateTime.utc(2026, 7, 30));
      });

      test('with neither or both polarities a scope changes no result', () {
        final scoped = FacetSelections()
          ..setHistoryVenue(grange, label: 'Grange')
          ..setHistoryMonths(3);
        final plain = FacetSelections();
        for (final polarities in [
          <bool>{},
          <bool>{true, false},
        ]) {
          scoped.callStatuses
            ..clear()
            ..addAll(polarities);
          plain.callStatuses
            ..clear()
            ..addAll(polarities);
          expect(
            buildCollectionFilter(
              ftsText: '',
              facets: scoped,
              defs: defs,
              today: today,
            ),
            _sameFilterAs(
              buildCollectionFilter(
                ftsText: '',
                facets: plain,
                defs: defs,
                today: today,
              ),
            ),
          );
          // The scopes stay set, inert: out of the count and out of isEmpty.
          expect(scoped.hasHistoryScope, isTrue);
          expect(scoped.activeScopeCount, 0);
          expect(scoped.activeCount, plain.activeCount);
        }
        expect(scoped.isEmpty, isFalse, reason: 'both polarities are chosen');
        scoped.callStatuses.clear();
        expect(scoped.isEmpty, isTrue);
        expect(scoped.activeCount, 0);
      });

      test('an applying scope counts once each, in the total too', () {
        final facets = FacetSelections()..callStatuses.add(true);
        expect(facets.activeCount, 1);
        facets.setHistoryVenue(grange, label: 'Grange');
        expect(facets.activeCount, 2);
        facets.setHistoryMonths(1);
        expect(facets.activeCount, 3);
        // A window is one scope, whichever way it was chosen.
        facets.setHistorySince(DateTime(2026, 1, 5));
        expect(facets.activeCount, 3);
        expect(facets.activeScopeCount, 2);
      });

      test('1 month is one calendar month back, not four weeks', () {
        final facets = FacetSelections()
          ..callStatuses.add(true)
          ..setHistoryMonths(1);
        expect(built(facets).since, DateTime.utc(2026, 9, 30));
        expect(
          built(facets).since,
          isNot(today.subtract(const Duration(days: 28))),
        );
      });

      test('calendar months clamp to the shorter month and cross years', () {
        expect(
          calendarMonthsBefore(DateTime.utc(2026, 3, 31), 1),
          DateTime.utc(2026, 2, 28),
        );
        expect(
          calendarMonthsBefore(DateTime.utc(2028, 3, 31), 1),
          DateTime.utc(2028, 2, 29),
        );
        expect(
          calendarMonthsBefore(DateTime.utc(2026, 2, 15), 3),
          DateTime.utc(2025, 11, 15),
        );
        expect(
          calendarMonthsBefore(DateTime.utc(2026, 1, 31), 6),
          DateTime.utc(2025, 7, 31),
        );
      });

      test('the cutoff is a calendar date, whatever time today carries', () {
        final facets = FacetSelections()
          ..callStatuses.add(true)
          ..setHistoryMonths(6);
        final cutoff = facets.historyCutoff(DateTime(2026, 10, 30, 23, 59))!;
        expect(cutoff, DateTime.utc(2026, 4, 30));
        expect(cutoff.isUtc, isTrue);
      });

      test('a chosen date and a preset replace one another', () {
        final facets = FacetSelections()
          ..callStatuses.add(true)
          ..setHistoryMonths(3)
          ..setHistorySince(DateTime(2026, 5, 17, 14));
        expect(facets.historyMonths, isNull);
        expect(built(facets).since, DateTime.utc(2026, 5, 17));
        facets.setHistoryMonths(6);
        expect(facets.historySince, isNull);
      });

      test('clear() and clearing the section drop the scopes', () {
        FacetSelections scoped() => FacetSelections()
          ..callStatuses.add(false)
          ..setHistoryVenue(grange, label: 'Grange')
          ..setHistoryMonths(3);
        expect(scoped()..clear(), _hasNoHistoryState);
        final facets = scoped();
        expect(facets.clearFacets({CollectionFacetIds.callStatus}), isTrue);
        expect(facets, _hasNoHistoryState);
        // A section holding only an inert scope still holds a selection.
        final inert = scoped()..callStatuses.clear();
        expect(inert.hasSelectionFor(CollectionFacetIds.callStatus), isTrue);
        expect(inert.clearFacets({CollectionFacetIds.callStatus}), isTrue);
        expect(inert, _hasNoHistoryState);
      });
    });

    test('a single source facet yields an identity SourceIdFilter leaf', () {
      final facets = FacetSelections()..sourceIds.add('s1');
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<SourceIdFilter>());
      expect((f as SourceIdFilter).sourceId, 's1');
    });

    test('multiple sources OR within the source facet', () {
      final facets = FacetSelections()..sourceIds.addAll(['s1', 's2']);
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<OrFilter>());
      final sources = (f as OrFilter).children
          .whereType<SourceIdFilter>()
          .toList();
      expect(sources.map((s) => s.sourceId).toSet(), {'s1', 's2'});
    });

    test('fts + facets compose into a flat AndFilter', () {
      final facets = FacetSelections()
        ..formations.add(FormationShape.reverseProgressionImproper)
        ..tagIds.addAll(['t1', 't2'])
        ..tagsMatchAll = false;
      final f = buildCollectionFilter(
        ftsText: 'swing',
        facets: facets,
        defs: defs,
      );
      expect(f, isA<AndFilter>());
      final children = (f as AndFilter).children;
      expect(children.whereType<FullTextFilter>(), hasLength(1));
      final formationFilters = children.whereType<FormationFilter>().toList();
      expect(formationFilters, hasLength(1));
      expect(
        formationFilters.single.shape,
        FormationShape.reverseProgressionImproper,
      );
      // The two tags collapse into one OR branch.
      expect(children.whereType<OrFilter>(), hasLength(1));
    });

    test('all-of tags stay flat beside fts and other facets (FIND-14)', () {
      final facets = FacetSelections()
        ..forms.add(DanceForm.contra)
        ..tagIds.addAll(['t1', 't2']);
      final f = buildCollectionFilter(
        ftsText: 'swing',
        facets: facets,
        defs: defs,
      );
      final children = (f as AndFilter).children;
      expect(children, hasLength(4));
      expect(children.whereType<TagFilter>(), hasLength(2));
      expect(children.whereType<AndFilter>(), isEmpty);
    });

    test('choice custom field ORs selected values', () {
      final facets = FacetSelections();
      facets.choiceValues['diff'] = {'easy', 'hard'};
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<OrFilter>());
      final leaves = (f as OrFilter).children.cast<CustomFieldFilter>();
      expect(leaves.map((l) => l.value).toSet(), {'easy', 'hard'});
      expect(leaves.every((l) => l.op == CustomFieldOp.is_), isTrue);
    });

    test('boolean custom field is a single is_ leaf', () {
      final facets = FacetSelections();
      facets.booleanValues['teach'] = true;
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<CustomFieldFilter>());
      expect((f as CustomFieldFilter).value, true);
    });

    test('a single level facet yields a LevelFilter(eq) leaf', () {
      final facets = FacetSelections()
        ..levels.add(DifficultyLevel.intermediateId);
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<LevelFilter>());
      final l = f as LevelFilter;
      expect(l.difficultyLevelId, DifficultyLevel.intermediateId);
      expect(l.op, LevelOp.eq);
    });

    test('multiple levels OR within the level facet', () {
      final facets = FacetSelections()
        ..levels.addAll({
          DifficultyLevel.beginnerId,
          DifficultyLevel.advancedId,
        });
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<OrFilter>());
      final levels = (f as OrFilter).children.whereType<LevelFilter>().toList();
      expect(levels.map((l) => l.difficultyLevelId).toSet(), {
        DifficultyLevel.beginnerId,
        DifficultyLevel.advancedId,
      });
      expect(levels.every((l) => l.op == LevelOp.eq), isTrue);
    });

    test('mixedLevel facet yields a MixedLevelFilter', () {
      final facets = FacetSelections()..mixedLevel = true;
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<MixedLevelFilter>());
      expect((f as MixedLevelFilter).mixed, isTrue);
    });

    test('mixer facet yields a MixerFilter (issue #732)', () {
      final facets = FacetSelections()..mixer = true;
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<MixerFilter>());
      expect((f as MixerFilter).mixer, isTrue);
    });

    test('minRating facet yields a RatingFilter with the chosen floor', () {
      final facets = FacetSelections()..minRating = 4;
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<RatingFilter>());
      expect((f as RatingFilter).minimum, 4);
    });

    test('a tempo range yields one TempoFilter, and counts as one '
        'selection (#2969)', () {
      final facets = FacetSelections();
      expect(facets.hasTempo, isFalse);
      facets.setTempo(min: 110, max: 120);
      expect(facets.isEmpty, isFalse);
      expect(facets.activeCount, 1);
      expect(facets.hasSelectionFor(CollectionFacetIds.tempo), isTrue);
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<TempoFilter>());
      expect(((f as TempoFilter).min, f.max), (110, 120));

      facets.setTempo(max: 120);
      final open = buildCollectionFilter(
        ftsText: '',
        facets: facets,
        defs: defs,
      );
      expect(((open as TempoFilter).min, open.max), (null, 120));

      expect(facets.clearFacets({CollectionFacetIds.tempo}), isTrue);
      expect(facets.hasTempo, isFalse);
      facets.setTempo(min: 100);
      facets.clear();
      expect(facets.hasTempo, isFalse);
      expect(facets.isEmpty, isTrue);
    });

    test('advanced tree ANDs onto the facet leaves', () {
      final facets = FacetSelections()..forms.add(DanceForm.contra);
      final root = BuilderGroup(children: [BuilderFigure(move: 'swing')]);
      final f = buildCollectionFilter(
        ftsText: '',
        facets: facets,
        defs: defs,
        advancedRoot: root,
      );
      expect(f, isA<AndFilter>());
      final children = (f as AndFilter).children;
      expect(children.whereType<FormFilter>(), hasLength(1));
      expect(children.whereType<FigureFilter>(), hasLength(1));
    });

    test(
      'text contains facet composes a CustomFieldFilter with contains op',
      () {
        final facets = FacetSelections();
        facets.textValues['note'] = const TextFacetState(
          op: CustomFieldOp.contains,
          value: 'petronella',
        );
        final f = buildCollectionFilter(
          ftsText: '',
          facets: facets,
          defs: defs,
        );
        expect(f, isA<CustomFieldFilter>());
        final cf = f as CustomFieldFilter;
        expect(cf.op, CustomFieldOp.contains);
        expect(cf.value, 'petronella');
      },
    );

    test('text equals facet composes a CustomFieldFilter with equals op', () {
      final facets = FacetSelections();
      facets.textValues['note'] = const TextFacetState(
        op: CustomFieldOp.equals,
        value: 'exact',
      );
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<CustomFieldFilter>());
      final cf = f as CustomFieldFilter;
      expect(cf.op, CustomFieldOp.equals);
      expect(cf.value, 'exact');
    });

    test('empty text facet value is skipped', () {
      final facets = FacetSelections();
      facets.textValues['note'] = const TextFacetState(
        op: CustomFieldOp.contains,
        value: '  ',
      );
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      // Empty value → skipped → match-all
      expect(f, isA<AndFilter>());
      expect((f as AndFilter).children, isEmpty);
    });

    test('number eq facet composes a CustomFieldFilter with eq op', () {
      final facets = FacetSelections();
      facets.numberValues['level'] = const NumberFacetState(
        op: CustomFieldOp.eq,
        lo: 3,
      );
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<CustomFieldFilter>());
      final cf = f as CustomFieldFilter;
      expect(cf.op, CustomFieldOp.eq);
      expect(cf.value, 3);
    });

    test('number lt facet composes a CustomFieldFilter with lt op', () {
      final facets = FacetSelections();
      facets.numberValues['level'] = const NumberFacetState(
        op: CustomFieldOp.lt,
        lo: 5,
      );
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      final cf = f as CustomFieldFilter;
      expect(cf.op, CustomFieldOp.lt);
      expect(cf.value, 5);
    });

    test('number gt facet composes a CustomFieldFilter with gt op', () {
      final facets = FacetSelections();
      facets.numberValues['level'] = const NumberFacetState(
        op: CustomFieldOp.gt,
        lo: 2,
      );
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      final cf = f as CustomFieldFilter;
      expect(cf.op, CustomFieldOp.gt);
      expect(cf.value, 2);
    });

    test('number between facet composes a [lo, hi] CustomFieldFilter', () {
      final facets = FacetSelections();
      facets.numberValues['level'] = const NumberFacetState(
        op: CustomFieldOp.between,
        lo: 2,
        hi: 7,
      );
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<CustomFieldFilter>());
      final cf = f as CustomFieldFilter;
      expect(cf.op, CustomFieldOp.between);
      expect(cf.value, [2, 7]);
    });

    test('incomplete between (hi is null) is skipped', () {
      final facets = FacetSelections();
      facets.numberValues['level'] = const NumberFacetState(
        op: CustomFieldOp.between,
        lo: 2,
      );
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      // Incomplete between → skipped → match-all
      expect(f, isA<AndFilter>());
      expect((f as AndFilter).children, isEmpty);
    });

    test('text facet ANDs with a form facet', () {
      final facets = FacetSelections()..forms.add(DanceForm.contra);
      facets.textValues['note'] = const TextFacetState(
        op: CustomFieldOp.contains,
        value: 'swing',
      );
      final f = buildCollectionFilter(ftsText: '', facets: facets, defs: defs);
      expect(f, isA<AndFilter>());
      final children = (f as AndFilter).children;
      expect(children.whereType<FormFilter>(), hasLength(1));
      expect(children.whereType<CustomFieldFilter>(), hasLength(1));
    });
  });

  group('buildCollectionFilter — calling-history inputs (characterization)', () {
    // These pin what the host passes in (callerFilter, performedOnly,
    // requireEventDate, tracking) and the `today` default, before the
    // translator moves into compendium_core (#2325). They were not asserted
    // anywhere: `built()` above always uses the defaults.
    CalledFilter calledWith({
      String? callerFilter,
      bool performedOnly = false,
      bool requireEventDate = false,
      CallingHistoryTracking tracking = CallingHistoryTracking.defaults,
      DateTime? today,
      int? months,
    }) {
      final facets = FacetSelections()..callStatuses.add(true);
      if (months != null) facets.setHistoryMonths(months);
      return buildCollectionFilter(
            ftsText: '',
            facets: facets,
            defs: defs,
            callerFilter: callerFilter,
            performedOnly: performedOnly,
            requireEventDate: requireEventDate,
            tracking: tracking,
            today: today,
          )
          as CalledFilter;
    }

    test(
      'callerFilter, performedOnly and requireEventDate reach CalledFilter',
      () {
        final called = calledWith(
          callerFilter: 'Ada',
          performedOnly: true,
          requireEventDate: true,
        );
        expect(called.callerFilter, 'Ada');
        expect(called.performedOnly, isTrue);
        expect(called.requireEventDate, isTrue);

        final plain = calledWith();
        expect(plain.callerFilter, isNull);
        expect(plain.performedOnly, isFalse);
        expect(plain.requireEventDate, isFalse);
      },
    );

    test('tracking reaches CalledFilter unchanged', () {
      const tracking = CallingHistoryTracking(
        recencyRequireEventDate: true,
        recencyRequirePerformed: true,
      );
      expect(calledWith(tracking: tracking).tracking, tracking);
      expect(calledWith().tracking, CallingHistoryTracking.defaults);
    });

    test('Collection never sets currentProgramId', () {
      expect(calledWith().currentProgramId, isNull);
    });

    test(
      'without `today`, the window is counted back from the clock at build time',
      () {
        // Bracket the call with two clock reads so the assertion holds at any
        // date and in any zone, including across midnight.
        final before = DateTime.now();
        final since = calledWith(months: 3).since;
        final after = DateTime.now();
        expect(since, isNotNull);
        expect(since!.isUtc, isTrue);
        expect(since.hour, 0);
        expect(
          since,
          anyOf(
            calendarMonthsBefore(before, 3),
            calendarMonthsBefore(after, 3),
          ),
        );
      },
    );
  });

  group('availableCollectionSorts', () {
    test(
      'Best match is offered first, and only for a bare full-text query',
      () {
        expect(availableCollectionSorts(bareFullText: true), [
          CollectionSort.relevance,
          CollectionSort.title,
          CollectionSort.author,
          CollectionSort.recentlyAdded,
          CollectionSort.lastCalled,
        ]);
        expect(availableCollectionSorts(bareFullText: false), [
          CollectionSort.title,
          CollectionSort.author,
          CollectionSort.recentlyAdded,
          CollectionSort.lastCalled,
        ]);
      },
    );
  });

  group('buildCollectionFilter — By phrase', () {
    test('empty selections add no branch', () {
      final f = buildCollectionFilter(
        ftsText: '',
        facets: FacetSelections(),
        defs: defs,
        byPhrase: ByPhraseSelections(),
      );
      expect(f, isA<AndFilter>());
      expect((f as AndFilter).children, isEmpty);
    });

    test('a single "match" move yields a sectioned FigureFilter leaf', () {
      final bp = ByPhraseSelections();
      bp.match['A1'] = ['petronella'];
      final f = buildCollectionFilter(
        ftsText: '',
        facets: FacetSelections(),
        defs: defs,
        byPhrase: bp,
      );
      expect(f, isA<FigureFilter>());
      final leaf = (f as FigureFilter).query as FigureLeaf;
      expect(leaf.move, 'petronella');
      expect(leaf.section, 'A1');
    });

    test('a single "do not match" move yields NotFilter(FigureFilter)', () {
      final bp = ByPhraseSelections();
      bp.exclude['B1'] = ['balance'];
      final f = buildCollectionFilter(
        ftsText: '',
        facets: FacetSelections(),
        defs: defs,
        byPhrase: bp,
      );
      expect(f, isA<NotFilter>());
      final inner = (f as NotFilter).child as FigureFilter;
      final leaf = inner.query as FigureLeaf;
      expect(leaf.move, 'balance');
      expect(leaf.section, 'B1');
    });

    test('multiple "match" moves in one phrase AND (each a positive leaf)', () {
      final bp = ByPhraseSelections();
      bp.match['A1'] = ['petronella', 'balance'];
      final f = buildCollectionFilter(
        ftsText: '',
        facets: FacetSelections(),
        defs: defs,
        byPhrase: bp,
      );
      expect(f, isA<AndFilter>());
      final figs = (f as AndFilter).children.whereType<FigureFilter>().toList();
      expect(figs, hasLength(2));
      expect(
        figs.every((x) => (x.query as FigureLeaf).section == 'A1'),
        isTrue,
      );
    });

    test('match + exclude across phrases all AND together', () {
      final bp = ByPhraseSelections();
      bp.match['A1'] = ['petronella'];
      bp.exclude['B1'] = ['balance'];
      final f = buildCollectionFilter(
        ftsText: '',
        facets: FacetSelections(),
        defs: defs,
        byPhrase: bp,
      );
      expect(f, isA<AndFilter>());
      final children = (f as AndFilter).children;
      expect(children.whereType<FigureFilter>(), hasLength(1));
      expect(children.whereType<NotFilter>(), hasLength(1));
    });

    test('by-phrase composes with a facet and full text', () {
      final facets = FacetSelections()..forms.add(DanceForm.contra);
      final bp = ByPhraseSelections();
      bp.match['A1'] = ['petronella'];
      final f = buildCollectionFilter(
        ftsText: 'reel',
        facets: facets,
        defs: defs,
        byPhrase: bp,
      );
      expect(f, isA<AndFilter>());
      final children = (f as AndFilter).children;
      expect(children.whereType<FullTextFilter>(), hasLength(1));
      expect(children.whereType<FormFilter>(), hasLength(1));
      expect(children.whereType<FigureFilter>(), hasLength(1));
    });

    test('blank move ids are skipped', () {
      final bp = ByPhraseSelections();
      bp.match['A1'] = ['   '];
      bp.exclude['B1'] = [''];
      final f = buildCollectionFilter(
        ftsText: '',
        facets: FacetSelections(),
        defs: defs,
        byPhrase: bp,
      );
      expect(f, isA<AndFilter>());
      expect((f as AndFilter).children, isEmpty);
    });
  });

  group('isBareFullText', () {
    test('true for text with no facets/advanced', () {
      expect(isBareFullText(ftsText: 'Al', facets: FacetSelections()), isTrue);
    });

    test('false when a facet is selected', () {
      final facets = FacetSelections()..forms.add(DanceForm.contra);
      expect(isBareFullText(ftsText: 'swing', facets: facets), isFalse);
    });

    test('false when the text is empty', () {
      expect(
        isBareFullText(ftsText: '   ', facets: FacetSelections()),
        isFalse,
      );
    });

    test('false when an advanced condition is present', () {
      final root = BuilderGroup(children: [BuilderFigure(move: 'swing')]);
      expect(
        isBareFullText(
          ftsText: 'swing',
          facets: FacetSelections(),
          advancedRoot: root,
        ),
        isFalse,
      );
    });

    test('false when a by-phrase constraint is present', () {
      final bp = ByPhraseSelections();
      bp.match['A1'] = ['petronella'];
      expect(
        isBareFullText(
          ftsText: 'swing',
          facets: FacetSelections(),
          byPhrase: bp,
        ),
        isFalse,
      );
    });

    test('false when a text custom-field facet is active', () {
      final facets = FacetSelections();
      facets.textValues['note'] = const TextFacetState(
        op: CustomFieldOp.contains,
        value: 'swing',
      );
      expect(isBareFullText(ftsText: 'swing', facets: facets), isFalse);
    });

    test('false when a number custom-field facet is active', () {
      final facets = FacetSelections();
      facets.numberValues['level'] = const NumberFacetState(
        op: CustomFieldOp.eq,
        lo: 3,
      );
      expect(isBareFullText(ftsText: 'swing', facets: facets), isFalse);
    });

    // --- effective-facet correctness (fix for isEmpty / isBareFullText) -----

    test(
      'whitespace-only text facet is NOT counted as active (isEmpty = true)',
      () {
        final facets = FacetSelections();
        facets.textValues['note'] = const TextFacetState(
          op: CustomFieldOp.contains,
          value: '   ',
        );
        expect(facets.isEmpty, isTrue);
      },
    );

    test('non-empty text facet IS counted as active (isEmpty = false)', () {
      final facets = FacetSelections();
      facets.textValues['note'] = const TextFacetState(
        op: CustomFieldOp.contains,
        value: 'swing',
      );
      expect(facets.isEmpty, isFalse);
    });

    test('between with no hi is NOT counted as active (isEmpty = true for '
        'number facet)', () {
      final facets = FacetSelections();
      facets.numberValues['level'] = const NumberFacetState(
        op: CustomFieldOp.between,
        lo: 2,
      );
      expect(facets.isEmpty, isTrue);
    });

    test('complete between IS counted as active (isEmpty = false)', () {
      final facets = FacetSelections();
      facets.numberValues['level'] = const NumberFacetState(
        op: CustomFieldOp.between,
        lo: 2,
        hi: 7,
      );
      expect(facets.isEmpty, isFalse);
    });

    test('level and mixedLevel facets count toward isEmpty', () {
      final withLevel = FacetSelections()
        ..levels.add(DifficultyLevel.beginnerId);
      expect(withLevel.isEmpty, isFalse);
      final withMixed = FacetSelections()..mixedLevel = true;
      expect(withMixed.isEmpty, isFalse);
    });

    test('mixer facet counts toward isEmpty (issue #732)', () {
      final withMixer = FacetSelections()..mixer = true;
      expect(withMixer.isEmpty, isFalse);
    });

    test('minRating facet counts toward isEmpty and clear() resets it', () {
      final facets = FacetSelections()..minRating = 3;
      expect(facets.isEmpty, isFalse);
      facets.clear();
      expect(facets.minRating, isNull);
      expect(facets.isEmpty, isTrue);
    });

    test('clear() resets level and mixedLevel facets', () {
      final facets = FacetSelections()
        ..levels.add(DifficultyLevel.advancedId)
        ..mixedLevel = false;
      expect(facets.isEmpty, isFalse);
      facets.clear();
      expect(facets.levels, isEmpty);
      expect(facets.mixedLevel, isNull);
      expect(facets.isEmpty, isTrue);
    });

    test('clear() resets mixer facet (issue #732)', () {
      final facets = FacetSelections()..mixer = true;
      expect(facets.isEmpty, isFalse);
      facets.clear();
      expect(facets.mixer, isNull);
      expect(facets.isEmpty, isTrue);
    });

    test('untagged counts toward isEmpty and clear() resets it (#1422)', () {
      final facets = FacetSelections()..untagged = true;
      expect(facets.isEmpty, isFalse);
      facets.clear();
      expect(facets.untagged, isFalse);
      expect(facets.isEmpty, isTrue);
    });

    test('an Untagged-only selection is not a bare full-text search', () {
      // 'Al' is within the two-character bare-FTS window, so the positive
      // control is true and the facet is the only thing that can flip it.
      final facets = FacetSelections()..untagged = true;
      expect(isBareFullText(ftsText: 'Al', facets: facets), isFalse);
      expect(isBareFullText(ftsText: 'Al', facets: FacetSelections()), isTrue);
    });

    // --- activeCount (issue #1393) ------------------------------------------
    //
    // The Filters header used to keep its own hand-written count that left out
    // level, mixed level, mixer and minimum rating. One row per FacetSelections
    // field, each setting that field ALONE, so a field missing from the count
    // fails on its own row and names itself.
    final activeCountRows = <String, void Function(FacetSelections)>{
      'forms': (f) => f.forms.add(DanceForm.contra),
      'formations': (f) => f.formations.add(FormationShape.dupleImproper),
      'progressions': (f) => f.progressions.add(Progression.values.first),
      'statuses': (f) => f.statuses.add(DanceStatus.active),
      'levels': (f) => f.levels.add(DifficultyLevel.beginnerId),
      'mixedLevel true': (f) => f.mixedLevel = true,
      'mixedLevel false': (f) => f.mixedLevel = false,
      'mixer': (f) => f.mixer = true,
      'callStatuses': (f) => f.callStatuses.add(true),
      'minRating': (f) => f.minRating = 3,
      'authorIds': (f) => f.authorIds.add('a1'),
      'tagIds': (f) => f.tagIds.add('t1'),
      'untagged': (f) => f.untagged = true,
      'sourceIds': (f) => f.sourceIds.add('s1'),
      'tunes': (f) => f.addTune('Dmaj'),
      'choiceValues': (f) => f.choiceValues['c'] = {'x'},
      'booleanValues': (f) => f.booleanValues['b'] = true,
      'textValues': (f) => f.textValues['t'] = const TextFacetState(
        op: CustomFieldOp.contains,
        value: 'swing',
      ),
      'numberValues': (f) => f.numberValues['n'] = const NumberFacetState(
        op: CustomFieldOp.eq,
        lo: 3,
      ),
    };

    test('activeCount is 0 for an empty selection', () {
      expect(FacetSelections().activeCount, 0);
    });

    for (final row in activeCountRows.entries) {
      test('activeCount counts ${row.key} and agrees with isEmpty', () {
        final facets = FacetSelections();
        row.value(facets);
        expect(facets.isEmpty, isFalse);
        expect(facets.activeCount, 1);
        facets.clear();
        expect(facets.activeCount, 0);
        expect(facets.isEmpty, isTrue);
      });
    }

    test('activeCount sums every field when all are set', () {
      final facets = FacetSelections();
      for (final key in activeCountRows.keys) {
        if (key == 'mixedLevel false') continue; // same field as 'true'
        activeCountRows[key]!(facets);
      }
      expect(facets.activeCount, activeCountRows.length - 1);
    });

    test('activeCount ignores ineffective text and between-without-hi', () {
      final facets = FacetSelections()
        ..textValues['t'] = const TextFacetState(
          op: CustomFieldOp.contains,
          value: '  ',
        )
        ..numberValues['n'] = const NumberFacetState(
          op: CustomFieldOp.between,
          lo: 2,
        );
      expect(facets.isEmpty, isTrue);
      expect(facets.activeCount, 0);
    });

    test(
      'isBareFullText is true when the only facets present are '
      'whitespace-only text and incomplete between (neither is effective)',
      () {
        final facets = FacetSelections();
        facets.textValues['note'] = const TextFacetState(
          op: CustomFieldOp.contains,
          value: '  ',
        );
        facets.numberValues['level'] = const NumberFacetState(
          op: CustomFieldOp.between,
          lo: 2,
        );
        expect(isBareFullText(ftsText: 'Al', facets: facets), isTrue);
      },
    );
  });

  group('Tags match mode (FIND-14)', () {
    test('selecting a second tag defaults to all; a third keeps the mode', () {
      final facets = FacetSelections();
      expect(facets.setTag('t1', selected: true), isTrue);
      facets.tagsMatchAll = false;
      expect(facets.setTag('t2', selected: true), isTrue);
      expect(facets.tagsMatchAll, isTrue, reason: 'second tag → all');

      facets.tagsMatchAll = false;
      expect(facets.setTag('t3', selected: true), isTrue);
      expect(facets.tagsMatchAll, isFalse, reason: 'third tag keeps any');
    });

    test('dropping back to one tag and adding another defaults to all', () {
      final facets = FacetSelections()
        ..setTag('t1', selected: true)
        ..setTag('t2', selected: true)
        ..tagsMatchAll = false;
      expect(facets.setTag('t2', selected: false), isTrue);
      expect(facets.tagsMatchAll, isFalse, reason: 'removal leaves it');
      facets.setTag('t3', selected: true);
      expect(facets.tagsMatchAll, isTrue);
    });

    test('re-selecting a selected tag changes nothing', () {
      final facets = FacetSelections()
        ..setTag('t1', selected: true)
        ..setTag('t2', selected: true)
        ..tagsMatchAll = false;
      expect(facets.setTag('t2', selected: true), isFalse);
      expect(facets.tagsMatchAll, isFalse);
      expect(facets.setTag('t9', selected: false), isFalse);
    });

    test('clear and clearFacets reset the mode to all', () {
      final facets = FacetSelections()
        ..tagIds.addAll(['t1', 't2'])
        ..tagsMatchAll = false;
      facets.clear();
      expect(facets.tagsMatchAll, isTrue);

      facets
        ..tagIds.addAll(['t1', 't2'])
        ..tagsMatchAll = false;
      facets.clearFacets({CollectionFacetIds.tags});
      expect(facets.tagIds, isEmpty);
      expect(facets.tagsMatchAll, isTrue);
    });

    test('retainTags drops tags no longer offered and reports it', () {
      final facets = FacetSelections()..tagIds.addAll(['t1', 't2']);
      expect(facets.retainTags(['t1', 't2', 't3']), isFalse);
      expect(facets.retainTags(['t1']), isTrue);
      expect(facets.tagIds, {'t1'});
    });

    test('retainTags keeps a tag the host opened with, and drops it once the '
        'user removes it and picks it again by hand', () {
      // A saved "family" search whose tag nobody carries yet must keep
      // searching for that tag, not quietly search for anything.
      final facets = FacetSelections()..tagIds.addAll(['kept', 'manual']);
      facets.keepSelectedTags();
      facets.setTag('picked', selected: true);
      expect(facets.retainTags(const []), isTrue);
      expect(facets.tagIds, {'kept', 'manual'});
      // Removing a kept tag ends the exemption: picked again by hand, it is
      // pruned like any other manual pick.
      facets
        ..setTag('kept', selected: false)
        ..setTag('kept', selected: true);
      facets.retainTags(const ['manual']);
      expect(facets.tagIds, {'manual'});
      // Clearing drops the marks too.
      facets
        ..clear()
        ..setTag('manual', selected: true);
      facets.retainTags(const []);
      expect(facets.tagIds, isEmpty);
    });

    test('Untagged alone is a selection of the Tags section, and clearing '
        'the section clears it', () {
      // With Tags hidden in Settings, a Tags section holding only Untagged
      // must still show (so it can be removed), and hiding Tags must clear it,
      // or UntaggedFilter narrows the list with no chip.
      final facets = FacetSelections()..untagged = true;
      expect(facets.hasSelectionFor(CollectionFacetIds.tags), isTrue);
      expect(facets.clearFacets({CollectionFacetIds.tags}), isTrue);
      expect(facets.untagged, isFalse);
      expect(facets.isEmpty, isTrue);
    });

    test('clearCount counts clears, not edits', () {
      final facets = FacetSelections();
      facets.setTag('t1', selected: true);
      expect(facets.clearCount, 0);
      facets.clear();
      expect(facets.clearCount, 1);
      // Nothing selected in the section: nothing cleared, nothing counted.
      facets.clearFacets({CollectionFacetIds.tags});
      expect(facets.clearCount, 1);
      facets.setTag('t1', selected: true);
      facets.clearFacets({CollectionFacetIds.tags, CollectionFacetIds.form});
      expect(facets.clearCount, 2);
    });

    test('the mode is not a selection: it never counts or makes non-empty', () {
      final facets = FacetSelections()..tagsMatchAll = false;
      expect(facets.isEmpty, isTrue);
      expect(facets.activeCount, 0);
    });
  });

  group('Meter and Key facets (ADR-006 F3)', () {
    DanceFilter build(FacetSelections facets) =>
        buildCollectionFilter(ftsText: '', facets: facets, defs: const []);

    test('picked meters are OR-ed, picked keys too, and the two AND-ed', () {
      final facets = FacetSelections()
        ..meters.addAll(['6/8', '9/8'])
        ..musicalKeys.add('D minor');
      final filter = build(facets) as AndFilter;
      expect(filter.children, hasLength(2));
      final meters = filter.children.first as OrFilter;
      expect(meters.children.map((f) => (f as MeterFilter).meter), [
        '6/8',
        '9/8',
      ]);
      expect((filter.children.last as MusicalKeyFilter).musicalKey, 'D minor');
      expect(facets.activeCount, 3);
      expect(facets.isEmpty, isFalse);
    });

    test('clearing a facet drops only its picks', () {
      final facets = FacetSelections()
        ..meters.add('6/8')
        ..musicalKeys.add('G');
      expect(facets.clearFacets({CollectionFacetIds.meter}), isTrue);
      expect(facets.meters, isEmpty);
      expect(facets.musicalKeys, ['G']);
      facets.clear();
      expect(facets.isEmpty, isTrue);
    });
  });

  group('Tunes facet (#1420)', () {
    DanceFilter build(FacetSelections facets, {String ftsText = ''}) =>
        buildCollectionFilter(ftsText: ftsText, facets: facets, defs: const []);

    test('one entered value compiles to the bare TunesFilter leaf', () {
      final facets = FacetSelections()..addTune('Dmaj');
      final filter = build(facets);
      expect(filter, isA<TunesFilter>());
      expect((filter as TunesFilter).query, 'Dmaj');
    });

    test('several values are AND-ed, not OR-ed (unlike Author)', () {
      final facets = FacetSelections()
        ..addTune('Dmaj')
        ..addTune('6/8');
      final filter = build(facets);
      expect(filter, isA<AndFilter>());
      final leaves = (filter as AndFilter).children;
      expect(leaves.every((f) => f is TunesFilter), isTrue);
      expect(leaves.map((f) => (f as TunesFilter).query), ['Dmaj', '6/8']);
    });

    test('the same two values on the Author facet are OR-ed: the contrast', () {
      final facets = FacetSelections()..authorIds.addAll(['a1', 'a2']);
      expect(build(facets), isA<OrFilter>());
    });

    test('is AND-ed with the other facets and the full-text query', () {
      final facets = FacetSelections()
        ..forms.add(DanceForm.contra)
        ..addTune('Dmaj')
        ..addTune('6/8');
      final filter = build(facets, ftsText: 'swing') as AndFilter;
      expect(filter.children.whereType<FullTextFilter>(), hasLength(1));
      expect(filter.children.whereType<FormFilter>(), hasLength(1));
      expect(filter.children.whereType<TunesFilter>(), hasLength(2));
      expect(filter.children, hasLength(4));
    });

    test('addTune trims, and refuses blanks and case-insensitive repeats', () {
      final facets = FacetSelections();
      expect(facets.addTune('  Dmaj  '), isTrue);
      expect(facets.tunes, ['Dmaj']);
      expect(facets.addTune('   '), isFalse);
      expect(facets.addTune(''), isFalse);
      expect(facets.addTune('dmaj'), isFalse);
      expect(facets.addTune(' DMAJ '), isFalse);
      expect(facets.tunes, ['Dmaj']);
      expect(facets.addTune('6/8'), isTrue);
      expect(facets.tunes, ['Dmaj', '6/8']);
    });

    test('a tunes selection stops the search being a bare full-text one', () {
      final facets = FacetSelections();
      expect(isBareFullText(ftsText: 'Al', facets: facets), isTrue);
      facets.addTune('Dmaj');
      expect(isBareFullText(ftsText: 'Al', facets: facets), isFalse);
    });
  });

  group('BuilderGroup folding', () {
    test('empty group folds to null', () {
      expect(BuilderGroup().toFilter(), isNull);
    });

    test('all-of yields AndFilter, any-of OrFilter', () {
      final all = BuilderGroup(
        kind: GroupKind.all,
        children: [
          BuilderFigure(move: 'swing'),
          BuilderFigure(move: 'balance'),
        ],
      );
      expect(all.toFilter(), isA<AndFilter>());

      final any = BuilderGroup(
        kind: GroupKind.any,
        children: [
          BuilderFigure(move: 'swing'),
          BuilderFigure(move: 'balance'),
        ],
      );
      expect(any.toFilter(), isA<OrFilter>());
    });

    test('none-of wraps the OR of children in a NotFilter', () {
      final none = BuilderGroup(
        kind: GroupKind.none,
        children: [
          BuilderFigure(move: 'swing'),
          BuilderFigure(move: 'balance'),
        ],
      );
      final f = none.toFilter();
      expect(f, isA<NotFilter>());
      expect((f as NotFilter).child, isA<OrFilter>());
    });

    test('a single-child group unwraps the redundant combinator', () {
      final all = BuilderGroup(
        kind: GroupKind.all,
        children: [BuilderFigure(move: 'swing')],
      );
      expect(all.toFilter(), isA<FigureFilter>());
    });

    test('incomplete figure rows are skipped', () {
      final group = BuilderGroup(
        children: [
          BuilderFigure(),
          BuilderFigure(move: 'swing'),
        ],
      );
      expect(group.toFilter(), isA<FigureFilter>());
    });
  });

  group('BuilderFigure / BuilderThen', () {
    test('figure with move, section and params folds to a FigureFilter', () {
      final fig = BuilderFigure(
        move: 'swing',
        section: 'B1',
        params: {'who': 'partners'},
      );
      final f = fig.toFilter();
      expect(f, isA<FigureFilter>());
      final query = (f as FigureFilter).query as FigureLeaf;
      expect(query.move, 'swing');
      expect(query.section, 'B1');
      expect(query.params['who'], 'partners');
    });

    test('figure without a move folds to null', () {
      expect(BuilderFigure(section: 'A1').toFilter(), isNull);
    });

    test('then needs both operands complete', () {
      final incomplete = BuilderThen(before: BuilderFigure(move: 'swing'));
      expect(incomplete.toFilter(), isNull);

      final complete = BuilderThen(
        before: BuilderFigure(move: 'petronella'),
        after: BuilderFigure(move: 'swing'),
      );
      final f = complete.toFilter();
      expect(f, isA<ThenFilter>());
      expect(((f as ThenFilter).before as FigureLeaf).move, 'petronella');
      expect((f.after as FigureLeaf).move, 'swing');
    });
  });

  group('BuilderFigure: any figure', () {
    test('an any-figure row is complete and folds to the any-figure query', () {
      final row = BuilderFigure(isAnyFigure: true);
      expect(row.isComplete, isTrue);
      final f = row.toFilter();
      expect(f, isA<FigureFilter>());
      expect((f! as FigureFilter).query, same(anyFigure));
    });

    test('a row with a move and no any-figure flag is unchanged', () {
      final row = BuilderFigure(move: 'swing');
      expect(row.isAnyFigure, isFalse);
      expect(
        ((row.toFilter()! as FigureFilter).query as FigureLeaf).move,
        'swing',
      );
    });

    test('any figure on either side of a then completes it', () {
      final before =
          BuilderThen(
                before: BuilderFigure(isAnyFigure: true),
                after: BuilderFigure(move: 'swing'),
              ).toFilter()!
              as ThenFilter;
      expect(before.before, same(anyFigure));
      expect((before.after as FigureLeaf).move, 'swing');

      final after =
          BuilderThen(
                before: BuilderFigure(move: 'swing'),
                after: BuilderFigure(isAnyFigure: true),
              ).toFilter()!
              as ThenFilter;
      expect((after.before as FigureLeaf).move, 'swing');
      expect(after.after, same(anyFigure));
    });
  });

  group('RemovedTagRows', () {
    test('take removes tag rows at every depth and counts them', () {
      final figure = BuilderFigure(move: 'swing');
      final then = BuilderThen();
      final inner = BuilderGroup(
        kind: GroupKind.any,
        children: [
          BuilderTag(tagId: 't2'),
          BuilderFigure(move: 'chain'),
        ],
      );
      final root = BuilderGroup(
        children: [
          BuilderTag(tagId: 't1'),
          figure,
          inner,
          then,
          BuilderTag(),
        ],
      );
      final removed = RemovedTagRows()..take(root);

      expect(removed.length, 3);
      expect(root.children, [figure, inner, then]);
      expect(inner.children.single, isA<BuilderFigure>());
    });

    test('a query with no tag rows is left alone and restores nothing', () {
      final root = BuilderGroup(children: [BuilderFigure(move: 'swing')]);
      final removed = RemovedTagRows()..take(root);
      expect(removed.isEmpty, isTrue);
      expect(root.children, hasLength(1));
      expect(removed.restoreInto(root), 0);
    });

    test('a group emptied by take folds to no filter', () {
      final root = BuilderGroup(children: [BuilderTag(tagId: 't1')]);
      RemovedTagRows().take(root);
      expect(root.toFilter(), isNull);
    });

    test('restoreInto puts every row back in its place, with its tag', () {
      final first = BuilderTag(tagId: 't1');
      final figure = BuilderFigure(move: 'swing');
      final deep = BuilderTag(tagId: 't2');
      final inner = BuilderGroup(
        kind: GroupKind.any,
        children: [
          BuilderFigure(move: 'chain'),
          deep,
        ],
      );
      final last = BuilderTag(tagId: 't3');
      final root = BuilderGroup(children: [first, figure, inner, last]);

      final removed = RemovedTagRows()..take(root);
      expect((root.toFilter()! as AndFilter).children, hasLength(2));
      expect(removed.restoreInto(root), 4 - 1);

      expect(root.children, [first, figure, inner, last]);
      expect(inner.children.last, same(deep));
      expect((root.toFilter()! as AndFilter).children, hasLength(4));
      expect(removed.isEmpty, isTrue, reason: 'restoring empties the keep');
    });

    test('rows added meanwhile stay; rows go back at their old index', () {
      final tag = BuilderTag(tagId: 't1');
      final root = BuilderGroup(
        children: [
          BuilderFigure(move: 'swing'),
          tag,
          BuilderFigure(move: 'a'),
        ],
      );
      final removed = RemovedTagRows()..take(root);
      final added = BuilderFigure(move: 'new');
      root.children.add(added);

      removed.restoreInto(root);

      expect(root.children[1], same(tag));
      expect(root.children, contains(added));
      expect(root.children, hasLength(4));
    });

    test('a group deleted meanwhile sends its rows to the top level', () {
      final tag = BuilderTag(tagId: 't1');
      final inner = BuilderGroup(children: [tag]);
      final root = BuilderGroup(children: [inner]);
      final removed = RemovedTagRows()..take(root);
      root.children.remove(inner);

      removed.restoreInto(root);

      expect(root.children, [tag]);
    });

    test('clear forgets the rows', () {
      final root = BuilderGroup(children: [BuilderTag(tagId: 't1')]);
      final removed = RemovedTagRows()..take(root);
      removed.clear();
      expect(removed.restoreInto(root), 0);
      expect(root.children, isEmpty);
    });
  });

  group('BuilderTag', () {
    test('a picked tag folds to a TagFilter', () {
      final f = BuilderTag(tagId: 't1').toFilter();
      expect(f, isA<TagFilter>());
      expect((f as TagFilter).tagId, 't1');
    });

    test('a row with no tag picked folds to null', () {
      expect(BuilderTag().toFilter(), isNull);
      expect(BuilderTag(tagId: '').toFilter(), isNull);
    });

    test('two tag rows in an all-of group AND the tags together', () {
      final f = BuilderGroup(
        kind: GroupKind.all,
        children: [
          BuilderTag(tagId: 't1'),
          BuilderTag(tagId: 't2'),
        ],
      ).toFilter();
      expect(f, isA<AndFilter>());
      final ids = [
        for (final c in (f as AndFilter).children) (c as TagFilter).tagId,
      ];
      expect(ids, ['t1', 't2']);
    });

    test('any-of ORs tags and none-of negates their OR', () {
      final any = BuilderGroup(
        kind: GroupKind.any,
        children: [
          BuilderTag(tagId: 't1'),
          BuilderTag(tagId: 't2'),
        ],
      ).toFilter();
      expect(any, isA<OrFilter>());

      final none = BuilderGroup(
        kind: GroupKind.none,
        children: [
          BuilderTag(tagId: 't1'),
          BuilderTag(tagId: 't2'),
        ],
      ).toFilter();
      expect(none, isA<NotFilter>());
      expect((none as NotFilter).child, isA<OrFilter>());
    });

    test('a tag row mixes with a figure row in one all-of group', () {
      final f = BuilderGroup(
        children: [
          BuilderTag(tagId: 't1'),
          BuilderFigure(move: 'swing'),
        ],
      ).toFilter();
      expect(f, isA<AndFilter>());
      final children = (f as AndFilter).children;
      expect(children[0], isA<TagFilter>());
      expect(children[1], isA<FigureFilter>());
    });

    test('an unpicked tag row is skipped beside a complete one', () {
      final f = BuilderGroup(
        children: [
          BuilderTag(),
          BuilderTag(tagId: 't1'),
        ],
      ).toFilter();
      expect(f, isA<TagFilter>());
    });

    test('a tag row alone makes the search non-bare full text', () {
      final root = BuilderGroup(children: [BuilderTag(tagId: 't1')]);
      expect(
        isBareFullText(
          ftsText: 'swing',
          facets: FacetSelections(),
          advancedRoot: root,
        ),
        isFalse,
      );
    });

    test('buildCollectionFilter folds a tag row into the top-level AND', () {
      final f = buildCollectionFilter(
        ftsText: '',
        facets: FacetSelections(),
        defs: const [],
        advancedRoot: BuilderGroup(children: [BuilderTag(tagId: 't1')]),
      );
      expect(f, isA<TagFilter>());
      expect((f as TagFilter).tagId, 't1');
    });
  });

  group('BuilderFigureGroup folding', () {
    test('empty group folds to null', () {
      expect(BuilderFigureGroup().toFigureQuery(), isNull);
    });

    test('all-of yields FigureAnd', () {
      final all = BuilderFigureGroup(
        kind: GroupKind.all,
        children: [
          BuilderFigure(move: 'swing'),
          BuilderFigure(move: 'balance'),
        ],
      );
      expect(all.toFigureQuery(), isA<FigureAnd>());
    });

    test('any-of yields FigureOr', () {
      final any = BuilderFigureGroup(
        kind: GroupKind.any,
        children: [
          BuilderFigure(move: 'swing'),
          BuilderFigure(move: 'balance'),
        ],
      );
      expect(any.toFigureQuery(), isA<FigureOr>());
    });

    test('none-of wraps FigureOr in FigureNot', () {
      final none = BuilderFigureGroup(
        kind: GroupKind.none,
        children: [
          BuilderFigure(move: 'swing'),
          BuilderFigure(move: 'balance'),
        ],
      );
      final q = none.toFigureQuery();
      expect(q, isA<FigureNot>());
      expect((q as FigureNot).child, isA<FigureOr>());
    });

    test('single-child group unwraps the redundant combinator', () {
      final single = BuilderFigureGroup(
        kind: GroupKind.any,
        children: [BuilderFigure(move: 'swing')],
      );
      // One effective child → no wrapping OR, just the leaf
      expect(single.toFigureQuery(), isA<FigureLeaf>());
      expect((single.toFigureQuery()! as FigureLeaf).move, 'swing');
    });

    test('single none-of child wraps in FigureNot(FigureLeaf)', () {
      final none = BuilderFigureGroup(
        kind: GroupKind.none,
        children: [BuilderFigure(move: 'chain')],
      );
      final q = none.toFigureQuery();
      expect(q, isA<FigureNot>());
      expect((q as FigureNot).child, isA<FigureLeaf>());
      expect(((q).child as FigureLeaf).move, 'chain');
    });

    test('incomplete figure children are skipped', () {
      final group = BuilderFigureGroup(
        kind: GroupKind.any,
        children: [
          BuilderFigure(), // incomplete — no move
          BuilderFigure(move: 'swing'),
        ],
      );
      // Skips incomplete → one effective child → unwraps to FigureLeaf
      final q = group.toFigureQuery();
      expect(q, isA<FigureLeaf>());
      expect((q! as FigureLeaf).move, 'swing');
    });

    test('all-incomplete children fold to null', () {
      final group = BuilderFigureGroup(
        kind: GroupKind.any,
        children: [BuilderFigure(), BuilderFigure()],
      );
      expect(group.toFigureQuery(), isNull);
    });

    test('FigureOr children contain the correct moves', () {
      final group = BuilderFigureGroup(
        kind: GroupKind.any,
        children: [
          BuilderFigure(move: 'swing'),
          BuilderFigure(move: 'balance'),
          BuilderFigure(move: 'petronella'),
        ],
      );
      final q = group.toFigureQuery() as FigureOr;
      final moves = q.children.cast<FigureLeaf>().map((l) => l.move).toSet();
      expect(moves, {'swing', 'balance', 'petronella'});
    });

    test('nested BuilderFigureGroup folds recursively', () {
      final inner = BuilderFigureGroup(
        kind: GroupKind.any,
        children: [
          BuilderFigure(move: 'swing'),
          BuilderFigure(move: 'balance'),
        ],
      );
      final outer = BuilderFigureGroup(
        kind: GroupKind.all,
        children: [
          inner,
          BuilderFigure(move: 'chain'),
        ],
      );
      final q = outer.toFigureQuery();
      expect(q, isA<FigureAnd>());
      final andChildren = (q as FigureAnd).children;
      expect(andChildren, hasLength(2));
      expect(andChildren.first, isA<FigureOr>());
      expect(andChildren.last, isA<FigureLeaf>());
    });
  });

  group('BuilderThen with figure groups', () {
    test(
      'before=group(any), after=leaf folds to ThenFilter(FigureOr, FigureLeaf)',
      () {
        final thenNode = BuilderThen(
          before: BuilderFigureGroup(
            kind: GroupKind.any,
            children: [
              BuilderFigure(move: 'swing'),
              BuilderFigure(move: 'balance'),
            ],
          ),
          after: BuilderFigure(move: 'chain'),
        );
        final f = thenNode.toFilter();
        expect(f, isA<ThenFilter>());
        final tf = f as ThenFilter;
        expect(tf.before, isA<FigureOr>());
        expect(tf.after, isA<FigureLeaf>());
        expect((tf.after as FigureLeaf).move, 'chain');
        final orMoves = (tf.before as FigureOr).children
            .cast<FigureLeaf>()
            .map((l) => l.move)
            .toSet();
        expect(orMoves, {'swing', 'balance'});
      },
    );

    test(
      'before=leaf, after=none-of-group folds to ThenFilter(FigureLeaf, FigureNot)',
      () {
        final thenNode = BuilderThen(
          before: BuilderFigure(move: 'petronella'),
          after: BuilderFigureGroup(
            kind: GroupKind.none,
            children: [BuilderFigure(move: 'chain')],
          ),
        );
        final f = thenNode.toFilter();
        expect(f, isA<ThenFilter>());
        final tf = f as ThenFilter;
        expect(tf.before, isA<FigureLeaf>());
        expect((tf.before as FigureLeaf).move, 'petronella');
        expect(tf.after, isA<FigureNot>());
        // none-of with one child → FigureNot(FigureLeaf)
        expect((tf.after as FigureNot).child, isA<FigureLeaf>());
        expect(((tf.after as FigureNot).child as FigureLeaf).move, 'chain');
      },
    );

    test('both operands groups: any-of before, none-of after', () {
      final thenNode = BuilderThen(
        before: BuilderFigureGroup(
          kind: GroupKind.any,
          children: [
            BuilderFigure(move: 'swing'),
            BuilderFigure(move: 'balance'),
          ],
        ),
        after: BuilderFigureGroup(
          kind: GroupKind.none,
          children: [
            BuilderFigure(move: 'chain'),
            BuilderFigure(move: 'hey'),
          ],
        ),
      );
      final f = thenNode.toFilter();
      expect(f, isA<ThenFilter>());
      final tf = f as ThenFilter;
      expect(tf.before, isA<FigureOr>());
      expect(tf.after, isA<FigureNot>());
      expect((tf.after as FigureNot).child, isA<FigureOr>());
      final notOrMoves = ((tf.after as FigureNot).child as FigureOr).children
          .cast<FigureLeaf>()
          .map((l) => l.move)
          .toSet();
      expect(notOrMoves, {'chain', 'hey'});
    });

    test('before=group with all-incomplete children, after=leaf → null', () {
      final thenNode = BuilderThen(
        before: BuilderFigureGroup(
          kind: GroupKind.any,
          children: [BuilderFigure(), BuilderFigure()], // all incomplete
        ),
        after: BuilderFigure(move: 'chain'),
      );
      expect(thenNode.toFilter(), isNull);
    });

    test(
      'before=group(all-of), after=leaf folds to ThenFilter(FigureAnd, FigureLeaf)',
      () {
        final thenNode = BuilderThen(
          before: BuilderFigureGroup(
            kind: GroupKind.all,
            children: [
              BuilderFigure(move: 'swing', section: 'B1'),
              BuilderFigure(move: 'circle'),
            ],
          ),
          after: BuilderFigure(move: 'star'),
        );
        final f = thenNode.toFilter();
        expect(f, isA<ThenFilter>());
        final tf = f as ThenFilter;
        expect(tf.before, isA<FigureAnd>());
        expect((tf.before as FigureAnd).children, hasLength(2));
      },
    );
  });
}

/// Two filters are equal when they have the same shape; the filter classes
/// have no `==`, so this compares what the tests care about.
Matcher _sameFilterAs(DanceFilter expected) => predicate<DanceFilter>(
  (actual) =>
      actual.runtimeType == expected.runtimeType &&
      (actual is! AndFilter ||
          (actual.children.length == (expected as AndFilter).children.length)),
  'is shaped like $expected',
);

final Matcher _hasNoHistoryState = predicate<FacetSelections>(
  (f) =>
      f.callStatuses.isEmpty &&
      !f.hasHistoryScope &&
      f.historyVenueLabel == null,
  'holds no calling-history state',
);
