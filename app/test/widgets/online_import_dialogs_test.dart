import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/callersbox_online.dart';
import 'package:compendium_app/src/data/import_io.dart'
    show UrlFetchFailureReason;
import 'package:compendium_app/src/data/online_search.dart';
import 'package:compendium_app/src/search/dance_detail_data.dart';
import 'package:compendium_app/src/widgets/online_import_dialogs.dart';
import 'package:compendium_app/src/widgets/online_import_snack_bar.dart';

import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';
import '../support/screen_size.dart';
import '../support/test_repositories.dart';
import '../support/text_scale.dart';

/// Pumps a trigger button, opens [showOnlineImportVariationDialog], and
/// returns the result future.
Future<Future<DedupeResolution?> Function()> _pumpVariationDialog(
  WidgetTester tester, {
  String existingTitle = 'Tangled Yarns',
  String existingId = 'dance-001',
}) async {
  DedupeResolution? result;
  var completed = false;
  await tester.binding.setSurfaceSize(const Size(800, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (ctx) => TextButton(
            key: const ValueKey('open-dialog'),
            onPressed: () async {
              final l10n = AppLocalizations.of(ctx);
              result = await showOnlineImportVariationDialog(
                ctx,
                l10n,
                existingTitle: existingTitle,
                existingId: existingId,
              );
              completed = true;
            },
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  return () async {
    while (!completed) {
      await tester.pumpAndSettle();
    }
    return result;
  };
}

/// Pumps a trigger button, opens [showOnlineImportCrossSourceDuplicateDialog],
/// and returns the result future.
Future<Future<DedupeResolution?> Function()> _pumpCrossSourceDialog(
  WidgetTester tester, {
  String existingTitle = 'Tangled Yarns',
  String existingId = 'dance-002',
}) async {
  DedupeResolution? result;
  var completed = false;
  await tester.binding.setSurfaceSize(const Size(800, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (ctx) => TextButton(
            key: const ValueKey('open-dialog'),
            onPressed: () async {
              final l10n = AppLocalizations.of(ctx);
              result = await showOnlineImportCrossSourceDuplicateDialog(
                ctx,
                l10n,
                existingTitle: existingTitle,
                existingId: existingId,
              );
              completed = true;
            },
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  return () async {
    while (!completed) {
      await tester.pumpAndSettle();
    }
    return result;
  };
}

/// Fake service: the first import returns [firstKind]; once a resolution is
/// supplied it returns `created`. Records every call so a test can see which
/// resolution (if any) was retried.
class _ConfirmingService implements OnlineSearchService {
  _ConfirmingService(this.firstKind);

  final OnlineImportKind firstKind;
  final resolutions = <DedupeResolution?>[];

  @override
  OnlineSource get source => OnlineSource.callersBox;

  @override
  Future<List<OnlineSearchResultRow>> search(OnlineSearchQuery query) =>
      throw UnimplementedError();

  @override
  Future<OnlinePreview> loadPreview(
    CompendiumRepositories repos,
    OnlineSearchResultRow result, {
    DateTime? now,
    DedupeIndex? index,
  }) => throw UnimplementedError();

  @override
  Future<OnlineImportResult> import(
    CompendiumRepositories repos,
    ImportRecordPlan plan, {
    DateTime? now,
    DedupeResolution? ambiguousResolution,
    List<String> defaultTagIds = const [],
  }) async {
    resolutions.add(ambiguousResolution);
    if (ambiguousResolution == null) {
      return OnlineImportResult(
        kind: firstKind,
        title: 'Existing Dance',
        danceId: 'existing',
      );
    }
    return const OnlineImportResult(
      kind: OnlineImportKind.created,
      title: 'Remote Dance',
      danceId: 'imported',
    );
  }
}

OnlinePreview _preview() {
  final dance = Dance(
    id: '',
    title: 'Remote Dance',
    authorIds: const [],
    tagIds: const [],
    tunes: const [],
    form: DanceForm.contra,
    formation: const Formation(FormationShape.dupleImproper),
    status: DanceStatus.active,
    figures: const [],
    customFields: const [],
    hook: '',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );
  return OnlinePreview(
    result: OnlineSearchResultRow(
      source: OnlineSource.callersBox,
      id: 'remote',
      name: 'Remote Dance',
      author: '',
      formation: '',
    ),
    detail: DanceDetailData(
      dance: dance,
      authorNames: const [],
      tagNames: const [],
      customFields: const [],
      relatedDanceTitles: const {},
      sourcesById: const {},
      crossRefLinker: DanceTitleLinker.build(const [], excludeId: ''),
    ),
    plan: ImportRecordPlan(
      draft: StructuredDraft(
        dance: dance,
        raw: const RawRecord(
          source: ProvenanceSource.callersbox,
          externalId: 'remote',
          payload: '{}',
        ),
      ),
      verdict: DedupeVerdict.isNew(),
    ),
  );
}

/// Pumps a button that runs [resolveAndImportOnline] against [service]; the
/// returned callback awaits the helper's result.
Future<Future<OnlineImportResult?> Function()> _pumpResolve(
  WidgetTester tester,
  _ConfirmingService service,
) async {
  OnlineImportResult? result;
  var completed = false;
  final repos = openTestRepositories();
  await tester.binding.setSurfaceSize(const Size(800, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (ctx) => TextButton(
            key: const ValueKey('open-dialog'),
            onPressed: () async {
              result = await resolveAndImportOnline(
                ctx,
                service: service,
                repos: repos,
                preview: _preview(),
                l10n: AppLocalizations.of(ctx),
              );
              completed = true;
            },
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open-dialog')));
  return () async {
    while (!completed) {
      await tester.pumpAndSettle();
    }
    return result;
  };
}

void main() {
  group('showOnlineImportVariationDialog (#797)', () {
    testWidgets('Cancel returns null', (tester) async {
      final getResult = await _pumpVariationDialog(tester);
      await tester.tap(find.byKey(const ValueKey('open-dialog')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('online-import-variation-cancel')),
      );
      final result = await getResult();
      expect(result, isNull);
    });

    testWidgets('variation button returns DedupeResolution.variation', (
      tester,
    ) async {
      final getResult = await _pumpVariationDialog(
        tester,
        existingId: 'dance-xyz',
      );
      await tester.tap(find.byKey(const ValueKey('open-dialog')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('online-import-variation-as-variation')),
      );
      final result = await getResult();
      expect(result?.kind, DedupeResolutionKind.variation);
      expect(result?.targetDanceId, 'dance-xyz');
    });

    testWidgets('same-dance button returns DedupeResolution.link', (
      tester,
    ) async {
      final getResult = await _pumpVariationDialog(
        tester,
        existingId: 'dance-abc',
      );
      await tester.tap(find.byKey(const ValueKey('open-dialog')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('online-import-variation-same-dance')),
      );
      final result = await getResult();
      expect(result?.kind, DedupeResolutionKind.link);
      expect(result?.targetDanceId, 'dance-abc');
    });
  });

  group('showOnlineImportCrossSourceDuplicateDialog (#811)', () {
    testWidgets('Cancel returns null — nothing is written', (tester) async {
      // RED (naive regression): if the cross-source dialog were skipped and
      // the identical-figures case fell through to duplicate(), no dialog
      // would appear. This test ensures the dialog shows and Cancel returns
      // null (so the caller writes nothing).
      final getResult = await _pumpCrossSourceDialog(tester);
      await tester.tap(find.byKey(const ValueKey('open-dialog')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(
          const ValueKey('online-import-cross-source-duplicate-dialog'),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(
          const ValueKey('online-import-cross-source-duplicate-cancel'),
        ),
      );
      final result = await getResult();
      expect(result, isNull);
    });

    testWidgets(
      '"Same dance" returns DedupeResolution.link — no variation offered',
      (tester) async {
        // The dialog must NOT offer "Import as a variation" for identical-figure
        // cross-source imports: a variation of canonically identical figures
        // would be indistinguishable in its figures from the original — the
        // original problem wearing a button.
        final getResult = await _pumpCrossSourceDialog(
          tester,
          existingId: 'dance-def',
        );
        await tester.tap(find.byKey(const ValueKey('open-dialog')));
        await tester.pumpAndSettle();

        // Variation button must be absent.
        expect(
          find.byKey(const ValueKey('online-import-variation-as-variation')),
          findsNothing,
        );

        await tester.tap(
          find.byKey(
            const ValueKey('online-import-cross-source-duplicate-same-dance'),
          ),
        );
        final result = await getResult();
        expect(result?.kind, DedupeResolutionKind.link);
        expect(result?.targetDanceId, 'dance-def');
      },
    );

    testWidgets('"Import a second copy" returns DedupeResolution.duplicate', (
      tester,
    ) async {
      // RED (naive regression): removing the "Import a second copy" button
      // leaves the user with no way to keep both sources, because Cancel
      // aborts the import entirely. This test confirms the button is present
      // and returns DedupeResolution.duplicate (which the pipeline commits as
      // a new dance via CommitAction.duplicate, creating the second copy).
      final getResult = await _pumpCrossSourceDialog(tester);
      await tester.tap(find.byKey(const ValueKey('open-dialog')));
      await tester.pumpAndSettle();

      // Button must be present.
      expect(
        find.byKey(
          const ValueKey('online-import-cross-source-duplicate-import-copy'),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(
          const ValueKey('online-import-cross-source-duplicate-import-copy'),
        ),
      );
      final result = await getResult();
      expect(result?.kind, DedupeResolutionKind.duplicate);
    });

    testWidgets('dialog title reads as expected', (tester) async {
      final getResult = await _pumpCrossSourceDialog(tester);
      await tester.tap(find.byKey(const ValueKey('open-dialog')));
      await tester.pumpAndSettle();

      // The title is the localized cross-source key, not the variation one.
      expect(find.text('You already have this dance'), findsOneWidget);
      // The variation dialog title ("Variation of ...?") must not appear.
      expect(find.textContaining('Variation of'), findsNothing);

      // Dismiss to keep test clean.
      await tester.tap(
        find.byKey(
          const ValueKey('online-import-cross-source-duplicate-cancel'),
        ),
      );
      await getResult();
    });

    // INTAKE-5: the dialog is also shown for a dance the user typed in, which
    // has no source, so its wording must not claim one.
    testWidgets('its body names no source', (tester) async {
      final getResult = await _pumpCrossSourceDialog(tester);
      await tester.tap(find.byKey(const ValueKey('open-dialog')));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Your collection already has "Tangled Yarns". Both versions have '
          'the same sequence of moves.',
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('source'),
        ),
        findsNothing,
      );

      await tester.tap(
        find.byKey(
          const ValueKey('online-import-cross-source-duplicate-cancel'),
        ),
      );
      await getResult();
    });
  });

  group('resolveAndImportOnline', () {
    testWidgets('retries with the chosen resolution after needsConfirmation', (
      tester,
    ) async {
      final service = _ConfirmingService(OnlineImportKind.needsConfirmation);
      final getResult = await _pumpResolve(tester, service);
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('online-import-variation-as-variation')),
      );
      final result = await getResult();

      expect(result?.kind, OnlineImportKind.created);
      expect(service.resolutions, hasLength(2));
      expect(service.resolutions[0], isNull);
      expect(service.resolutions[1]?.kind, DedupeResolutionKind.variation);
      expect(service.resolutions[1]?.targetDanceId, 'existing');
    });

    testWidgets(
      'retries with the chosen resolution after needsConfirmationIdentical',
      (tester) async {
        final service = _ConfirmingService(
          OnlineImportKind.needsConfirmationIdentical,
        );
        final getResult = await _pumpResolve(tester, service);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(
            const ValueKey('online-import-cross-source-duplicate-import-copy'),
          ),
        );
        final result = await getResult();

        expect(result?.kind, OnlineImportKind.created);
        expect(service.resolutions[1]?.kind, DedupeResolutionKind.duplicate);
      },
    );

    testWidgets(
      'returns null and writes nothing when the dialog is cancelled',
      (tester) async {
        final service = _ConfirmingService(OnlineImportKind.needsConfirmation);
        final getResult = await _pumpResolve(tester, service);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('online-import-variation-cancel')),
        );
        final result = await getResult();

        expect(result, isNull);
        // Only the probing import ran; no resolved retry was committed.
        expect(service.resolutions, [isNull]);
      },
    );

    testWidgets('returns the first result untouched when no confirmation is '
        'needed', (tester) async {
      final service = _ConfirmingService(OnlineImportKind.alreadyInCollection);
      final getResult = await _pumpResolve(tester, service);
      final result = await getResult();

      expect(result?.kind, OnlineImportKind.alreadyInCollection);
      expect(find.byType(AlertDialog), findsNothing);
      expect(service.resolutions, [isNull]);
    });
  });

  group('resolveAndImportOnline: possible matches (#1907)', () {
    // The real Caller's Box service and a real collection: `A-1 Reel
    // {variant}` by Chris Weiler arriving beside his `A1 Reel (Imp Var)`.
    Future<
      ({
        CompendiumRepositories repos,
        Future<OnlineImportResult?> Function() run,
      })
    >
    pump(WidgetTester tester, {bool deleteCandidate = false}) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'weiler', name: 'Chris Weiler'),
      );
      final stamp = DateTime.utc(2026);
      await repos.dances.create(
        Dance(
          id: 'impvar',
          title: 'A1 Reel (Imp Var)',
          authorIds: const ['weiler'],
          createdAt: stamp,
          updatedAt: stamp,
        ),
      );
      final service = CallersBoxOnline(
        jsonFetcher: (_) async => jsonEncode({
          'ID': '1606',
          'Name': 'A-1 Reel {variant}',
          'Authors': ['Chris Weiler'],
          'Permission': 'full',
          'phrases': [
            {
              'name': 'A1',
              'figures': ['(8) Long lines forward and back'],
            },
          ],
        }),
      );
      final preview = await service.loadPreview(
        repos,
        const OnlineSearchResultRow(
          source: OnlineSource.callersBox,
          id: '1606',
          name: '',
          author: '',
          formation: '',
        ),
      );
      if (deleteCandidate) {
        await repos.dances.softDelete('impvar', at: DateTime.utc(2026, 2));
      }
      OnlineImportResult? result;
      var completed = false;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                key: const ValueKey('open-dialog'),
                onPressed: () async {
                  result = await resolveAndImportOnline(
                    ctx,
                    service: service,
                    repos: repos,
                    preview: preview,
                    l10n: AppLocalizations.of(ctx),
                  );
                  completed = true;
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-dialog')));
      await tester.pumpAndSettle();
      return (
        repos: repos,
        run: () async {
          while (!completed) {
            await tester.pumpAndSettle();
          }
          return result;
        },
      );
    }

    testWidgets('"Import as a new dance" adds a dance and replaces nothing', (
      tester,
    ) async {
      final (:repos, :run) = await pump(tester);
      await tester.tap(
        find.byKey(const ValueKey('online-import-possible-match-new')),
      );
      final result = await run();

      expect(result?.kind, OnlineImportKind.created);
      expect(result?.danceId, isNot('impvar'));
      expect(await repos.dances.listAll(), hasLength(2));
      expect(
        (await repos.dances.getById('impvar'))!.title,
        'A1 Reel (Imp Var)',
      );
    });

    testWidgets('Cancel returns null and writes nothing', (tester) async {
      final (:repos, :run) = await pump(tester);
      await tester.tap(
        find.byKey(const ValueKey('online-import-possible-match-cancel')),
      );

      expect(await run(), isNull);
      expect(await repos.dances.listAll(), hasLength(1));
    });

    testWidgets('a candidate deleted since the preview leaves nothing to ask '
        'about, so the dance is simply added', (tester) async {
      final (:repos, :run) = await pump(tester, deleteCandidate: true);

      expect(
        find.byKey(const ValueKey('online-import-possible-match-dialog')),
        findsNothing,
      );
      final result = await run();
      expect(result?.kind, OnlineImportKind.created);
      expect(await repos.dances.listAll(), hasLength(1));
    });
  });

  group('resolveAndImportOnline: several of your dances match (#3135)', () {
    // Two of the caller's dances share the incoming Caller's Box dance's title
    // and author, so both are confident matches. #3119's rule for the import
    // review applies here too: each is offered with what tells it apart, and
    // the one the caller picks is the one compared, replaced and undone.
    final incomingJson = jsonEncode({
      'ID': '2201',
      'Name': 'Mad Robin Medley',
      'Authors': ['Chris Weiler'],
      'Permission': 'full',
      'phrases': [
        {
          'name': 'A1',
          'figures': ['(8) Long lines forward and back'],
        },
      ],
    });

    List<Figure> figuresOf(Dance dance) =>
        (dance.figuresSource as DecodedFigures).figures;

    // The same dance as The Caller's Box serves it without the choreographer's
    // permission to share figures: replacing a dance with it would erase them.
    final incomingFigurelessJson = jsonEncode({
      'ID': '2201',
      'Name': 'Mad Robin Medley',
      'Authors': ['Chris Weiler'],
      'Permission': 'limited',
      'FormationBase': 'Duple Minor - Improper',
      'Progression': 'Single',
    });

    Future<
      ({
        CompendiumRepositories repos,
        Future<OnlineImportResult?> Function() run,
      })
    >
    pump(
      WidgetTester tester, {
      bool alike = false,
      bool figureless = false,
      bool mineIdentical = false,
      Size size = const Size(800, 1200),
      double textScale = 1,
    }) async {
      await setScreenSize(tester, size);
      final service = CallersBoxOnline(
        jsonFetcher: (_) async =>
            figureless ? incomingFigurelessJson : incomingJson,
      );
      const row = OnlineSearchResultRow(
        source: OnlineSource.callersBox,
        id: '2201',
        name: '',
        author: '',
        formation: '',
      );
      // When [mineIdentical], your own edition has the incoming figures, as
      // parsed into a collection that has neither edition.
      final incomingFigures = mineIdentical
          ? figuresOf(
              (await service.loadPreview(
                openTestRepositories(),
                row,
              )).plan.draft.dance,
            )
          : null;
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'weiler', name: 'Chris Weiler'),
      );
      final stamp = DateTime.utc(2026);
      // Your own edition: two figures, entered by hand.
      await repos.dances.create(
        Dance(
          id: 'mine',
          title: 'Mad Robin Medley',
          authorIds: const ['weiler'],
          figures:
              incomingFigures ??
              [
                customFigure('Circle left once around'),
                customFigure('Neighbor swing'),
              ],
          createdAt: stamp,
          updatedAt: stamp,
        ),
      );
      // A second edition: three figures, from ContraDB (or, when [alike],
      // exactly like the first, so nothing tells them apart).
      await repos.dances.create(
        Dance(
          id: 'other',
          title: 'Mad Robin Medley',
          authorIds: const ['weiler'],
          figures: [
            customFigure('Circle left once around'),
            customFigure('Neighbor swing'),
            if (!alike) customFigure('Partner balance and swing'),
          ],
          provenance: alike
              ? null
              : Provenance(
                  source: ProvenanceSource.contradb,
                  externalId: '77',
                  importedAt: stamp,
                ),
          createdAt: stamp,
          updatedAt: stamp,
        ),
      );
      final preview = await service.loadPreview(repos, row);
      OnlineImportResult? result;
      var completed = false;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: textScaleBuilder(textScale),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                key: const ValueKey('open-dialog'),
                onPressed: () async {
                  final l10n = AppLocalizations.of(ctx);
                  final messenger = ScaffoldMessenger.of(ctx);
                  result = await resolveAndImportOnline(
                    ctx,
                    service: service,
                    repos: repos,
                    preview: preview,
                    l10n: l10n,
                  );
                  // As every surface does: report the result, with Undo.
                  if (result case final done?) {
                    showOnlineImportSnackBar(
                      messenger,
                      l10n: l10n,
                      result: done,
                      repos: repos,
                      accessibleNavigation: true,
                    );
                  }
                  completed = true;
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-dialog')));
      await tester.pumpAndSettle();
      return (
        repos: repos,
        run: () async {
          while (!completed) {
            await tester.pumpAndSettle();
          }
          return result;
        },
      );
    }

    Finder option(String id) =>
        find.byKey(ValueKey('online-import-confident-match-$id'));

    testWidgets('offers both, each with what tells it apart', (tester) async {
      await pump(tester);

      expect(
        find.byKey(const ValueKey('online-import-confident-match-dialog')),
        findsOneWidget,
      );
      expect(option('mine'), findsOneWidget);
      expect(option('other'), findsOneWidget);
      expect(
        find.descendant(
          of: option('mine'),
          matching: find.text('By Chris Weiler · 2 figures'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: option('other'),
          matching: find.text('By Chris Weiler · 3 figures · From ContraDB'),
        ),
        findsOneWidget,
      );
      // Nothing is asked about either dance until the caller picks one.
      expect(
        find.byKey(const ValueKey('online-import-variation-dialog')),
        findsNothing,
      );
    });

    // FIX-A (screenshot review, 2026-12-21): the question after the choice
    // named the chosen dance by its title alone, which every offered dance
    // shares; it now says which one, as the chooser did.
    const chosen = ValueKey('online-import-chosen-dance-details');

    testWidgets('the question about a chosen dance that differs says which '
        'one was chosen', (tester) async {
      await pump(tester);
      await tester.tap(option('other'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('online-import-variation-dialog')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('online-import-variation-dialog')),
          matching: find.byKey(chosen),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'The one you chose: By Chris Weiler · 3 figures · From ContraDB',
        ),
        findsOneWidget,
      );
    });

    testWidgets('at 2x text on a 360 dp phone the question naming the chosen '
        'dance wraps without overflow', (tester) async {
      // Real glyph widths: the test font's full-em boxes stack the chooser's
      // buttons over its rows at this size.
      await loadBundledFonts(tester);
      await pump(tester, size: const Size(360, 740), textScale: 2);
      await tester.ensureVisible(option('other'));
      await tester.pumpAndSettle();
      await tester.tap(option('other'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('online-import-variation-dialog')),
        findsOneWidget,
      );
      await tester.ensureVisible(find.byKey(chosen));
      expect(
        find.text(
          'The one you chose: By Chris Weiler · 3 figures · From ContraDB',
        ),
        findsOneWidget,
      );
    });

    testWidgets('the question about a chosen dance that is identical says '
        'which one was chosen', (tester) async {
      await pump(tester, mineIdentical: true);
      await tester.tap(option('mine'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(
          const ValueKey('online-import-cross-source-duplicate-dialog'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(
            const ValueKey('online-import-cross-source-duplicate-dialog'),
          ),
          matching: find.byKey(chosen),
        ),
        findsOneWidget,
      );
      expect(
        find.text('The one you chose: By Chris Weiler · 1 figure'),
        findsOneWidget,
      );
    });

    testWidgets('Same dance replaces only the chosen dance, and Undo restores '
        'only that one', (tester) async {
      final (:repos, :run) = await pump(tester);
      final mineBefore = figuresOf((await repos.dances.getById('mine'))!);
      final otherBefore = figuresOf((await repos.dances.getById('other'))!);

      await tester.tap(option('other'));
      await tester.pumpAndSettle();
      // The comparison is against the chosen dance: its figures differ.
      expect(
        find.byKey(const ValueKey('online-import-variation-dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('online-import-variation-same-dance')),
      );
      final result = await run();

      expect(result?.kind, OnlineImportKind.created);
      expect(result?.danceId, 'other');
      expect(await repos.dances.listAll(), hasLength(2));
      // The incoming record's one figure, over the chosen dance's three.
      expect(figuresOf((await repos.dances.getById('other'))!), hasLength(1));
      expect(figuresOf((await repos.dances.getById('mine'))!), mineBefore);

      await tester.tap(find.byKey(const ValueKey('online-import-undo')));
      await tester.pumpAndSettle();

      expect(await repos.dances.listAll(), hasLength(2));
      expect(figuresOf((await repos.dances.getById('other'))!), otherBefore);
      expect(figuresOf((await repos.dances.getById('mine'))!), mineBefore);
    });

    testWidgets('Import as a variation varies the chosen dance', (
      tester,
    ) async {
      final (:repos, :run) = await pump(tester);
      await tester.tap(option('mine'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('online-import-variation-as-variation')),
      );
      final result = await run();

      expect(result?.kind, OnlineImportKind.created);
      final created = (await repos.dances.getById(result!.danceId!))!;
      expect(created.id, isNot(anyOf('mine', 'other')));
      expect(
        [
          for (final link in created.links)
            if (link.kind == LinkKind.relatedDance) link.targetDanceId,
        ],
        ['mine'],
      );
    });

    testWidgets('dances that look exactly alike are not offered to replace', (
      tester,
    ) async {
      final (:repos, :run) = await pump(tester, alike: true);

      expect(
        find.byKey(const ValueKey('online-import-confident-match-dialog')),
        findsOneWidget,
      );
      expect(option('mine'), findsNothing);
      expect(option('other'), findsNothing);
      // Nothing is left to choose, so the dialog does not ask for a choice.
      expect(
        tester
            .widget<Text>(
              find.byKey(
                const ValueKey('online-import-confident-match-none-offered'),
              ),
            )
            .data,
        contains('none of them can be chosen here'),
      );
      expect(find.textContaining('Choose the one'), findsNothing);
      expect(
        find.byKey(const ValueKey('online-import-confident-match-withheld')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey('online-import-confident-match-new')),
      );
      final result = await run();

      expect(result?.kind, OnlineImportKind.created);
      expect(result?.danceId, isNot(anyOf('mine', 'other')));
      expect(await repos.dances.listAll(), hasLength(3));
    });

    // Overflow is what this can catch (shown red by removing the scroll
    // view); the 48 dp heights pin today's ListTile and button sizes.
    testWidgets('at 2x text on a 360 dp phone the dialog does not overflow and '
        'its targets stay at least 48 dp tall', (tester) async {
      await pump(tester, size: const Size(360, 740), textScale: 2);

      expect(tester.takeException(), isNull);
      for (final id in ['mine', 'other']) {
        await tester.ensureVisible(option(id));
        expect(tester.getSize(option(id)).height, greaterThanOrEqualTo(48));
      }
      expect(
        find.text('By Chris Weiler · 3 figures · From ContraDB'),
        findsOneWidget,
      );
      for (final key in [
        'online-import-confident-match-cancel',
        'online-import-confident-match-new',
      ]) {
        expect(
          tester.getSize(find.byKey(ValueKey(key))).height,
          greaterThanOrEqualTo(48),
        );
      }
    });

    testWidgets('a chosen dance deleted while the dialog was open is not '
        'imported over: the question is asked again about the one left', (
      tester,
    ) async {
      final (:repos, :run) = await pump(tester);
      await repos.dances.softDelete('other', at: DateTime.utc(2026, 2));
      await tester.tap(option('other'));
      await tester.pumpAndSettle();

      // One dance is left, so it is asked about directly, and not as the
      // one chosen: the user chose the dance that went.
      expect(
        find.byKey(const ValueKey('online-import-variation-dialog')),
        findsOneWidget,
      );
      expect(find.byKey(chosen), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('online-import-variation-same-dance')),
      );
      final result = await run();

      expect(result?.kind, OnlineImportKind.created);
      expect(result?.danceId, 'mine');
      expect(figuresOf((await repos.dances.getById('mine'))!), hasLength(1));
    });

    testWidgets('a record with no figures can vary the chosen dance but not '
        'replace it', (tester) async {
      final (:repos, :run) = await pump(tester, figureless: true);
      await tester.tap(option('other'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('online-import-variation-same-dance')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('online-import-no-figures-note')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('online-import-variation-as-variation')),
      );
      final result = await run();

      expect(result?.kind, OnlineImportKind.created);
      expect(result?.danceId, isNot(anyOf('mine', 'other')));
      expect(figuresOf((await repos.dances.getById('other'))!), hasLength(3));
    });

    test('the service asks for a choice, in candidate order, and writes '
        'nothing', () async {
      final repos = openTestRepositories();
      final stamp = DateTime.utc(2026);
      for (final id in ['a', 'b']) {
        await repos.dances.create(
          Dance(
            id: id,
            title: 'Mad Robin Medley',
            createdAt: stamp,
            updatedAt: stamp,
          ),
        );
      }
      final incoming = Dance(
        id: '',
        title: 'Mad Robin Medley',
        figures: [customFigure('Long lines forward and back')],
        createdAt: stamp,
        updatedAt: stamp,
      );
      final result = await commitPreviewedOnlinePlan(
        repos,
        ImportRecordPlan(
          draft: StructuredDraft(
            dance: incoming,
            raw: const RawRecord(
              source: ProvenanceSource.contradb,
              externalId: '9',
              payload: '{}',
            ),
          ),
          verdict: DedupeVerdict.ambiguous(const [
            DedupeCandidate(danceId: 'b', score: 1, confident: true),
            DedupeCandidate(danceId: 'x', score: 0.8),
            DedupeCandidate(danceId: 'a', score: 1, confident: true),
          ]),
        ),
        now: stamp,
        ambiguousResolution: null,
        defaultTagIds: const [],
        importFailedReason: UrlFetchFailureReason.contraDbImportFailed,
        debugLabel: 'test',
      );

      expect(result.kind, OnlineImportKind.needsConfidentMatchChoice);
      expect(result.confidentMatchIds, ['b', 'a']);
      expect(result.danceId, isNull);
      expect(await repos.dances.listAll(), hasLength(2));
    });

    testWidgets('Cancel returns null and writes nothing', (tester) async {
      final (:repos, :run) = await pump(tester);
      await tester.tap(
        find.byKey(const ValueKey('online-import-confident-match-cancel')),
      );

      expect(await run(), isNull);
      expect(await repos.dances.listAll(), hasLength(2));
    });
  });

  group('resolveAndImportOnline: a figureless record', () {
    // The Caller's Box record for a dance whose permission is below `full`:
    // metadata only. Replacing a dance with it would erase its figures.
    final figurelessJson = jsonEncode({
      'ID': '1606',
      'Name': 'A-1 Reel {variant}',
      'Authors': ['Chris Weiler'],
      'Permission': 'limited',
      'FormationBase': 'Duple Minor - Improper',
      'Progression': 'Single',
    });

    Future<
      ({
        CompendiumRepositories repos,
        Future<OnlineImportResult?> Function() run,
      })
    >
    pump(
      WidgetTester tester, {
      required String existingTitle,
      Provenance? provenance,
      bool existingHasFigures = true,
    }) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'weiler', name: 'Chris Weiler'),
      );
      final stamp = DateTime.utc(2026);
      await repos.dances.create(
        Dance(
          id: 'mine',
          title: existingTitle,
          authorIds: const ['weiler'],
          figures: existingHasFigures
              ? [customFigure('Circle left once around')]
              : const [],
          provenance: provenance,
          createdAt: stamp,
          updatedAt: stamp,
        ),
      );
      final service = CallersBoxOnline(
        jsonFetcher: (_) async => figurelessJson,
      );
      final preview = await service.loadPreview(
        repos,
        const OnlineSearchResultRow(
          source: OnlineSource.callersBox,
          id: '1606',
          name: '',
          author: '',
          formation: '',
        ),
      );
      OnlineImportResult? result;
      var completed = false;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                key: const ValueKey('open-dialog'),
                onPressed: () async {
                  result = await resolveAndImportOnline(
                    ctx,
                    service: service,
                    repos: repos,
                    preview: preview,
                    l10n: AppLocalizations.of(ctx),
                  );
                  completed = true;
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-dialog')));
      await tester.pumpAndSettle();
      return (
        repos: repos,
        run: () async {
          while (!completed) {
            await tester.pumpAndSettle();
          }
          return result;
        },
      );
    }

    Future<void> expectMineUntouched(CompendiumRepositories repos) async {
      final mine = (await repos.dances.getById('mine'))!;
      expect(mine.figuresSource, isA<DecodedFigures>());
      expect((mine.figuresSource as DecodedFigures).figures, hasLength(1));
    }

    testWidgets('under another title is added as a new dance without asking '
        'which dance to replace', (tester) async {
      final (:repos, :run) = await pump(
        tester,
        existingTitle: 'A1 Reel (Imp Var)',
      );

      expect(
        find.byKey(const ValueKey('online-import-possible-match-dialog')),
        findsNothing,
      );
      final result = await run();
      expect(result?.kind, OnlineImportKind.created);
      expect(result?.danceId, isNot('mine'));
      expect(await repos.dances.listAll(), hasLength(2));
      await expectMineUntouched(repos);
    });

    testWidgets('matching your dance with different figures cannot replace it, '
        'but can still be a variation', (tester) async {
      final (:repos, :run) = await pump(
        tester,
        existingTitle: 'A-1 Reel {variant}',
      );

      expect(
        find.byKey(const ValueKey('online-import-variation-dialog')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('online-import-variation-same-dance')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey('online-import-variation-as-variation')),
      );
      final result = await run();

      expect(result?.kind, OnlineImportKind.created);
      expect(result?.danceId, isNot('mine'));
      expect(await repos.dances.listAll(), hasLength(2));
      await expectMineUntouched(repos);
    });

    testWidgets('identical to a copy from another source (both empty) cannot '
        'replace it either', (tester) async {
      final (:repos, :run) = await pump(
        tester,
        existingTitle: 'A-1 Reel {variant}',
        existingHasFigures: false,
        provenance: Provenance(
          source: ProvenanceSource.contradb,
          externalId: '77',
          importedAt: DateTime.utc(2026),
        ),
      );

      expect(
        find.byKey(
          const ValueKey('online-import-cross-source-duplicate-dialog'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const ValueKey('online-import-cross-source-duplicate-same-dance'),
        ),
        findsNothing,
      );
      await tester.tap(
        find.byKey(
          const ValueKey('online-import-cross-source-duplicate-import-copy'),
        ),
      );
      final result = await run();

      expect(result?.kind, OnlineImportKind.created);
      expect(await repos.dances.listAll(), hasLength(2));
    });
  });
}
