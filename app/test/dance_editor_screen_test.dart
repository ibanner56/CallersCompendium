import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/settings_keys.dart';
import 'package:compendium_app/src/data/walkthrough_snippet_library_controller.dart';
import 'package:compendium_app/src/data/walkthrough_snippet_library_scope.dart';
import 'package:compendium_app/src/editor/editor_draft_codec.dart';
import 'package:compendium_app/src/editor/editor_snapshot.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
import 'package:compendium_app/src/screens/dance_editor/dance_editor_form.dart';
import 'package:compendium_app/src/screens/dance_editor/name_picker.dart';
import 'package:compendium_app/src/screens/dance_list_screen.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/color_schemes.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';
import 'package:compendium_app/src/widgets/lingo_text_editing_controller.dart';
import 'package:compendium_app/src/widgets/section_header.dart';

import 'support/dropdown.dart';
import 'support/starting_figures.dart';
import 'support/test_repositories.dart';
import 'support/new_dance_draft.dart';
import 'support/real_fonts.dart';
import 'support/dance_editor_setup.dart';
import 'support/l10n_harness.dart';
import 'support/type_figure.dart';
import 'figures_support.dart';

final _now = DateTime.utc(2026, 1, 1);

class _SnippetSettings extends SettingsRepository {
  _SnippetSettings(super.db);

  Completer<void>? pendingWrite;
  int snippetWrites = 0;

  @override
  Future<void> set(String key, Object? value, {DateTime? at}) async {
    if (key == kWalkthroughSnippetsKey) {
      snippetWrites++;
      await pendingWrite?.future;
    }
    await super.set(key, value, at: at);
  }
}

Dance _dance({
  required String id,
  String title = 'Original',
  List<Figure> figures = const [],
  DanceForm form = DanceForm.contra,
  List<String> authorIds = const [],
  List<String> tagIds = const [],
  List<DanceLink> links = const [],
  List<CustomFieldValue> customFields = const [],
  DanceLevel? level,
  bool mixedLevel = false,
  int? rating,
  PartialDate? composedOn,
}) => Dance(
  id: id,
  title: title,
  figures: figures,
  form: form,
  authorIds: authorIds,
  tagIds: tagIds,
  links: links,
  customFields: customFields,
  level: level,
  mixedLevel: mixedLevel,
  rating: rating,
  composedOn: composedOn,
  createdAt: _now,
  updatedAt: _now,
);

/// Taps Save and reads back the dance [id] as it was stored.
Future<Dance> _saveAndRead(
  WidgetTester tester,
  CompendiumRepositories repos,
  String id,
) async {
  await tester.ensureVisible(find.byKey(const ValueKey('save-dance')));
  await tester.tap(find.byKey(const ValueKey('save-dance')));
  await tester.pumpAndSettle();
  return (await repos.dances.getById(id))!;
}

/// Whether primary focus is [finder]'s widget or inside it.
bool _focusIsWithin(Finder finder) {
  final focus = FocusManager.instance.primaryFocus;
  if (focus == null || finder.evaluate().isEmpty) return false;
  final target = finder.evaluate().first;
  var found = false;
  focus.context?.visitAncestorElements((e) {
    if (e == target) found = true;
    return !found;
  });
  return found || focus.context == target;
}

/// Pumps a trivial home that pushes the editor, so the editor's Save/pop flow
/// returns to a real route (mirroring how it is reached in the app).
Future<void> _pumpEditor(
  WidgetTester tester,
  CompendiumRepositories repos, {
  String? danceId,
  ThemeData? theme,
  Size surfaceSize = const Size(1200, 3600),
  Dialect? activeDialect,
  TextScaler? textScaler,
  WalkthroughSnippetLibraryController? snippetController,
}) async {
  // Tall surface so the full editor form (which grew with the walkthrough
  // field, #370, and the phrase-structure rows, #2304) lays out without the trailing controls falling beyond a
  // lazily-built ListView's cache extent, which makes `ensureVisible`
  // under-scroll the last element in widget tests.
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final notifier = ValueNotifier<Dialect>(activeDialect ?? Dialect.larksRobins);
  addTearDown(notifier.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      theme: theme,
      builder: (context, child) {
        Widget scoped = RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(notifier: notifier, child: child!),
        );
        if (snippetController != null) {
          scoped = WalkthroughSnippetLibraryScope(
            controller: snippetController,
            child: scoped,
          );
        }
        return textScaler == null
            ? scoped
            : MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: textScaler),
                child: scoped,
              );
      },
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            key: const ValueKey('open-editor'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<String>(
                builder: (_) => DanceEditorScreen(danceId: danceId),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open-editor')));
  await tester.pumpAndSettle();
  // Most tests reach the setup panel's fields, so it is opened for them; its
  // own folding is tested in dance_editor_setup_panel_test.dart.
  await openDanceEditorSetup(tester);
}

/// Types [typed] into figure [index]'s move field and taps the [optionId]
/// suggestion, mirroring the keyboard-first move picker.
/// Expands the accordion editor for the figure at [index] (no-op if the editor
/// is already open). Figures render as collapsed summary rows at rest.
Future<void> _openFigure(WidgetTester tester, int index) async {
  if (find.byKey(ValueKey('figure-$index-move-input')).evaluate().isNotEmpty) {
    return;
  }
  await tester.tap(find.byKey(ValueKey('figure-$index-summary')));
  await tester.pumpAndSettle();
}

/// Opens the ⋮ overflow menu for figure [index] and taps its [suffix] item
/// (e.g. 'delete', 'cut', 'move-up').
Future<void> _tapFigureMenuItem(
  WidgetTester tester,
  int index,
  String suffix,
) async {
  await tester.tap(find.byKey(ValueKey('figure-$index-menu')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('figure-$index-$suffix')));
  await tester.pumpAndSettle();
}

Future<void> _selectMoveInEditor(
  WidgetTester tester,
  int index,
  String typed,
  String optionId,
) async {
  await _openFigure(tester, index);
  await tester.enterText(
    find.byKey(ValueKey('figure-$index-move-input')),
    typed,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('figure-$index-move-option-$optionId')));
  await tester.pumpAndSettle();
}

/// Expands the collapsible "More details" (Tier 2) section so its fields
/// (status, level, dates, tags, tunes, links, published sources, related
/// dances, custom fields) become visible and hittable. Idempotent: if the
/// section is already expanded, it does nothing (so calling it again — e.g.
/// via [addRelatedDance] — never toggles it closed).
Future<void> _expandMoreDetails(WidgetTester tester) async {
  if (find.byKey(const ValueKey('related-dance-add')).evaluate().isNotEmpty) {
    return;
  }
  final tile = find.byKey(const ValueKey('more-details-tile'));
  await tester.ensureVisible(tile);
  await tester.tap(tile);
  await tester.pumpAndSettle();
}

/// The text box inside the field found by [field].
EditableText _editableIn(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );

/// Reads the value a dropdown's own [FormFieldState] is holding, which is what
/// the closed field displays.
///
/// Issue #775: these assertions used to read the value back out of a
/// value-encoded `ValueKey`, which only proved the parent passed that value
/// down. Going through the field's state proves the field is showing it.
T? _dropdownValue<T>(WidgetTester tester) => tester
    .state<FormFieldState<T>>(
      find.byWidgetPredicate((w) => w is AppDropdownField<T>),
    )
    .value;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('new dance: empty title blocks save', (tester) async {
    final repos = openTestRepositories();
    await _pumpEditor(tester, repos);

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    expect(find.text('Title is required'), findsOneWidget);
    expect(await repos.dances.listAll(), isEmpty);
  });

  testWidgets('the Hook field explains itself with a line of helper text', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpEditor(tester, repos);

    final helper = find.descendant(
      of: find.byKey(const ValueKey('hook-field')),
      matching: find.textContaining('Why you would call this dance'),
    );
    await tester.scrollUntilVisible(
      helper,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(helper, findsOneWidget);
  });

  testWidgets('new dance: save creates a dance', (tester) async {
    final repos = openTestRepositories();
    await _pumpEditor(tester, repos);

    await tester.enterText(
      find.byKey(const ValueKey('title-field')),
      'My New Dance',
    );
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final dances = await repos.dances.listAll();
    expect(dances, hasLength(1));
    expect(dances.single.title, 'My New Dance');
    // Returned to the launching route.
    expect(find.byKey(const ValueKey('open-editor')), findsOneWidget);
  });

  testWidgets('edit existing: title round-trips', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Original'));
    await _pumpEditor(tester, repos, danceId: 'd1');

    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller?.text,
      isNotNull,
    );
    expect(find.text('Original'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('title-field')),
      'Renamed',
    );
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(saved!.title, 'Renamed');
    // createdAt preserved from the original.
    expect(saved.createdAt, _now);
  });

  group("Rachel Fifer's dances keep larks and robins in the editor", () {
    final notedFigure = Figure(
      move: 'allemande',
      params: const {'beats': 8},
      note: 'role1s go first',
    );

    String noteOf(WidgetTester tester) => tester
        .widget<DanceEditorForm>(find.byType(DanceEditorForm))
        .controller
        .figureDrafts
        .first
        .note;

    Future<void> addRae(WidgetTester tester) async {
      await _pick(tester, 'author', 'Rae', 'c1');
    }

    testWidgets('adding and removing her as an author converts the drafts, and '
        'Save stores canonical role words', (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'c1', name: 'Rae Fifer'),
      );
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'c2', name: 'Gene Hubert'),
      );
      await repos.dances.create(
        _dance(id: 'd1', authorIds: ['c2'], figures: [notedFigure]),
      );
      await _pumpEditor(
        tester,
        repos,
        danceId: 'd1',
        activeDialect: Dialect.leadsFollows,
      );
      expect(noteOf(tester), 'leads go first');

      await addRae(tester);
      expect(noteOf(tester), 'larks go first');

      await _unpick(tester, 'author', 'c1');
      expect(noteOf(tester), 'leads go first');

      await addRae(tester);
      expect(noteOf(tester), 'larks go first');
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = await repos.dances.getById('d1');
      expect(saved!.authorIds, ['c2', 'c1']);
      expect(
        (saved.figuresSource as DecodedFigures).figures.first.note,
        'role1s go first',
      );
    });

    testWidgets('a title that names one of her dances converts the drafts '
        'when no author is named', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', figures: [notedFigure]));
      await _pumpEditor(
        tester,
        repos,
        danceId: 'd1',
        activeDialect: Dialect.leadsFollows,
      );
      expect(noteOf(tester), 'leads go first');

      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Renewed Joy',
      );
      await tester.pumpAndSettle();
      expect(noteOf(tester), 'larks go first');

      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Renewed',
      );
      await tester.pumpAndSettle();
      expect(noteOf(tester), 'leads go first');
    });
  });

  group('renaming an author onto a taken name (T3)', () {
    // `c1` sorts first, so it is the id a merge keeps (sync-spec §6.6).
    Future<CompendiumRepositories> seed() async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'c1', name: 'Pat Smith', website: 'pat.example'),
      );
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'c2', name: 'Sam Jones'),
      );
      await repos.dances.create(_dance(id: 'd1', authorIds: ['c2']));
      return repos;
    }

    Future<void> renameC2(
      WidgetTester tester, {
      required String name,
      String? website,
    }) async {
      await _editPicked(tester, 'author', 'c2');
      await tester.enterText(
        find.byKey(const ValueKey('choreographer-name-field')),
        name,
      );
      if (website != null) {
        await tester.enterText(
          find.byKey(const ValueKey('choreographer-website-field')),
          website,
        );
      }
      await tester.tap(find.byKey(const ValueKey('choreographer-save')));
      await tester.pumpAndSettle();
    }

    List<String> authorNames(WidgetTester tester) =>
        _pickedNames(tester, 'author');

    testWidgets('offers a merge, and Keep editing saves nothing and re-opens '
        'the details with the typed name', (tester) async {
      final repos = await seed();
      await _pumpEditor(tester, repos, danceId: 'd1');

      await renameC2(tester, name: 'Pat Smith');

      expect(find.byKey(const ValueKey('library-merge-offer')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('choreographer-duplicate-snackbar')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey('library-merge-offer-keep-editing')),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('choreographer-name-field')),
            )
            .controller!
            .text,
        'Pat Smith',
      );
      await tester.tap(find.byKey(const ValueKey('choreographer-cancel')));
      await tester.pumpAndSettle();

      // Issue #1348: nothing was written, so the chip still reads the stored
      // name, not the one that was typed.
      expect((await repos.choreographers.getById('c2'))!.name, 'Sam Jones');
      expect(authorNames(tester), ['Sam Jones']);
    });

    testWidgets('Merge lists the detail it drops, leaves one author, credits '
        'it in the draft, and Undo puts both back', (tester) async {
      final repos = await seed();
      await _pumpEditor(tester, repos, danceId: 'd1');

      await renameC2(tester, name: 'Pat Smith', website: 'sam.example');

      expect(find.textContaining('sam.example'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('library-merge-offer-merge')));
      await tester.pumpAndSettle();

      expect(await repos.choreographers.getById('c2'), isNull);
      expect(
        (await repos.choreographers.getById('c1'))!.website,
        'pat.example',
      );
      expect((await repos.dances.getById('d1'))!.authorIds, ['c1']);
      expect(authorNames(tester), ['Pat Smith']);

      await tester.tap(
        find.byKey(const ValueKey('dance-editor-author-merge-undo')),
      );
      await tester.pumpAndSettle();

      expect((await repos.choreographers.getById('c2'))!.name, 'Sam Jones');
      expect((await repos.dances.getById('d1'))!.authorIds, ['c2']);
      expect(authorNames(tester), ['Sam Jones']);
    });

    testWidgets('Undo of a merge of two authors the dance both credits '
        'puts both credits back in the draft', (tester) async {
      final repos = await seed();
      await repos.dances.update(_dance(id: 'd1', authorIds: ['c2', 'c1']));
      await _pumpEditor(tester, repos, danceId: 'd1');

      await renameC2(tester, name: 'Pat Smith');
      await tester.tap(find.byKey(const ValueKey('library-merge-offer-merge')));
      await tester.pumpAndSettle();
      expect(authorNames(tester), ['Pat Smith']);

      await tester.tap(
        find.byKey(const ValueKey('dance-editor-author-merge-undo')),
      );
      await tester.pumpAndSettle();
      expect(authorNames(tester), ['Sam Jones', 'Pat Smith']);

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      expect((await repos.dances.getById('d1'))!.authorIds, ['c2', 'c1']);
    });

    testWidgets('a name only a deleted author holds is taken, with the '
        "dialog's other details, and no merge offer", (tester) async {
      final repos = await seed();
      // `c1` is credited nowhere, so it can be deleted.
      final _ = await repos.references.deleteUnused(ReferenceKind.author, 'c1');
      await _pumpEditor(tester, repos, danceId: 'd1');

      await renameC2(tester, name: 'Pat Smith', website: 'sam.example');

      expect(find.byKey(const ValueKey('library-merge-offer')), findsNothing);
      expect(
        find.byKey(const ValueKey('choreographer-duplicate-snackbar')),
        findsNothing,
      );
      final renamed = await repos.choreographers.getById('c2');
      expect(renamed!.name, 'Pat Smith');
      expect(renamed.website, 'sam.example');
      expect(authorNames(tester), ['Pat Smith']);
    });

    testWidgets('after a merge, Save credits the merged author', (
      tester,
    ) async {
      final repos = await seed();
      await _pumpEditor(tester, repos, danceId: 'd1');

      await renameC2(tester, name: 'Pat Smith');
      await tester.tap(find.byKey(const ValueKey('library-merge-offer-merge')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = await repos.dances.getById('d1');
      expect(saved!.authorIds, ['c1']);
    });
  });

  testWidgets('walkthrough default persists independently of an unsaved dance', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await clearStartingFigures(repos);
    final settings = _SnippetSettings(repos.db);
    final snippets = WalkthroughSnippetLibraryController(settings);
    addTearDown(snippets.dispose);
    await _pumpEditor(tester, repos, snippetController: snippets);
    await tester.enterText(
      find.byKey(const ValueKey('title-field')),
      'Never saved',
    );
    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-add-figure')));
    await tester.pumpAndSettle();
    await _selectMoveInEditor(tester, 0, 'sw', 'swing');
    final editor = tester.widget<FigureListEditor>(
      find.byType(FigureListEditor),
    );
    final figure = editor.drafts.single.toFigure()!;
    final signature = figureSnippetSignature(figure, contraTaxonomy)!;
    await tester.tap(find.byKey(const ValueKey('figure-0-add-walkthrough')));
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('figure-0-walkthrough'));
    expect(find.textContaining('without saving this dance'), findsOneWidget);
    await tester.enterText(field, 'Turn together.');
    expect(settings.snippetWrites, 0);
    settings.pendingWrite = Completer<void>();
    await tester.tap(find.byKey(const ValueKey('figure-0-move-input')));
    await tester.pumpAndSettle();
    expect(settings.snippetWrites, 1);
    expect(await repos.settings.get(kWalkthroughSnippetsKey), isNull);
    // The controller already resolves the in-memory default while its write is
    // pending. A rebuild must still describe the lifecycle, not claim success.
    await tester.enterText(
      find.byKey(const ValueKey('title-field')),
      'Still unsaved',
    );
    await tester.pump();
    expect(find.textContaining('Saved as your default'), findsNothing);
    settings.pendingWrite!.complete();
    await tester.pumpAndSettle();
    final reloaded = WalkthroughSnippetLibraryController(repos.settings);
    addTearDown(reloaded.dispose);
    await reloaded.load();
    expect(reloaded.resolve(signature), 'Turn together.');
    expect(await repos.dances.listAll(), isEmpty);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(await repos.dances.listAll(), isEmpty);

    await repos.dances.create(
      _dance(
        id: 'matching',
        figures: [
          figure,
          testFigure(
            move: 'swing',
            params: {
              'who': figure.params['who'] == 'partners'
                  ? 'neighbors'
                  : 'partners',
            },
          ),
        ],
      ),
    );
    await _pumpEditor(
      tester,
      repos,
      danceId: 'matching',
      snippetController: reloaded,
    );
    await _openFigure(tester, 0);
    expect(find.text('Turn together.'), findsOneWidget);
    expect(
      find.textContaining('Matching figures use your reusable default'),
      findsOneWidget,
    );
    await _openFigure(tester, 1);
    expect(
      find.byKey(const ValueKey('figure-1-add-walkthrough')),
      findsOneWidget,
    );
    expect(settings.snippetWrites, 1);
  });

  for (final choice in ['local', 'shared', 'dismiss']) {
    testWidgets('walkthrough divergence keeps the $choice choice on blur', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final settings = _SnippetSettings(repos.db);
      final snippets = WalkthroughSnippetLibraryController(settings);
      addTearDown(snippets.dispose);
      final figure = Figure(move: 'swing', params: {'who': 'partners'});
      final signature = figureSnippetSignature(figure, contraTaxonomy)!;
      await snippets.setSnippet(signature, 'Turn together.');
      await repos.dances.create(_dance(id: 'd1', figures: [figure]));
      await _pumpEditor(
        tester,
        repos,
        danceId: 'd1',
        snippetController: snippets,
      );
      await _openFigure(tester, 0);
      final field = find.byKey(const ValueKey('figure-0-walkthrough'));
      final move = find.byKey(const ValueKey('figure-0-move-input'));
      // Unchanged and empty values neither write nor ask; blank reuses default.
      for (final value in [' Turn together. ', '']) {
        await tester.enterText(field, value);
        await tester.tap(move);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('snippet-use-everywhere')),
          findsNothing,
        );
        expect(settings.snippetWrites, 1);
        expect(snippets.resolve(signature), 'Turn together.');
      }
      await tester.enterText(field, 'A different instruction.');
      await tester.pump();
      expect(find.textContaining('This wording differs'), findsOneWidget);
      await tester.tap(move);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('snippet-use-everywhere')),
        findsOneWidget,
      );
      if (choice == 'dismiss') {
        await tester.tapAt(const Offset(5, 5));
      } else {
        await tester.tap(
          find.byKey(
            ValueKey(
              choice == 'shared'
                  ? 'snippet-use-everywhere'
                  : 'snippet-just-this-dance',
            ),
          ),
        );
      }
      await tester.pumpAndSettle();
      final draft = tester
          .widget<FigureListEditor>(find.byType(FigureListEditor))
          .drafts
          .single;
      expect(
        draft.walkthroughOverride,
        choice == 'shared' ? null : 'A different instruction.',
      );
      expect(
        snippets.resolve(signature),
        choice == 'shared' ? 'A different instruction.' : 'Turn together.',
      );
      expect(settings.snippetWrites, choice == 'shared' ? 2 : 1);
      expect(
        find.byKey(const ValueKey('snippet-use-everywhere')),
        findsNothing,
      );
      expect(
        find.textContaining(
          choice == 'shared'
              ? 'Matching figures use your reusable default'
              : 'This wording differs',
        ),
        findsOneWidget,
      );
    });
  }

  testWidgets('blank first walkthrough does not learn a default', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final settings = _SnippetSettings(repos.db);
    final snippets = WalkthroughSnippetLibraryController(settings);
    addTearDown(snippets.dispose);
    await repos.dances.create(
      _dance(
        id: 'd1',
        figures: [Figure(move: 'swing')],
      ),
    );
    await _pumpEditor(
      tester,
      repos,
      danceId: 'd1',
      snippetController: snippets,
    );
    await _openFigure(tester, 0);
    await tester.tap(find.byKey(const ValueKey('figure-0-add-walkthrough')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('figure-0-walkthrough')),
      '   ',
    );
    await tester.tap(find.byKey(const ValueKey('figure-0-move-input')));
    await tester.pumpAndSettle();
    expect(settings.snippetWrites, 0);
    expect(find.byKey(const ValueKey('snippet-use-everywhere')), findsNothing);
    expect(find.textContaining('without saving this dance'), findsOneWidget);
  });

  testWidgets('filling the walkthrough leaves out a heading', (tester) async {
    final repos = openTestRepositories();
    final snippets = WalkthroughSnippetLibraryController(
      _SnippetSettings(repos.db),
    );
    addTearDown(snippets.dispose);
    await repos.dances.create(
      _dance(
        id: 'd1',
        figures: [
          testFigure(
            move: customMove,
            params: const {'text': 'Part 1', lineKindParam: 'heading'},
            walkthroughOverride: 'Teach this first.',
          ),
          Figure(move: 'swing', walkthroughOverride: 'Swing on.'),
          testFigure(
            move: customMove,
            params: const {'text': 'Rest', 'beats': 8},
            walkthroughOverride: 'Catch your breath.',
          ),
        ],
      ),
    );
    await _pumpEditor(
      tester,
      repos,
      danceId: 'd1',
      snippetController: snippets,
    );
    final fill = find.byKey(const ValueKey('fill-walkthrough-from-snippets'));
    await tester.ensureVisible(fill);
    await tester.tap(fill);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const ValueKey('walkthrough-field')),
          )
          .controller!
          .text,
      'Swing on.\n\nCatch your breath.',
    );
  });

  testWidgets('walkthrough round-trips on save', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Original'));
    await _pumpEditor(tester, repos, danceId: 'd1');

    await tester.enterText(
      find.byKey(const ValueKey('walkthrough-field')),
      'A1: neighbours balance and swing.\nB1: circle left.',
    );
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(
      saved!.walkthrough,
      'A1: neighbours balance and swing.\nB1: circle left.',
    );
  });

  testWidgets('level and mixed level round-trip on save', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Original'));
    await _pumpEditor(tester, repos, danceId: 'd1');

    await _expandMoreDetails(tester);

    // Pick a level from the dropdown.
    await tester.tap(find.byKey(const ValueKey('level-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Intermediate').last);
    await tester.pumpAndSettle();

    // Toggle mixed level on.
    await tester.tap(find.byKey(const ValueKey('mixed-level-field')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(saved!.difficultyLevelId, DifficultyLevel.intermediateId);
    expect(saved.mixedLevel, isTrue);
  });

  testWidgets('mixer toggles on and round-trips on save (issue #732)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Original'));
    await _pumpEditor(tester, repos, danceId: 'd1');

    // The mixer chip sits under the formation dropdown, not behind the
    // More details expander.
    await tester.tap(find.byKey(const ValueKey('mixer-field')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(saved!.mixer, isTrue);
  });

  testWidgets('Type and Formation carry floating labels, not headings', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpEditor(tester, repos);

    for (final key in const ['form-field', 'formation-field']) {
      final decorator = find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(InputDecorator),
      );
      expect(
        tester.widget<InputDecorator>(decorator).decoration.labelText,
        isNotNull,
        reason: key,
      );
    }
    // Each label is drawn once (in the field), not also as a heading.
    expect(find.text('Type'), findsOneWidget);
    expect(find.text('Formation'), findsOneWidget);
  });

  testWidgets('type: changing an existing contra dance to square persists '
      '(issue #1418)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Original'));
    await _pumpEditor(tester, repos, danceId: 'd1');

    expect(_dropdownValue<DanceForm>(tester), DanceForm.contra);

    // Picked by the same label the Collection filter and tile use.
    await tester.tap(find.byKey(const ValueKey('form-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Square').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(saved!.form, DanceForm.square);
  });

  testWidgets('type: a new dance changed to English starts on duple minor, '
      'and its list has no contra formations', (tester) async {
    final repos = openTestRepositories();
    await _pumpEditor(tester, repos);
    expect(
      _dropdownValue<FormationShape>(tester),
      FormationShape.dupleImproper,
    );

    await tester.tap(find.byKey(const ValueKey('form-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English (ECD)').last);
    await tester.pumpAndSettle();

    expect(_dropdownValue<FormationShape>(tester), FormationShape.dupleMinor);
    final formation = find.byKey(const ValueKey('formation-field'));
    await tester.ensureVisible(formation);
    await tester.tap(formation);
    await tester.pumpAndSettle();
    expect(find.text('Duple minor'), findsWidgets);
    expect(find.text('Improper'), findsNothing);
  });

  testWidgets('type: a mouse click on a desktop picks another type', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpEditor(tester, repos);
    expect(_dropdownValue<DanceForm>(tester), DanceForm.contra);

    // A press, a frame, a release: the menu once closed on the press, so no
    // click picked anything (#2292).
    await pickDropdownEntry(
      tester,
      find.byKey(const ValueKey('form-field')),
      'Square',
    );

    expect(_dropdownValue<DanceForm>(tester), DanceForm.square);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('selecting Unspecified clears an existing level', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'd1', title: 'Original', level: DanceLevel.advanced),
    );
    await _pumpEditor(tester, repos, danceId: 'd1');

    await _expandMoreDetails(tester);

    await tester.tap(find.byKey(const ValueKey('level-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unspecified').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(saved!.difficultyLevelId, isNull);
  });

  testWidgets('rating: setting a star round-trips on save', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Original'));
    await _pumpEditor(tester, repos, danceId: 'd1');

    await tester.tap(find.byKey(const ValueKey('rating-star-4')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(saved!.rating, 4);
  });

  testWidgets('rating: tapping the selected star clears to unrated', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Original', rating: 3));
    await _pumpEditor(tester, repos, danceId: 'd1');

    // Tapping the current top star (3) unsets the rating.
    await tester.tap(find.byKey(const ValueKey('rating-star-3')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(saved!.rating, isNull);
  });

  testWidgets('rating: clear button unsets an existing rating', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Original', rating: 5));
    await _pumpEditor(tester, repos, danceId: 'd1');

    await tester.tap(find.byKey(const ValueKey('rating-clear')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(saved!.rating, isNull);
  });

  testWidgets('rating: undo reverts a change; redo re-applies it', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Original'));
    await _pumpEditor(tester, repos, danceId: 'd1');

    // Set a rating (pushes an undo entry immediately).
    await tester.tap(find.byKey(const ValueKey('rating-star-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rating-clear')), findsOneWidget);

    // Undo → back to unrated (no clear button, no filled stars).
    await tester.tap(find.byKey(const ValueKey('undo-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rating-clear')), findsNothing);

    // Redo → rating restored.
    await tester.tap(find.byKey(const ValueKey('redo-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rating-clear')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();
    final saved = await repos.dances.getById('d1');
    expect(saved!.rating, 2);
  });

  testWidgets('rating: stars and clear expose semantic labels', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Original', rating: 3));
    await _pumpEditor(tester, repos, danceId: 'd1');

    final handle = tester.ensureSemantics();

    // Overall control exposes a semantic value reflecting the current rating.
    // (label 'Rating' + value '3 of 5 stars' → announced 'Rating, 3 of 5 stars'.)
    expect(
      tester
          .getSemantics(find.byKey(const ValueKey('rating-field')))
          .getSemanticsData()
          .value,
      '3 of 5 stars',
    );

    // Each star is an actionable control with a descriptive label.
    expect(find.bySemanticsLabel('Set rating to 4 of 5 stars'), findsOneWidget);

    // The clear action is labelled.
    expect(find.bySemanticsLabel('Clear rating'), findsOneWidget);

    handle.dispose();
  });

  testWidgets('composed date: year-only round-trips on save', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Original'));
    await _pumpEditor(tester, repos, danceId: 'd1');

    await _expandMoreDetails(tester);

    await tester.enterText(
      find.byKey(const ValueKey('composed-on-year')),
      '1989',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(saved!.composedOn, PartialDate(1989));
    expect(saved.composedOn!.precision, DatePrecision.year);
  });

  testWidgets('composed date: year+month round-trips on save', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Original'));
    await _pumpEditor(tester, repos, danceId: 'd1');

    await _expandMoreDetails(tester);

    await tester.enterText(
      find.byKey(const ValueKey('composed-on-year')),
      '2004',
    );
    await tester.pumpAndSettle();

    // Month becomes selectable once a valid year is present.
    final monthField = find.byKey(const ValueKey('composed-on-month'));
    await tester.ensureVisible(monthField);
    await tester.tap(monthField);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mar').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(saved!.composedOn, PartialDate(2004, 3));
    expect(saved.composedOn!.precision, DatePrecision.month);
  });

  testWidgets('composed date: changing year clears a now-invalid day', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Original'));
    await _pumpEditor(tester, repos, danceId: 'd1');

    await _expandMoreDetails(tester);

    await tester.enterText(
      find.byKey(const ValueKey('composed-on-year')),
      '2004', // leap year
    );
    await tester.pumpAndSettle();

    // Pick February …
    await tester.ensureVisible(find.byKey(const ValueKey('composed-on-month')));
    await tester.tap(find.byKey(const ValueKey('composed-on-month')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Feb').last);
    await tester.pumpAndSettle();
    // … and the 29th (valid in 2004).
    await tester.ensureVisible(find.byKey(const ValueKey('composed-on-day')));
    await tester.tap(find.byKey(const ValueKey('composed-on-day')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('29').last);
    await tester.pumpAndSettle();

    // Switch to a non-leap year: Feb 29 is no longer valid. This must not throw
    // (the Day dropdown would otherwise get an initialValue absent from items).
    await tester.enterText(
      find.byKey(const ValueKey('composed-on-year')),
      '2005',
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    // Day was cleared; year+month precision remains.
    expect(saved!.composedOn, PartialDate(2005, 2));
  });

  testWidgets('revised date loads and clearing the year clears it', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'd1', title: 'Original', composedOn: PartialDate(1995, 6)),
    );
    await _pumpEditor(tester, repos, danceId: 'd1');

    await _expandMoreDetails(tester);

    // The existing year is shown in the field.
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('composed-on-year')))
          .controller!
          .text,
      '1995',
    );

    // Clearing the year clears the whole date.
    await tester.enterText(find.byKey(const ValueKey('composed-on-year')), '');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(saved!.composedOn, isNull);
  });

  testWidgets('invalid phrase structure blocks save', (tester) async {
    final repos = openTestRepositories();
    await _pumpEditor(tester, repos);

    await tester.enterText(find.byKey(const ValueKey('title-field')), 'X');
    await tester.enterText(find.byKey(const ValueKey('phrase-field')), 'abc');
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    expect(find.textContaining('phrases*bars*beatsPerBar'), findsOneWidget);
    expect(await repos.dances.listAll(), isEmpty);
  });

  testWidgets('inline choreographer creation', (tester) async {
    final repos = openTestRepositories();
    await _pumpEditor(tester, repos);

    await _pick(tester, 'author', 'Gene Hubert', 'create:Gene Hubert');

    // Choreographer persisted immediately on creation.
    final choreographers = await repos.choreographers.listAll();
    expect(choreographers.map((c) => c.name), contains('Gene Hubert'));

    // Shown in the field, then save and confirm it is attached to the dance.
    expect(_pickedNames(tester, 'author'), ['Gene Hubert']);
    await tester.enterText(
      find.byKey(const ValueKey('title-field')),
      'With Author',
    );
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final dance = (await repos.dances.listAll()).single;
    expect(dance.authorIds, hasLength(1));
    expect(dance.authorIds.single, choreographers.single.id);
  });

  testWidgets('new dance focuses the title field after load', (tester) async {
    final repos = openTestRepositories();
    await _pumpEditor(tester, repos, danceId: null);

    final titleEditable = find.descendant(
      of: find.byKey(const ValueKey('title-field')),
      matching: find.byType(EditableText),
    );
    final editable = tester.widget<EditableText>(titleEditable);
    expect(editable.focusNode.hasPrimaryFocus, isTrue);

    // Typing with no tap or finder-based enterText lands in the title: the
    // simulated IME reaches whichever field holds focus.
    tester.testTextInput.enterText('p');
    await tester.pump();
    expect(editable.controller.text, 'p');
  });

  testWidgets('existing dance keeps focus inside the editor after load', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Original'));
    await _pumpEditor(tester, repos, danceId: 'd1');

    // The outer shortcut Focus must own focus so Ctrl-Z/Ctrl-Y fire without a
    // tap; the title is not stolen for an existing dance.
    final primary = FocusManager.instance.primaryFocus;
    expect(primary, isNotNull);
    expect(
      find.descendant(
        of: find.byType(Scaffold).first,
        matching: find.byKey(const ValueKey('title-field')),
      ),
      findsOneWidget,
    );
    final scaffoldContext = tester.element(find.byType(Scaffold).first);
    expect(Focus.of(scaffoldContext).hasPrimaryFocus, isTrue);
    final titleEditable = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('title-field')),
        matching: find.byType(EditableText),
      ),
    );
    expect(titleEditable.focusNode.hasPrimaryFocus, isFalse);
  });

  testWidgets("an author's edit button opens details and saves shared "
      "edits", (tester) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.choreographers.upsert(
      Choreographer(id: 'c1', name: 'Gene Hubert'),
    );
    await _pumpEditor(tester, repos, danceId: null);

    // Add the existing author, then edit them from the list.
    await _pick(tester, 'author', 'Gene', 'c1');
    expect(_pickedNames(tester, 'author'), ['Gene Hubert']);
    await _editPicked(tester, 'author', 'c1');

    // The list closed, and the dialog is open.
    expect(find.byKey(const ValueKey('author-input')), findsNothing);
    expect(find.text('Author details'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('choreographer-name-field')),
      'Gene H.',
    );
    await tester.enterText(
      find.byKey(const ValueKey('choreographer-email-field')),
      'gene@example.com',
    );
    await tester.tap(find.byKey(const ValueKey('choreographer-save')));
    await tester.pumpAndSettle();

    // Shared record persisted immediately (independent of dance save).
    final saved = await repos.choreographers.getById('c1');
    expect(saved!.name, 'Gene H.');
    expect(saved.email, 'gene@example.com');
    // The field reads the renamed author.
    expect(_pickedNames(tester, 'author'), ['Gene H.']);
  });

  testWidgets('tags have no edit button', (tester) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'flowy'));
    await repos.dances.create(
      _dance(id: 'd-tag-seed', title: 'Tagged seed', tagIds: ['t1']),
    );
    await _pumpEditor(tester, repos);

    await _expandMoreDetails(tester);
    await _openPicker(tester, 'tag');

    expect(find.byKey(const ValueKey('tag-option-t1')), findsOneWidget);
    expect(find.byKey(const ValueKey('tag-edit-t1')), findsNothing);
  });

  testWidgets('a name found by typing is checked, the search clears and '
      'keeps focus, and the next name can be typed straight away', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'flowy'));
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't2', name: 'smooth'));
    await repos.dances.create(
      _dance(id: 'd-tag-seed', title: 'Tagged seed', tagIds: ['t1', 't2']),
    );
    await _pumpEditor(tester, repos);
    await _expandMoreDetails(tester);
    await _openPicker(tester, 'tag');

    TextField search() =>
        tester.widget<TextField>(find.byKey(const ValueKey('tag-input')));
    bool checked(String id) => tester
        .widget<CheckboxListTile>(find.byKey(ValueKey('tag-option-$id')))
        .value!;

    await tester.enterText(find.byKey(const ValueKey('tag-input')), 'flowy');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tag-option-t1')));
    await tester.pumpAndSettle();
    expect(search().controller!.text, isEmpty);
    expect(search().focusNode!.hasFocus, isTrue);
    expect(checked('t1'), isTrue);

    await tester.enterText(find.byKey(const ValueKey('tag-input')), 'smooth');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tag-option-t2')));
    await tester.pumpAndSettle();
    expect(checked('t1'), isTrue);
    expect(checked('t2'), isTrue);

    await _closePicker(tester, 'tag');
    expect(_pickedNames(tester, 'tag'), ['flowy', 'smooth']);
  });

  testWidgets('creating a new tag inline checks it and clears the search', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpEditor(tester, repos);

    await _expandMoreDetails(tester);
    await _openPicker(tester, 'tag');
    await tester.enterText(find.byKey(const ValueKey('tag-input')), 'sparkly');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tag-option-create:sparkly')));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('tag-input')),
    );
    expect(field.controller!.text, isEmpty);
    // The new tag is listed, checked.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('tag-options')),
        matching: find.text('sparkly'),
      ),
      findsOneWidget,
    );
    await _closePicker(tester, 'tag');
    expect(_pickedNames(tester, 'tag'), ['sparkly']);
    expect(await repos.tags.listAll(), isEmpty);
  });

  testWidgets('saving a new dance commits its staged inline tag atomically', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpEditor(tester, repos);
    await tester.enterText(
      find.byKey(const ValueKey('title-field')),
      'Tagged dance',
    );
    await _expandMoreDetails(tester);
    await _pick(tester, 'tag', 'sparkly', 'create:sparkly');
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final savedDance = (await repos.dances.listAll()).single;
    final savedTag = (await repos.tags.listAll()).single;
    expect(savedDance.title, 'Tagged dance');
    expect(savedDance.tagIds, [savedTag.id]);
    expect(savedTag.name, 'sparkly');
  });

  testWidgets('failed dance save rolls back its staged inline tag', (
    tester,
  ) async {
    final db = openWidgetTestDatabase();
    final failingDances = _FailingDanceCreateRepository(db, contraTaxonomy);
    final repos = CompendiumRepositories(
      db,
      contraTaxonomy,
      dances: failingDances,
    );
    await _pumpEditor(tester, repos);
    await tester.enterText(
      find.byKey(const ValueKey('title-field')),
      'Rejected dance',
    );
    await _expandMoreDetails(tester);
    await _pick(tester, 'tag', 'sparkly', 'create:sparkly');

    failingDances.failNextCreate = true;
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    expect(failingDances.fired, isTrue);
    expect(await repos.dances.listAll(), isEmpty);
    expect(await repos.tags.listAll(), isEmpty);
  });

  testWidgets(
    'a draft-cleanup failure after a committed new-dance save is not reported '
    'as a failed save and cannot be retried into a duplicate',
    (tester) async {
      final db = openWidgetTestDatabase();
      final settings = _FailingDraftRemoveSettingsRepository(db);
      final repos = CompendiumRepositories(
        db,
        contraTaxonomy,
        settings: settings,
      );
      await _pumpEditor(tester, repos);
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Committed dance',
      );
      // Let the debounced autosave write the draft that cleanup must remove.
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(await newDanceDraft(repos), isNotNull);

      settings.removeFailuresRemaining = 1000;
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      // The fault fired (a test whose fault never fires proves nothing) and
      // cleanup was retried a bounded number of times, not once and not forever.
      expect(settings.draftRemoveCalls, 3);
      // The dance committed exactly once and the save is not reported failed.
      expect(await repos.dances.listAll(), hasLength(1));
      expect(
        find.text(
          "Couldn't save the dance. Your changes are still here. Try again.",
        ),
        findsNothing,
      );
      // The editor closed back to the launching route, so there is no editor
      // left on which to press Save again and mint a second dance.
      expect(find.byKey(const ValueKey('open-editor')), findsOneWidget);
      expect(find.byKey(const ValueKey('save-dance')), findsNothing);
    },
  );

  testWidgets(
    'a transient draft-cleanup failure after a committed save is retried and '
    'the draft is removed',
    (tester) async {
      final db = openWidgetTestDatabase();
      final settings = _FailingDraftRemoveSettingsRepository(db);
      final repos = CompendiumRepositories(
        db,
        contraTaxonomy,
        settings: settings,
      );
      await _pumpEditor(tester, repos);
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Committed dance',
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(await newDanceDraft(repos), isNotNull);

      settings.removeFailuresRemaining = 1;
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      expect(settings.draftRemoveCalls, 2);
      expect(await newDanceDraft(repos), isNull);
      expect(await repos.dances.listAll(), hasLength(1));
      expect(
        find.text(
          "Couldn't save the dance. Your changes are still here. Try again.",
        ),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('open-editor')), findsOneWidget);
    },
  );

  testWidgets('an empty tag entry does not add a chip or corrupt state', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'flowy'));
    await repos.dances.create(
      _dance(id: 'd-tag-seed', title: 'Tagged seed', tagIds: ['t1']),
    );
    await _pumpEditor(tester, repos);

    await _expandMoreDetails(tester);

    // Whitespace-only input is no search: the whole list shows, nothing is
    // offered for creation, and Enter commits nothing.
    await _openPicker(tester, 'tag');
    await tester.enterText(find.byKey(const ValueKey('tag-input')), '   ');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tag-option-t1')), findsOneWidget);
    expect(find.byKey(const ValueKey('tag-option-create:')), findsNothing);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await _closePicker(tester, 'tag');
    expect(_pickedNames(tester, 'tag'), isEmpty);

    // The field is still usable: a real tag can still be added afterwards.
    await _pick(tester, 'tag', 'flowy', 't1');
    expect(_pickedNames(tester, 'tag'), ['flowy']);
  });

  testWidgets(
    'disposing the picker mid-create does not touch the disposed controller',
    (tester) async {
      // Reproduces the async gap on the create path (#402 follow-up): onCreate
      // is a real Future, so if the editor is dismissed before it completes the
      // owned controller/focus node must not be used. Guarded by !mounted.
      final createCompleter = Completer<String>();
      var addCount = 0;

      Widget harness(bool showPicker) => MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: showPicker
              ? NamePicker(
                  fieldKey: 'tag',
                  selectedIds: const [],
                  namesById: const {},
                  options: const [],
                  onAdd: (_) => addCount++,
                  onRemove: (_) {},
                  onCreate: (_) => createCompleter.future,
                )
              : const SizedBox.shrink(),
        ),
      );

      await tester.pumpWidget(harness(true));
      await tester.tap(find.byKey(const ValueKey('tag-field')));
      await tester.pumpAndSettle();
      await _openPicker(tester, 'tag');
      await tester.enterText(
        find.byKey(const ValueKey('tag-input')),
        'sparkly',
      );
      await tester.pumpAndSettle();
      // Commit via the create option; onSelected now awaits onCreate.
      await tester.tap(find.byKey(const ValueKey('tag-option-create:sparkly')));
      await tester.pump();

      // Tear the picker down while the create is still in flight, then let the
      // future resolve. Without the !mounted guard this would throw
      // "A TextEditingController was used after being disposed."
      await tester.pumpWidget(harness(false));
      createCompleter.complete('t-new');
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // The guard short-circuits before onAdd/clear once disposed.
      expect(addCount, 0);
    },
  );

  testWidgets(
    'committing an author clears the shared picker input and keeps focus',
    (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'c1', name: 'Gene Hubert'),
      );
      await _pumpEditor(tester, repos, danceId: null);

      await _openPicker(tester, 'author');
      await tester.enterText(
        find.byKey(const ValueKey('author-input')),
        'Gene',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('author-option-c1')));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const ValueKey('author-option-c1')),
            )
            .value,
        isTrue,
      );
      // The shared NamePicker clears + keeps focus for authors too, so the
      // guarantee can't silently regress for one field but not the other.
      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('author-input')),
      );
      expect(field.controller!.text, isEmpty);
      expect(field.focusNode!.hasFocus, isTrue);
    },
  );

  testWidgets(
    'a refused author create reports it instead of failing silently',
    (tester) async {
      // The safety net for a future divergence between `NamePicker`'s match and
      // the repository's lookup. Before #1410 the two disagreed on canonically
      // equivalent input, `_createChoreographer` did not catch, and the throw
      // landed in an unawaited `async` callback: no author, no message.
      final db = openWidgetTestDatabase();
      final refusing = _RefusingChoreographerRepository(db);
      final repos = CompendiumRepositories(
        db,
        contraTaxonomy,
        choreographers: refusing,
      );
      await _pumpEditor(tester, repos, danceId: null);

      await _openPicker(tester, 'author');
      await tester.enterText(
        find.byKey(const ValueKey('author-input')),
        'Gene Hubert',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('author-option-create:Gene Hubert')),
      );
      await tester.pumpAndSettle();

      expect(refusing.fired, isTrue, reason: 'the create really was attempted');
      expect(
        find.byKey(const ValueKey('choreographer-create-duplicate-snackbar')),
        findsOneWidget,
      );
      // The creation wording, not the rename one: nothing was created, and the
      // user's next step is to pick the existing author.
      expect(
        find.textContaining("The new author wasn't created"),
        findsOneWidget,
      );
      // The typed name is still there to act on, and nothing is attached.
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('author-input')))
            .controller
            ?.text,
        'Gene Hubert',
      );
      await _closePicker(tester, 'author');
      expect(_pickedNames(tester, 'author'), isEmpty);
    },
  );

  testWidgets('surfaces non-blocking phrase warnings', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        figures: [
          Figure(move: 'swing', params: {'who': 'partners', 'beats': 20}),
        ],
      ),
    );
    await _pumpEditor(tester, repos, danceId: 'd1');

    expect(find.byKey(const ValueKey('warnings-card')), findsOneWidget);
    expect(find.textContaining('beats'), findsWidgets);
  });

  testWidgets('custom text field value round-trips', (tester) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.customFieldDefs.upsert(
      CustomFieldDef(
        id: 'f1',
        key: 'extra',
        label: 'Extra',
        type: CustomFieldType.text,
      ),
    );
    await _pumpEditor(tester, repos);

    await tester.enterText(find.byKey(const ValueKey('title-field')), 'CF');
    await _expandMoreDetails(tester);
    await tester.enterText(
      find.byKey(const ValueKey('custom-f1')),
      'hello world',
    );
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final dance = (await repos.dances.listAll()).single;
    expect(dance.customFields, hasLength(1));
    expect(dance.customFields.single.fieldId, 'f1');
    expect(dance.customFields.single.value, 'hello world');
  });

  testWidgets('non-finite custom number values block save', (tester) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.customFieldDefs.upsert(
      CustomFieldDef(
        id: 'f-num',
        key: 'number',
        label: 'Number',
        type: CustomFieldType.number,
      ),
    );
    await _pumpEditor(tester, repos);

    await tester.enterText(find.byKey(const ValueKey('title-field')), 'CF');
    await _expandMoreDetails(tester);
    final field = find.byKey(const ValueKey('custom-f-num'));
    for (final raw in ['1e400', '-1e400', 'Infinity', 'NaN']) {
      await tester.enterText(field, raw);
      final moreDetails = find.text('More details');
      await tester.ensureVisible(moreDetails);
      await tester.tap(moreDetails);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('custom-f-num'), skipOffstage: false),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('custom-field-validation-error')),
        findsOneWidget,
        reason: raw,
      );
      expect(await repos.dances.listAll(), isEmpty, reason: raw);
    }
  });

  // A Save with a blank title and a bad custom number shows the title first:
  // going down to the number would let the lazy list drop the title, whose
  // error would then not show until the next Save (#3120 review N1).
  testWidgets('a blank title is shown before a bad custom number further down', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.customFieldDefs.upsert(
      CustomFieldDef(
        id: 'f-num',
        key: 'number',
        label: 'Number',
        type: CustomFieldType.number,
      ),
    );
    await repos.dances.create(
      _dance(
        id: 'legacy',
        title: 'Legacy',
        figures: [
          for (var i = 0; i < 40; i++)
            Figure(move: 'balance', params: const {'beats': 4}),
        ],
      ),
    );
    await repos.db.customUpdate(
      'INSERT INTO ${repos.db.customFieldValues.actualTableName} '
      '(dance_id, field_id, value_text, value_num) VALUES (?, ?, NULL, 1e400)',
      variables: [
        drift.Variable.withString('legacy'),
        drift.Variable.withString('f-num'),
      ],
      updates: {repos.db.customFieldValues},
    );
    await _pumpEditor(
      tester,
      repos,
      danceId: 'legacy',
      surfaceSize: const Size(600, 500),
    );
    await tester.enterText(find.byKey(const ValueKey('title-field')), '');
    await tester.pumpAndSettle();
    // Leave the emptied title: a focused field keeps its list item built,
    // which would hide a reveal that let the lazy list drop it.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    expect((await repos.dances.getById('legacy'))!.title, 'Legacy');
    final title = find.byKey(const ValueKey('title-field'));
    expect(
      find.descendant(of: title, matching: find.text('Title is required')),
      findsOneWidget,
    );
    final viewport = tester.getRect(find.byType(ListView).first);
    expect(tester.getRect(title).top, greaterThanOrEqualTo(viewport.top));
    expect(tester.getRect(title).bottom, lessThanOrEqualTo(viewport.bottom));
  });

  testWidgets(
    'legacy invalid custom number blocks save before its section mounts',
    (tester) async {
      final repos = openTestRepositories();
      final def = CustomFieldDef(
        id: 'f-num',
        key: 'number',
        label: 'Number',
        type: CustomFieldType.number,
      );
      // ignore: unused_result
      await repos.customFieldDefs.upsert(def);
      await repos.dances.create(_dance(id: 'legacy', title: 'Legacy'));
      await repos.db.customUpdate(
        'INSERT INTO ${repos.db.customFieldValues.actualTableName} '
        '(dance_id, field_id, value_text, value_num) VALUES (?, ?, NULL, 1e400)',
        variables: [
          drift.Variable.withString('legacy'),
          drift.Variable.withString('f-num'),
        ],
        updates: {repos.db.customFieldValues},
      );

      await _pumpEditor(
        tester,
        repos,
        danceId: 'legacy',
        surfaceSize: const Size(1200, 800),
      );

      expect(find.byKey(const ValueKey('custom-f-num')), findsNothing);
      // The message at the top names the field (#3120 F15).
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('custom-field-validation-error')),
          matching: find.text('Number: enter a number'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('save-dance')), findsOneWidget);
      // Save goes to the field, out of view and not yet built, rather than
      // to the top: it is on screen with its error, and focused (#3120 F15).
      final field = find.byKey(const ValueKey('custom-f-num'));
      expect(field, findsOneWidget);
      expect(
        find.descendant(of: field, matching: find.text('Enter a number')),
        findsOneWidget,
      );
      expect(_editableIn(tester, field).focusNode.hasFocus, isTrue);
      expect(
        tester.getRect(field).overlaps(Offset.zero & const Size(1200, 800)),
        isTrue,
      );
    },
  );

  testWidgets('an invalid custom number on screen: Save stays on the field, '
      'focuses it, and the error goes as it is corrected (#3120 F15)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.customFieldDefs.upsert(
      CustomFieldDef(
        id: 'f-num',
        key: 'number',
        label: 'Difficulty',
        type: CustomFieldType.number,
      ),
    );
    await _pumpEditor(tester, repos, surfaceSize: const Size(1200, 800));
    await tester.enterText(find.byKey(const ValueKey('title-field')), 'CF');
    final form = find
        .descendant(
          of: find.byType(ListView).first,
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('more-details-tile')),
      300,
      scrollable: form,
    );
    // Clear of the Save button floating over the bottom of the form.
    await tester.drag(form, const Offset(0, -250));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('more-details-tile')));
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('custom-f-num'));
    await tester.scrollUntilVisible(field, 300, scrollable: form);
    await tester.drag(form, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.enterText(field, 'abc');
    await tester.pumpAndSettle();
    final offset = tester.state<ScrollableState>(form).position.pixels;
    expect(offset, greaterThan(0));
    // Move the focus away, as tapping Save does on a desktop.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    expect(await repos.dances.listAll(), isEmpty);
    // Not sent back to the top of the form.
    expect(field, findsOneWidget);
    expect(
      tester.getRect(field).overlaps(Offset.zero & const Size(1200, 800)),
      isTrue,
    );
    expect(_editableIn(tester, field).focusNode.hasFocus, isTrue);
    expect(
      find.descendant(of: field, matching: find.text('Enter a number')),
      findsOneWidget,
    );

    // Corrected, the field's error goes without another Save.
    await tester.enterText(field, '4');
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: field, matching: find.text('Enter a number')),
      findsNothing,
    );
    expect(
      find.byKey(
        const ValueKey('custom-field-validation-error'),
        skipOffstage: false,
      ),
      findsNothing,
    );
  });

  testWidgets('inline add-option on a choice field persists and selects it', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.customFieldDefs.upsert(
      CustomFieldDef(
        id: 'adj',
        key: 'adjectives',
        label: 'Adjectives',
        type: CustomFieldType.choice,
        choices: const ['driving'],
      ),
    );
    await _pumpEditor(tester, repos);

    await tester.enterText(find.byKey(const ValueKey('title-field')), 'CF');
    await _expandMoreDetails(tester);

    // Open the inline "add option" dialog, enter a new adjective, confirm.
    await tester.ensureVisible(
      find.byKey(const ValueKey('custom-adj-add-option')),
    );
    // The button is the last row of a lazy list, so the scroll lands a
    // frame late; settle before tapping or the tap can miss below the screen.
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('custom-adj-add-option')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('add-option-input')),
      'lyrical',
    );
    await tester.tap(find.byKey(const ValueKey('add-option-confirm')));
    await tester.pumpAndSettle();

    // The option is persisted to the field definition immediately.
    final def = await repos.customFieldDefs.getById('adj');
    expect(def!.choices, ['driving', 'lyrical']);

    // Saving the dance keeps the newly-added option as the selected value.
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();
    final dance = (await repos.dances.listAll()).single;
    expect(dance.customFields.single.value, 'lyrical');
  });

  testWidgets('inline add-option rejects a duplicate without persisting', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.customFieldDefs.upsert(
      CustomFieldDef(
        id: 'adj',
        key: 'adjectives',
        label: 'Adjectives',
        type: CustomFieldType.choice,
        choices: const ['driving'],
      ),
    );
    await _pumpEditor(tester, repos);

    await tester.enterText(find.byKey(const ValueKey('title-field')), 'CF');
    await _expandMoreDetails(tester);

    await tester.ensureVisible(
      find.byKey(const ValueKey('custom-adj-add-option')),
    );
    // The button is the last row of a lazy list, so the scroll lands a
    // frame late; settle before tapping or the tap can miss below the screen.
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('custom-adj-add-option')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('add-option-input')),
      'driving',
    );
    await tester.tap(find.byKey(const ValueKey('add-option-confirm')));
    await tester.pumpAndSettle();

    // Duplicate is reported inline; the dialog stays open and nothing is added.
    expect(find.text('That option already exists.'), findsOneWidget);
    final def = await repos.customFieldDefs.getById('adj');
    expect(def!.choices, ['driving']);
  });

  testWidgets('untouched boolean custom field is not persisted', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.customFieldDefs.upsert(
      CustomFieldDef(
        id: 'b1',
        key: 'flag',
        label: 'Flag',
        type: CustomFieldType.boolean,
      ),
    );
    await _pumpEditor(tester, repos);

    await tester.enterText(find.byKey(const ValueKey('title-field')), 'B');
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    // The switch was never toggled: no spurious `false` value is written.
    final dance = (await repos.dances.listAll()).single;
    expect(dance.customFields, isEmpty);
  });

  testWidgets('toggled boolean custom field round-trips', (tester) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.customFieldDefs.upsert(
      CustomFieldDef(
        id: 'b1',
        key: 'flag',
        label: 'Flag',
        type: CustomFieldType.boolean,
      ),
    );
    await _pumpEditor(tester, repos);
    await tester.binding.setSurfaceSize(const Size(1200, 3600));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('title-field')), 'B');
    await _expandMoreDetails(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('custom-b1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('custom-b1')));
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final dance = (await repos.dances.listAll()).single;
    expect(dance.customFields, hasLength(1));
    expect(dance.customFields.single.value, true);
  });

  testWidgets('relatedDance link: edit round-trip via the editor', (
    tester,
  ) async {
    // PR3: relatedDance links are now first-class editable, not read-only.
    final repos = openTestRepositories();
    // FK target for the relatedDance link.
    await repos.dances.create(_dance(id: 'd2', title: 'Target'));
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Has related',
        links: [
          DanceLink(id: 'l1', kind: LinkKind.relatedDance, targetDanceId: 'd2'),
          DanceLink(
            id: 'l2',
            kind: LinkKind.source,
            url: 'https://example.com',
          ),
        ],
      ),
    );
    await _pumpEditor(tester, repos, danceId: 'd1');

    await tester.enterText(
      find.byKey(const ValueKey('title-field')),
      'Has related (edited)',
    );
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    final kinds = saved!.links.map((l) => l.kind).toList();
    // Both links survive the round-trip.
    expect(kinds, containsAll([LinkKind.relatedDance, LinkKind.source]));
    final related = saved.links.firstWhere(
      (l) => l.kind == LinkKind.relatedDance,
    );
    expect(related.targetDanceId, 'd2');
  });

  testWidgets('autocomplete options are keyed by id, not display name', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.choreographers.upsert(Choreographer(id: 'c1', name: 'Chris'));
    await _pumpEditor(tester, repos);

    await _openPicker(tester, 'author');

    await tester.enterText(find.byKey(const ValueKey('author-input')), 'Chris');
    await tester.pumpAndSettle();

    // Existing options are keyed by id so two same-named entities (dedup is
    // deferred) can't produce a duplicate-key crash in the options list.
    expect(find.byKey(const ValueKey('author-option-c1')), findsOneWidget);
  });

  testWidgets('Collection New dance FAB opens the editor', (tester) async {
    final repos = openTestRepositories();
    // A dance of the user's own: the floating New waits for a list.
    await repos.dances.create(
      Dance(
        id: 'd1',
        title: 'Petronella',
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    );
    await tester.binding.setSurfaceSize(const Size(1200, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
    addTearDown(notifier.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(notifier: notifier, child: child!),
        ),
        home: const DanceListScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('new-dance')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('new-dance')));
    await tester.pumpAndSettle();

    expect(find.text('New dance'), findsWidgets);
    expect(find.byKey(const ValueKey('title-field')), findsOneWidget);
  });

  testWidgets('adding a figure via type-ahead persists on save', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await clearStartingFigures(repos);
    await _pumpEditor(tester, repos);

    await tester.enterText(find.byKey(const ValueKey('title-field')), 'Swung');
    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-add-figure')));
    await tester.pumpAndSettle();
    await _selectMoveInEditor(tester, 0, 'sw', 'swing');

    // Progression + note round-trip alongside the params.
    await tester.tap(find.byKey(const ValueKey('figure-0-progression')));
    await tester.pumpAndSettle();
    // The note field is on-demand — reveal it before typing.
    await tester.tap(find.byKey(const ValueKey('figure-0-add-note')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('figure-0-note')),
      'big swing',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final dance = (await repos.dances.listAll()).single;
    expect(figuresOf(dance), hasLength(1));
    final figure = figuresOf(dance).single;
    expect(figure.move, 'swing');
    expect(figure.params['who'], 'partners');
    expect(figure.params['beats'], 8);
    expect(figure.progression, isTrue);
    expect(figure.note, 'big swing');
  });

  testWidgets('a pass entered without who and where does not save until they '
      'are chosen (taxonomy v40)', (tester) async {
    final repos = openTestRepositories();
    await clearStartingFigures(repos);
    await _pumpEditor(tester, repos);

    await tester.enterText(find.byKey(const ValueKey('title-field')), 'Pass');
    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-add-figure')));
    await tester.pumpAndSettle();
    await _selectMoveInEditor(tester, 0, 'pass thr', 'pass_through');
    expect(find.byKey(const ValueKey('figure-0-needs-values')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('save-needs-figure-values')),
      findsOneWidget,
    );
    expect(await repos.dances.listAll(), isEmpty);

    tester.binding.focusManager.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-0-who')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('neighbors').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-0-where')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('across').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-0-needs-values')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();
    final figure = figuresOf((await repos.dances.listAll()).single).single;
    expect(figure.move, 'pass_through');
    expect(figure.params['who'], 'neighbors');
    expect(figure.params['where'], 'across');
    expect(figure.params, isNot(contains('passType')));
  });

  testWidgets('a pass loaded with the dance saves as it is (taxonomy v40)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final dance = _dance(
      id: 'd-pass',
      title: 'Stored pass',
      figures: [Figure(move: 'pass_through')],
    );
    await repos.dances.create(dance);
    await _pumpEditor(tester, repos, danceId: 'd-pass');

    await tester.enterText(
      find.byKey(const ValueKey('title-field')),
      'Stored pass, renamed',
    );
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('save-needs-figure-values')),
      findsNothing,
    );
    final saved = (await repos.dances.listAll()).single;
    expect(saved.title, 'Stored pass, renamed');
    expect(figuresOf(saved).single.params, isNot(contains('who')));
  });

  testWidgets('a custom figure persists on save', (tester) async {
    final repos = openTestRepositories();
    await clearStartingFigures(repos);
    await _pumpEditor(tester, repos);

    await tester.enterText(find.byKey(const ValueKey('title-field')), 'Custom');
    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-add-figure')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('figure-0-move-input')),
      'scoop them up',
    );
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final dance = (await repos.dances.listAll()).single;
    expect(figuresOf(dance).single.isCustom, isTrue);
    expect(figuresOf(dance).single.params['text'], 'scoop them up');
  });

  testWidgets('editing an existing figure round-trips', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        figures: [
          Figure(move: 'swing', params: {'who': 'partners', 'beats': 8}),
        ],
      ),
    );
    await _pumpEditor(tester, repos, danceId: 'd1');

    // The existing figure loads as a collapsed summary; open it to edit.
    await _openFigure(tester, 0);
    expect(find.byKey(const ValueKey('figure-0-beats')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('figure-0-beats')), '16');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(figuresOf(saved!).single.params['beats'], 16);
  });

  testWidgets('deleting a figure removes it on save', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        figures: [
          Figure(move: 'swing', params: {'who': 'partners', 'beats': 8}),
          Figure(move: 'balance', params: {'who': 'neighbors', 'beats': 4}),
        ],
      ),
    );
    await _pumpEditor(tester, repos, danceId: 'd1');

    await _tapFigureMenuItem(tester, 0, 'delete');
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(figuresOf(saved!), hasLength(1));
    expect(figuresOf(saved).single.move, 'balance');
  });

  // ── Related dances subsection ─────────────────────────────────────────────

  /// Finds the related-dance picker TextField by its unique labelText.
  Finder pickerField() => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.labelText == 'Related dance',
  );

  /// Expands "More details" and adds a blank related-dance row.
  Future<void> addRelatedDance(WidgetTester tester) async {
    await _expandMoreDetails(tester);
    final addButton = find.byKey(const ValueKey('related-dance-add'));
    await tester.ensureVisible(addButton);
    await tester.tap(addButton);
    await tester.pumpAndSettle();
  }

  testWidgets('relatedDance: create via picker and save', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'target', title: 'Target Dance'));
    await _pumpEditor(tester, repos);

    await tester.enterText(
      find.byKey(const ValueKey('title-field')),
      'With Related',
    );

    // Add a related-dance row in the dedicated subsection.
    await addRelatedDance(tester);

    // Type in the picker to search, then tap the matching option.
    await tester.enterText(pickerField().first, 'Target');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('link-dance-option-target')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    // The created dance (not 'target') should have 1 relatedDance link.
    final all = await repos.dances.listAll();
    final created = all.firstWhere((d) => d.id != 'target');
    expect(created.links, hasLength(1));
    expect(created.links.single.kind, LinkKind.relatedDance);
    expect(created.links.single.targetDanceId, 'target');

    final target = await repos.dances.getById('target');
    expect(
      target!.links,
      contains(
        isA<DanceLink>()
            .having((l) => l.kind, 'kind', LinkKind.relatedDance)
            .having((l) => l.targetDanceId, 'targetDanceId', created.id),
      ),
    );
  });

  testWidgets('relatedDance: note round-trips as the link label', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'target', title: 'Target Dance'));
    await _pumpEditor(tester, repos);

    await tester.enterText(
      find.byKey(const ValueKey('title-field')),
      'With Noted Relation',
    );

    await addRelatedDance(tester);
    await tester.enterText(pickerField().first, 'Target');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('link-dance-option-target')));
    await tester.pumpAndSettle();

    // Add a note; it is stored on the DanceLink label.
    final noteField = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey &&
          (w.key as ValueKey).value.toString().startsWith(
            'related-dance-note-',
          ),
    );
    await tester.enterText(noteField.first, 'same author');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final all = await repos.dances.listAll();
    final created = all.firstWhere((d) => d.id != 'target');
    expect(created.links.single.kind, LinkKind.relatedDance);
    expect(created.links.single.targetDanceId, 'target');
    expect(created.links.single.label, 'same author');
  });

  group(
    'relatedDance: a row saves the dance it shows, or stops (#3120 F24)',
    () {
      Finder errorText() =>
          find.text('Pick a dance from the list, or remove this row');

      Future<void> titled(WidgetTester tester, String title) =>
          tester.enterText(find.byKey(const ValueKey('title-field')), title);

      Future<void> save(WidgetTester tester) async {
        await tester.tap(find.byKey(const ValueKey('save-dance')));
        await tester.pumpAndSettle();
      }

      testWidgets('Enter in the field picks the first suggestion', (
        tester,
      ) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'target', title: 'Target Dance'));
        await _pumpEditor(tester, repos);
        await titled(tester, 'Entered');
        await addRelatedDance(tester);

        await tester.enterText(pickerField().first, 'Targ');
        await tester.pumpAndSettle();
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(pickerField().first).controller!.text,
          'Target Dance',
        );

        await save(tester);
        final created = (await repos.dances.listAll()).firstWhere(
          (d) => d.id != 'target',
        );
        expect(created.links.single.targetDanceId, 'target');
      });

      testWidgets('Enter in the phone picker sheet picks the first suggestion', (
        tester,
      ) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'target', title: 'Target Dance'));
        // A phone (the size the picker reads to use its sheet).
        const size = Size(390, 844);
        tester.view.physicalSize = size * tester.view.devicePixelRatio;
        addTearDown(tester.view.resetPhysicalSize);
        await _pumpEditor(tester, repos, surfaceSize: size);
        await titled(tester, 'Sheet Entered');
        final form = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('more-details-tile')),
          300,
          scrollable: form,
        );
        await tester.tap(find.byKey(const ValueKey('more-details-tile')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('related-dance-add')),
          300,
          scrollable: form,
        );
        // Clear of the Save button floating over the bottom of the form.
        await tester.drag(form, const Offset(0, -250));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('related-dance-add')));
        await tester.pumpAndSettle();

        // The launcher opens the sheet; its field is the only one labelled so.
        // The launcher's own field absorbs the tap, which its wrapper takes.
        await tester.tap(pickerField().first, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsOneWidget);
        await tester.enterText(pickerField().first, 'Targ');
        await tester.pumpAndSettle();
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);

        await save(tester);
        final created = (await repos.dances.listAll()).firstWhere(
          (d) => d.id != 'target',
        );
        expect(created.links.single.targetDanceId, 'target');
      });

      testWidgets('editing the text clears the dance it named, and Save stops '
          'on the row instead of saving the old dance', (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'target', title: 'Target Dance'));
        await repos.dances.create(_dance(id: 'other', title: 'Other Dance'));
        await _pumpEditor(tester, repos);
        await titled(tester, 'Edited');
        await addRelatedDance(tester);
        await tester.enterText(pickerField().first, 'Target');
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('link-dance-option-target')),
        );
        await tester.pumpAndSettle();

        // Typed over, nothing picked: the field no longer names Target Dance.
        await tester.enterText(pickerField().first, 'Something else');
        await tester.pumpAndSettle();
        await save(tester);

        expect(find.byKey(const ValueKey('save-dance')), findsOneWidget);
        expect(errorText(), findsOneWidget);
        expect(await repos.dances.listAll(), hasLength(2));

        // Picking a dance clears the message without another Save.
        await tester.enterText(pickerField().first, 'Other');
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('link-dance-option-other')));
        await tester.pumpAndSettle();
        expect(errorText(), findsNothing);
        await save(tester);
        final created = (await repos.dances.listAll()).firstWhere(
          (d) => d.id != 'target' && d.id != 'other',
        );
        expect(created.links.single.targetDanceId, 'other');
      });

      testWidgets('a row with a note but no dance stops Save, with the message '
          'on the row and the field focused', (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'target', title: 'Target Dance'));
        await _pumpEditor(tester, repos);
        await titled(tester, 'Noted Only');
        await addRelatedDance(tester);
        final noteField = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey &&
              (w.key as ValueKey).value.toString().startsWith(
                'related-dance-note-',
              ),
        );
        await tester.enterText(noteField.first, 'same caller');
        await tester.pumpAndSettle();
        await save(tester);

        expect(await repos.dances.listAll(), hasLength(1));
        expect(errorText(), findsOneWidget);
        expect(
          tester
              .widget<EditableText>(
                find.descendant(
                  of: pickerField().first,
                  matching: find.byType(EditableText),
                ),
              )
              .focusNode
              .hasFocus,
          isTrue,
        );
      });

      // On a phone the dance field is a launcher that opens the picker sheet
      // when it takes focus. Save leaves it unfocused, so the sheet does not
      // cover the message saying why Save stopped (#3120 F24).
      testWidgets('on a phone, Save stops on the row without opening the '
          'picker over its message', (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'target', title: 'Target Dance'));
        const size = Size(390, 844);
        tester.view.physicalSize = size * tester.view.devicePixelRatio;
        addTearDown(tester.view.resetPhysicalSize);
        await _pumpEditor(tester, repos, surfaceSize: size);
        await titled(tester, 'Phone Noted');
        final form = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('more-details-tile')),
          300,
          scrollable: form,
        );
        await tester.tap(find.byKey(const ValueKey('more-details-tile')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('related-dance-add')),
          300,
          scrollable: form,
        );
        await tester.drag(form, const Offset(0, -250));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('related-dance-add')));
        await tester.pumpAndSettle();
        final noteField = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey &&
              (w.key as ValueKey).value.toString().startsWith(
                'related-dance-note-',
              ),
        );
        await tester.enterText(noteField.first, 'same caller');
        await tester.pumpAndSettle();
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await save(tester);

        expect(await repos.dances.listAll(), hasLength(1));
        expect(find.byType(BottomSheet), findsNothing);
        expect(errorText(), findsOneWidget);
      });

      testWidgets('a row corrected after Save takes its message away, and a '
          'new row is not flagged before the next Save', (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'target', title: 'Target Dance'));
        await _pumpEditor(tester, repos);
        await titled(tester, 'Fixed Then Added');
        await addRelatedDance(tester);
        await tester.enterText(pickerField().first, 'nothing like it');
        await tester.pumpAndSettle();
        await save(tester);
        final banner = find.byKey(
          const ValueKey('related-dance-validation-error'),
        );
        expect(banner, findsOneWidget);

        await tester.enterText(pickerField().first, 'Target');
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('link-dance-option-target')),
        );
        await tester.pumpAndSettle();
        expect(banner, findsNothing);

        await addRelatedDance(tester);
        await tester.enterText(pickerField().last, 'also nothing');
        await tester.pumpAndSettle();
        expect(banner, findsNothing, reason: 'not flagged until Save');
      });

      testWidgets('a row left blank is dropped and the dance saves', (
        tester,
      ) async {
        final repos = openTestRepositories();
        await _pumpEditor(tester, repos);
        await titled(tester, 'Blank Row');
        await addRelatedDance(tester);
        await save(tester);

        final created = (await repos.dances.listAll()).single;
        expect(created.title, 'Blank Row');
        expect(created.links, isEmpty);
      });

      testWidgets('undo after typing over a picked dance shows it again', (
        tester,
      ) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'target', title: 'Target Dance'));
        await _pumpEditor(tester, repos);
        await titled(tester, 'Undone');
        await addRelatedDance(tester);
        await tester.enterText(pickerField().first, 'Target');
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('link-dance-option-target')),
        );
        await tester.pumpAndSettle();
        // Let the pick settle into its own undo step.
        await tester.pump(const Duration(seconds: 1));
        await tester.enterText(pickerField().first, 'Typed over');
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();

        final undo = find.byKey(const ValueKey('undo-button'));
        await tester.ensureVisible(undo);
        await tester.tap(undo);
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(pickerField().first).controller!.text,
          'Target Dance',
        );
        await save(tester);
        final created = (await repos.dances.listAll()).firstWhere(
          (d) => d.id != 'target',
        );
        expect(created.links.single.targetDanceId, 'target');
      });
    },
  );

  testWidgets(
    'relatedDance: a loaded link surfaces in the related-dances editor '
    '(note pre-filled) and never leaks into the generic links list',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'target', title: 'Target Dance'));
      // A dance that already has BOTH a relatedDance link (with a note) and a
      // generic source link, exactly like data written before the editor reorg
      // (PR #108) that split related dances into their own subsection.
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Has related',
          links: [
            DanceLink(
              id: 'l1',
              kind: LinkKind.relatedDance,
              targetDanceId: 'target',
              label: 'kindred spirit',
            ),
            DanceLink(
              id: 'l2',
              kind: LinkKind.source,
              url: 'https://example.com',
              label: 'the source',
            ),
          ],
        ),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');
      await _expandMoreDetails(tester);

      // The pre-existing relatedDance link surfaces in the dedicated editor
      // with its note pre-filled from the link label.
      final noteField = find.byKey(const ValueKey('related-dance-note-l1'));
      expect(noteField, findsOneWidget);
      expect(
        tester.widget<TextField>(noteField).controller?.text,
        'kindred spirit',
      );

      // The relatedDance link must NOT appear in the generic links editor…
      expect(find.byKey(const ValueKey('link-kind-l1')), findsNothing);
      expect(find.byKey(const ValueKey('link-url-l1')), findsNothing);
      // …while the genuine source link still does.
      expect(find.byKey(const ValueKey('link-url-l2')), findsOneWidget);

      // Saving without touching the links strands neither link.
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = await repos.dances.getById('d1');
      final related = saved!.links.firstWhere(
        (l) => l.kind == LinkKind.relatedDance,
      );
      expect(related.targetDanceId, 'target');
      expect(related.label, 'kindred spirit');
      final source = saved.links.firstWhere((l) => l.kind == LinkKind.source);
      expect(source.url, 'https://example.com');
    },
  );

  testWidgets('relatedDance: remove removes it on save', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'target', title: 'Target'));
    await repos.dances.create(
      _dance(
        id: 'd1',
        links: [
          DanceLink(
            id: 'l1',
            kind: LinkKind.relatedDance,
            targetDanceId: 'target',
          ),
        ],
      ),
    );
    await repos.dances.update(
      (await repos.dances.getById('target'))!.copyWith(
        links: [
          DanceLink(
            id: 'target-reverse',
            kind: LinkKind.relatedDance,
            targetDanceId: 'd1',
          ),
        ],
      ),
    );
    await _pumpEditor(tester, repos, danceId: 'd1');

    await _expandMoreDetails(tester);

    // Remove the related dance.
    final removeButton = find.byKey(const ValueKey('related-dance-remove-l1'));
    await tester.ensureVisible(removeButton);
    await tester.tap(removeButton);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('title-field')),
      'No relations',
    );
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(saved!.links, isEmpty);
    expect((await repos.dances.getById('target'))!.links, isEmpty);
  });

  testWidgets('relatedDance: picker excludes the dance being edited', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Self Dance'));
    await repos.dances.create(_dance(id: 'd2', title: 'Other Dance'));
    await _pumpEditor(tester, repos, danceId: 'd1');

    await addRelatedDance(tester);

    // Type to show options.
    await tester.enterText(pickerField().first, 'Dance');
    await tester.pumpAndSettle();

    // 'Self Dance' (d1) must NOT appear — it is the dance being edited.
    expect(find.byKey(const ValueKey('link-dance-option-d1')), findsNothing);
    // 'Other Dance' (d2) SHOULD appear.
    expect(find.byKey(const ValueKey('link-dance-option-d2')), findsOneWidget);
  });

  testWidgets('relatedDance: picker excludes soft-deleted dances', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'live', title: 'Live Dance'));
    await repos.dances.create(_dance(id: 'gone', title: 'Gone Dance'));
    await repos.dances.softDelete('gone', at: DateTime.now().toUtc());
    await _pumpEditor(tester, repos);

    await addRelatedDance(tester);

    await tester.enterText(pickerField().first, 'Dance');
    await tester.pumpAndSettle();

    // Live Dance is in the picker; Gone Dance is soft-deleted and excluded.
    expect(
      find.byKey(const ValueKey('link-dance-option-live')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('link-dance-option-gone')), findsNothing);
  });

  testWidgets(
    'relatedDance: soft-deleted target shows "(missing dance)" in picker',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'gone-target', title: 'Was Here'));
      await repos.dances.create(
        _dance(
          id: 'd1',
          links: [
            DanceLink(
              id: 'l1',
              kind: LinkKind.relatedDance,
              targetDanceId: 'gone-target',
            ),
          ],
        ),
      );
      // Soft-delete the target so it is absent from _danceNamesById on load.
      await repos.dances.softDelete('gone-target', at: DateTime.now().toUtc());
      await _pumpEditor(tester, repos, danceId: 'd1');

      await _expandMoreDetails(tester);

      // Picker shows placeholder because target is soft-deleted (not in listAll).
      expect(find.text('(missing dance)'), findsOneWidget);
    },
  );

  testWidgets('relatedDance: undo of removal restores the relatedDance link', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'target', title: 'Target'));
    await repos.dances.create(
      _dance(
        id: 'd1',
        links: [
          DanceLink(
            id: 'l1',
            kind: LinkKind.relatedDance,
            targetDanceId: 'target',
          ),
        ],
      ),
    );
    await _pumpEditor(tester, repos, danceId: 'd1');

    await _expandMoreDetails(tester);

    // The remove button is present.
    expect(
      find.byKey(const ValueKey('related-dance-remove-l1')),
      findsOneWidget,
    );

    // Remove the related dance — triggers an immediate undo snapshot push.
    await tester.tap(find.byKey(const ValueKey('related-dance-remove-l1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('related-dance-remove-l1')), findsNothing);

    // Undo — the related dance is restored.
    await tester.tap(find.byKey(const ValueKey('undo-button')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('related-dance-remove-l1')),
      findsOneWidget,
    );

    // Save and confirm the relatedDance link is persisted.
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final saved = await repos.dances.getById('d1');
    expect(saved!.links, hasLength(1));
    expect(saved.links.single.kind, LinkKind.relatedDance);
    expect(saved.links.single.targetDanceId, 'target');
  });

  testWidgets('URL kinds still work after PR3 changes', (tester) async {
    final repos = openTestRepositories();
    await _pumpEditor(tester, repos);

    await tester.enterText(
      find.byKey(const ValueKey('title-field')),
      'URL Test',
    );
    await _expandMoreDetails(tester);
    await tester.tap(find.byKey(const ValueKey('link-add')));
    await tester.pumpAndSettle();

    // Default kind is 'source' — URL field is visible.
    final urlField = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey &&
          (w.key as ValueKey).value.toString().startsWith('link-url-'),
    );
    await tester.enterText(urlField.first, 'https://example.com');
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final dance = (await repos.dances.listAll()).single;
    expect(dance.links, hasLength(1));
    expect(dance.links.single.kind, LinkKind.source);
    expect(dance.links.single.url, 'https://example.com');
  });

  group('source citations —', () {
    Future<void> attachExisting(
      WidgetTester tester,
      String query,
      String sourceId,
    ) async {
      await _expandMoreDetails(tester);
      final input = find.byKey(const ValueKey('source-input'));
      await tester.ensureVisible(input);
      await tester.enterText(input, query);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('source-option-$sourceId')));
      await tester.pumpAndSettle();
    }

    testWidgets('attach an existing source persists on save', (tester) async {
      final repos = openTestRepositories();
      await repos.publishedSources.upsert(
        PublishedSource(id: 's1', title: 'Zesty Contras', author: 'Jennings'),
      );
      await repos.dances.create(_dance(id: 'd1', title: 'Original'));
      await _pumpEditor(tester, repos, danceId: 'd1');

      await attachExisting(tester, 'Zesty', 's1');
      expect(find.byKey(const ValueKey('source-chip-s1')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = await repos.dances.getById('d1');
      expect(saved!.sourceCitations, hasLength(1));
      expect(saved.sourceCitations.single.sourceId, 's1');
    });

    testWidgets('edit page and number round-trips on save', (tester) async {
      final repos = openTestRepositories();
      await repos.publishedSources.upsert(
        PublishedSource(id: 's1', title: 'Zesty Contras'),
      );
      await repos.dances.create(_dance(id: 'd1', title: 'Original'));
      await _pumpEditor(tester, repos, danceId: 'd1');

      await attachExisting(tester, 'Zesty', 's1');

      await tester.enterText(
        find.byKey(const ValueKey('source-page-s1')),
        '12-14',
      );
      await tester.enterText(
        find.byKey(const ValueKey('source-number-s1')),
        'A1',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = await repos.dances.getById('d1');
      final citation = saved!.sourceCitations.single;
      expect(citation.sourceId, 's1');
      expect(citation.page, '12-14');
      expect(citation.number, 'A1');
    });

    testWidgets('remove a citation drops it on save', (tester) async {
      final repos = openTestRepositories();
      await repos.publishedSources.upsert(
        PublishedSource(id: 's1', title: 'Zesty Contras'),
      );
      await repos.dances.create(_dance(id: 'd1', title: 'Original'));
      await _pumpEditor(tester, repos, danceId: 'd1');

      await attachExisting(tester, 'Zesty', 's1');
      final chip = find.byKey(const ValueKey('source-chip-s1'));
      expect(chip, findsOneWidget);

      // The InputChip's delete affordance removes the citation.
      await tester.tap(
        find.descendant(of: chip, matching: find.byType(Icon)).last,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('source-chip-s1')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = await repos.dances.getById('d1');
      expect(saved!.sourceCitations, isEmpty);
    });

    testWidgets('create a new source inline via the details dialog', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Original'));
      await _pumpEditor(tester, repos, danceId: 'd1');

      await _expandMoreDetails(tester);

      final input = find.byKey(const ValueKey('source-input'));
      await tester.ensureVisible(input);
      await tester.enterText(input, 'Shadrach');
      await tester.pumpAndSettle();
      // The "create" option is offered when no exact title match exists.
      await tester.tap(
        find.byKey(const ValueKey('source-option-create:Shadrach')),
      );
      await tester.pumpAndSettle();

      // The details dialog opens prefilled with the typed title.
      expect(find.byKey(const ValueKey('source-title-field')), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('source-author-field')),
        'Carol Ormand',
      );
      await tester.tap(find.byKey(const ValueKey('source-save')));
      await tester.pumpAndSettle();

      // A new source was persisted and a citation chip added.
      final sources = await repos.publishedSources.listAll();
      expect(sources, hasLength(1));
      expect(sources.single.title, 'Shadrach');
      expect(sources.single.author, 'Carol Ormand');

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = await repos.dances.getById('d1');
      expect(saved!.sourceCitations, hasLength(1));
      expect(saved.sourceCitations.single.sourceId, sources.single.id);
    });

    testWidgets('editing a source clears a nullable field to null', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.publishedSources.upsert(
        PublishedSource(id: 's1', title: 'Zesty Contras', author: 'Jennings'),
      );
      await repos.dances.create(_dance(id: 'd1', title: 'Original'));
      await _pumpEditor(tester, repos, danceId: 'd1');

      await attachExisting(tester, 'Zesty', 's1');

      // Open the shared-source details dialog from the chip.
      await tester.tap(find.byKey(const ValueKey('source-chip-s1')));
      await tester.pumpAndSettle();
      // Clear the author field.
      await tester.enterText(
        find.byKey(const ValueKey('source-author-field')),
        '',
      );
      await tester.tap(find.byKey(const ValueKey('source-save')));
      await tester.pumpAndSettle();

      final updated = await repos.publishedSources.getById('s1');
      expect(updated!.author, isNull);
    });
  });

  group('two-tier layout —', () {
    testWidgets('Progression shares a row with Type and Formation, and Rating '
        'one with the formation flags, in Tier 1', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Original'));
      await _pumpEditor(tester, repos, danceId: 'd1');

      // Both are visible without expanding "More details" (they are Tier 1).
      expect(find.text('Progression'), findsOneWidget);
      expect(find.byKey(const ValueKey('rating-field')), findsOneWidget);

      // On a wide form they share rows with their neighbours.
      double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;
      expect(top('progression-field'), top('formation-field'));
      expect(top('progression-field'), top('form-field'));
      final mixer = tester.getCenter(find.byKey(const ValueKey('mixer-field')));
      final rating = tester.getRect(find.byKey(const ValueKey('rating-field')));
      expect(mixer.dy, inInclusiveRange(rating.top, rating.bottom));
    });

    testWidgets('dropdown values read at the same weight as typed values', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Original'));
      await _pumpEditor(tester, repos, danceId: 'd1');

      final bodyLarge = Theme.of(
        tester.element(find.byKey(const ValueKey('title-field'))),
      ).textTheme.bodyLarge!;
      // The text each dropdown's closed field shows.
      final values = tester
          .widgetList<EditableText>(
            find.descendant(
              of: find.byWidgetPredicate(
                (w) => w.runtimeType.toString().startsWith('AppDropdownField<'),
              ),
              matching: find.byType(EditableText),
            ),
          )
          .toList();
      expect(values, isNotEmpty);
      for (final value in values) {
        expect(value.style.fontWeight, bodyLarge.fontWeight);
        expect(value.style.fontSize, bodyLarge.fontSize);
      }
    });

    testWidgets('the five rating stars stay on one line at a phone width', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Original'));
      await _pumpEditor(
        tester,
        repos,
        danceId: 'd1',
        surfaceSize: const Size(390, 3200),
      );
      await tester.tap(find.byKey(const ValueKey('rating-star-3')));
      await tester.pumpAndSettle();

      final tops = [
        for (var star = 1; star <= 5; star++)
          tester.getTopLeft(find.byKey(ValueKey('rating-star-$star'))).dy,
      ];
      expect(tops.toSet(), hasLength(1), reason: 'stars wrapped: $tops');
      // Clear (shown once rated) joins them on the same line.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('rating-clear'))).dy,
        tops.first,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('More details is collapsed by default and expands on tap', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Original'));
      await _pumpEditor(tester, repos, danceId: 'd1');

      // Collapsed: a Tier-2 field (Status dropdown / mixed-level) is not shown.
      expect(find.byKey(const ValueKey('mixed-level-field')), findsNothing);
      expect(find.text('More details'), findsOneWidget);

      // It keeps its leading "additional details" icon, but is coloured like
      // the "Credits, formation and music" panel: no filled background, the
      // same outline and padding.
      final more = tester.widget<ExpansionTile>(
        find.byKey(const ValueKey('more-details-tile')),
      );
      final setup = tester.widget<ExpansionTile>(
        find.byKey(const ValueKey('setup-tile')),
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('more-details-tile')),
          matching: find.byIcon(Icons.tune),
        ),
        findsOneWidget,
      );
      expect(more.backgroundColor, setup.backgroundColor);
      expect(more.collapsedBackgroundColor, setup.collapsedBackgroundColor);
      expect(more.shape, setup.shape);
      expect(more.collapsedShape, setup.collapsedShape);
      expect(more.tilePadding, setup.tilePadding);
      expect(more.childrenPadding, setup.childrenPadding);

      // Expand → Tier-2 fields become visible.
      await _expandMoreDetails(tester);
      expect(find.byKey(const ValueKey('mixed-level-field')), findsOneWidget);
    });

    testWidgets(
      'editing an unrelated field preserves a loaded non-default type',
      (tester) async {
        final repos = openTestRepositories();
        // Persist a dance whose form is not the default (contra).
        await repos.dances.create(
          Dance(
            id: 'd1',
            title: 'ECD Dance',
            form: DanceForm.ecd,
            createdAt: _now,
            updatedAt: _now,
          ),
        );
        await _pumpEditor(tester, repos, danceId: 'd1');
        await _expandMoreDetails(tester);

        // The Type field opens on the stored value, not the contra default
        // (issue #1418; it was absent from the editor until then).
        expect(_dropdownValue<DanceForm>(tester), DanceForm.ecd);

        // Editing an unrelated field and saving preserves the form value.
        await tester.enterText(
          find.byKey(const ValueKey('title-field')),
          'ECD Dance (edited)',
        );
        await tester.tap(find.byKey(const ValueKey('save-dance')));
        await tester.pumpAndSettle();

        final saved = await repos.dances.getById('d1');
        expect(saved!.title, 'ECD Dance (edited)');
        expect(saved.form, DanceForm.ecd);
      },
    );
  });

  group('ECD dance fields (ADR-006 §12.1 F2, F3; §9.2 point 7)', () {
    Future<CompendiumRepositories> withEcdDance() async {
      final repos = openTestRepositories();
      for (final (id, name) in [
        ('playford', 'John Playford'),
        ('pat', 'Pat Shaw'),
      ]) {
        final _ = await repos.choreographers.upsert(
          Choreographer(id: id, name: name),
        );
      }
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Hole in the Wall',
          form: DanceForm.ecd,
          authorIds: const ['playford'],
          interpreterIds: const ['pat'],
          interpretedOn: PartialDate(1975),
          composedOn: PartialDate(1695),
          meter: '3/2',
          musicalKey: 'D minor',
          formation: const Formation(FormationShape.dupleMinor, improper: true),
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      return repos;
    }

    // The maintainer's ruling, 2026-11-28: any edit that changes bar timing
    // keeps the figures' bars, with the notice and its one-step Undo.
    testWidgets('Twice on a phrase in other beats to the bar keeps the '
        'figures\' bars, and the notice\'s Undo takes it back', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'd2',
          title: 'Mixed Dance',
          form: DanceForm.ecd,
          phraseStructure: 'A:1*4*3 + B:1*8*2',
          formation: const Formation(FormationShape.dupleMinor),
          figures: [
            testFigure(move: 'ecd_circle', params: {'beats': 12}),
            testFigure(move: 'ecd_circle', params: {'beats': 8}),
          ],
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await _pumpEditor(tester, repos, danceId: 'd2');
      await tester.ensureVisible(
        find.byKey(const ValueKey('named-phrase-0-plays')),
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('named-phrase-0-plays')),
          matching: find.text('Twice'),
        ),
      );
      await tester.pump();
      expect(
        find.text('Figure counts changed so each figure keeps its bars.'),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('meter-bars-notice-undo')));
      await tester.pumpAndSettle();
      final saved = await _saveAndRead(tester, repos, 'd2');
      expect(saved.phraseStructure.raw, 'A:1*4*3 + B:1*8*2');
      expect(
        [
          for (final f in (saved.figuresSource as DecodedFigures).figures)
            f.beats,
        ],
        [12, 8],
      );
    });

    testWidgets('an English dance times its figures in bars of its meter, '
        'and follows the meter as it is edited', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'd2',
          title: 'Bars Dance',
          form: DanceForm.ecd,
          meter: '3/2',
          formation: const Formation(FormationShape.dupleMinor),
          figures: [
            testFigure(move: 'ecd_circle', params: {'beats': 12}),
          ],
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await _pumpEditor(tester, repos, danceId: 'd2');
      // With no stated beats per bar, the meter outranks the phrase
      // structure (ADR-006 §5.5): twelve beats in 3/2 are four bars, though
      // the phrase structure is the standard one, two beats a bar.
      expect(find.text('4 bars'), findsOneWidget);

      // Corrected to 2/2, the figure keeps its 4 bars: its count is now 8
      // beats (pre-release audit finding A2-02), and a notice says so.
      await tester.enterText(find.byKey(const ValueKey('meter-field')), '2/2');
      // At once, not only after the autosave debounce rebuilds the form.
      await tester.pump();
      expect(find.text('4 bars'), findsOneWidget);
      expect(
        find.text(
          'Figure counts changed so each figure keeps its bars, now with 2 '
          'beats to the bar.',
        ),
        findsOneWidget,
      );
      // Its Undo takes back the Meter and the count together.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('meter-bars-notice-undo')));
      await tester.pump();
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: find.byKey(const ValueKey('meter-field')),
                matching: find.byType(TextField),
              ),
            )
            .controller
            ?.text,
        '3/2',
      );
      expect(find.text('4 bars'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('meter-bars-notice')), findsNothing);
      final saved = await _saveAndRead(tester, repos, 'd2');
      expect(saved.meter, '3/2');
      expect((saved.figuresSource as DecodedFigures).figures.single.beats, 12);
    });

    // The guard of #2970: a 4/4 dance counted in 2 times its figures in bars
    // of 2 beats, not of the meter's 4.
    testWidgets('a dance in 4/4 counted in 2 times its figures in bars of 2 '
        'beats, and keeps their bars when the count is typed (#2970)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'd2',
          title: 'Counted in Two',
          form: DanceForm.ecd,
          meter: '4/4',
          beatsPerBar: 2,
          formation: const Formation(FormationShape.dupleMinor),
          figures: [
            testFigure(move: 'ecd_circle', params: {'beats': 8}),
          ],
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await _pumpEditor(tester, repos, danceId: 'd2');
      expect(find.text('4 bars'), findsOneWidget);

      // Cleared, the meter counts the bars again: the figure keeps its 4
      // bars, now 16 beats, and the notice says so.
      await tester.enterText(
        find.byKey(const ValueKey('beats-per-bar-field')),
        '',
      );
      await tester.pump();
      expect(find.text('4 bars'), findsOneWidget);
      expect(
        find.text(
          'Figure counts changed so each figure keeps its bars, now with 4 '
          'beats to the bar.',
        ),
        findsOneWidget,
      );
      await tester.pumpAndSettle();
      final saved = await _saveAndRead(tester, repos, 'd2');
      expect(saved.beatsPerBar, isNull);
      expect((saved.figuresSource as DecodedFigures).figures.single.beats, 16);
    });

    testWidgets('a Meter that leaves a count no whole number of beats changes '
        'no count, and says the figures read in the new bars', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'd2',
          title: 'Bars Dance',
          form: DanceForm.ecd,
          meter: '4/4',
          formation: const Formation(FormationShape.dupleMinor),
          figures: [
            // A bar and a half of 4/4: 4½ beats in 3/2.
            testFigure(move: 'ecd_circle', params: {'beats': 6}),
          ],
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await _pumpEditor(tester, repos, danceId: 'd2');
      expect(find.text('1½ bars'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('meter-field')), '3/2');
      await tester.pump();
      expect(find.text('2 bars'), findsOneWidget);
      expect(
        find.text(
          'Figure counts not changed: not every figure could keep its bars '
          'exactly, so they now read in bars of 3 beats. Check them.',
        ),
        findsOneWidget,
      );
      await tester.pumpAndSettle();
      final saved = await _saveAndRead(tester, repos, 'd2');
      expect((saved.figuresSource as DecodedFigures).figures.single.beats, 6);
    });

    testWidgets('a notice put away before it has come in, behind a snackbar '
        'going out, goes when it comes in', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'd2',
          title: 'Bars Dance',
          form: DanceForm.ecd,
          formation: const Formation(FormationShape.dupleMinor),
          figures: [
            testFigure(move: 'ecd_circle', params: {'beats': 8}),
          ],
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await _pumpEditor(tester, repos, danceId: 'd2');
      ScaffoldMessenger.of(
        tester.element(find.byKey(const ValueKey('meter-field'))),
      ).showSnackBar(const SnackBar(content: Text('Earlier')));
      await tester.ensureVisible(find.byKey(const ValueKey('mixer-field')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('meter-field')), '3/2');
      await tester.pump();
      // At once, while "Earlier" is still going out: an edit with an undo
      // step of its own takes the waiting Meter step into it, so the
      // notice's Undo no longer applies.
      await tester.tap(find.byKey(const ValueKey('mixer-field')));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('meter-bars-notice')), findsNothing);
      expect(find.text('Earlier'), findsNothing);
    });

    testWidgets('the notice goes once a later edit means its Undo would take '
        'back something else', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'd2',
          title: 'Bars Dance',
          form: DanceForm.ecd,
          formation: const Formation(FormationShape.dupleMinor),
          figures: [
            testFigure(move: 'ecd_circle', params: {'beats': 8}),
          ],
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await _pumpEditor(tester, repos, danceId: 'd2');
      await tester.enterText(find.byKey(const ValueKey('meter-field')), '3/2');
      await tester.pump();
      expect(find.byKey(const ValueKey('meter-bars-notice')), findsOneWidget);
      // Past the undo debounce, so the Meter edit is a step of its own.
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('meter-bars-notice')), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Renamed',
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('meter-bars-notice')), findsNothing);
    });

    group('named phrases', () {
      Future<CompendiumRepositories> ecdDance({
        String meter = '2/2',
        String phraseStructure = '',
        DanceForm form = DanceForm.ecd,
      }) async {
        final repos = openTestRepositories();
        await repos.dances.create(
          Dance(
            id: 'd3',
            title: 'Phrased Dance',
            form: form,
            meter: meter,
            phraseStructure: phraseStructure,
            formation: Formation(
              form == DanceForm.ecd
                  ? FormationShape.dupleMinor
                  : FormationShape.dupleImproper,
            ),
            figures: [
              testFigure(
                move: form == DanceForm.ecd ? 'ecd_circle' : 'circle',
                params: {'beats': 8},
              ),
            ],
            createdAt: _now,
            updatedAt: _now,
          ),
        );
        return repos;
      }

      Future<String> savedStructure(
        WidgetTester tester,
        CompendiumRepositories repos,
      ) async {
        await tester.ensureVisible(find.byKey(const ValueKey('save-dance')));
        await tester.tap(find.byKey(const ValueKey('save-dance')));
        await tester.pumpAndSettle();
        return (await repos.dances.getById('d3'))!.phraseStructure.raw;
      }

      Future<void> setBars(WidgetTester tester, int row, String bars) async {
        await tester.enterText(
          find.byKey(ValueKey('named-phrase-$row-bars')),
          bars,
        );
        await tester.pump();
      }

      Future<void> setPlays(WidgetTester tester, int row, String label) async {
        await tester.tap(
          find.descendant(
            of: find.byKey(ValueKey('named-phrase-$row-plays')),
            matching: find.text(label),
          ),
        );
        await tester.pump();
      }

      testWidgets('a caller names an A of 4 bars played twice and a B of 8 '
          'played once', (tester) async {
        final repos = await ecdDance();
        await _pumpEditor(tester, repos, danceId: 'd3');
        expect(find.byKey(const ValueKey('phrase-field')), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const ValueKey('named-phrases-start')),
        );
        await tester.tap(find.byKey(const ValueKey('named-phrases-start')));
        await tester.pump();
        // The standard structure starts as A and B, each 8 bars twice.
        expect(find.byKey(const ValueKey('named-phrases')), findsOneWidget);
        expect(find.byKey(const ValueKey('phrase-field')), findsNothing);
        await setBars(tester, 0, '4');
        await setPlays(tester, 1, 'Once');
        expect(await savedStructure(tester, repos), 'A:2*4*2 + B:1*8*2');
        final saved = (await repos.dances.getById('d3'))!;
        expect(saved.phraseStructure.labels, ['A1', 'A2', 'B']);
      });

      testWidgets('naming the phrases is its own undo step, apart from the '
          'bars typed next', (tester) async {
        final repos = await ecdDance();
        await _pumpEditor(tester, repos, danceId: 'd3');
        await tester.ensureVisible(
          find.byKey(const ValueKey('named-phrases-start')),
        );
        await tester.tap(find.byKey(const ValueKey('named-phrases-start')));
        await tester.pump();
        await setBars(tester, 0, '4');
        await tester.pump(const Duration(seconds: 1));
        await tester.ensureVisible(find.byKey(const ValueKey('undo-button')));
        await tester.tap(find.byKey(const ValueKey('undo-button')));
        await tester.pump();
        // The bars go back to 8; the phrases stay named.
        expect(find.byKey(const ValueKey('named-phrases')), findsOneWidget);
        expect(
          tester
              .widget<TextField>(
                find.byKey(const ValueKey('named-phrase-0-bars')),
              )
              .controller
              ?.text,
          '8',
        );
      });

      testWidgets('A, B and C each played once', (tester) async {
        final repos = await ecdDance(phraseStructure: 'A:1*4*2 + B:1*4*2');
        await _pumpEditor(tester, repos, danceId: 'd3');
        expect(find.byKey(const ValueKey('named-phrase-1-bars')), findsOne);
        await tester.ensureVisible(
          find.byKey(const ValueKey('named-phrases-add')),
        );
        await tester.tap(find.byKey(const ValueKey('named-phrases-add')));
        await tester.pump();
        // All three names are used, so no more can be added.
        expect(find.byKey(const ValueKey('named-phrases-add')), findsNothing);
        expect(
          await savedStructure(tester, repos),
          'A:1*4*2 + B:1*4*2 + C:1*8*2',
        );
      });

      testWidgets('the meter sets the beats in each named phrase\'s bars', (
        tester,
      ) async {
        final repos = await ecdDance(phraseStructure: 'A:2*4*2 + B:1*8*2');
        await _pumpEditor(tester, repos, danceId: 'd3');
        await tester.enterText(
          find.byKey(const ValueKey('meter-field')),
          '3/2',
        );
        await tester.pump();
        expect(await savedStructure(tester, repos), 'A:2*4*3 + B:1*8*3');
      });

      Future<void> setBeatsPerBar(
        WidgetTester tester,
        int row,
        String beats,
      ) async {
        await tester.enterText(
          find.byKey(ValueKey('named-phrase-$row-beats')),
          beats,
        );
        await tester.pump();
      }

      String fieldText(WidgetTester tester, String key) =>
          tester.widget<TextField>(find.byKey(ValueKey(key))).controller!.text;

      testWidgets('each named phrase shows its own beats to the bar (#2303)', (
        tester,
      ) async {
        final repos = await ecdDance(
          meter: '3/4 and 6/8',
          phraseStructure: 'A:2*4*3 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        expect(fieldText(tester, 'named-phrase-0-beats'), '3');
        expect(fieldText(tester, 'named-phrase-1-beats'), '2');
      });

      testWidgets("a phrase's beats to the bar keep its figures' bars, and a "
          'notice says so (question 48)', (tester) async {
        // One figure of 4 bars of two beats, in A.
        final repos = await ecdDance(
          meter: '',
          phraseStructure: 'A:2*4*2 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await setBeatsPerBar(tester, 0, '3');
        expect(
          find.text('Figure counts changed so each figure keeps its bars.'),
          findsOneWidget,
        );
        await tester.pumpAndSettle();
        expect(await savedStructure(tester, repos), 'A:2*4*3 + B:1*8*2');
        final saved = await repos.dances.getById('d3');
        expect(
          (saved!.figuresSource as DecodedFigures).figures.single.beats,
          12,
        );
      });

      testWidgets('a caller sets one phrase\'s beats to the bar, and the other '
          'keeps its own (#2303)', (tester) async {
        final repos = await ecdDance(
          meter: '',
          phraseStructure: 'A:2*4*2 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await setBeatsPerBar(tester, 0, '3');
        expect(await savedStructure(tester, repos), 'A:2*4*3 + B:1*8*2');
      });

      testWidgets('a beats count of zero says so and changes nothing', (
        tester,
      ) async {
        final repos = await ecdDance(
          meter: '',
          phraseStructure: 'A:2*4*2 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await setBeatsPerBar(tester, 0, '0');
        expect(
          find.byKey(const ValueKey('named-phrases-invalid')),
          findsOneWidget,
        );
        expect(await savedStructure(tester, repos), 'A:2*4*2 + B:1*8*2');
      });

      testWidgets(
        'a phrase added to a Meter that names two meters takes the first '
        'phrase\'s beats and keeps the rest as they are (#2303)',
        (tester) async {
          final repos = await ecdDance(
            meter: '3/4 and 6/8',
            phraseStructure: 'A:2*4*3 + B:1*8*2',
          );
          await _pumpEditor(tester, repos, danceId: 'd3');
          await tester.ensureVisible(
            find.byKey(const ValueKey('named-phrases-add')),
          );
          await tester.tap(find.byKey(const ValueKey('named-phrases-add')));
          await tester.pump();
          // The Meter names two meters, so a new phrase takes the first row's.
          expect(
            await savedStructure(tester, repos),
            'A:2*4*3 + B:1*8*2 + C:1*8*3',
          );
        },
      );

      testWidgets('editing a Meter that states the same beats to the bar as '
          'before leaves phrases that all differ from it alone (#2303)', (
        tester,
      ) async {
        // The phrases were set to 2 by hand under a Meter of 3/4: adding a word
        // to the Meter states no new beats, so it must not set them to 3.
        final repos = await ecdDance(
          meter: '3/4',
          phraseStructure: 'A:2*4*2 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await tester.enterText(
          find.byKey(const ValueKey('meter-field')),
          '3/4 waltz',
        );
        await tester.pump();
        expect(await savedStructure(tester, repos), 'A:2*4*2 + B:1*8*2');
      });

      testWidgets('a beats field takes digits only', (tester) async {
        final repos = await ecdDance(
          meter: '',
          phraseStructure: 'A:2*4*2 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await setBeatsPerBar(tester, 0, 'a3b');
        expect(fieldText(tester, 'named-phrase-0-beats'), '3');
        expect(await savedStructure(tester, repos), 'A:2*4*3 + B:1*8*2');
      });

      testWidgets('editing a Meter that still states the same beats to the bar '
          'keeps each phrase\'s own (#2303)', (tester) async {
        final repos = await ecdDance(
          meter: '3/4',
          phraseStructure: 'A:2*4*3 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await tester.enterText(
          find.byKey(const ValueKey('meter-field')),
          '3/4 waltz',
        );
        await tester.pump();
        expect(await savedStructure(tester, repos), 'A:2*4*3 + B:1*8*2');
      });

      testWidgets('a Meter that names two meters keeps each phrase\'s own '
          '(#2303)', (tester) async {
        final repos = await ecdDance(
          meter: '3/4',
          phraseStructure: 'A:2*4*3 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await tester.enterText(
          find.byKey(const ValueKey('meter-field')),
          '3/4 and 6/8',
        );
        await tester.pump();
        expect(await savedStructure(tester, repos), 'A:2*4*3 + B:1*8*2');
      });

      testWidgets('a Meter that states other beats to the bar sets them in '
          'every phrase of a uniform structure', (tester) async {
        final repos = await ecdDance(
          meter: '3/4',
          phraseStructure: 'A:2*4*3 + B:1*8*3',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await tester.enterText(
          find.byKey(const ValueKey('meter-field')),
          '2/4',
        );
        await tester.pump();
        expect(await savedStructure(tester, repos), 'A:2*4*2 + B:1*8*2');
      });

      testWidgets('a Meter never rewrites phrases that differ in beats to the '
          'bar (#2303)', (tester) async {
        final repos = await ecdDance(
          meter: '3/4',
          phraseStructure: 'A:2*4*3 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await tester.enterText(
          find.byKey(const ValueKey('meter-field')),
          '2/4',
        );
        await tester.pump();
        expect(await savedStructure(tester, repos), 'A:2*4*3 + B:1*8*2');
      });

      testWidgets('typing a Meter one character at a time keeps the phrases '
          'that differ (#2303)', (tester) async {
        final repos = await ecdDance(
          meter: '3/4 and 6/8',
          phraseStructure: 'A:2*4*3 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        const typed = '3/4 and 6/8';
        for (var i = 1; i <= typed.length; i++) {
          await tester.enterText(
            find.byKey(const ValueKey('meter-field')),
            typed.substring(0, i),
          );
          await tester.pump();
        }
        expect(await savedStructure(tester, repos), 'A:2*4*3 + B:1*8*2');
      });

      testWidgets('undoing a Meter edit restores what the next edit is '
          'compared with (#2303)', (tester) async {
        // The Meter says 3/4 but the phrases count 2: it is changed to 4/4,
        // which sets them to 4, and undone. The next edit leaves the Meter at
        // 3/4 as it was, so it sets nothing.
        final repos = await ecdDance(
          meter: '3/4',
          phraseStructure: 'A:2*4*2 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await tester.enterText(
          find.byKey(const ValueKey('meter-field')),
          '4/4',
        );
        await tester.pump(const Duration(seconds: 1));
        await tester.ensureVisible(find.byKey(const ValueKey('undo-button')));
        await tester.tap(find.byKey(const ValueKey('undo-button')));
        await tester.pump();
        await tester.enterText(
          find.byKey(const ValueKey('meter-field')),
          '3/4 waltz',
        );
        await tester.pump();
        expect(await savedStructure(tester, repos), 'A:2*4*2 + B:1*8*2');
      });

      testWidgets('naming the phrases keeps the beats of a structure that '
          'differs (#2303)', (tester) async {
        final repos = await ecdDance(
          meter: '3/4',
          phraseStructure: '2*4*3 + 1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await tester.ensureVisible(
          find.byKey(const ValueKey('named-phrases-start')),
        );
        await tester.tap(find.byKey(const ValueKey('named-phrases-start')));
        await tester.pump();
        expect(await savedStructure(tester, repos), 'A:2*4*3 + B:1*8*2');
      });

      testWidgets('an empty or too large beats count says so and changes '
          'nothing', (tester) async {
        final repos = await ecdDance(
          meter: '',
          phraseStructure: 'A:2*4*2 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await setBeatsPerBar(tester, 0, '');
        expect(find.text('1 to 12'), findsOneWidget);
        await setBeatsPerBar(tester, 0, '99');
        expect(find.text('1 to 12'), findsOneWidget);
        expect(await savedStructure(tester, repos), 'A:2*4*2 + B:1*8*2');
      });

      // A bar of more than 12 beats has no meter to name it, so a bar range
      // typed over it is counted by the default 2 beats (ecdMeterForBars):
      // the field stops at 12, the beats a meter can name.
      testWidgets('13 beats to the bar is refused and changes nothing', (
        tester,
      ) async {
        final repos = await ecdDance(
          meter: '',
          phraseStructure: 'A:2*4*2 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await setBeatsPerBar(tester, 0, '13');
        expect(find.text('1 to 12'), findsOneWidget);
        expect(await savedStructure(tester, repos), 'A:2*4*2 + B:1*8*2');
      });

      testWidgets('12 beats to the bar is accepted', (tester) async {
        final repos = await ecdDance(
          meter: '',
          phraseStructure: 'A:2*4*2 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await setBeatsPerBar(tester, 0, '12');
        expect(find.text('1 to 12'), findsNothing);
        expect(await savedStructure(tester, repos), 'A:2*4*12 + B:1*8*2');
      });

      testWidgets('a stored phrase of more than 12 beats shows the error and '
          'keeps the stored structure', (tester) async {
        final repos = await ecdDance(
          meter: '',
          phraseStructure: 'A:2*4*16 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        expect(fieldText(tester, 'named-phrase-0-beats'), '16');
        expect(find.text('1 to 12'), findsOneWidget);
        // Editing another phrase writes nothing while the 16 stands.
        await setBars(tester, 1, '4');
        expect(await savedStructure(tester, repos), 'A:2*4*16 + B:1*8*2');
      });

      testWidgets('a stored phrase of more than 12 beats is fixed by typing '
          'a count it can have', (tester) async {
        final repos = await ecdDance(
          meter: '',
          phraseStructure: 'A:2*4*16 + B:1*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await setBeatsPerBar(tester, 0, '3');
        expect(find.text('1 to 12'), findsNothing);
        expect(await savedStructure(tester, repos), 'A:2*4*3 + B:1*8*2');
      });

      testWidgets('an empty bar count changes nothing and says why', (
        tester,
      ) async {
        final repos = await ecdDance(phraseStructure: 'A:2*4*2 + B:1*8*2');
        await _pumpEditor(tester, repos, danceId: 'd3');
        await setBars(tester, 1, '');
        expect(
          find.byKey(const ValueKey('named-phrases-invalid')),
          findsOneWidget,
        );
        expect(await savedStructure(tester, repos), 'A:2*4*2 + B:1*8*2');
      });

      testWidgets('removing every phrase goes back to the standard structure', (
        tester,
      ) async {
        final repos = await ecdDance(phraseStructure: 'A:1*16*2');
        await _pumpEditor(tester, repos, danceId: 'd3');
        await tester.tap(find.byKey(const ValueKey('named-phrase-0-remove')));
        await tester.pump();
        expect(find.byKey(const ValueKey('named-phrases-start')), findsOne);
        expect(find.byKey(const ValueKey('phrase-field')), findsOneWidget);
        expect(await savedStructure(tester, repos), '');
      });

      testWidgets('removing every phrase in 3/2 keeps the meter\'s beats', (
        tester,
      ) async {
        final repos = await ecdDance(meter: '3/2', phraseStructure: 'A:1*16*3');
        await _pumpEditor(tester, repos, danceId: 'd3');
        await tester.tap(find.byKey(const ValueKey('named-phrase-0-remove')));
        await tester.pump();
        expect(await savedStructure(tester, repos), '4*8*3');
      });

      testWidgets('changing the form away from English keeps the phrases\' '
          'lengths and drops their names', (tester) async {
        final repos = await ecdDance(phraseStructure: 'A:2*4*2 + B:1*8*2');
        await _pumpEditor(tester, repos, danceId: 'd3');
        await tester.ensureVisible(find.byKey(const ValueKey('form-field')));
        await tester.tap(find.byKey(const ValueKey('form-field')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Contra').last);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('named-phrases')), findsNothing);
        expect(await savedStructure(tester, repos), '2*4*2 + 1*8*2');
      });

      testWidgets('a contra dance is not offered named phrases', (
        tester,
      ) async {
        final repos = await ecdDance(form: DanceForm.contra);
        await _pumpEditor(tester, repos, danceId: 'd3');
        expect(find.byKey(const ValueKey('named-phrases-start')), findsNothing);
        expect(find.byKey(const ValueKey('phrase-field')), findsOneWidget);
      });

      testWidgets('a phrase is renamed from its name field', (tester) async {
        final repos = await ecdDance(phraseStructure: 'A:2*4*2 + B:1*8*2');
        await _pumpEditor(tester, repos, danceId: 'd3');
        final name = find.byKey(const ValueKey('named-phrase-1-name'));
        await tester.ensureVisible(name);
        await tester.tap(name);
        await tester.pumpAndSettle();
        // A is taken by the other row, so only B and C are offered.
        await tester.tap(find.text('C').last);
        await tester.pumpAndSettle();
        expect(find.text('Bars in C'), findsOneWidget);
        expect(await savedStructure(tester, repos), 'A:2*4*2 + C:1*8*2');
      });

      testWidgets('a contra dance can\'t save typed phrase names', (
        tester,
      ) async {
        final repos = await ecdDance(form: DanceForm.contra);
        await _pumpEditor(tester, repos, danceId: 'd3');
        await tester.enterText(
          find.byKey(const ValueKey('phrase-field')),
          'A:2*8*2 + B:2*8*2',
        );
        await tester.pump();
        expect(await savedStructure(tester, repos), '');
        expect(
          find.text('Phrase names (A:, B:, C:) are for English dances only.'),
          findsOneWidget,
        );
      });

      testWidgets('a default with phrase names gives a new contra dance '
          'the lengths only', (tester) async {
        final repos = openTestRepositories();
        await repos.settings.set(kDefaultDanceFormKey, DanceForm.contra.name);
        await repos.settings.set(
          kDefaultDancePhraseStructureKey,
          'A:2*8*2 + B:1*8*2',
        );
        await _pumpEditor(tester, repos);
        expect(
          tester
              .widget<TextFormField>(find.byKey(const ValueKey('phrase-field')))
              .controller
              ?.text,
          '2*8*2 + 1*8*2',
        );
      });

      testWidgets('typing a named structure keeps the field until the caller '
          'leaves it', (tester) async {
        final repos = await ecdDance();
        await _pumpEditor(tester, repos, danceId: 'd3');
        final field = find.byKey(const ValueKey('phrase-field'));
        await tester.ensureVisible(field);
        await tester.tap(field);
        await tester.pump();
        // Already named after its first part: the field stays while focused.
        await tester.enterText(field, 'A:2*8*2');
        await tester.pump();
        expect(field, findsOneWidget);
        await tester.enterText(field, 'A:2*8*2 + B:1*8*2');
        await tester.pump();
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();
        expect(field, findsNothing);
        expect(find.byKey(const ValueKey('named-phrase-1-bars')), findsOne);
        expect(await savedStructure(tester, repos), 'A:2*8*2 + B:1*8*2');
      });

      testWidgets('naming the standard structure in 4/4 keeps its 8 bars', (
        tester,
      ) async {
        final repos = await ecdDance(meter: '4/4');
        await _pumpEditor(tester, repos, danceId: 'd3');
        await tester.ensureVisible(
          find.byKey(const ValueKey('named-phrases-start')),
        );
        await tester.tap(find.byKey(const ValueKey('named-phrases-start')));
        await tester.pump();
        expect(await savedStructure(tester, repos), 'A:2*8*4 + B:2*8*4');
      });

      testWidgets('a bar count past the most allowed is shown on its field', (
        tester,
      ) async {
        final repos = await ecdDance(phraseStructure: 'A:2*4*2 + B:1*8*2');
        await _pumpEditor(tester, repos, danceId: 'd3');
        expect(find.text('Bars in A'), findsOneWidget);
        expect(find.text('Bars in B'), findsOneWidget);
        await setBars(tester, 1, '1001');
        expect(find.text('1 to 1000'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('named-phrases-invalid')),
          findsOneWidget,
        );
        await setBars(tester, 1, '1000');
        expect(find.text('1 to 1000'), findsNothing);
        expect(await savedStructure(tester, repos), 'A:2*4*2 + B:1*1000*2');
      });

      // The rows a contra or square dance reads its phrase structure as
      // (#2304); they write the text the formula field holds.
      String? rowText(WidgetTester tester, int row, String name) => tester
          .widget<TextField>(find.byKey(ValueKey('phrase-row-$row-$name')))
          .controller
          ?.text;

      Future<void> setRow(
        WidgetTester tester,
        int row,
        String name,
        String text,
      ) async {
        final field = find.byKey(ValueKey('phrase-row-$row-$name'));
        await tester.ensureVisible(field);
        await tester.enterText(field, text);
        await tester.pump();
      }

      String formulaText(WidgetTester tester) => tester
          .widget<TextFormField>(find.byKey(const ValueKey('phrase-field')))
          .controller!
          .text;

      testWidgets('a contra dance reads its phrase structure as rows', (
        tester,
      ) async {
        final repos = await ecdDance(
          form: DanceForm.contra,
          phraseStructure: '2*8*2 + 2*10*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        expect(find.byKey(const ValueKey('phrase-rows')), findsOneWidget);
        expect(rowText(tester, 0, 'phrases'), '2');
        expect(rowText(tester, 1, 'bars'), '10');
        expect(find.byKey(const ValueKey('named-phrases')), findsNothing);
        expect(find.byKey(const ValueKey('named-phrases-start')), findsNothing);
        expect(formulaText(tester), '2*8*2 + 2*10*2');
      });

      testWidgets('a row edit is the formula the field shows, and saves', (
        tester,
      ) async {
        final repos = await ecdDance(
          form: DanceForm.contra,
          phraseStructure: '2*8*2 + 2*10*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        await setRow(tester, 1, 'bars', '9');
        expect(formulaText(tester), '2*8*2 + 2*9*2');
        expect(await savedStructure(tester, repos), '2*8*2 + 2*9*2');
      });

      testWidgets('saving without touching the rows keeps the text as it '
          'was imported', (tester) async {
        final repos = await ecdDance(
          form: DanceForm.contra,
          phraseStructure: '2*8*2+2*10*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        expect(await savedStructure(tester, repos), '2*8*2+2*10*2');
      });

      testWidgets('a square dance gets the rows too', (tester) async {
        final repos = await ecdDance(
          form: DanceForm.square,
          phraseStructure: '6*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        expect(rowText(tester, 0, 'phrases'), '6');
        await setRow(tester, 0, 'phrases', '8');
        expect(await savedStructure(tester, repos), '8*8*2');
      });

      testWidgets('an English dance gets the rows too, and the offer to '
          'name its phrases', (tester) async {
        final repos = await ecdDance();
        await _pumpEditor(tester, repos, danceId: 'd3');
        expect(
          find.byKey(const ValueKey('named-phrases-start')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('phrase-rows')), findsOneWidget);
        await setRow(tester, 0, 'phrases', '6');
        expect(await savedStructure(tester, repos), '6*8*2');
      });

      testWidgets('changing an English dance to contra shows its phrases as '
          'rows, names dropped', (tester) async {
        final repos = await ecdDance(phraseStructure: 'A:2*4*2 + B:1*8*2');
        await _pumpEditor(tester, repos, danceId: 'd3');
        expect(find.byKey(const ValueKey('phrase-rows')), findsNothing);
        await tester.ensureVisible(find.byKey(const ValueKey('form-field')));
        await tester.tap(find.byKey(const ValueKey('form-field')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Contra').last);
        await tester.pumpAndSettle();
        expect(rowText(tester, 0, 'phrases'), '2');
        expect(rowText(tester, 0, 'bars'), '4');
        expect(rowText(tester, 1, 'phrases'), '1');
        expect(rowText(tester, 1, 'bars'), '8');
      });

      testWidgets('adding a row is its own undo step, and undo puts the rows '
          'back', (tester) async {
        final repos = await ecdDance(
          form: DanceForm.contra,
          phraseStructure: '3*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        final add = find.byKey(const ValueKey('phrase-rows-add'));
        await tester.ensureVisible(add);
        await tester.tap(add);
        await tester.pump();
        expect(formulaText(tester), '3*8*2 + 1*8*2');
        expect(find.byKey(const ValueKey('phrase-row-1-bars')), findsOneWidget);
        await tester.ensureVisible(find.byKey(const ValueKey('undo-button')));
        await tester.tap(find.byKey(const ValueKey('undo-button')));
        await tester.pump();
        expect(formulaText(tester), '3*8*2');
        expect(find.byKey(const ValueKey('phrase-row-1-bars')), findsNothing);
      });

      testWidgets('typing phrase names into a contra dance disables the rows '
          'and saves nothing until it reads as it did', (tester) async {
        final repos = await ecdDance(form: DanceForm.contra);
        await _pumpEditor(tester, repos, danceId: 'd3');
        final field = find.byKey(const ValueKey('phrase-field'));
        await tester.ensureVisible(field);
        await tester.enterText(field, 'A:2*8*2 + B:2*8*2');
        await tester.pump();
        expect(
          tester
              .widget<TextField>(
                find.byKey(const ValueKey('phrase-row-0-bars')),
              )
              .enabled,
          isFalse,
        );
        expect(await savedStructure(tester, repos), '');
        await tester.enterText(field, '');
        await tester.pump();
        expect(
          tester
              .widget<TextField>(
                find.byKey(const ValueKey('phrase-row-0-bars')),
              )
              .enabled,
          isTrue,
        );
        await setRow(tester, 0, 'bars', '6');
        expect(await savedStructure(tester, repos), '4*6*2');
      });

      testWidgets('the formula field stays put while its text does not read', (
        tester,
      ) async {
        final repos = await ecdDance(
          form: DanceForm.contra,
          phraseStructure: '2*8*2',
        );
        await _pumpEditor(tester, repos, danceId: 'd3');
        final field = find.byKey(const ValueKey('phrase-field'));
        await tester.ensureVisible(field);
        final before = tester.getTopLeft(field);
        await tester.enterText(field, '2*8*2 +');
        await tester.pump();
        expect(tester.getTopLeft(field), before);
        await tester.enterText(field, 'A:2*8*2 + B:2*8*2');
        await tester.pump();
        expect(tester.getTopLeft(field), before);
        // Once it reads again the rows follow it: a second component is a
        // second row, which does move the field.
        await tester.enterText(field, '2*8*2 + 1*4*2');
        await tester.pump();
        expect(rowText(tester, 1, 'bars'), '4');
      });
    });

    testWidgets('an English dance shows its credits, meter, key and the '
        'improper chip up front, and saves edits to them', (tester) async {
      final repos = await withEcdDance();
      await _pumpEditor(tester, repos, danceId: 'd1');

      // Up front: More details is still collapsed.
      expect(find.byKey(const ValueKey('mixed-level-field')), findsNothing);
      expect(_pickedNames(tester, 'interpreter'), ['Pat Shaw']);
      expect(find.byKey(const ValueKey('composed-on-year')), findsOneWidget);
      expect(find.byKey(const ValueKey('interpreted-on-year')), findsOneWidget);
      final meter = find.byKey(const ValueKey('meter-field'));
      final key = find.byKey(const ValueKey('musical-key-field'));
      expect(tester.widget<TextFormField>(meter).controller?.text, '3/2');
      expect(tester.widget<TextFormField>(key).controller?.text, 'D minor');
      final improper = find.byKey(const ValueKey('improper-field'));
      expect(tester.widget<FilterChip>(improper).selected, isTrue);

      await tester.enterText(meter, '9/8');
      await tester.enterText(key, 'G major');
      await tester.ensureVisible(improper);
      await tester.tap(improper);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('interpreted-on-year')),
        '1976',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = await repos.dances.getById('d1');
      expect(saved!.meter, '9/8');
      expect(saved.musicalKey, 'G major');
      expect(saved.formation.improper, isFalse);
      expect(saved.interpretedOn, PartialDate(1976));
      expect(saved.interpreterIds, ['pat']);
      expect(saved.authorIds, ['playford']);
      expect(saved.composedOn, PartialDate(1695));
    });

    testWidgets('an English dance has its Barnes reference under its '
        'credits, its key and tempo above its phrase structure, and its '
        'Meter and Counted in inside it', (tester) async {
      final repos = await withEcdDance();
      await _pumpEditor(tester, repos, danceId: 'd1');

      Finder byKey(String key) => find.byKey(ValueKey(key));
      final phraseTile = byKey('phrase-structure-tile');
      bool inPhraseTile(String key) => find
          .descendant(of: phraseTile, matching: byKey(key))
          .evaluate()
          .isNotEmpty;

      final barnes = tester.getRect(byKey('barnes-reference-field'));
      final authors = tester.getRect(byKey('authors-credit-line'));
      final interpreters = tester.getRect(byKey('interpreters-credit-line'));
      // Directly under both credit lines, as wide as the two together.
      expect(barnes.top, greaterThanOrEqualTo(authors.bottom));
      expect(barnes.top, greaterThanOrEqualTo(interpreters.bottom));
      expect(barnes.left, authors.left);
      expect(barnes.right, interpreters.right);
      expect(
        barnes.bottom,
        lessThanOrEqualTo(tester.getRect(byKey('form-field')).top),
      );

      final tile = tester.getRect(phraseTile);
      for (final key in ['musical-key-field', 'tempo-field']) {
        expect(inPhraseTile(key), isFalse, reason: key);
        expect(
          tester.getRect(byKey(key)).bottom,
          lessThanOrEqualTo(tile.top),
          reason: key,
        );
        expect(
          tester.getRect(byKey(key)).top,
          greaterThanOrEqualTo(tester.getRect(byKey('improper-field')).bottom),
          reason: key,
        );
      }
      for (final key in [
        'phrase-rows',
        'named-phrases-start',
        'meter-field',
        'beats-per-bar-field',
        'phrase-field',
      ]) {
        expect(inPhraseTile(key), isTrue, reason: key);
      }
      // None of them is left in More details.
      await _expandMoreDetails(tester);
      final moreDetails = byKey('more-details-tile');
      for (final key in [
        'barnes-reference-field',
        'musical-key-field',
        'tempo-field',
        'meter-field',
        'beats-per-bar-field',
      ]) {
        expect(
          find.descendant(of: moreDetails, matching: byKey(key)),
          findsNothing,
          reason: key,
        );
      }
    });

    testWidgets("a square's own fields sit up front for a square, and the "
        "text of an `other` saves (ADR-007 §8.1)", (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'd1', title: 'Circle Three Quarters').copyWith(
          form: DanceForm.square,
          repeatOrder: SquareRepeatOrder.other,
          newPartner: SquareNewPartner.rightHandRole2,
        ),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');

      // Up front: found without opening More details.
      for (final key in ['square-kind', 'repeat-order', 'new-partner']) {
        expect(find.byKey(ValueKey('$key-field')), findsOneWidget);
      }
      expect(find.text('Right-hand robin'), findsOneWidget);
      // The text field shows only for `other`.
      expect(
        find.byKey(const ValueKey('new-partner-text-field')),
        findsNothing,
      );
      final text = find.byKey(const ValueKey('repeat-order-text-field'));
      await tester.enterText(text, ' Heads once, sides once ');
      await tester.tap(find.byKey(const ValueKey('singing-field')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = (await repos.dances.getById('d1'))!;
      expect(saved.repeatOrderText, 'Heads once, sides once');
      expect(saved.newPartner, SquareNewPartner.rightHandRole2);
      expect(saved.singing, isTrue);
    });

    testWidgets('free form drops the phrase checks and the phrase field, '
        'shows the bare total, and saves (ADR-007 §8.1)', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Phrased',
          // A custom line, which every form shares, so the only warning is
          // the phrase one.
          figures: [customFigure('Allemande left your corner', beats: 20)],
        ).copyWith(form: DanceForm.square),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');

      // A main part starts phrased: 20 beats miss the phrase total.
      final toggle = find.byKey(const ValueKey('free-form-field'));
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      expect(find.byKey(const ValueKey('warnings-card')), findsOneWidget);
      expect(find.byKey(const ValueKey('phrase-field')), findsOneWidget);
      expect(find.text('Total: 20 / 64 beats'), findsOneWidget);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('warnings-card')), findsNothing);
      expect(find.byKey(const ValueKey('phrase-field')), findsNothing);
      expect(find.text('Total: 20 beats'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      final saved = (await repos.dances.getById('d1'))!;
      expect(saved.freeForm, isTrue);
      expect(saved.isFreeForm, isTrue);
      expect(saved.phraseStructure, PhraseStructure.standard);
    });

    testWidgets('a phrase text left unreadable before turning free form on '
        'neither blocks Save nor leaves its warnings', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Phrased',
          figures: [customFigure('Allemande left your corner', beats: 20)],
        ).copyWith(form: DanceForm.square, phraseStructure: '6*8*2'),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');
      expect(find.byKey(const ValueKey('warnings-card')), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('phrase-field')), '4*');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('free-form-field')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('warnings-card')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      final saved = (await repos.dances.getById('d1'))!;
      expect(saved.freeForm, isTrue);
      // The last structure that parsed is kept for when it goes off again.
      expect(saved.phraseStructure, PhraseStructure.parse('6*8*2'));
    });

    testWidgets('patter starts free form, and turning it off is what is '
        'saved', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Patter',
        ).copyWith(form: DanceForm.square, squareKind: SquareKind.patter),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');

      final toggle = find.byKey(const ValueKey('free-form-field'));
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      expect(find.byKey(const ValueKey('phrase-field')), findsNothing);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('phrase-field')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      expect((await repos.dances.getById('d1'))!.freeForm, isFalse);
    });

    testWidgets('setting the switch back to what the kind gives saves it as '
        'following the kind', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Patter',
        ).copyWith(form: DanceForm.square, squareKind: SquareKind.patter),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');
      final toggle = find.byKey(const ValueKey('free-form-field'));
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      final saved = (await repos.dances.getById('d1'))!;
      expect(saved.freeForm, isNull);
      expect(saved.isFreeForm, isTrue);
    });

    // Pre-release audit finding B-01: a stored choice could not be set back
    // to what the kind gives, because Save kept it.
    testWidgets('a stored free form turned back off for a main part is saved '
        'as following the kind', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Main, stored free',
        ).copyWith(form: DanceForm.square, freeForm: true),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');
      final toggle = find.byKey(const ValueKey('free-form-field'));
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      final saved = (await repos.dances.getById('d1'))!;
      expect(saved.freeForm, isNull);
      expect(saved.isFreeForm, isFalse);
    });

    testWidgets('stored phrased patter turned back to free form is saved as '
        'following the kind', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'd1', title: 'Patter, stored phrased').copyWith(
          form: DanceForm.square,
          squareKind: SquareKind.patter,
          freeForm: false,
        ),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');
      final toggle = find.byKey(const ValueKey('free-form-field'));
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      final saved = (await repos.dances.getById('d1'))!;
      expect(saved.freeForm, isNull);
      expect(saved.isFreeForm, isTrue);
    });

    testWidgets("a square's sequence states one count for its steps, and "
        'saves them untimed (ADR-007 Q10)', (tester) async {
      final repos = openTestRepositories();
      // "Forward again and swing the opposite (8)": two calls, one count.
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Forward Again',
          figures: [
            Figure.sequence(
              figures: [
                Figure(move: 'sq_forward_and_back'),
                Figure(move: 'sq_swing'),
              ],
              beats: 8,
            ),
          ],
        ).copyWith(form: DanceForm.square, freeForm: true),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');
      await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
      await tester.pumpAndSettle();

      final span = find.byKey(const ValueKey('figure-0-sequence-span'));
      expect(tester.widget<TextField>(span).controller!.text, '8');
      expect(find.text('Beats for all'), findsOneWidget);
      expect(find.byKey(const ValueKey('warnings-card')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      final saved = figuresOf((await repos.dances.getById('d1'))!).single;
      expect(saved.beats, 8);
      expect(saved.subFigures.any(stepStatesTiming), isFalse);
    });

    testWidgets("a contra dance's sequence offers no span and shows its "
        "steps' total", (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Contra',
          figures: [
            Figure.sequence(
              figures: [
                Figure(move: 'balance', params: const {'beats': 4}),
                Figure(move: 'swing', params: const {'beats': 12}),
              ],
              beats: 16,
            ),
          ],
        ),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');
      await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('figure-0-sequence-span')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('figure-0-sequence-beats')),
        findsOneWidget,
      );
    });

    testWidgets("another form shows none of a square's own fields, and "
        'keeps the ones it has on save', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'd1', title: 'Contra').copyWith(
          squareKind: SquareKind.breakPart,
          repeatOrder: SquareRepeatOrder.other,
          repeatOrderText: 'Heads once',
          newPartner: SquareNewPartner.corner,
          singing: true,
        ),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');
      await _expandMoreDetails(tester);
      for (final key in [
        'square-kind',
        'free-form',
        'repeat-order',
        'repeat-order-text',
        'new-partner',
        'singing',
      ]) {
        expect(
          find.byKey(ValueKey('$key-field'), skipOffstage: false),
          findsNothing,
          reason: key,
        );
      }

      await tester.enterText(find.byKey(const ValueKey('title-field')), 'C2');
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      final saved = (await repos.dances.getById('d1'))!;
      expect(saved.title, 'C2');
      expect(saved.squareKind, SquareKind.breakPart);
      expect(saved.repeatOrder, SquareRepeatOrder.other);
      expect(saved.repeatOrderText, 'Heads once');
      expect(saved.newPartner, SquareNewPartner.corner);
      expect(saved.singing, isTrue);
    });

    testWidgets('only a main part offers the singing call box', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Break',
        ).copyWith(form: DanceForm.square, squareKind: SquareKind.breakPart),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');

      expect(find.byKey(const ValueKey('square-kind-field')), findsOneWidget);
      expect(find.byKey(const ValueKey('singing-field')), findsNothing);
    });

    testWidgets('other titles and the Barnes reference load, and save '
        'one title per line with blanks and repeats dropped', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'd1', title: 'Money Musk').copyWith(
          form: DanceForm.ecd,
          alternateTitles: ['Monymusk'],
          barnesReference: 'NiB',
        ),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');
      await _expandMoreDetails(tester);

      final titles = find.byKey(const ValueKey('alternate-titles-field'));
      final barnes = find.byKey(const ValueKey('barnes-reference-field'));
      expect(tester.widget<TextFormField>(titles).controller?.text, 'Monymusk');
      expect(tester.widget<TextFormField>(barnes).controller?.text, 'NiB');

      await tester.enterText(
        titles,
        'Monymusk\n\n  Sir Archibald Grant  \nMonymusk',
      );
      await tester.enterText(barnes, ' BIII p. 92 ');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = await repos.dances.getById('d1');
      expect(saved!.alternateTitles, ['Monymusk', 'Sir Archibald Grant']);
      expect(saved.barnesReference, 'BIII p. 92');
    });

    // The maintainer's ruling, 2026-11-28: the Barnes reference is a plain
    // text field, so a tune's name in it is not struck as a discouraged term.
    testWidgets('the Barnes reference is a plain field: a discouraged word '
        'in a tune name is neither struck nor hinted', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'd1', title: 'Money Musk').copyWith(form: DanceForm.ecd),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');
      await _expandMoreDetails(tester);

      final barnes = find.byKey(const ValueKey('barnes-reference-field'));
      await tester.enterText(barnes, 'Ladies of London, BIII p. 92');
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('barnes-reference-lingo-hint')),
        findsNothing,
      );
      final controller = tester.widget<TextFormField>(barnes).controller!;
      expect(controller, isNot(isA<LingoTextEditingController>()));
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      expect(
        (await repos.dances.getById('d1'))!.barnesReference,
        'Ladies of London, BIII p. 92',
      );
    });

    testWidgets('other titles stop at the bounds a saved dance keeps, so '
        'nothing typed is cut on save', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Money Musk'));
      await _pumpEditor(tester, repos, danceId: 'd1');
      await _expandMoreDetails(tester);

      final titles = find.byKey(const ValueKey('alternate-titles-field'));
      await tester.enterText(
        titles,
        [
          'x' * (kMaxAlternateTitleLength + 10),
          for (var i = 0; i < kMaxAlternateTitles + 3; i++) 'Title $i',
        ].join('\n'),
      );
      await tester.pumpAndSettle();
      final shown = tester
          .widget<TextFormField>(titles)
          .controller!
          .text
          .split('\n');
      expect(shown, hasLength(kMaxAlternateTitles));
      expect(shown.first, 'x' * kMaxAlternateTitleLength);

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      final saved = await repos.dances.getById('d1');
      expect(saved!.alternateTitles, shown);
    });

    testWidgets('only an English dance has a Barnes reference field', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Money Musk'));
      await _pumpEditor(tester, repos, danceId: 'd1');
      await _expandMoreDetails(tester);

      expect(
        find.byKey(const ValueKey('alternate-titles-field')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('barnes-reference-field')),
        findsNothing,
      );
    });

    testWidgets('the Barnes reference stops at its bound in code units, so '
        'characters outside the Basic Multilingual Plane are not cut on '
        'save', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'd1', title: 'Money Musk').copyWith(form: DanceForm.ecd),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');
      await _expandMoreDetails(tester);

      final barnes = find.byKey(const ValueKey('barnes-reference-field'));
      // 60 fiddles: 60 characters, 120 code units.
      await tester.enterText(barnes, '\u{1F3BB}' * 60);
      await tester.pumpAndSettle();
      final shown = tester.widget<TextFormField>(barnes).controller!.text;
      expect(shown, '\u{1F3BB}' * (kMaxBarnesReferenceLength ~/ 2));

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      final saved = await repos.dances.getById('d1');
      expect(saved!.barnesReference, shown);
    });

    testWidgets('an interpreter is picked from the people list', (
      tester,
    ) async {
      final repos = await withEcdDance();
      await _pumpEditor(tester, repos, danceId: 'd1');

      await _pick(tester, 'interpreter', 'John', 'playford');
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = await repos.dances.getById('d1');
      expect(saved!.interpreterIds, ['pat', 'playford']);
      expect(saved.authorIds, ['playford']);
    });

    testWidgets('an English dance takes each credit as a year, beside its '
        'names where there is room', (tester) async {
      final repos = await withEcdDance();
      await _pumpEditor(tester, repos, danceId: 'd1');

      for (final (line, names, year) in [
        ('authors-credit-line', 'author-field', 'composed-on-year'),
        (
          'interpreters-credit-line',
          'interpreter-field',
          'interpreted-on-year',
        ),
      ]) {
        final inLine = find.descendant(
          of: find.byKey(ValueKey(line)),
          matching: find.byKey(ValueKey(year)),
        );
        expect(inLine, findsOneWidget);
        // Same line: the year box starts beside the names, not under them.
        final namesBox = tester.getRect(find.byKey(ValueKey(names)));
        final yearBox = tester.getRect(inLine);
        expect(yearBox.left, greaterThan(namesBox.right), reason: line);
        expect(yearBox.top, lessThan(namesBox.bottom), reason: line);
      }
      // A year, with no month or day to pick.
      expect(find.byKey(const ValueKey('composed-on-month')), findsNothing);
      expect(find.byKey(const ValueKey('interpreted-on-day')), findsNothing);
      expect(
        find.text('When the dance was composed (year, or add month/day)'),
        findsNothing,
      );
    });

    testWidgets('on a narrow screen an English credit year goes under its '
        'names', (tester) async {
      final repos = await withEcdDance();
      await _pumpEditor(
        tester,
        repos,
        danceId: 'd1',
        surfaceSize: const Size(300, 3200),
      );

      final namesBox = tester.getRect(
        find.byKey(const ValueKey('author-field')),
      );
      final yearBox = tester.getRect(
        find.byKey(const ValueKey('composed-on-year')),
      );
      expect(yearBox.top, greaterThanOrEqualTo(namesBox.bottom));
    });

    testWidgets('with large text an English credit year goes under its '
        'names, even where the system scales large sizes less', (tester) async {
      final repos = await withEcdDance();
      await _pumpEditor(
        tester,
        repos,
        danceId: 'd1',
        // A phone at 200% text with a nonlinear scaler, as Android 14 has:
        // body text doubles, a large size barely grows.
        surfaceSize: const Size(411, 3200),
        textScaler: const _NonlinearTextScaler(),
      );

      final namesBox = tester.getRect(
        find.byKey(const ValueKey('author-field')),
      );
      final yearBox = tester.getRect(
        find.byKey(const ValueKey('composed-on-year')),
      );
      expect(yearBox.top, greaterThanOrEqualTo(namesBox.bottom));
    });

    testWidgets('resizing the window closes an open list, and the credit '
        'line flips with its names intact', (tester) async {
      final repos = await withEcdDance();
      await _pumpEditor(tester, repos, danceId: 'd1');

      await _openPicker(tester, 'interpreter');
      // The window itself resizes (MediaQuery), not only the test surface.
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(300, 3200);
      addTearDown(tester.view.reset);
      await tester.binding.setSurfaceSize(const Size(300, 3200));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('interpreter-input')), findsNothing);
      final names = tester.getRect(
        find.byKey(const ValueKey('interpreter-field')),
      );
      final year = tester.getRect(
        find.byKey(const ValueKey('interpreted-on-year')),
      );
      expect(year.top, greaterThanOrEqualTo(names.bottom));
      expect(_pickedNames(tester, 'interpreter'), ['Pat Shaw']);
    });

    testWidgets('an English credit keeps a stored month and day until its '
        'year is edited, which stores the year alone', (tester) async {
      final repos = await withEcdDance();
      final stored = (await repos.dances.getById('d1'))!;
      await repos.dances.update(
        stored.copyWith(
          composedOn: PartialDate(1695, 3, 14),
          interpretedOn: PartialDate(1975, 6),
        ),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');

      final interpreted = find.byKey(const ValueKey('interpreted-on-year'));
      expect(tester.widget<TextField>(interpreted).controller?.text, '1975');
      await tester.enterText(interpreted, '1976');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = (await repos.dances.getById('d1'))!;
      expect(saved.interpretedOn, PartialDate(1976));
      // Not edited, so not rewritten.
      expect(saved.composedOn, PartialDate(1695, 3, 14));
    });

    testWidgets('a contra dance keeps its credits in More details, its '
        'Meter with its phrase structure, and no key, tempo, Barnes '
        'reference or improper chip', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Original',
        ).copyWith(meter: '2/4', musicalKey: 'G major'),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');

      final meter = find.byKey(const ValueKey('meter-field'));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('phrase-structure-tile')),
          matching: meter,
        ),
        findsOneWidget,
      );
      expect(tester.widget<TextFormField>(meter).controller?.text, '2/4');
      expect(find.byKey(const ValueKey('interpreter-field')), findsNothing);

      await _expandMoreDetails(tester);
      for (final key in [
        'improper',
        'musical-key',
        'tempo',
        'barnes-reference',
        'beats-per-bar',
      ]) {
        expect(
          find.byKey(ValueKey('$key-field'), skipOffstage: false),
          findsNothing,
          reason: key,
        );
      }
      expect(find.byKey(const ValueKey('interpreter-field')), findsOneWidget);
      expect(find.byKey(const ValueKey('interpreted-on-year')), findsOneWidget);

      // The key it has is kept, not cleared: only the field is gone.
      await tester.enterText(meter, '6/8');
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      final saved = (await repos.dances.getById('d1'))!;
      expect(saved.meter, '6/8');
      expect(saved.musicalKey, 'G major');
    });

    testWidgets('a date half entered keeps its text when a change of form '
        'moves the field', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Original'));
      await _pumpEditor(tester, repos, danceId: 'd1');
      await _expandMoreDetails(tester);

      final year = find.byKey(const ValueKey('composed-on-year'));
      // Not yet a valid year, so the field holds it as text only.
      await tester.enterText(year, '0');
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const ValueKey('form-field')));
      await tester.tap(find.byKey(const ValueKey('form-field')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English (ECD)').last);
      await tester.pumpAndSettle();

      expect(tester.widget<TextField>(year).controller?.text, '0');
    });

    testWidgets('switching an English dance to contra saves it proper, and '
        'switching back restores the chip', (tester) async {
      final repos = await withEcdDance();
      await _pumpEditor(tester, repos, danceId: 'd1');

      final form = find.byKey(const ValueKey('form-field'));
      Future<void> pickForm(String label) async {
        await tester.tap(form);
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }

      final improper = find.byKey(const ValueKey('improper-field'));
      await pickForm('Contra');
      expect(improper, findsNothing);
      await pickForm('English (ECD)');
      expect(tester.widget<FilterChip>(improper).selected, isTrue);
      await pickForm('Contra');

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      final saved = await repos.dances.getById('d1');
      expect(saved!.form, DanceForm.contra);
      expect(saved.formation.improper, isFalse);
      // Meter, key and credits are kept whatever the form.
      expect(saved.meter, '3/2');
      expect(saved.interpreterIds, ['pat']);
    });

    testWidgets('switching an English dance to contra hides its Barnes '
        'reference and saves it cleared; switching back first keeps it', (
      tester,
    ) async {
      Future<Dance?> saveAfter(List<String> forms) async {
        final repos = openTestRepositories();
        await repos.dances.create(
          _dance(
            id: 'd1',
            title: 'Money Musk',
          ).copyWith(form: DanceForm.ecd, barnesReference: 'BIII p. 92'),
        );
        await _pumpEditor(tester, repos, danceId: 'd1');
        final barnes = find.byKey(const ValueKey('barnes-reference-field'));
        expect(barnes, findsOneWidget);
        for (final label in forms) {
          await tester.tap(find.byKey(const ValueKey('form-field')));
          await tester.pumpAndSettle();
          await tester.tap(find.text(label).last);
          await tester.pumpAndSettle();
        }
        if (forms.last == 'Contra') {
          await _expandMoreDetails(tester);
          expect(barnes, findsNothing);
        }
        await tester.tap(find.byKey(const ValueKey('save-dance')));
        await tester.pumpAndSettle();
        return repos.dances.getById('d1');
      }

      final cleared = await saveAfter(['Contra']);
      expect(cleared!.form, DanceForm.contra);
      expect(cleared.barnesReference, '');

      final kept = await saveAfter(['Contra', 'English (ECD)']);
      expect(kept!.form, DanceForm.ecd);
      expect(kept.barnesReference, 'BIII p. 92');
    });
  });

  group('sectioned layout —', () {
    testWidgets('editor groups the body under shared SectionHeaders', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Original'));
      await _pumpEditor(tester, repos, danceId: 'd1');

      // The body is grouped into distinct, labelled sections rendered by the
      // shared SectionHeader (the same widget Settings uses).
      expect(find.widgetWithText(SectionHeader, 'Details'), findsOneWidget);
      expect(find.widgetWithText(SectionHeader, 'Figures'), findsOneWidget);
      expect(find.widgetWithText(SectionHeader, 'Notes'), findsOneWidget);

      // Sectioning preserved the pre-existing fields (Tier-1 metadata, the
      // figures editor, and the collapsible "More details" drawer).
      expect(find.byKey(const ValueKey('title-field')), findsOneWidget);
      expect(find.text('Authors'), findsOneWidget);
      expect(find.text('Formation'), findsOneWidget);
      expect(find.byType(FigureListEditor), findsOneWidget);
      expect(find.text('More details'), findsOneWidget);
    });
  });

  group('DD.1 new-dance metadata defaults', () {
    testWidgets('new dance seeds form/formation/progression/phrase from '
        'saved defaults', (tester) async {
      final repos = openTestRepositories();
      await repos.settings.set(kDefaultDanceFormKey, DanceForm.square.name);
      await repos.settings.set(
        kDefaultDanceFormationShapeKey,
        // A shape squares offer (ADR-007 §8.1) other than their default.
        FormationShape.circle.name,
      );
      await repos.settings.set(
        kDefaultDanceProgressionKey,
        Progression.triple.name,
      );
      await repos.settings.set(kDefaultDancePhraseStructureKey, '6*8*2');

      await _pumpEditor(tester, repos);

      // The seeded phrase shows in the phrase field before any edit.
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('phrase-field')))
            .controller
            ?.text,
        '6*8*2',
      );
      // The seeded formation shows in the formation dropdown.
      expect(_dropdownValue<FormationShape>(tester), FormationShape.circle);
      // ...and the seeded type shows in the type dropdown (issue #1418).
      expect(_dropdownValue<DanceForm>(tester), DanceForm.square);

      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Seeded Dance',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = (await repos.dances.listAll()).single;
      expect(saved.form, DanceForm.square);
      expect(saved.formation.shape, FormationShape.circle);
      expect(saved.progression, Progression.triple);
      expect(saved.phraseStructure.raw, '6*8*2');
    });

    testWidgets('new dance with no saved defaults keeps hardcoded defaults', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpEditor(tester, repos);

      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('phrase-field')))
            .controller
            ?.text,
        '',
      );

      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Plain Dance',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = (await repos.dances.listAll()).single;
      expect(saved.form, DanceForm.contra);
      expect(saved.formation.shape, FormationShape.dupleImproper);
      expect(saved.progression, Progression.single);
      expect(saved.phraseStructure, PhraseStructure.standard);
    });

    testWidgets('existing dance ignores the defaults (its stored values win)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // Saved defaults differ from the existing dance's stored metadata.
      await repos.settings.set(kDefaultDanceFormKey, DanceForm.square.name);
      await repos.settings.set(
        kDefaultDanceFormationShapeKey,
        FormationShape.grid.name,
      );
      await repos.settings.set(
        kDefaultDanceProgressionKey,
        Progression.quadruple.name,
      );
      await repos.settings.set(kDefaultDancePhraseStructureKey, '6*8*2');

      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Existing',
          form: DanceForm.ecd,
          formation: const Formation(FormationShape.circleMixer),
          progression: Progression.none,
          phraseStructure: '8*8*1',
          createdAt: _now,
          updatedAt: _now,
        ),
      );

      await _pumpEditor(tester, repos, danceId: 'd1');

      // The existing dance's phrase and formation are shown, not the defaults.
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('phrase-field')))
            .controller
            ?.text,
        '8*8*1',
      );
      expect(
        _dropdownValue<FormationShape>(tester),
        FormationShape.circleMixer,
      );

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = await repos.dances.getById('d1');
      expect(saved!.form, DanceForm.ecd);
      expect(saved.formation.shape, FormationShape.circleMixer);
      expect(saved.progression, Progression.none);
      expect(saved.phraseStructure.raw, '8*8*1');
    });

    testWidgets('"last used" starts a new dance as the last new dance\'s type, '
        'and only a new dance sets it', (tester) async {
      final repos = openTestRepositories();
      await repos.settings.set(kDefaultDanceFormKey, kDefaultDanceFormLastUsed);
      await repos.settings.set(kLastUsedDanceFormKey, DanceForm.ecd.name);
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Existing',
          form: DanceForm.square,
          createdAt: _now,
          updatedAt: _now,
        ),
      );

      // Saving an existing dance leaves the last used type alone.
      await _pumpEditor(tester, repos, danceId: 'd1');
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      expect(await repos.settings.get(kLastUsedDanceFormKey), 'ecd');

      await _pumpEditor(tester, repos);
      expect(_dropdownValue<DanceForm>(tester), DanceForm.ecd);
    });

    testWidgets('saving a new dance records its type as last used', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(kDefaultDanceFormKey, DanceForm.square.name);
      await repos.settings.set(kLastUsedDanceFormKey, DanceForm.ecd.name);
      await _pumpEditor(tester, repos);
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Next Dance',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = (await repos.dances.listAll()).singleWhere(
        (d) => d.title == 'Next Dance',
      );
      expect(saved.form, DanceForm.square);
      expect(await repos.settings.get(kLastUsedDanceFormKey), 'square');
    });

    testWidgets('a restored draft overrides the seeded defaults', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(kDefaultDanceFormKey, DanceForm.square.name);
      await repos.settings.set(
        kDefaultDanceFormationShapeKey,
        FormationShape.longways.name,
      );
      await repos.settings.set(
        kDefaultDanceProgressionKey,
        Progression.triple.name,
      );
      await repos.settings.set(kDefaultDancePhraseStructureKey, '6*8*2');
      await saveStandStillStartingFigures(repos);

      // A previously-autosaved draft for a NEW dance, with its own metadata.
      const draft = EditorSnapshot(
        title: 'Drafted Dance',
        hook: '',
        notes: '',
        phrase: '2*8*4',
        formationDetail: '',
        form: DanceForm.ecd,
        formationShape: FormationShape.becketCw,
        progression: Progression.double,
        status: DanceStatus.active,
        authorIds: [],
        tagIds: [],
        tunes: [],
        links: [],
        sourceCitations: [],
        customValues: {},
        figureDrafts: [],
      );
      await repos.settings.set('editor_draft:new', encodeDraft(draft));

      await _pumpEditor(tester, repos);

      // Restore dialog appears; choose to restore the draft.
      await tester.tap(find.byKey(const ValueKey('draft-restore')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = (await repos.dances.listAll()).single;
      // The restored draft's metadata wins over the seeded defaults.
      expect(saved.title, 'Drafted Dance');
      expect(saved.form, DanceForm.ecd);
      expect(saved.formation.shape, FormationShape.becketCw);
      expect(saved.progression, Progression.double);
      expect(saved.phraseStructure.raw, '2*8*4');
      // The restored draft's (empty) figure list overrides the saved starting
      // figures rather than being appended to them.
      expect(figuresOf(saved), isEmpty);
    });

    testWidgets(
      'deduplicates staged and live tags that resolve to one natural key',
      (tester) async {
        final repos = openTestRepositories();
        // ignore: unused_result
        await repos.tags.upsert(Tag(id: 't-live', name: 'Easy'));
        await repos.dances.create(
          _dance(id: 'd-reference', title: 'Reference', tagIds: ['t-live']),
        );
        const stagedId = 'provisional-easy';
        final draft = EditorSnapshot(
          title: 'Drafted Dance',
          hook: '',
          notes: '',
          phrase: '',
          formationDetail: '',
          form: DanceForm.contra,
          formationShape: FormationShape.dupleImproper,
          progression: Progression.single,
          status: DanceStatus.active,
          authorIds: [],
          tagIds: [stagedId],
          tunes: [],
          links: [],
          sourceCitations: [],
          customValues: {},
          figureDrafts: [],
          stagedTags: [Tag(id: stagedId, name: 'easy')],
        );
        await repos.settings.set('editor_draft:new', encodeDraft(draft));

        await _pumpEditor(tester, repos);
        await tester.tap(find.byKey(const ValueKey('draft-restore')));
        await tester.pumpAndSettle();
        await _expandMoreDetails(tester);
        await _pick(tester, 'tag', 'easy', 't-live');
        await tester.tap(find.byKey(const ValueKey('save-dance')));
        await tester.pumpAndSettle();

        final saved = (await repos.dances.listAll()).singleWhere(
          (dance) => dance.title == 'Drafted Dance',
        );
        expect(saved.tagIds, ['t-live']);
      },
    );

    testWidgets('new dance seeds figures from a saved template', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultDanceFiguresTemplateKey,
        encodeFigures([
          Figure(
            move: 'balance',
            params: const {'who': 'neighbors', 'beats': 4},
          ),
          Figure(
            move: 'swing',
            params: const {'who': 'neighbors', 'beats': 12},
          ),
        ]),
      );
      await _pumpEditor(tester, repos);

      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Templated Dance',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = (await repos.dances.listAll()).single;
      expect(figuresOf(saved), hasLength(2));
      expect(figuresOf(saved)[0].move, 'balance');
      expect(figuresOf(saved)[0].params['beats'], 4);
      expect(figuresOf(saved)[1].move, 'swing');
      expect(figuresOf(saved)[1].params['beats'], 12);
    });

    testWidgets(
      'new dance with an empty saved template opens with no figures',
      (tester) async {
        final repos = openTestRepositories();
        await repos.settings.set(
          kDefaultDanceFiguresTemplateKey,
          encodeFigures(const []),
        );
        await _pumpEditor(tester, repos);

        await tester.enterText(
          find.byKey(const ValueKey('title-field')),
          'Blank Dance',
        );
        await tester.tap(find.byKey(const ValueKey('save-dance')));
        await tester.pumpAndSettle();

        final saved = (await repos.dances.listAll()).single;
        expect(figuresOf(saved), isEmpty);
      },
    );

    testWidgets('existing dance is unaffected by the figures template', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultDanceFiguresTemplateKey,
        encodeFigures([
          Figure(
            move: 'balance',
            params: const {'who': 'neighbors', 'beats': 4},
          ),
        ]),
      );
      await repos.dances.create(
        _dance(
          id: 'd1',
          figures: [
            Figure(
              move: 'swing',
              params: const {'who': 'partners', 'beats': 8},
            ),
          ],
        ),
      );
      await _pumpEditor(tester, repos, danceId: 'd1');

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = await repos.dances.getById('d1');
      expect(figuresOf(saved!), hasLength(1));
      expect(figuresOf(saved).single.move, 'swing');
    });
  });

  testWidgets('a failed Save brings back the invalid custom number even '
      'when the list has let go of it', (tester) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.customFieldDefs.upsert(
      CustomFieldDef(
        id: 'f-num',
        key: 'number',
        label: 'Number',
        type: CustomFieldType.number,
      ),
    );
    await repos.dances.create(
      _dance(
        id: 'long',
        figures: [
          for (var i = 0; i < 40; i++)
            Figure(move: 'balance', params: const {'beats': 4}),
        ],
      ),
    );
    await _pumpEditor(
      tester,
      repos,
      danceId: 'long',
      surfaceSize: const Size(600, 500),
    );
    await tester.scrollUntilVisible(
      find.text('More details'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await _expandMoreDetails(tester);
    await tester.enterText(find.byKey(const ValueKey('custom-f-num')), '1e400');
    final list = find.byType(ListView).first;
    await tester.drag(list, const Offset(0, -20000));
    await tester.pumpAndSettle();
    final banner = find.byKey(
      const ValueKey('custom-field-validation-error'),
      skipOffstage: false,
    );
    expect(banner, findsNothing, reason: 'the list has let go of the message');

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    // The field itself is brought back and focused, its own message beside
    // it; the banner at the top names it (#3120 F15).
    final field = find.byKey(const ValueKey('custom-f-num'));
    final viewport = tester.getRect(list);
    final rect = tester.getRect(field);
    expect(rect.top, greaterThanOrEqualTo(viewport.top));
    expect(rect.bottom, lessThanOrEqualTo(viewport.bottom));
    expect(_editableIn(tester, field).focusNode.hasFocus, isTrue);
    expect(
      find.descendant(of: field, matching: find.text('Enter a number')),
      findsOneWidget,
    );
  });

  // A failed Save puts each message on its own field. Nothing scrolled to the
  // first, so on a short window it could sit above the fold.
  group('a failed Save shows the first invalid field', () {
    void expectInView(WidgetTester tester, Finder field) {
      final viewport = tester.getRect(find.byType(ListView).first);
      final rect = tester.getRect(field);
      expect(rect.top, greaterThanOrEqualTo(viewport.top));
      expect(rect.bottom, lessThanOrEqualTo(viewport.bottom));
    }

    testWidgets(
      'a missing title scrolls back to the title, above a later one',
      (tester) async {
        final repos = openTestRepositories();
        await _pumpEditor(tester, repos, surfaceSize: const Size(600, 500));
        // A later field is invalid too: the first one on the page is shown.
        await tester.enterText(
          find.byKey(const ValueKey('phrase-field')),
          'abc',
        );
        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await tester.pumpAndSettle();
        final title = find.byKey(const ValueKey('title-field'));
        final viewport = tester.getRect(find.byType(ListView).first);
        expect(
          tester.getRect(title).top,
          lessThan(viewport.top),
          reason: 'the title starts above the fold',
        );

        await tester.tap(find.byKey(const ValueKey('save-dance')));
        await tester.pumpAndSettle();

        expect(find.text('Title is required'), findsOneWidget);
        expectInView(tester, title);
      },
    );
  });

  // October behaviour audit, AUTH-1, maintainer decision AUTH-1-move-blur =
  // (a): a move name typed into a row's Move box without Enter is applied
  // when the box is left, and anything else is put back. Tapping Save does
  // not always take focus from the box, so Save and Back settle it too.
  group('text left in a Move box (AUTH-1)', () {
    Future<CompendiumRepositories> seeded() async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          figures: [
            Figure(move: 'balance', params: const {'beats': 4}),
            Figure(
              move: 'swing',
              params: const {'who': 'partners', 'beats': 8},
            ),
          ],
        ),
      );
      return repos;
    }

    Future<void> typeInMoveBox(WidgetTester tester, String text) async {
      await _openFigure(tester, 0);
      await tester.tap(find.byKey(const ValueKey('figure-0-move-input')));
      await tester.enterText(
        find.byKey(const ValueKey('figure-0-move-input')),
        text,
      );
      await tester.pumpAndSettle();
    }

    Future<List<Figure>> saveAndRead(
      WidgetTester tester,
      CompendiumRepositories repos,
    ) async {
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      return figuresOf((await repos.dances.getById('d1'))!);
    }

    testWidgets('Save applies a move named exactly', (tester) async {
      final repos = await seeded();
      await _pumpEditor(tester, repos, danceId: 'd1');
      await typeInMoveBox(tester, 'star');

      final saved = await saveAndRead(tester, repos);
      expect([for (final f in saved) f.move], ['star', 'swing']);
    });

    testWidgets('Save puts back text that only part of a name matches', (
      tester,
    ) async {
      final repos = await seeded();
      await _pumpEditor(tester, repos, danceId: 'd1');
      await typeInMoveBox(tester, 'sta');

      final saved = await saveAndRead(tester, repos);
      expect([for (final f in saved) f.move], ['balance', 'swing']);
    });

    testWidgets('Back with a move name in the box asks before discarding it', (
      tester,
    ) async {
      final repos = await seeded();
      await _pumpEditor(tester, repos, danceId: 'd1');
      await typeInMoveBox(tester, 'star');

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
    });

    testWidgets('Back with text that would be put back leaves without asking', (
      tester,
    ) async {
      final repos = await seeded();
      await _pumpEditor(tester, repos, danceId: 'd1');
      await typeInMoveBox(tester, 'sta');

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.byKey(const ValueKey('open-editor')), findsOneWidget);
    });

    testWidgets('closing the row applies a move named exactly', (tester) async {
      final repos = await seeded();
      await _pumpEditor(tester, repos, danceId: 'd1');
      await typeInMoveBox(tester, 'star');
      await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('figure-0-move-input')), findsNothing);

      final saved = await saveAndRead(tester, repos);
      expect([for (final f in saved) f.move], ['star', 'swing']);
    });

    testWidgets('opening another row applies a move named exactly', (
      tester,
    ) async {
      final repos = await seeded();
      await _pumpEditor(tester, repos, danceId: 'd1');
      await typeInMoveBox(tester, 'star');
      await tester.tap(find.byKey(const ValueKey('figure-1-summary')));
      await tester.pumpAndSettle();

      final saved = await saveAndRead(tester, repos);
      expect([for (final f in saved) f.move], ['star', 'swing']);
    });
  });

  // Decision D2 on #1177 (Isaac, orchestration session, 2026-10-16): with
  // free-text entry, which is always on now, Enter on unmatched text in an
  // existing row's Move box runs the free-text parser. Its other half, that a
  // new dance then starts empty, went with the switch: a new dance starts with
  // eight stand stills for everyone (the maintainer, 2 January 2027).
  group('free-text entry on existing rows and new dances (#1177)', () {
    Future<void> submitInMoveBox(
      WidgetTester tester,
      int index,
      String line,
    ) async {
      await _openFigure(tester, index);
      await tester.enterText(
        find.byKey(ValueKey('figure-$index-move-input')),
        line,
      );
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    Future<List<Figure>> saveAndRead(
      WidgetTester tester,
      CompendiumRepositories repos,
    ) async {
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      return figuresOf(
        await repos.dances.getById('d1') ??
            (await repos.dances.listAll()).single,
      );
    }

    Future<void> seedDance(CompendiumRepositories repos) => repos.dances.create(
      _dance(
        id: 'd1',
        figures: [
          Figure(move: 'stand_still', params: const {'beats': 8}),
          Figure(move: 'stand_still', params: const {'beats': 8}),
          Figure(move: 'swing', params: const {'who': 'partners', 'beats': 8}),
        ],
      ),
    );

    testWidgets(
      'a new dance with no saved template starts with eight stand stills',
      (tester) async {
        final repos = openTestRepositories();
        await _pumpEditor(tester, repos);

        await tester.enterText(
          find.byKey(const ValueKey('title-field')),
          'Typed Dance',
        );
        final saved = await saveAndRead(tester, repos);
        expect(saved, standStills(8));
      },
    );

    testWidgets('a saved starting template still seeds a new dance', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultDanceFiguresTemplateKey,
        encodeFigures([
          Figure(move: 'swing', params: const {'who': 'neighbors', 'beats': 8}),
        ]),
      );
      await _pumpEditor(tester, repos);

      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Templated',
      );
      final saved = await saveAndRead(tester, repos);
      expect(saved.single.move, 'swing');
    });

    testWidgets('Enter on a typed line in an existing row replaces the row '
        'with the parsed figure', (tester) async {
      final repos = openTestRepositories();
      await seedDance(repos);
      await _pumpEditor(tester, repos, danceId: 'd1');

      await submitInMoveBox(tester, 0, 'neighbors balance & swing');

      final saved = await saveAndRead(tester, repos);
      expect(saved.map((f) => f.move), ['swing', 'stand_still', 'swing']);
      expect(saved[0].params['who'], 'neighbors');
      expect(saved[0].params['prefix'], 'balance');
      expect(saved[0].customOrigin, CustomOrigin.userEntered);
    });

    testWidgets('a line that parses to several figures replaces the row with '
        'all of them, in place', (tester) async {
      final repos = openTestRepositories();
      await seedDance(repos);
      await _pumpEditor(tester, repos, danceId: 'd1');

      await submitInMoveBox(tester, 1, 'circle left 3/4; turn alone');

      final saved = await saveAndRead(tester, repos);
      expect(saved.map((f) => f.move), [
        'stand_still',
        'circle',
        'turn_alone',
        'swing',
      ]);
    });

    testWidgets('an unrecognized line becomes a flagged parser-gap custom', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await seedDance(repos);
      await _pumpEditor(tester, repos, danceId: 'd1');

      await submitInMoveBox(tester, 0, 'do a barrel roll into the sunset');

      final saved = await saveAndRead(tester, repos);
      expect(saved, hasLength(3));
      expect(saved[0].isCustom, isTrue);
      // A parser gap, not a stated choice: badged and reparse-eligible.
      expect(saved[0].customOrigin, CustomOrigin.importGap);
    });

    testWidgets('Add figure opens an empty row whose Move box offers moves, '
        'and the arrow keys and Enter choose one', (tester) async {
      final repos = openTestRepositories();
      await seedDance(repos);
      await _pumpEditor(tester, repos, danceId: 'd1');

      final box = await addEmptyFigure(tester);
      expect(box, findsOneWidget);
      expect(find.byKey(const ValueKey('figure-3-move-input')), findsOneWidget);
      await tester.enterText(box, 'sw');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('figure-3-move-option-swing')),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      final saved = await saveAndRead(tester, repos);
      expect(saved, hasLength(4));
      expect(saved.last.move, 'swing');
    });

    testWidgets('Enter on a whole line in a new row reads it into figures', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await seedDance(repos);
      await _pumpEditor(tester, repos, danceId: 'd1');

      await typeNewFigure(tester, 'neighbors balance & swing; long lines');

      final saved = await saveAndRead(tester, repos);
      expect(saved, hasLength(5));
      expect([for (final f in saved.skip(3)) f.move], ['swing', 'long_lines']);
      expect(saved[3].params['who'], 'neighbors');
      expect(saved[3].params['prefix'], 'balance');
    });

    /// Pumps the editor at the size the Move box reads to use its sheet.
    Future<void> pumpOnPhone(
      WidgetTester tester,
      CompendiumRepositories repos, {
      String? danceId,
    }) async {
      const size = Size(390, 844);
      tester.view.physicalSize = size * tester.view.devicePixelRatio;
      addTearDown(tester.view.resetPhysicalSize);
      await _pumpEditor(tester, repos, danceId: danceId, surfaceSize: size);
    }

    /// Chooses Add figure and returns the field of the sheet it opens.
    Future<Finder> addFigureOnPhone(WidgetTester tester) async {
      final add = find.byKey(const ValueKey('figure-add'));
      await tester.scrollUntilVisible(
        add,
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      // Clear of the Save button floating over the bottom of the form.
      await Scrollable.ensureVisible(tester.element(add), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('figure-add-figure')));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      return find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(EditableText),
      );
    }

    testWidgets(
      'on a phone, a new row opens the sheet to type in, and Enter on '
      'a whole line reads it and closes the sheet',
      (tester) async {
        final repos = openTestRepositories();
        await clearStartingFigures(repos);
        await pumpOnPhone(tester, repos);
        await tester.enterText(
          find.byKey(const ValueKey('title-field')),
          'Typed Dance',
        );

        for (final line in ['neighbors balance & swing; long lines', 'sw']) {
          final field = await addFigureOnPhone(tester);
          expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
          await tester.enterText(field, line);
          await tester.pumpAndSettle();
          if (line == 'sw') {
            await tester.tap(
              find.descendant(
                of: find.byType(BottomSheet),
                matching: find.text('swing'),
              ),
            );
          } else {
            await tester.testTextInput.receiveAction(TextInputAction.done);
          }
          await tester.pumpAndSettle();
          expect(find.byType(BottomSheet), findsNothing);
        }

        final saved = await saveAndRead(tester, repos);
        expect(
          [for (final f in saved) f.move],
          ['swing', 'long_lines', 'swing'],
        );
      },
    );

    testWidgets('in a narrow window, the down arrow and Enter choose a '
        'suggestion', (tester) async {
      final repos = openTestRepositories();
      await seedDance(repos);
      await pumpOnPhone(tester, repos, danceId: 'd1');
      await tester.enterText(await addFigureOnPhone(tester), 'sw');
      await tester.pumpAndSettle();
      for (final key in [
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.enter,
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }
      expect(find.byType(BottomSheet), findsNothing);
      expect((await saveAndRead(tester, repos)).last.move, 'swat_the_flea');
    });

    testWidgets('Esc closes the figure once a click chose a suggestion', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await seedDance(repos);
      await _pumpEditor(tester, repos, danceId: 'd1');
      await tester.enterText(await addEmptyFigure(tester), 'sw');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('figure-3-move-option-swing')),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(openMoveBox).focusNode!.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(openMoveBox, findsNothing);
    });

    testWidgets(
      'Esc closes the box\'s own menu, then the suggestions, then the '
      'figure',
      (tester) async {
        final repos = openTestRepositories();
        await seedDance(repos);
        await _pumpEditor(tester, repos, danceId: 'd1');
        await tester.enterText(await addEmptyFigure(tester), 'petro');
        await tester.pumpAndSettle();
        final menu = find.byType(AdaptiveTextSelectionToolbar);
        final option = find.byKey(
          const ValueKey('figure-3-move-option-petronella'),
        );
        await tester.tap(
          openMoveBox,
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryButton,
        );
        await tester.pumpAndSettle();
        expect(menu, findsOne);

        Future<void> esc() async {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
        }

        await esc();
        expect(menu, findsNothing);
        expect(option, findsOne);
        await esc();
        expect(option, findsNothing);
        expect(openMoveBox, findsOne);
        await esc();
        expect(openMoveBox, findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.linux),
    );

    testWidgets('the arrow keys do not scroll the page the Move box is on', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await seedDance(repos);
      await _pumpEditor(
        tester,
        repos,
        danceId: 'd1',
        surfaceSize: const Size(1000, 600),
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('figure-add')),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      final box = await addEmptyFigure(tester);
      await tester.enterText(box, 'a');
      await tester.pumpAndSettle();
      final top = tester.getTopLeft(box);
      for (var i = 0; i < 8; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(box), top);
      }
    });

    // Enter used to take the first suggestion for any text that part of a
    // move's name or keywords contains, which read none of these lines.
    group('Enter on a line that part of a move contains', () {
      Future<List<(String, Map<String, Object?>)>> enterAll(
        WidgetTester tester,
        DanceForm form,
        List<String> lines,
      ) async {
        final repos = openTestRepositories();
        await repos.dances.create(
          Dance(
            id: 'd1',
            title: 'Lines',
            form: form,
            formation: const Formation(FormationShape.dupleImproper),
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
        await _pumpEditor(tester, repos, danceId: 'd1');
        for (final line in lines) {
          await typeNewFigure(tester, line);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
        }
        return [
          for (final f in await saveAndRead(tester, repos)) (f.move, f.params),
        ];
      }

      testWidgets('reads the line in a contra dance', (tester) async {
        final figures = await enterAll(tester, DanceForm.contra, [
          'N swing',
          'cast off',
          'mirror gate',
          'arm left',
        ]);
        expect(figures.map((f) => f.$1), [
          'swing',
          'cast',
          'gate',
          'ecd_arm_turn',
        ]);
        expect(figures[0].$2['who'], 'neighbors');
        expect(figures[1].$2['direction'], 'down');
        expect(figures[1].$2['places'], 1);
        expect(figures[2].$2['direction'], 'mirror');
        expect(figures[3].$2['hand'], 'left');
      });

      testWidgets('reads the line in an English dance', (tester) async {
        final figures = await enterAll(tester, DanceForm.ecd, [
          'face partner',
          'down a double',
          'half figure 8',
        ]);
        expect(figures.map((f) => f.$1), [
          'ecd_face',
          'ecd_forward_and_back',
          'ecd_figure_eight',
        ]);
        expect(figures[0].$2['endFacingWhom'], 'partners');
        expect(figures[1].$2['where'], 'down');
        expect(figures[2].$2['fraction'], 'half');
      });

      testWidgets('takes a move by its other name, though the text reads as '
          'another with a note', (tester) async {
        final figures = await enterAll(tester, DanceForm.contra, [
          'pass through to an ocean wave',
        ]);
        expect(figures.single.$1, 'pass_the_ocean');
      });

      // ADR-015: text the app does not recognize is seen to be that, rather
      // than turned into the nearest figure.
      testWidgets(
        'keeps what it cannot read, rather than a figure with that in '
        'its name',
        (tester) async {
          const lines = ['sw', 'flea', 'left'];
          final figures = await enterAll(tester, DanceForm.contra, lines);
          expect(figures.map((f) => f.$1), everyElement(customMove));
          expect(figures.map((f) => f.$2['text']), lines);
        },
      );

      testWidgets('one Undo takes the line back', (tester) async {
        final repos = openTestRepositories();
        await clearStartingFigures(repos);
        await _pumpEditor(tester, repos);
        await typeNewFigure(tester, 'N swing');
        final summary = find.byKey(const ValueKey('figure-0-summary'));
        expect(
          find.descendant(
            of: summary,
            matching: find.textContaining('neighbor swing'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('undo-button')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: summary,
            matching: find.text('(empty — choose a move)'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('takes a suggestion the arrow keys moved to', (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(
          Dance(
            id: 'd1',
            title: 'Lines',
            form: DanceForm.ecd,
            formation: const Formation(FormationShape.dupleMinor),
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
        await _pumpEditor(tester, repos, danceId: 'd1');
        await typeNewFigure(tester, 'ring');
        await tester.enterText(await addEmptyFigure(tester), 'ring');
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        final saved = await saveAndRead(tester, repos);
        expect(
          [for (final f in saved) f.move],
          ['ecd_circle', 'ecd_balance_ring'],
        );
      });

      testWidgets('has room for a long line in the phone\'s sheet, above the '
          'keyboard at large text', (tester) async {
        await loadBundledFonts(tester);
        const size = Size(360, 640);
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = size;
        addTearDown(tester.view.reset);
        await _pumpEditor(
          tester,
          openTestRepositories(),
          theme: AppTheme.fromScheme(AppColorSchemes.light),
          surfaceSize: size,
          textScaler: const TextScaler.linear(2),
        );
        final field = await addFigureOnPhone(tester);
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.enterText(
          field,
          'neighbors balance and swing, then ladies chain across to your '
          'partner and courtesy turn',
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(BottomSheet), findsOneWidget);
      });
    });

    testWidgets('a line break pasted into a Move box becomes a space, not '
        'nothing (#1824)', (tester) async {
      final repos = openTestRepositories();
      await seedDance(repos);
      await _pumpEditor(tester, repos, danceId: 'd1');

      final box = await addEmptyFigure(tester);
      await tester.enterText(box, 'neighbors balance\n& swing');
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(box).controller!.text,
        'neighbors balance & swing',
      );
      // Enter is still Enter in it, not a new line.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      final saved = await saveAndRead(tester, repos);
      expect(saved, hasLength(4));
      expect(saved.last.move, 'swing');
      expect(saved.last.params['prefix'], 'balance');
    });

    // AUTH-1-move-blur = (a) puts back text left in a Move box unless it is
    // exactly a name. A figure still empty has nothing to put back, so a line
    // left in it is entered instead (the maintainer, 30 December 2026).
    group('a line typed in an empty figure and not entered', () {
      const line = 'neighbors balance & swing';

      Future<CompendiumRepositories> typed(
        WidgetTester tester, [
        String text = line,
      ]) async {
        final repos = openTestRepositories();
        await seedDance(repos);
        await _pumpEditor(tester, repos, danceId: 'd1');
        await tester.enterText(await addEmptyFigure(tester), text);
        await tester.pumpAndSettle();
        return repos;
      }

      void expectLineAdded(List<Figure> saved) {
        expect(saved, hasLength(4));
        expect(saved.last.move, 'swing');
        expect(saved.last.params['who'], 'neighbors');
        expect(saved.last.params['prefix'], 'balance');
      }

      testWidgets('is added by Save', (tester) async {
        final repos = await typed(tester);
        expectLineAdded(await saveAndRead(tester, repos));
      });

      testWidgets('is added by opening another figure', (tester) async {
        final repos = await typed(tester);
        await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('figure-0-move-input')), findsOne);
        expectLineAdded(await saveAndRead(tester, repos));
      });

      testWidgets('is added by moving to another field', (tester) async {
        final repos = await typed(tester);
        await tester.showKeyboard(find.byKey(const ValueKey('title-field')));
        await tester.pumpAndSettle();
        // As when what was typed is a move's name.
        expect(tester.widget<TextField>(openMoveBox).controller!.text, 'swing');
        expectLineAdded(await saveAndRead(tester, repos));
      });

      testWidgets('is added by Ctrl-Enter, which opens the next empty figure', (
        tester,
      ) async {
        final repos = await typed(tester);
        Future<void> ctrlEnter() async {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
          await tester.pumpAndSettle();
        }

        await ctrlEnter();
        final next = find.byKey(const ValueKey('figure-4-move-input'));
        expect(tester.widget<TextField>(next).controller!.text, isEmpty);
        expect(tester.widget<TextField>(next).focusNode!.hasFocus, isTrue);
        await tester.enterText(next, 'circle left 3/4');
        await ctrlEnter();
        expect(find.byKey(const ValueKey('figure-5-move-input')), findsOne);

        final saved = await saveAndRead(tester, repos);
        expect([for (final f in saved.skip(3)) f.move], ['swing', 'circle']);
      });

      testWidgets('is kept as an unrecognized figure when it cannot be read', (
        tester,
      ) async {
        final repos = await typed(tester, 'wiggle the thingummy');
        final saved = await saveAndRead(tester, repos);
        expect(saved, hasLength(4));
        expect(saved.last.isCustom, isTrue);
        expect(saved.last.params['text'], 'wiggle the thingummy');
        expect(saved.last.customOrigin, CustomOrigin.importGap);
      });

      testWidgets('is kept so too when it is part of a move\'s name', (
        tester,
      ) async {
        final repos = await typed(tester, 'petro');
        final saved = await saveAndRead(tester, repos);
        expect(saved, hasLength(4));
        expect(saved.last.isCustom, isTrue);
        expect(saved.last.params['text'], 'petro');
      });

      testWidgets('takes a move named by it in full', (tester) async {
        final repos = await typed(tester, 'ocean wave');
        final saved = await saveAndRead(tester, repos);
        expect(saved.last.move, 'pass_the_ocean');
      });

      // Its Move box opens empty too.
      testWidgets('in a stand still is added too, and Back asks first', (
        tester,
      ) async {
        final repos = openTestRepositories();
        await seedDance(repos);
        await _pumpEditor(tester, repos, danceId: 'd1');
        await _openFigure(tester, 1);
        await tester.enterText(openMoveBox, line);
        await tester.pumpAndSettle();

        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Discard changes?'), findsOneWidget);
        await tester.tap(find.text('Keep editing'));
        await tester.pumpAndSettle();

        final saved = await saveAndRead(tester, repos);
        expect(
          [for (final f in saved) f.move],
          ['stand_still', 'swing', 'swing'],
        );
      });

      // Opening the menu takes focus from the box.
      for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
        testWidgets('is added by the figure\'s own menu, which opens '
            '(${kind.name})', (tester) async {
          await typed(tester);
          await tester.tap(
            find.byKey(const ValueKey('figure-3-menu')),
            kind: kind,
          );
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('figure-3-summary')),
              matching: find.textContaining('balance & swing'),
            ),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const ValueKey('figure-3-duplicate')));
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('figure-4-summary')), findsOne);
        });
      }

      // Pressing the button leaves the box, which enters the line; the click
      // comes when it is released.
      testWidgets('is added by a click on the figure\'s row, which closes it', (
        tester,
      ) async {
        final repos = await typed(tester);
        final click = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('figure-3-summary'))),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        await click.up();
        await tester.pumpAndSettle();
        expect(openMoveBox, findsNothing);
        expectLineAdded(await saveAndRead(tester, repos));
      });

      testWidgets('is added by a press outside it, which leaves the figure '
          'open', (tester) async {
        final repos = await typed(tester);
        await tester.tap(
          find.text('Figures').first,
          kind: PointerDeviceKind.mouse,
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(openMoveBox).controller!.text, 'swing');
        expectLineAdded(await saveAndRead(tester, repos));
      });

      testWidgets('is not left in the box of the stand still it starts with', (
        tester,
      ) async {
        final repos = await typed(tester, 'stand still; $line');
        await tester.showKeyboard(find.byKey(const ValueKey('title-field')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('figure-4-summary')), findsOne);
        expect(tester.widget<TextField>(openMoveBox).controller!.text, isEmpty);

        await tester.tap(find.byKey(const ValueKey('undo-button')));
        await tester.pumpAndSettle();
        await _openFigure(tester, 3);
        await tester.enterText(openMoveBox, 'stand still; $line');
        await tester.pumpAndSettle();
        final saved = await saveAndRead(tester, repos);
        expect(
          [for (final f in saved.skip(3)) f.move],
          ['stand_still', 'swing'],
        );
      });

      testWidgets('is still there when Esc closes the suggestions, and added '
          'when it closes the figure', (tester) async {
        final repos = await typed(tester, 'petro');
        final option = find.byKey(
          const ValueKey('figure-3-move-option-petronella'),
        );
        expect(option, findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(option, findsNothing);
        expect(tester.widget<TextField>(openMoveBox).controller!.text, 'petro');

        // Typing on shows them again, for Esc to close again.
        await tester.enterText(openMoveBox, 'petronel');
        await tester.pumpAndSettle();
        expect(option, findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(option, findsNothing);
        expect(openMoveBox, findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(openMoveBox, findsNothing);
        final saved = await saveAndRead(tester, repos);
        expect(saved.last.params['text'], 'petronel');
      });

      testWidgets('is brought back by Redo after Undo', (tester) async {
        final repos = await typed(tester);
        await tester.tap(find.byKey(const ValueKey('undo-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('redo-button')));
        await tester.pumpAndSettle();
        expectLineAdded(await saveAndRead(tester, repos));
      });

      testWidgets('is added by closing the phone\'s sheet', (tester) async {
        final repos = openTestRepositories();
        await seedDance(repos);
        await pumpOnPhone(tester, repos, danceId: 'd1');
        await tester.enterText(await addFigureOnPhone(tester), line);
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(195, 20));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);

        expectLineAdded(await saveAndRead(tester, repos));
      });

      testWidgets('in a figure that has a move is put back', (tester) async {
        final repos = openTestRepositories();
        await seedDance(repos);
        await _pumpEditor(tester, repos, danceId: 'd1');
        await _openFigure(tester, 2);
        await tester.enterText(openMoveBox, line);
        await tester.pumpAndSettle();
        final saved = await saveAndRead(tester, repos);
        expect(saved, hasLength(3));
        expect(saved.last.params['prefix'], isNot('balance'));
      });

      // On a computer, switching windows takes focus from the box and gives it
      // back: the line is still being typed.
      testWidgets('is still in the box after switching windows', (
        tester,
      ) async {
        FocusManager.instance.listenToApplicationLifecycleChangesIfSupported();
        await typed(tester);
        final box = tester.widget<TextField>(openMoveBox);
        expect(box.focusNode!.hasFocus, isTrue);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pumpAndSettle();
        expect(box.focusNode!.hasFocus, isFalse);
        expect(tester.widget<TextField>(openMoveBox).controller!.text, line);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        expect(box.focusNode!.hasFocus, isTrue);
        expect(tester.widget<TextField>(openMoveBox).controller!.text, line);
      }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
    });

    // The added row is what counts as unsaved, whatever is typed in it.
    testWidgets('Back from a new row asks before discarding it and the line '
        'typed in it', (tester) async {
      final repos = openTestRepositories();
      await seedDance(repos);
      await _pumpEditor(tester, repos, danceId: 'd1');

      await tester.enterText(
        await addEmptyFigure(tester),
        'neighbors balance & swing',
      );
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Discard changes?'), findsOneWidget);
    });

    // Earlier versions stored a "Free-text entry" switch, off by default; one
    // left off, or synced from a device still on such a version, does nothing.
    testWidgets('a stored "off" Free-text entry switch changes nothing', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await clearStartingFigures(repos);
      await repos.settings.set(kFreeTextEntryKey, false);
      await _pumpEditor(tester, repos);
      expect(find.textContaining('or type a whole line'), findsOneWidget);
      expect(find.byKey(const ValueKey('figure-0-summary')), findsNothing);

      // A line is read in a new row, and in a row already in the list.
      await typeNewFigure(tester, 'neighbors balance & swing');
      await typeNewFigure(tester, 'long lines');
      await submitInMoveBox(tester, 0, 'circle left 3/4; turn alone');

      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Typed Dance',
      );
      final saved = await saveAndRead(tester, repos);
      expect(saved.map((f) => f.move), ['circle', 'turn_alone', 'long_lines']);
    });
  });

  group('per-move insert defaults (DD.3)', () {
    testWidgets('inserting a move applies the saved param override', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await clearStartingFigures(repos);
      // Configure a per-move default: circle goes right (default is left).
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'circle': {'direction': 'right'},
        }),
      );
      await _pumpEditor(tester, repos);

      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Circled',
      );
      await tester.tap(find.byKey(const ValueKey('figure-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('figure-add-figure')));
      await tester.pumpAndSettle();
      await _selectMoveInEditor(tester, 0, 'circle', 'circle');

      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final figure = figuresOf((await repos.dances.listAll()).single).single;
      expect(figure.move, 'circle');
      // Overridden param takes the configured value...
      expect(figure.params['direction'], 'right');
      // ...while non-overridden params keep the taxonomy defaults.
      expect(figure.params['places'], 3);
      expect(figure.params['beats'], 8);
    });
  });

  group('Save in the top bar + delete (UI consistency pass)', () {
    testWidgets(
      'Save is the top bar\'s last action, nothing floats over the form, and '
      'it shows a spinner while saving',
      (tester) async {
        final repos = openTestRepositories();
        await _pumpEditor(tester, repos);

        // Save is in the top bar, as in every full-screen editor: a floating
        // Save covered the form's fields.
        final save = find.byKey(const ValueKey('save-dance'));
        expect(save, findsOneWidget);
        expect(
          find.descendant(of: find.byType(AppBar), matching: save),
          findsOneWidget,
        );
        expect(find.byType(FloatingActionButton), findsNothing);

        await tester.enterText(
          find.byKey(const ValueKey('title-field')),
          'Spinner Dance',
        );
        await tester.tap(save);
        // One frame after tapping: `_saving` is true, so Save renders a
        // spinner in place of its label (disabled while in flight).
        await tester.pump();
        expect(
          find.descendant(
            of: save,
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );

        await tester.pumpAndSettle();
        // Save completed and popped back to the launcher route.
        expect(find.byType(DanceEditorScreen), findsNothing);
        expect((await repos.dances.listAll()).single.title, 'Spinner Dance');
      },
    );

    testWidgets('on a phone, Save is the check icon, so the title keeps room '
        'beside Undo, Redo and the ⋮ menu', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Editable'));
      await _pumpEditor(tester, repos, danceId: 'd1');
      // MediaQuery reads the view's size, not the test surface's.
      await tester.binding.setSurfaceSize(const Size(360, 800));
      tester.view.physicalSize =
          const Size(360, 800) * tester.view.devicePixelRatio;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpAndSettle();

      final save = find.byKey(const ValueKey('save-dance'));
      expect(
        find.descendant(of: find.byType(AppBar), matching: save),
        findsOneWidget,
      );
      expect(
        find.descendant(of: save, matching: find.byIcon(Icons.check)),
        findsOneWidget,
      );
      expect(find.byTooltip('Save'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    group('on a phone, Delete lives in the ⋮ More actions menu (#3073)', () {
      Future<void> pumpCompact(
        WidgetTester tester,
        CompendiumRepositories repos, {
        String? danceId = 'd1',
        TextScaler? textScaler,
        double width = 360,
      }) async {
        await _pumpEditor(
          tester,
          repos,
          danceId: danceId,
          textScaler: textScaler,
        );
        // MediaQuery reads the view's size, not the test surface's.
        await tester.binding.setSurfaceSize(Size(width, 800));
        tester.view.physicalSize =
            Size(width, 800) * tester.view.devicePixelRatio;
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpAndSettle();
      }

      final overflow = find.byKey(
        const ValueKey('dance-editor-actions-overflow'),
      );
      final deleteInBar = find.descendant(
        of: find.byType(AppBar),
        matching: find.byKey(const ValueKey('delete-dance')),
      );

      testWidgets('the bar has no direct Delete; Save is still last', (
        tester,
      ) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Doomed Dance'));
        await pumpCompact(tester, repos);

        expect(deleteInBar, findsNothing);
        expect(overflow, findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.byKey(const ValueKey('undo-button')),
          ),
          findsOneWidget,
        );
        // Save is the right-most action; the ⋮ sits left of it.
        final save = tester.getTopLeft(
          find.byKey(const ValueKey('save-dance')),
        );
        expect(save.dx, greaterThan(tester.getTopLeft(overflow).dx));
        expect(
          save.dx,
          greaterThan(
            tester.getTopLeft(find.byKey(const ValueKey('redo-button'))).dx,
          ),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('⋮ opens, and its Delete dance item deletes', (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Doomed Dance'));
        await pumpCompact(tester, repos);

        expect(find.byTooltip('More actions'), findsOneWidget);
        await tester.tap(overflow);
        await tester.pumpAndSettle();
        final item = find.byKey(const ValueKey('delete-dance'));
        expect(item, findsOneWidget);
        expect(
          find.descendant(of: item, matching: find.text('Delete dance')),
          findsOneWidget,
        );
        await tester.tap(item);
        await tester.pumpAndSettle();

        expect(find.byType(DanceEditorScreen), findsNothing);
        expect(find.byKey(const ValueKey('deleted-snackbar')), findsOneWidget);
        final deleted = await repos.dances.getById('d1', includeDeleted: true);
        expect(deleted!.deletedAt, isNotNull);
      });

      testWidgets('Escape closes the menu: no delete, edits kept, focus back '
          'on ⋮', (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Keep Me'));
        await pumpCompact(tester, repos);
        await tester.enterText(
          find.byKey(const ValueKey('title-field')),
          'Edited title',
        );
        await tester.pump();

        // Open by keyboard, as a keyboard user would: Flutter returns focus
        // to whatever held it when the menu opened.
        var reached = false;
        for (var i = 0; i < 60 && !reached; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          reached = _focusIsWithin(overflow);
        }
        expect(reached, isTrue, reason: 'Tab never reached the ⋮ menu');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('delete-dance')), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('delete-dance')), findsNothing);
        expect(find.byType(DanceEditorScreen), findsOneWidget);
        expect((await repos.dances.getById('d1'))!.deletedAt, isNull);
        expect(find.text('Edited title'), findsOneWidget);
        expect(_focusIsWithin(overflow), isTrue);
      });

      testWidgets('a tap outside closes the menu without deleting', (
        tester,
      ) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Keep Me'));
        await pumpCompact(tester, repos);

        await tester.tap(overflow);
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(5, 700));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('delete-dance')), findsNothing);
        expect(find.byType(DanceEditorScreen), findsOneWidget);
        expect((await repos.dances.getById('d1'))!.deletedAt, isNull);
      });

      testWidgets(
        'keyboard: Tab to ⋮, Enter opens, Enter on the item deletes',
        (tester) async {
          final repos = openTestRepositories();
          await repos.dances.create(_dance(id: 'd1', title: 'Doomed Dance'));
          await pumpCompact(tester, repos);

          // Tab until the ⋮ holds focus (it is reachable in the bar's order).
          var reached = false;
          for (var i = 0; i < 60 && !reached; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pump();
            reached = _focusIsWithin(overflow);
          }
          expect(reached, isTrue, reason: 'Tab never reached the ⋮ menu');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('delete-dance')), findsOneWidget);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();

          expect(find.byType(DanceEditorScreen), findsNothing);
          final deleted = await repos.dances.getById(
            'd1',
            includeDeleted: true,
          );
          expect(deleted!.deletedAt, isNotNull);
        },
      );

      testWidgets('a new dance has no ⋮ and no Delete', (tester) async {
        final repos = openTestRepositories();
        await pumpCompact(tester, repos, danceId: null);

        expect(overflow, findsNothing);
        expect(find.byKey(const ValueKey('delete-dance')), findsNothing);
        expect(find.byKey(const ValueKey('save-dance')), findsOneWidget);
      });

      testWidgets('at 600 dp the bar keeps the direct Delete, no ⋮', (
        tester,
      ) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Doomed Dance'));
        await pumpCompact(tester, repos, width: 600);

        expect(deleteInBar, findsOneWidget);
        expect(overflow, findsNothing);
      });

      testWidgets('2x text at 320 dp with the draft-failure marker does not '
          'overflow', (tester) async {
        final failing = openTestRepositoriesWithFailingSettings();
        failing.settings.failWrites = false;
        await failing.repos.dances.create(
          _dance(id: 'd1', title: 'Doomed Dance'),
        );
        await pumpCompact(
          tester,
          failing.repos,
          width: 320,
          textScaler: const TextScaler.linear(2),
        );
        failing.settings.failWrites = true;
        await tester.enterText(
          find.byKey(const ValueKey('title-field')),
          'First',
        );
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump();

        expect(find.byKey(const ValueKey('draft-not-saved')), findsOneWidget);
        expect(overflow, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets(
      'Delete soft-deletes the dance, pops, and shows an undo snackbar',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Doomed Dance'));
        await _pumpEditor(tester, repos, danceId: 'd1');

        expect(find.byKey(const ValueKey('delete-dance')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('delete-dance')));
        await tester.pumpAndSettle();

        // Navigated back to the launcher route.
        expect(find.byType(DanceEditorScreen), findsNothing);
        expect(find.text('open'), findsOneWidget);

        // Undo snackbar names the deleted dance.
        expect(find.byKey(const ValueKey('deleted-snackbar')), findsOneWidget);
        expect(find.text('"Doomed Dance" deleted.'), findsOneWidget);

        // Soft-deleted (not hard-deleted): excluded from listAll, restorable.
        expect(
          (await repos.dances.listAll()).where((d) => d.id == 'd1'),
          isEmpty,
        );
        final deleted = await repos.dances.getById('d1', includeDeleted: true);
        expect(deleted, isNotNull);
        expect(deleted!.deletedAt, isNotNull);

        // Undo restores it.
        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        final restored = await repos.dances.getById('d1');
        expect(restored, isNotNull);
        expect(restored!.deletedAt, isNull);
      },
    );

    testWidgets('Delete is hidden for a new (unsaved) dance', (tester) async {
      final repos = openTestRepositories();
      await _pumpEditor(tester, repos);
      // Save is always available; delete only appears for a saved dance.
      expect(find.byKey(const ValueKey('save-dance')), findsOneWidget);
      expect(find.byKey(const ValueKey('delete-dance')), findsNothing);
    });

    testWidgets(
      'a second tap on Delete while the first write is in flight is ignored',
      (tester) async {
        // Re-entrancy guard on `_delete`, mirroring `_saving`. Without it both
        // taps run to completion: two soft-deletes and two pops, the second of
        // which lands on the route *under* the editor. Gate `softDelete` so the
        // window is deterministic.
        final db = openWidgetTestDatabase();
        final dances = _GatedDanceRepository(db, contraTaxonomy);
        final repos = CompendiumRepositories(
          db,
          contraTaxonomy,
          dances: dances,
        );
        await repos.dances.create(_dance(id: 'd1', title: 'Doomed Dance'));
        await _pumpEditor(tester, repos, danceId: 'd1');

        final delete = find.byKey(const ValueKey('delete-dance'));
        await tester.tap(delete);
        await tester.pump();
        expect(dances.softDeleteCalls, 1);
        await tester.tap(delete, warnIfMissed: false);
        await tester.pump();

        dances.release();
        await tester.pumpAndSettle();

        expect(dances.softDeleteCalls, 1);
        // Exactly one pop: back on the launcher route, not past it.
        expect(find.byType(DanceEditorScreen), findsNothing);
        expect(find.text('open'), findsOneWidget);
        expect(find.byKey(const ValueKey('deleted-snackbar')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('lingo strikethrough on prose fields', () {
    // Flattens the styled span the field's [LingoTextEditingController] renders
    // for its current text into (text, decoration) parts.
    List<(String, TextDecoration?)> lingoParts(
      WidgetTester tester,
      String fieldKey,
    ) {
      final editable = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(ValueKey(fieldKey)),
          matching: find.byType(EditableText),
        ),
      );
      final controller = editable.controller as LingoTextEditingController;
      final span = controller.buildTextSpan(
        context: tester.element(find.byKey(ValueKey(fieldKey))),
        style: null,
        withComposing: false,
      );
      final parts = <(String, TextDecoration?)>[];
      void visit(InlineSpan s) {
        if (s is! TextSpan) return;
        if (s.children != null) {
          for (final child in s.children!) {
            visit(child);
          }
        } else if (s.text != null && s.text!.isNotEmpty) {
          parts.add((s.text!, s.style?.decoration));
        }
      }

      visit(span);
      return parts;
    }

    // Decision sheet question 65 (pre-release audit finding GAPE-04): a
    // title names the dance, so a discouraged word in it is part of a name.
    testWidgets('Title and Other titles are plain fields: a discouraged '
        'word is neither struck nor hinted, and saves as typed', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Old'));
      await _pumpEditor(tester, repos, danceId: 'd1');
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Gents of Gypsy Hill',
      );
      await _expandMoreDetails(tester);
      await tester.enterText(
        find.byKey(const ValueKey('alternate-titles-field')),
        'Ladies Delight',
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('title-lingo-hint')), findsNothing);
      expect(
        find.byKey(const ValueKey('alternate-titles-lingo-hint')),
        findsNothing,
      );
      for (final key in ['title-field', 'alternate-titles-field']) {
        final editable = tester.widget<EditableText>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(EditableText),
          ),
        );
        expect(
          editable.controller,
          isNot(isA<LingoTextEditingController>()),
          reason: key,
        );
      }
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      final saved = (await repos.dances.getById('d1'))!;
      expect(saved.title, 'Gents of Gypsy Hill');
      expect(saved.alternateTitles, ['Ladies Delight']);
    });

    testWidgets('Calling notes strikes through a discouraged term', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpEditor(tester, repos);
      await tester.enterText(
        find.byKey(const ValueKey('notes-field')),
        'ask the gents to allemande',
      );
      await tester.pump();

      final parts = lingoParts(tester, 'notes-field');
      final gents = parts.firstWhere(
        (p) => p.$1.toLowerCase() == 'gents',
        orElse: () => ('', null),
      );
      expect(gents.$2, TextDecoration.lineThrough);
      expect(find.byKey(const ValueKey('notes-lingo-hint')), findsOneWidget);
    });

    testWidgets('no discouraged term means no strike-through and no hint', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpEditor(tester, repos);
      await tester.enterText(
        find.byKey(const ValueKey('notes-field')),
        'happy swing',
      );
      await tester.pump();

      final parts = lingoParts(tester, 'notes-field');
      for (final p in parts) {
        expect(p.$2, isNot(TextDecoration.lineThrough));
      }
      expect(find.byKey(const ValueKey('notes-lingo-hint')), findsNothing);
    });
  });

  group('Themed field decoration (UX-2 §5.3/§8)', () {
    testWidgets('Title field inherits the shared themed input border '
        '(filled, 12dp) instead of a hard-coded bare border', (tester) async {
      final repos = openTestRepositories();
      await _pumpEditor(tester, repos, theme: AppTheme.light);

      final decorator = tester.widget<InputDecorator>(
        find.descendant(
          of: find.byKey(const ValueKey('title-field')),
          matching: find.byType(InputDecorator),
        ),
      );

      // Filled treatment comes from the shared InputDecorationTheme.
      expect(decorator.decoration.filled, isTrue);
      // Removing the ad-hoc `OutlineInputBorder()` lets the field pick up the
      // theme's 12dp radius; a bare default border would be 4dp.
      final border = decorator.decoration.border;
      expect(border, isA<OutlineInputBorder>());
      expect(
        (border as OutlineInputBorder).borderRadius,
        const BorderRadius.all(Radius.circular(12)),
      );
    });
  });

  group('live reference data (issue #768, PR 9)', () {
    testWidgets(
      'a choreographer/tag/dance/source written elsewhere appears without '
      'reopening the editor',
      (tester) async {
        final repos = openTestRepositories();
        await _pumpEditor(tester, repos);

        // ignore: unused_result
        await repos.choreographers.upsert(
          Choreographer(id: 'c1', name: 'Gene Hubert'),
        );
        // ignore: unused_result
        await repos.tags.upsert(Tag(id: 't1', name: 'flowy'));
        await repos.publishedSources.upsert(
          PublishedSource(id: 's1', title: 'Zesty Contras'),
        );
        await repos.dances.create(
          _dance(id: 'd-other', title: 'Petronella Twirl', tagIds: ['t1']),
        );
        await tester.pumpAndSettle();

        // Author picker: option only exists if the choreographer cache was
        // re-read after the write above (the editor never queried it itself).
        await _openPicker(tester, 'author');
        await tester.enterText(
          find.byKey(const ValueKey('author-input')),
          'Gene',
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('author-option-c1')), findsOneWidget);
        await _closePicker(tester, 'author');

        // Tag picker (Tier 2 — must expand "More details" first).
        await _expandMoreDetails(tester);
        await _openPicker(tester, 'tag');
        await tester.enterText(
          find.byKey(const ValueKey('tag-input')),
          'flowy',
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('tag-option-t1')), findsOneWidget);
      },
    );
  });

  group('the draft survives a reference-data reload (issue #768, PR 9)', () {
    testWidgets(
      'a held title, undo stack and figure survive an unrelated tag write',
      (tester) async {
        // Opened against an EXISTING dance (not a new one): the mutation this
        // test must catch — re-running the one-shot `_load()` on a stream
        // emission — only clobbers something observable when there is a
        // stored value to clobber the edit back to. A brand-new dance's
        // `_load()` does not touch `titleController.text` when no seed title
        // is set, so it would pass against that mutation for the wrong
        // reason (nothing to overwrite, not "the overwrite was prevented").
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Original Title'));
        await _pumpEditor(tester, repos, danceId: 'd1');

        await tester.enterText(
          find.byKey(const ValueKey('title-field')),
          'My Working Title',
        );
        // Past the undo-push debounce (mirrors editor_autosave_undo_test.dart),
        // so the draft is recorded as dirty before the write below.
        await tester.pump(const Duration(milliseconds: 600));
        expect(
          tester
              .widget<IconButton>(find.byKey(const ValueKey('undo-button')))
              .onPressed,
          isNotNull,
          reason: 'typing must register as a dirty draft before the write',
        );

        // An unrelated write the reference-data stream must wake for — but
        // must not route into the draft.
        // ignore: unused_result
        await repos.tags.upsert(Tag(id: 't-unrelated', name: 'unrelated-tag'));
        await repos.dances.create(
          _dance(
            id: 'd-unrelated-tag',
            title: 'Unrelated tag seed',
            tagIds: ['t-unrelated'],
          ),
        );
        await tester.pumpAndSettle();

        // Negative: the draft is untouched. Re-running `_load()` from a
        // stream emission (the mutation this test is written to catch) would
        // re-fetch the STORED dance and reset the title field back to
        // 'Original Title', clobbering the unsaved edit.
        expect(find.text('My Working Title'), findsOneWidget);
        expect(find.text('Original Title'), findsNothing);
        expect(
          tester
              .widget<IconButton>(find.byKey(const ValueKey('undo-button')))
              .onPressed,
          isNotNull,
          reason: 'the undo stack must survive the reload',
        );

        // Positive control: the write did reach the screen, so the negatives
        // above are evidence the reload is scoped correctly rather than
        // evidence that nothing happened.
        await _expandMoreDetails(tester);
        await _openPicker(tester, 'tag');
        await tester.enterText(
          find.byKey(const ValueKey('tag-input')),
          'unrelated',
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('tag-option-t-unrelated')),
          findsOneWidget,
        );
        await _closePicker(tester, 'tag');

        // Save still works: the draft was never disturbed.
        await tester.tap(find.byKey(const ValueKey('save-dance')));
        await tester.pumpAndSettle();
        final saved = await repos.dances.getById('d1');
        expect(saved!.title, 'My Working Title');
      },
    );
  });

  group('bounded reload count (issue #768, PR 9)', () {
    testWidgets(
      'a program write does not reload; a burst of dance-source writes '
      'coalesces',
      (tester) async {
        final db = openWidgetTestDatabase();
        final counting = _CountingDanceRepository(db, contraTaxonomy);
        final repos = CompendiumRepositories(
          db,
          contraTaxonomy,
          dances: counting,
        );
        await _pumpEditor(tester, repos);
        await tester.pumpAndSettle();
        final afterInitialLoad = counting.listAllCalls;
        expect(afterInitialLoad, greaterThan(0));

        // A program write does not touch the editor's read set at all.
        await repos.programs.create(
          Program(
            id: 'p1',
            title: 'Autumn Ball',
            status: ProgramStatus.draft,
            slots: const [],
            createdAt: _now,
            updatedAt: _now,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          counting.listAllCalls,
          afterInitialLoad,
          reason:
              'the editor renders nothing program-derived, so a program '
              'write must not reload it',
        );

        // A burst of writes to OTHER dances (the shape a batch-tag loop
        // produces) must coalesce rather than reload once per write.
        for (var i = 0; i < 10; i++) {
          await repos.dances.create(
            Dance(
              id: 'burst$i',
              title: 'Burst $i',
              createdAt: _now,
              updatedAt: _now,
            ),
          );
        }
        await tester.pumpAndSettle();

        // Paired positive: the counter can move at all, so the bound below is
        // evidence about coalescing and not about a dead subscription.
        expect(
          counting.listAllCalls,
          greaterThan(afterInitialLoad),
          reason: 'without this, the bound below would pass for a dead reload',
        );
        expect(
          counting.listAllCalls - afterInitialLoad,
          lessThan(10),
          reason: 'a 10-write burst must not produce one reload per write',
        );
      },
    );
  });

  group('a reference-data load error is surfaced (issue #768, PR 9)', () {
    testWidgets('a failed choreographer read renders the load-error message', (
      tester,
    ) async {
      final failer = _FailOneChoreographersSelect();
      final repos = CompendiumRepositories(
        openWidgetTestDatabase(
          executor: NativeDatabase.memory().interceptWith(failer),
          closeOnTearDown: false,
        ),
        contraTaxonomy,
      );
      addTearDown(repos.db.close);

      failer.arm();
      await _pumpEditor(tester, repos);
      await tester.pumpAndSettle();

      expect(
        failer.fired,
        isTrue,
        reason: 'the injected failure must actually have fired',
      );
      expect(
        find.text('Couldn\'t load the dance. Nothing was changed. Try again.'),
        findsOneWidget,
      );
    });

    testWidgets('Retry reloads the editor from scratch', (tester) async {
      final failer = _FailOneChoreographersSelect();
      final repos = CompendiumRepositories(
        openWidgetTestDatabase(
          executor: NativeDatabase.memory().interceptWith(failer),
          closeOnTearDown: false,
        ),
        contraTaxonomy,
      );
      addTearDown(repos.db.close);
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Chase the Squirrel',
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      );

      failer.arm();
      await _pumpEditor(tester, repos, danceId: 'd1');
      await tester.pumpAndSettle();
      expect(failer.fired, isTrue, reason: 'the injected failure must fire');
      expect(
        find.text('Couldn\'t load the dance. Nothing was changed. Try again.'),
        findsOneWidget,
      );
      expect(find.byType(TextFormField), findsNothing);

      await tester.tap(find.byKey(const ValueKey('load-error-retry')));
      await tester.pumpAndSettle();

      expect(
        find.text('Couldn\'t load the dance. Nothing was changed. Try again.'),
        findsNothing,
      );
      expect(
        find.widgetWithText(TextFormField, 'Chase the Squirrel'),
        findsOneWidget,
        reason: 'one title field with the stored title, not two',
      );
    });

    testWidgets('Retry after a mid-edit stream error keeps the typed draft', (
      tester,
    ) async {
      final failer = _FailOneChoreographersSelect();
      final repos = CompendiumRepositories(
        openWidgetTestDatabase(
          executor: NativeDatabase.memory().interceptWith(failer),
          closeOnTearDown: false,
        ),
        contraTaxonomy,
      );
      addTearDown(repos.db.close);

      await _pumpEditor(tester, repos);
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Typed Title',
      );
      failer.arm();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'chestnut'));
      await tester.pumpAndSettle();
      expect(failer.fired, isTrue, reason: 'the injected failure must fire');
      expect(
        find.text('Couldn\'t load the dance. Nothing was changed. Try again.'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('load-error-retry')));
      await tester.pumpAndSettle();

      expect(
        find.text('Couldn\'t load the dance. Nothing was changed. Try again.'),
        findsNothing,
      );
      expect(find.text('Typed Title'), findsOneWidget);
    });

    testWidgets('a subsequent write recovers the editor after a stream error', (
      tester,
    ) async {
      final failer = _FailOneChoreographersSelect();
      final repos = CompendiumRepositories(
        openWidgetTestDatabase(
          executor: NativeDatabase.memory().interceptWith(failer),
          closeOnTearDown: false,
        ),
        contraTaxonomy,
      );
      addTearDown(repos.db.close);

      failer.arm();
      await _pumpEditor(tester, repos);
      await tester.pumpAndSettle();

      expect(
        failer.fired,
        isTrue,
        reason: 'the injected failure must actually have fired',
      );
      expect(
        find.text('Couldn\'t load the dance. Nothing was changed. Try again.'),
        findsOneWidget,
      );

      // A new write triggers reference-data stream re-emission, which
      // now succeeds because failer only failed one select.
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'c1', name: 'Gene Hubert'),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Couldn\'t load the dance. Nothing was changed. Try again.'),
        findsNothing,
        reason: 'successful stream emission must clear _loadError',
      );
      expect(
        find.byKey(const ValueKey('save-dance')),
        findsOneWidget,
        reason: 'the editor UI must be restored on recovery',
      );
    });
  });

  group('unreadable stored lists are surfaced in the editor (#1347)', () {
    // The controller can report an unreadable source while the form omits the
    // warning, and nothing else in the suite would notice: the editor shows an
    // empty figure list and an empty tune list, which is exactly what a dance
    // with neither looks like. The editor is the screen where that confusion is
    // most costly, because the user is one tap from adding content of their own
    // and replacing text they were never told existed.
    testWidgets('both notices are shown when both columns are undecodable', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Corrupt',
          figures: [Figure(move: 'swing')],
        ),
      );
      await repos.db.customStatement(
        'UPDATE dances SET figures_json = ?, tunes_json = ? WHERE id = ?',
        ['[{"kind":', '[1,2,3]', 'd1'],
      );

      await _pumpEditor(tester, repos, danceId: 'd1');

      expect(
        find.textContaining("The saved figures can't be read"),
        findsOneWidget,
      );
      // The tunes field lives inside the collapsed "More details" panel, so its
      // notice is built but offstage until the panel is opened. Expand, then
      // assert the notice is *onstage*: a `skipOffstage: false` finder would
      // pass on a build where the notice exists but no user can reach it.
      await _expandMoreDetails(tester);
      await tester.ensureVisible(
        find
            .textContaining(
              "The saved tunes can't be read",
              skipOffstage: false,
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining("The saved tunes can't be read"),
        findsOneWidget,
      );
    });

    testWidgets('neither notice is shown for a healthy dance', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Fine',
          figures: [Figure(move: 'swing')],
        ),
      );

      await _pumpEditor(tester, repos, danceId: 'd1');

      // `skipOffstage: false` deliberately: the tunes notice lays out below the
      // fold, so an onstage-only finder would report "absent" for a build that
      // renders it. This asserts it is not in the tree at all.
      expect(
        find.textContaining("can't be read", skipOffstage: false),
        findsNothing,
      );
    });
  });
}

/// A [DanceRepository] that counts [listAll] calls, so a test can assert a
/// bound on how many times the reference-data stream re-read rather than only
/// observing its rendered effect.
class _CountingDanceRepository extends DanceRepository {
  _CountingDanceRepository(super.db, super.taxonomy);

  int listAllCalls = 0;

  @override
  Future<List<Dance>> listAll({bool includeDeleted = false}) {
    listAllCalls++;
    return super.listAll(includeDeleted: includeDeleted);
  }
}

/// Fails one new-dance write after the editor has staged its tags.
class _FailingDanceCreateRepository extends DanceRepository {
  _FailingDanceCreateRepository(super.db, super.taxonomy);

  bool failNextCreate = false;
  bool fired = false;

  @override
  Future<void> create(Dance dance, {bool upgradeBorrowedTwins = true}) {
    if (failNextCreate) {
      failNextCreate = false;
      fired = true;
      return Future.error(StateError('injected dance create failure'));
    }
    return super.create(dance, upgradeBorrowedTwins: upgradeBorrowedTwins);
  }
}

/// Fails exactly one `choreographers` select once armed, then delegates
/// normally. Mirrors `_FailOneVenuesSelect` in `per_consumer_read_sets_test.dart`.
class _FailOneChoreographersSelect extends drift.QueryInterceptor {
  bool _armed = false;
  bool _fired = false;

  bool get fired => _fired;

  void arm() => _armed = true;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    drift.QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (_armed && !_fired && statement.contains('FROM "choreographers"')) {
      _fired = true;
      throw Exception('injected transient choreographers read failure');
    }
    return executor.runSelect(statement, args);
  }
}

/// Refuses every choreographer create the way a live natural-key collision
/// does, so the editor's safety net can be exercised.
///
/// The net is unreachable through the real UI once `NamePicker` and the
/// repository agree — which is the point of the root-cause fix — so the
/// collision is injected here rather than staged. That is not an artificial
/// scenario: the picker's options are a cache snapshot, and a row that arrived
/// between the snapshot and the tap is exactly the divergence this catches.
class _RefusingChoreographerRepository extends ChoreographerRepository {
  _RefusingChoreographerRepository(super.db);

  bool fired = false;

  @override
  Future<String> upsert(
    Choreographer c, {
    DateTime? at,
    bool localUserEdit = false,
  }) {
    fired = true;
    return Future.error(
      const DuplicateNaturalKeyError(
        table: 'choreographers',
        column: 'name',
        value: 'Gene Hubert',
        holderId: 'c1',
      ),
    );
  }
}

/// A [DanceRepository] whose [softDelete] suspends on a gate until [release]
/// is called, so a test can land a second tap inside the write's window.
class _GatedDanceRepository extends DanceRepository {
  _GatedDanceRepository(super.db, super.taxonomy);

  final Completer<void> _gate = Completer<void>();
  int softDeleteCalls = 0;

  void release() {
    if (!_gate.isCompleted) _gate.complete();
  }

  @override
  Future<void> softDelete(String id, {required DateTime at}) async {
    softDeleteCalls++;
    await _gate.future;
    await super.softDelete(id, at: at);
  }
}

/// Throws from [remove] for a dance-editor draft key while
/// [removeFailuresRemaining] is positive, then delegates. Counts every draft
/// removal so a test can prove the injected fault actually fired.
class _FailingDraftRemoveSettingsRepository extends SettingsRepository {
  _FailingDraftRemoveSettingsRepository(super.db);

  int removeFailuresRemaining = 0;
  int draftRemoveCalls = 0;

  @override
  Future<void> remove(String key, {DateTime? at, bool permanent = false}) {
    if (key.startsWith(kDanceEditorDraftKeyPrefix)) {
      draftRemoveCalls++;
      if (removeFailuresRemaining > 0) {
        removeFailuresRemaining--;
        return Future.error(StateError('injected draft remove failure'));
      }
    }
    return super.remove(key, at: at, permanent: permanent);
  }
}

/// Android 14's kind of text scaling at 200%: body sizes double, while a
/// size of 100 or more grows by only a tenth.
class _NonlinearTextScaler extends TextScaler {
  const _NonlinearTextScaler();

  @override
  double scale(double fontSize) =>
      fontSize >= 100 ? fontSize * 1.1 : fontSize * 2;

  @override
  // The linear equivalent the framework asks for in a few places.
  double get textScaleFactor => 2;
}

/// Opens the [field] name picker's list (`author`, `interpreter`, `tag`),
/// unless it is already open.
Future<void> _openPicker(WidgetTester tester, String field) async {
  if (find.byKey(ValueKey('$field-input')).evaluate().isNotEmpty) return;
  final closed = find.byKey(ValueKey('$field-field'));
  await tester.ensureVisible(closed);
  await tester.pumpAndSettle();
  await tester.tap(closed);
  await tester.pumpAndSettle();
}

/// Closes the [field] name picker's list with its Done button.
Future<void> _closePicker(WidgetTester tester, String field) async {
  await tester.tap(find.byKey(ValueKey('$field-done')));
  await tester.pumpAndSettle();
}

/// Opens the [field] picker, types [query], checks the option keyed
/// [option] (an id, or `create:<name>`), and closes the list.
Future<void> _pick(
  WidgetTester tester,
  String field,
  String query,
  String option,
) async {
  await _openPicker(tester, field);
  await tester.enterText(find.byKey(ValueKey('$field-input')), query);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('$field-option-$option')));
  await tester.pumpAndSettle();
  await _closePicker(tester, field);
}

/// Unchecks [id] in the [field] picker, and closes the list.
Future<void> _unpick(WidgetTester tester, String field, String id) async {
  await _openPicker(tester, field);
  await tester.tap(find.byKey(ValueKey('$field-option-$id')));
  await tester.pumpAndSettle();
  await _closePicker(tester, field);
}

/// Opens the details of [id] from the [field] picker's edit button.
Future<void> _editPicked(WidgetTester tester, String field, String id) async {
  await _openPicker(tester, field);
  await tester.tap(find.byKey(ValueKey('$field-edit-$id')));
  await tester.pumpAndSettle();
}

/// The names the closed [field] picker reads, in order.
List<String> _pickedNames(WidgetTester tester, String field) {
  final text = tester
      .widget<Text>(
        find.descendant(
          of: find.byKey(ValueKey('$field-field')),
          matching: find.byKey(ValueKey('$field-names')),
        ),
      )
      .data!;
  return text.isEmpty ? const [] : text.split(', ');
}
