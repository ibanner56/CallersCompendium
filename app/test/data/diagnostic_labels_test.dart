import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/archive_intake_labels.dart';
import 'package:compendium_app/src/data/archive_intake_service.dart';
import 'package:compendium_app/src/data/import_diagnostic_labels.dart';
import 'package:compendium_app/src/data/migration_error_labels.dart';
import 'package:compendium_app/src/data/migration_guard.dart';
import 'package:compendium_app/src/data/validation_issue_labels.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The typed `data` each mapped [ValidationIssue] code needs, so the localizer
/// can be exercised for every arm.
ValidationIssue _validationIssue(String code) => ValidationIssue(
  severity: ValidationSeverity.warning,
  code: code,
  message: 'diagnostic english for $code',
  data: switch (code) {
    'phrase_overflow' || 'phrase_underflow' => {'actual': 68, 'expected': 64},
    'sequence_exceeds_phrase' => {'position': 2, 'actual': 40, 'limit': 32},
    'orphaned_alt' => {'position': 2, 'text': 'Petronella'},
    incompleteFigureValidationCode => {'position': 3},
    'sequence_span_mismatch' => {
      'position': 2,
      'actual': 8,
      'expected': 12,
      'allTimed': true,
    },
    otherFormFiguresValidationCode => {
      'count': 2,
      'figureForm': 'ecd',
      'danceForm': 'contra',
    },
    figureCrossesPhraseCode => {'position': 3, 'label': 'A2'},
    'empty_substitution' => {'source': 'jays'},
    'dialect_collision' => {
      'source': 'jays',
      'existing': 'lords',
      'substitution': 'larks',
    },
    _ => const <String, Object?>{},
  },
);

void main() {
  late AppLocalizations l10n;

  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('validationIssueMessage', () {
    test('every mapped code resolves to a non-generic, non-empty string', () {
      for (final code in mappedValidationCodes) {
        final msg = validationIssueMessage(l10n, _validationIssue(code));
        expect(msg, isNotEmpty, reason: code);
        // startsWith, not equals: in a debug build (which tests are) the
        // fallback is "<generic> [code: message]", so `equals` could never
        // match and this assertion could not fail.
        expect(msg, isNot(startsWith(l10n.validationGeneric)), reason: code);
      }
    });

    test('an unknown code falls back to the generic localized message', () {
      final msg = validationIssueMessage(
        l10n,
        const ValidationIssue(
          severity: ValidationSeverity.warning,
          code: 'not_a_real_code',
          message: 'x',
        ),
      );
      // In debug (tests run in debug) the raw diagnostic is appended for devs,
      // but the user-facing generic prefix is always present.
      expect(msg, contains(l10n.validationGeneric));
    });

    test('figures of another form name both forms (ADR-006 W5)', () {
      // ADR-010 §4.5: in a dance of any form the warning counts only figures
      // the dance's own form has one of its own for, and no longer speaks of
      // the picker, which offers the other forms' figures.
      expect(
        validationIssueMessage(
          l10n,
          _validationIssue(otherFormFiguresValidationCode),
        ),
        'This dance is Contra, but 2 figures are from English (ECD), and '
        'Contra has a figure of its own for each. They are kept as they are.',
      );
    });

    test('square calls, and figures in a square dance, are worded like any '
        'other form\'s (ADR-010 §4.5, §9, the flip)', () {
      ValidationIssue issue(String figureForm, String danceForm, int count) =>
          ValidationIssue(
            severity: ValidationSeverity.warning,
            code: otherFormFiguresValidationCode,
            message: 'x',
            data: {
              'count': count,
              'figureForm': figureForm,
              'danceForm': danceForm,
            },
          );
      expect(
        validationIssueMessage(l10n, issue('square', 'ecd', 1)),
        'This dance is English (ECD), but 1 figure is from Square, and '
        'English (ECD) has a figure of its own for each. They are kept as '
        'they are.',
      );
      expect(
        validationIssueMessage(l10n, issue('square', 'contra', 3)),
        'This dance is Contra, but 3 figures are from Square, and Contra has '
        'a figure of its own for each. They are kept as they are.',
      );
      expect(
        validationIssueMessage(l10n, issue('ecd', 'square', 1)),
        'This dance is Square, but 1 figure is from English (ECD), and '
        'Square has a figure of its own for each. They are kept as they are.',
      );
      expect(
        validationIssueMessage(l10n, issue('contra', 'square', 2)),
        'This dance is Square, but 2 figures are from Contra, and Square has '
        'a figure of its own for each. They are kept as they are.',
      );
    });

    test('a figure across a phrase names the figure and the phrase', () {
      expect(
        validationIssueMessage(l10n, _validationIssue(figureCrossesPhraseCode)),
        'Figure 3 runs past the end of A2. In a square dance, the calls of '
        'each phrase should fill it exactly.',
      );
    });

    group('counts read in bars for a dance timed in bars', () {
      ValidationIssue issue(String code, Map<String, Object?> data) =>
          ValidationIssue(
            severity: ValidationSeverity.warning,
            code: code,
            message: 'x',
            data: data,
          );

      test('a phrase mismatch', () {
        final i = issue('phrase_overflow', {'actual': 66, 'expected': 64});
        expect(
          validationIssueMessage(l10n, i, timing: const BarTiming.fixed(2)),
          'The figures total 33 bars; the phrase structure expects 32 bars.',
        );
        // Without a bar it is in beats, as before.
        expect(
          validationIssueMessage(l10n, i),
          'The figures total 66 beats; the phrase structure expects 64.',
        );
        // As it is where a label has moved a step between phrases whose bars
        // differ.
        final moved = issue('phrase_underflow', {
          'actual': 28,
          'expected': 40,
          'moved': true,
        });
        final mixed = BarTiming.byPhrase(
          PhraseStructure.parse('A:2*4*3 + B:1*8*2'),
        );
        expect(
          validationIssueMessage(l10n, moved, timing: mixed),
          'The figures total 28 beats; the phrase structure expects 40.',
        );
        expect(
          validationIssueMessage(l10n, moved, timing: const BarTiming.fixed(2)),
          'The figures total 14 bars; the phrase structure expects 20 bars.',
        );
      });

      test('a sequence longer than a phrase', () {
        expect(
          validationIssueMessage(
            l10n,
            issue('sequence_exceeds_phrase', {
              'position': 3,
              'actual': 20,
              'limit': 16,
            }),
            timing: const BarTiming.fixed(2),
          ),
          'A sequence in figure 3 is 10 bars, longer than its phrase '
          '(8 bars).',
        );
      });

      test('a sequence span, timed or with room for none', () {
        expect(
          validationIssueMessage(
            l10n,
            issue('sequence_span_mismatch', {
              'position': 2,
              'actual': 3,
              'expected': 8,
              'allTimed': true,
            }),
            timing: const BarTiming.fixed(2),
          ),
          'The steps of the sequence in figure 2 take 1½ bars; the sequence '
          'takes 4 bars.',
        );
        expect(
          validationIssueMessage(
            l10n,
            issue('sequence_span_mismatch', {
              'position': 2,
              'actual': 2,
              'expected': 2,
              'allTimed': false,
            }),
            timing: const BarTiming.fixed(2),
          ),
          'The timed steps of the sequence in figure 2 take 1 bar, leaving '
          'none of its 1 bar for the rest.',
        );
      });

      group('where the phrases differ in beats per bar (#2303)', () {
        // A1 and A2 are 4 bars of 3 beats (0-24), B is 8 bars of 2 (24-40).
        final mixed = BarTiming.byPhrase(
          PhraseStructure.parse('A:2*4*3 + B:1*8*2'),
        );

        test('a phrase mismatch counts from the start of the dance', () {
          expect(
            validationIssueMessage(
              l10n,
              issue('phrase_underflow', {'actual': 28, 'expected': 40}),
              timing: mixed,
            ),
            'The figures total 10 bars; the phrase structure expects 16 bars.',
          );
        });

        test('a sequence counts from its start, and its limit by its own '
            'phrase', () {
          // 10 beats from 18 are 3 + 3 + 2 + 2: 4 bars. The limit is B, 16
          // beats, 8 bars of 2, which no walk from the sequence would give.
          expect(
            validationIssueMessage(
              l10n,
              issue('sequence_exceeds_phrase', {
                'position': 2,
                'actual': 10,
                'limit': 16,
                'startBeat': 18,
                'limitStart': 24,
              }),
              timing: mixed,
            ),
            'A sequence in figure 2 is 4 bars, longer than its phrase '
            '(8 bars).',
          );
        });

        test('a limit with no one bar length reads the whole message in '
            'beats', () {
          expect(
            validationIssueMessage(
              l10n,
              issue('sequence_exceeds_phrase', {
                'position': 2,
                'actual': 10,
                'limit': 16,
                'startBeat': 18,
              }),
              timing: mixed,
            ),
            contains('beats'),
          );
        });

        test('a sequence span counts both from the sequence\'s start', () {
          expect(
            validationIssueMessage(
              l10n,
              issue('sequence_span_mismatch', {
                'position': 2,
                'actual': 8,
                'expected': 10,
                'allTimed': true,
                'startBeat': 18,
              }),
              timing: mixed,
            ),
            'The steps of the sequence in figure 2 take 3 bars; the sequence '
            'takes 4 bars.',
          );
        });
      });

      test('a count that is no whole number of half bars stays in beats', () {
        expect(
          validationIssueMessage(
            l10n,
            issue('phrase_underflow', {'actual': 47, 'expected': 48}),
            timing: const BarTiming.fixed(3),
          ),
          'The figures total 47 beats; the phrase structure expects 48.',
        );
      });
    });

    test('a sequence span that has no room for its untimed steps says so', () {
      expect(
        validationIssueMessage(
          l10n,
          const ValidationIssue(
            severity: ValidationSeverity.warning,
            code: 'sequence_span_mismatch',
            message: 'x',
            data: {
              'position': 2,
              'actual': 12,
              'expected': 12,
              'allTimed': false,
            },
          ),
        ),
        contains('leaving none'),
      );
    });

    test('an incomplete figure names its position (AUTH-2)', () {
      final msg = validationIssueMessage(
        l10n,
        const ValidationIssue(
          severity: ValidationSeverity.warning,
          code: incompleteFigureValidationCode,
          message: 'x',
          data: {'position': 3},
        ),
      );
      expect(msg, 'Figure 3 is not complete, so Save leaves it out.');
    });

    test('orphaned_alt without text uses the un-named variant', () {
      final msg = validationIssueMessage(
        l10n,
        const ValidationIssue(
          severity: ValidationSeverity.warning,
          code: 'orphaned_alt',
          message: 'x',
          data: {'position': 3},
        ),
      );
      expect(msg, l10n.validationOrphanedAlt(3));
    });

    test('a phrase warning missing its beat counts falls back to generic (no '
        '"0 beats")', () {
      final msg = validationIssueMessage(
        l10n,
        const ValidationIssue(
          severity: ValidationSeverity.warning,
          code: 'phrase_overflow',
          message: 'figures total 68 beats; structure expects 64',
        ),
      );
      expect(msg, contains(l10n.validationGeneric));
      expect(msg, isNot(contains(l10n.validationPhraseBeatMismatch(0, 0))));
    });
  });

  group('importIssueMessage', () {
    // The complete set of ImportIssue codes produced by compendium_core's
    // adapters (as of this PR). If core adds a code, this list — and the mapper
    // — must grow, or the code will silently render the generic fallback.
    const producedCodes = {
      'archive_custom_field_key_conflict',
      'archive_entries_unreadable',
      'archive_newer_schema',
      'archive_program_empty_slot',
      'archive_program_unresolved_dance',
      'archive_program_unresolved_venue',
      'archive_read_error',
      'archive_read_warning',
      'archive_related_dance_unresolved',
      'callersbox_direction_unmapped',
      'callersbox_formation_unclassified',
      'callersbox_phrase_structure_unreadable',
      'callersbox_progression_unmapped',
      'callersbox_search_tier',
      'cc_date_assumed_mdy',
      'cc_date_reduced_precision',
      'cc_missing_title',
      'cc_new_level',
      'cc_bars_meter_mixed',
      'cc_bars_meter_unstated',
      'cc_inactive_level',
      'cc_program_deleted_dance',
      'cc_program_empty_slot',
      'cc_program_unparsed_date',
      'cc_program_unresolved_dance',
      'cc_rating_out_of_range',
      'cc_unmapped_formation',
      'cc_unmapped_level',
      'cc_unmapped_progression',
      'cc_unmapped_type',
      'cc_unparsed_date',
      'cc_unparsed_rating',
      'cc_user_field_key_adjusted',
      'cc_user_field_label_missing',
      'contradb_figures_unreadable',
      'csv_becket_assumed_cw',
      'csv_value_kept_in_notes',
      'dance_organiser_events_skipped',
      'dance_organiser_events_unreadable',
      'dance_organiser_form_undecided',
      'dance_organiser_instructions_incomplete',
      'dance_organiser_programme_incomplete',
      'dance_organiser_unmapped_formation',
      'contradb_formation_unclassified',
      'contradb_html_beats_unreadable',
      'contradb_html_formation_unclassified',
      'contradb_html_missing_title',
      'contradb_html_no_figures_table',
      'contradb_move_fallback',
      'contradb_param_unmapped',
      'cc_related_dance_unresolved',
      'duplicate_external_id_in_batch',
      'usr_file_truncated',
      'usr_figures_from_dance_rows',
      'usr_phrase_groups_orphaned',
      'usr_lines_dropped',
      'usr_sets_skipped',
      'usr_related_rows_skipped',
      'usr_terms_skipped',
    };

    test('every produced code is mapped (no silent English leak)', () {
      expect(mappedImportIssueCodes, equals(producedCodes));
    });

    test('every mapped code resolves to a non-generic, non-empty string', () {
      // Supply the safe structured data the data-requiring codes need, so this
      // asserts a genuinely specific message (not the generic fallback).
      Map<String, Object?> dataFor(String code) => switch (code) {
        'cc_unparsed_date' || 'cc_date_assumed_mdy' => {'field': 'composed'},
        'cc_date_reduced_precision' => {'field': 'composed', 'year': 2004},
        'contradb_param_unmapped' => {'param': 'hand'},
        'cc_new_level' => {'level': 'Easy/Intermediate'},
        'archive_entries_unreadable' => {'count': 2},
        'csv_value_kept_in_notes' => {'column': 3},
        'archive_custom_field_key_conflict' => {
          'label': 'Tempo',
          'key': 'tempo_2',
        },
        _ => const <String, Object?>{},
      };
      for (final code in mappedImportIssueCodes) {
        final msg = importIssueMessage(
          l10n,
          ImportIssue(
            severity: ImportIssueSeverity.warning,
            code: code,
            message: 'diagnostic english for $code',
            data: dataFor(code),
          ),
        );
        expect(msg, isNotEmpty, reason: code);
        // startsWith, not equals: in a debug build (which tests are) the
        // fallback is "<generic> [code: message]", so `equals` could never
        // match and this assertion could not fail.
        expect(msg, isNot(startsWith(l10n.importIssueGeneric)), reason: code);
      }
    });

    // Fix-B item 3: the CSV "kept in the calling notes" row said only "This
    // item was imported with a note."
    test('a CSV value kept in the notes names its column', () {
      ImportIssue issue(Map<String, Object?> data) => ImportIssue(
        severity: ImportIssueSeverity.warning,
        code: 'csv_value_kept_in_notes',
        message: 'diagnostic english',
        data: data,
      );
      final withColumn = importIssueMessage(l10n, issue({'column': 3}));
      expect(withColumn, isNot(startsWith(l10n.importIssueGeneric)));
      expect(withColumn, contains('3'));
      expect(withColumn.toLowerCase(), contains('calling notes'));
      // Without a column it is still specific, and says nothing false.
      final without = importIssueMessage(l10n, issue(const {}));
      expect(without, isNot(startsWith(l10n.importIssueGeneric)));
      expect(without, isNot(contains('3')));
      expect(without.toLowerCase(), contains('calling notes'));
    });

    // #3119: only the count reaches the screen, and without one the generic
    // message shows rather than a sentence about no entries.
    test('unreadable entries show their count and nothing else', () {
      ImportIssue issue(Map<String, Object?> data) => ImportIssue(
        severity: ImportIssueSeverity.warning,
        code: 'archive_entries_unreadable',
        message: 'diagnostic english',
        data: data,
      );
      expect(
        importIssueMessage(l10n, issue({'count': 3})),
        l10n.importIssueArchiveEntriesUnreadable(3),
      );
      expect(
        importIssueMessage(l10n, issue(const {})),
        startsWith(l10n.importIssueGeneric),
      );
      expect(
        unreadableEntryCountOf([
          issue({'count': 3}),
        ]),
        3,
      );
      expect(unreadableEntryCountOf([issue(const {})]), 0);
    });

    test('inactive levels use the localized unmapped-level message', () {
      final issue = ImportIssue(
        severity: ImportIssueSeverity.warning,
        code: 'cc_inactive_level',
        message: 'diagnostic english',
      );
      expect(importIssueMessage(l10n, issue), l10n.importIssueUnmappedLevel);
    });
  });

  group('importIssueMessage — safe placeholders (D2/D3, CWE-209)', () {
    // Each of these codes carries our own SAFE structured data alongside an
    // untrusted external echo in `message`. The localized output must surface
    // the safe value and never the untrusted raw text.
    ImportIssue issue(String code, Map<String, Object?> data, {int? figIdx}) =>
        ImportIssue(
          severity: ImportIssueSeverity.info,
          code: code,
          message: 'raw SECRETVALUE "SECRETVALUE" leaked here',
          figureIndex: figIdx,
          data: data,
        );

    test('cc_unparsed_date surfaces the composed/revised field, not the raw '
        'value', () {
      final composed = importIssueMessage(
        l10n,
        issue('cc_unparsed_date', {'field': 'composed'}),
      );
      final revised = importIssueMessage(
        l10n,
        issue('cc_unparsed_date', {'field': 'revised'}),
      );
      expect(composed, contains(l10n.importDateFieldComposed));
      expect(revised, contains(l10n.importDateFieldRevised));
      expect(composed, isNot(contains('SECRETVALUE')));
      expect(revised, isNot(contains('SECRETVALUE')));
    });

    test('archive_custom_field_key_conflict names the receiver\'s field and '
        'the new key, and nothing from the file (INTAKE-2)', () {
      final named = importIssueMessage(
        l10n,
        issue('archive_custom_field_key_conflict', {
          'label': 'Tempo',
          'key': 'tempo_2',
        }),
      );
      expect(
        named,
        l10n.importIssueArchiveCustomFieldKeyConflict('Tempo', 'tempo_2'),
      );
      expect(named, isNot(contains('SECRETVALUE')));
      // A clash between two of the file's own fields carries no names.
      final unnamed = importIssueMessage(
        l10n,
        issue('archive_custom_field_key_conflict', const {}),
      );
      expect(unnamed, l10n.importIssueArchiveCustomFieldKeyConflictGeneric);
    });

    test('cc_date_reduced_precision surfaces the year and field, not the raw '
        'value', () {
      final msg = importIssueMessage(
        l10n,
        issue('cc_date_reduced_precision', {'field': 'revised', 'year': 2004}),
      );
      expect(msg, contains('2004'));
      expect(msg, contains(l10n.importDateFieldRevised));
      expect(msg, isNot(contains('SECRETVALUE')));
    });

    test('cc_date_assumed_mdy surfaces the field, not the raw value', () {
      final msg = importIssueMessage(
        l10n,
        issue('cc_date_assumed_mdy', {'field': 'composed'}),
      );
      expect(msg, contains(l10n.importDateFieldComposed));
      expect(msg, isNot(contains('SECRETVALUE')));
    });

    test('contradb_param_unmapped surfaces the taxonomy parameter name, not '
        'the source move name/value', () {
      final msg = importIssueMessage(
        l10n,
        issue('contradb_param_unmapped', {'param': 'hand'}),
      );
      expect(msg, contains('hand'));
      expect(msg, isNot(contains('SECRETVALUE')));
    });

    test('contradb_param_unmapped surfaces the safe counts', () {
      final msg = importIssueMessage(
        l10n,
        issue('contradb_param_unmapped', {'provided': 4, 'mapped': 2}),
      );
      expect(msg, contains('4'));
      expect(msg, contains('2'));
      expect(msg, isNot(contains('SECRETVALUE')));
    });

    test('contradb_move_fallback surfaces the 1-based figure position', () {
      final msg = importIssueMessage(
        l10n,
        issue('contradb_move_fallback', const {}, figIdx: 2),
      );
      expect(msg, contains('3'));
      expect(msg, isNot(contains('SECRETVALUE')));
    });

    test('cc_date_reduced_precision missing its year falls back to generic (no '
        '"year 0")', () {
      final msg = importIssueMessage(
        l10n,
        issue('cc_date_reduced_precision', {'field': 'revised'}),
      );
      // Falls back to the generic message (in debug the raw diagnostic is
      // appended, but the misleading "year 0" copy is never produced).
      expect(msg, contains(l10n.importIssueGeneric));
      expect(
        msg,
        isNot(
          contains(
            l10n.importIssueDateReducedPrecision(
              0,
              l10n.importDateFieldRevised,
            ),
          ),
        ),
      );
    });

    test('a date note with a missing/unrecognized field falls back to generic '
        '(no mislabeling)', () {
      for (final code in ['cc_unparsed_date', 'cc_date_assumed_mdy']) {
        final msg = importIssueMessage(l10n, issue(code, const {}));
        expect(msg, contains(l10n.importIssueGeneric), reason: code);
      }
      // Even with a valid year, an unrecognized field degrades to generic
      // rather than defaulting the field label.
      final reduced = importIssueMessage(
        l10n,
        issue('cc_date_reduced_precision', {'year': 2004, 'field': 'bogus'}),
      );
      expect(reduced, contains(l10n.importIssueGeneric));
    });
  });

  group('importRecordErrorMessage (CWE-209)', () {
    test('every ImportErrorCode maps to a non-generic string', () {
      final generic = {
        for (final stage in ImportStage.values)
          importRecordErrorMessage(
            l10n,
            ImportError(
              stage: stage,
              source: ProvenanceSource.contradb,
              message: 'x',
            ),
          ),
      };
      final seen = <String>{};
      for (final code in ImportErrorCode.values) {
        if (code == ImportErrorCode.unknown) continue;
        for (final stage in ImportStage.values) {
          final msg = importRecordErrorMessage(
            l10n,
            ImportError(
              stage: stage,
              source: ProvenanceSource.contradb,
              message: 'SECRET /Users/isaac/private.json',
              code: code,
            ),
          );
          expect(msg, isNotEmpty, reason: code.name);
          expect(generic, isNot(contains(msg)), reason: code.name);
          expect(msg, isNot(contains('SECRET')), reason: code.name);
          if (stage == ImportStage.discover) {
            expect(seen.add(msg), isTrue, reason: '${code.name} is distinct');
          }
        }
      }
    });

    test('an unknown code falls back to the stage message', () {
      const error = ImportError(
        stage: ImportStage.discover,
        source: ProvenanceSource.contradb,
        message: 'x',
      );
      expect(
        importRecordErrorMessage(l10n, error),
        l10n.importRecordErrorDiscover,
      );
    });

    test('never surfaces the raw error message, whatever the stage', () {
      for (final stage in ImportStage.values) {
        final error = ImportError(
          stage: stage,
          source: ProvenanceSource.contradb,
          message: 'SECRET /Users/isaac/private/path.json parse blew up',
          externalId: 'ext-42',
        );
        final msg = importRecordErrorMessage(l10n, error);
        expect(msg, isNotEmpty, reason: stage.name);
        expect(msg, isNot(contains('SECRET')), reason: stage.name);
        expect(msg, isNot(contains('/Users/isaac')), reason: stage.name);
        expect(msg, isNot(contains('ext-42')), reason: stage.name);
      }
    });
  });

  group('archiveIntakeRejectionMessage', () {
    test('every reason resolves to a non-empty string', () {
      for (final reason in ArchiveIntakeRejectionReason.values) {
        expect(archiveIntakeRejectionMessage(l10n, reason), isNotEmpty);
      }
    });
  });

  group('migration error labels', () {
    test('downgrade message is non-empty', () {
      expect(databaseDowngradeMessage(l10n), isNotEmpty);
    });

    test('unknown snapshot cause has no trailing sentence', () {
      expect(
        snapshotCauseSentence(l10n, SnapshotFailureCause.unknown),
        isEmpty,
      );
    });

    test('a database another app holds open gets its own copy, naming '
        'the remedy rather than the disk/folder advice', () {
      final failure = SnapshotFailure(
        fromVersion: 2,
        toVersion: 2,
        cause: SnapshotFailureCause.databaseInUse,
        error: const SnapshotDatabaseInUse('/raw/path'),
      );
      final consent = migrationSnapshotConsentBody(l10n, failure);
      final aborted = migrationSnapshotAbortedMessage(l10n, failure);
      for (final text in [consent, aborted]) {
        expect(
          text.toLowerCase(),
          contains('another app has your library open'),
        );
        expect(text.toLowerCase(), contains('close any other app'));
        expect(text.toLowerCase(), isNot(contains('free up space')));
        expect(text, isNot(contains('/raw/path')));
      }
      // The reset flow appends the sentence alone: it names the remedy too.
      expect(
        snapshotCauseSentence(l10n, SnapshotFailureCause.databaseInUse),
        contains('Close any other app'),
      );
    });

    test('the generic consent body weaves in a known cause', () {
      final failure = SnapshotFailure(
        fromVersion: 1,
        toVersion: 2,
        cause: SnapshotFailureCause.diskFull,
        error: 'x',
      );
      expect(
        migrationSnapshotConsentBody(l10n, failure),
        contains('\n\n${l10n.migrationSnapshotCauseDiskFull}'),
      );
      expect(
        migrationSnapshotConsentBody(
          l10n,
          SnapshotFailure(
            fromVersion: 1,
            toVersion: 2,
            cause: SnapshotFailureCause.unknown,
            error: 'x',
          ),
        ),
        l10n.migrationSnapshotConsentBody(''),
      );
    });

    test('known snapshot causes weave a cause sentence into the message', () {
      for (final cause in [
        SnapshotFailureCause.diskFull,
        SnapshotFailureCause.unwritableBackupsDir,
      ]) {
        final failure = SnapshotFailure(
          fromVersion: 1,
          toVersion: 2,
          cause: cause,
          error: 'raw /path detail',
        );
        final msg = migrationSnapshotAbortedMessage(l10n, failure);
        expect(msg, contains(snapshotCauseSentence(l10n, cause)));
        expect(msg, isNot(contains('/path')));
      }
    });
  });
}
