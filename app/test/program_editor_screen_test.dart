import 'dart:async';
import 'dart:io';

import 'package:compendium_app/src/widgets/app_snack_bar_action.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart' show testFigure;
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:printing/printing.dart' show LayoutCallback;

import 'package:compendium_app/src/data/undo_prompt_duration_scope.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/confirm_before_delete_scope.dart';
import 'package:compendium_app/src/data/mark_all_sets_status_scope.dart';
import 'package:compendium_app/src/data/dialect_library_controller.dart';
import 'package:compendium_app/src/data/dialect_library_scope.dart';
import 'package:compendium_app/src/diagnostics/crash_reporter.dart';
import 'package:compendium_app/src/diagnostics/error_log.dart';
import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/data/program_templates.dart';
import 'package:compendium_app/src/data/online_search.dart';
import 'package:compendium_app/src/data/program_auto_commit_scope.dart';
import 'package:compendium_app/src/data/repeated_dance_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/search/dance_detail_data.dart';
import 'package:compendium_app/src/screens/program_editor_screen.dart';
import 'package:compendium_app/src/widgets/app_bar_text_action.dart';
import 'package:compendium_app/src/widgets/app_shortcuts.dart'
    show SaveIntent, appShortcuts;
import 'package:compendium_app/src/widgets/collection_picker.dart';
import 'package:compendium_app/src/widgets/online_result_tile.dart';
import 'package:compendium_app/src/widgets/online_search_toggle.dart';
import 'package:compendium_app/src/widgets/picker_suggestions.dart';
import 'package:compendium_app/src/widgets/program_export_menu.dart'
    show PdfLayouter, ProgramExportMenu;
import 'package:compendium_app/src/widgets/program_slot_list_editor.dart';

import 'support/program_template_seed.dart';
import 'support/dropdown.dart';
import 'support/test_repositories.dart';
import 'support/l10n_harness.dart';
import 'support/pdf_probe.dart';

import 'package:compendium_app/src/theme/app_breakpoints.dart';

final _now = DateTime.utc(2026, 1, 1);

Dance _dance({
  required String id,
  required String title,
  List<Figure> figures = const [],
  List<String> authorIds = const [],
  List<String> tagIds = const [],
}) => Dance(
  id: id,
  title: title,
  authorIds: authorIds,
  tagIds: tagIds,
  form: DanceForm.contra,
  formation: const Formation(FormationShape.dupleImproper),
  status: DanceStatus.active,
  figures: figures,
  customFields: const [],
  hook: '',
  createdAt: _now,
  updatedAt: _now,
);

/// Pumps the builder in its full-screen (routed) shape with a wide surface so
/// the inline picker pane engages, an [ActiveDialectScope], and embedded
/// callbacks (so save/duplicate/delete don't pop the navigator during tests).
Future<void> _pumpBuilder(
  WidgetTester tester,
  CompendiumRepositories repos, {
  String? programId,
  bool autoCommit = false,
  bool markAllSetsStatus = true,
  RepeatedDanceHandling repeatedDances = RepeatedDanceHandling.add,
  void Function(String)? onSaved,
  VoidCallback? onDeleted,
  void Function(String)? onNavigateTo,
  OnlineSearchService? callersBoxOnline,
  OnlineSearchService? contraDbOnline,
  PdfLayouter? pdfLayouter,
  Size size = const Size(1200, 2000),
  Dialect? activeDialect,
  DialectsByForm? dialects,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final notifier = ValueNotifier<Dialect>(activeDialect ?? Dialect.larksRobins);
  addTearDown(notifier.dispose);
  final byForm = dialects == null ? null : ValueNotifier(dialects);
  if (byForm != null) addTearDown(byForm.dispose);
  final autoCommitNotifier = ValueNotifier<bool>(autoCommit);
  addTearDown(autoCommitNotifier.dispose);
  final markAllSetsStatusNotifier = ValueNotifier<bool>(markAllSetsStatus);
  addTearDown(markAllSetsStatusNotifier.dispose);
  final repeatedDancesNotifier = ValueNotifier(repeatedDances);
  addTearDown(repeatedDancesNotifier.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: _dialectScope(
          notifier,
          byForm,
          ProgramAutoCommitScope(
            notifier: autoCommitNotifier,
            child: MarkAllSetsStatusScope(
              notifier: markAllSetsStatusNotifier,
              child: RepeatedDanceScope(
                notifier: repeatedDancesNotifier,
                child: _saveShortcuts(child!),
              ),
            ),
          ),
        ),
      ),
      home: ProgramEditorScreen(
        programId: programId,
        onSaved: onSaved ?? (_) {},
        onDeleted: onDeleted,
        onNavigateTo: onNavigateTo,
        callersBoxOnline: callersBoxOnline,
        contraDbOnline: contraDbOnline,
        pdfLayouter: pdfLayouter,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Binds the app's own Ctrl/Cmd-S keys from [appShortcuts] to [SaveIntent],
/// as the root `MaterialApp` does, so a test can press the real keys.
Widget _saveShortcuts(Widget child) => Shortcuts(
  shortcuts: {
    for (final entry in appShortcuts.entries)
      if (entry.value is SaveIntent) entry.key: entry.value,
  },
  child: child,
);

/// Scrolls [finder]'s widget into view, like `tester.ensureVisible`, but moves
/// each enclosing scrollable only as far as it must, and pumps a frame after.
///
/// `tester.ensureVisible` aligns the widget's leading edge with the start of
/// *every* scrollable around it, the editor's Editor/Matrix [TabBarView]
/// included. On the two-pane layout the inline picker fills the right half of
/// the page, so revealing anything in it slides that view more than half a page
/// sideways, and the view settles on the Matrix tab: the Editor tab, with the
/// picker and its open search panel, is then no longer built.
///
/// Two passes, because each policy scrolls one way only: `keepVisibleAtEnd`
/// brings up a widget below the view, then `keepVisibleAtStart` brings down
/// one above it (and keeps the top of a widget taller than the view).
Future<void> _reveal(WidgetTester tester, Finder finder) async {
  for (final policy in const [
    ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    ScrollPositionAlignmentPolicy.keepVisibleAtStart,
  ]) {
    await Scrollable.ensureVisible(
      tester.element(finder),
      alignmentPolicy: policy,
    );
    await tester.pump();
  }
}

/// One dialect for every form from [notifier], or each form's own from
/// [byForm] when given.
Widget _dialectScope(
  ValueNotifier<Dialect> notifier,
  ValueNotifier<DialectsByForm>? byForm,
  Widget child,
) => byForm == null
    ? ActiveDialectScope(notifier: notifier, child: child)
    : ActiveDialectScope.byForm(dialects: byForm, child: child);

/// Opens the collapsed Tier 2 metadata drawer when a test needs its fields.
/// Repeated calls are safe, which keeps tests focused on their actual action.
Future<void> _expandMoreDetails(WidgetTester tester) async {
  final tile = tester.widget<ExpansionTile>(
    find.byKey(const ValueKey('program-more-details-tile')),
  );
  if (!tile.controller!.isExpanded) {
    await tester.tap(find.text('More details'));
    await tester.pumpAndSettle();
  }
}

class _ProgramOnlineService implements OnlineSearchService {
  @override
  OnlineSource get source => OnlineSource.callersBox;

  @override
  Future<List<OnlineSearchResultRow>> search(OnlineSearchQuery query) async => [
    const OnlineSearchResultRow(
      source: OnlineSource.callersBox,
      id: 'remote',
      name: 'Imported Dance',
      author: 'Imported Author',
      formation: 'Duple Improper',
    ),
  ];

  @override
  Future<OnlinePreview> loadPreview(
    CompendiumRepositories repos,
    OnlineSearchResultRow result, {
    DateTime? now,
    DedupeIndex? index,
  }) async {
    final dance = _dance(
      id: '',
      title: result.name,
      authorIds: const ['imported-author'],
    );
    return OnlinePreview(
      result: result,
      detail: DanceDetailData(
        dance: dance,
        authorNames: const ['Imported Author'],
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

  @override
  Future<OnlineImportResult> import(
    CompendiumRepositories repos,
    ImportRecordPlan plan, {
    DateTime? now,
    DedupeResolution? ambiguousResolution,
    List<String> defaultTagIds = const [],
  }) async {
    // ignore: unused_result
    await repos.choreographers.upsert(
      Choreographer(id: 'imported-author', name: 'Imported Author'),
    );
    await repos.dances.create(
      _dance(
        id: 'imported',
        title: 'Imported Dance',
        authorIds: const ['imported-author'],
        tagIds: defaultTagIds,
      ),
    );
    return const OnlineImportResult(
      kind: OnlineImportKind.created,
      title: 'Imported Dance',
      danceId: 'imported',
    );
  }
}

/// Every result is the dance `d1`, already in the collection.
class _OwnedProgramOnlineService extends _ProgramOnlineService {
  @override
  Future<OnlineImportResult> import(
    CompendiumRepositories repos,
    ImportRecordPlan plan, {
    DateTime? now,
    DedupeResolution? ambiguousResolution,
    List<String> defaultTagIds = const [],
  }) async => const OnlineImportResult(
    kind: OnlineImportKind.alreadyInCollection,
    title: 'Imported Dance',
    danceId: 'd1',
  );
}

class _QueuedProgramOnlineService extends _ProgramOnlineService {
  final committed = [Completer<void>(), Completer<void>()];
  final release = [Completer<void>(), Completer<void>()];
  var _importIndex = 0;

  @override
  Future<OnlineImportResult> import(
    CompendiumRepositories repos,
    ImportRecordPlan plan, {
    DateTime? now,
    DedupeResolution? ambiguousResolution,
    List<String> defaultTagIds = const [],
  }) async {
    final index = _importIndex++;
    final result = await super.import(
      repos,
      plan,
      now: now,
      ambiguousResolution: ambiguousResolution,
      defaultTagIds: defaultTagIds,
    );
    committed[index].complete();
    await release[index].future;
    return result;
  }
}

class _PreviewQueuedProgramOnlineService extends _ProgramOnlineService {
  final previewStarted = Completer<void>();
  final releasePreview = Completer<void>();

  @override
  Future<OnlinePreview> loadPreview(
    CompendiumRepositories repos,
    OnlineSearchResultRow result, {
    DateTime? now,
    DedupeIndex? index,
  }) async {
    previewStarted.complete();
    await releasePreview.future;
    return super.loadPreview(repos, result, now: now, index: index);
  }
}

class _TwoQueuedPreviewProgramOnlineService extends _ProgramOnlineService {
  final firstPreviewStarted = Completer<void>();
  final secondPreviewStarted = Completer<void>();
  final releaseSecondPreview = Completer<void>();

  @override
  Future<List<OnlineSearchResultRow>> search(OnlineSearchQuery query) async =>
      const [
        OnlineSearchResultRow(
          source: OnlineSource.callersBox,
          id: 'first',
          name: 'First Preview',
          author: 'Imported Author',
          formation: 'Duple Improper',
        ),
        OnlineSearchResultRow(
          source: OnlineSource.callersBox,
          id: 'second',
          name: 'Second Preview',
          author: 'Imported Author',
          formation: 'Duple Improper',
        ),
      ];

  @override
  Future<OnlinePreview> loadPreview(
    CompendiumRepositories repos,
    OnlineSearchResultRow result, {
    DateTime? now,
    DedupeIndex? index,
  }) async {
    if (result.id == 'first') {
      firstPreviewStarted.complete();
      return Completer<OnlinePreview>().future;
    }
    secondPreviewStarted.complete();
    await releaseSecondPreview.future;
    return super.loadPreview(repos, result, now: now, index: index);
  }
}

Future<void> _startInlineOnlineImport(WidgetTester tester) async {
  final picker = find.byKey(const ValueKey('inline-picker'));
  await tester.tap(
    find.descendant(
      of: picker,
      matching: find.byKey(const ValueKey('picker-online-search-enable')),
    ),
  );
  await tester.enterText(
    find.descendant(
      of: picker,
      matching: find.byKey(const ValueKey('picker-search')),
    ),
    'Imported Dance',
  );
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(of: picker, matching: find.byType(OnlineResultTile)),
  );
  await tester.pump();
}

Future<void> _pump(
  WidgetTester tester,
  CompendiumRepositories repos, {
  String? programId,
  void Function(String)? onSaved,
  VoidCallback? onDeleted,
  void Function(String)? onNavigateTo,
  DialectLibraryController? dialectLibrary,
  bool confirmBeforeDelete = false,
  ProgramTemplateChoice templateChoice =
      const ProgramTemplateChoice.useDefault(),
}) async {
  await tester.binding.setSurfaceSize(const Size(800, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final confirm = ValueNotifier<bool>(confirmBeforeDelete);
  addTearDown(confirm.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ConfirmBeforeDeleteScope(
          notifier: confirm,
          child: _saveShortcuts(
            dialectLibrary == null
                ? child!
                : DialectLibraryScope(
                    libraries: DialectLibraries.withContra(dialectLibrary),
                    child: child!,
                  ),
          ),
        ),
      ),
      home: ProgramEditorScreen(
        programId: programId,
        onSaved: onSaved,
        onDeleted: onDeleted,
        onNavigateTo: onNavigateTo,
        templateChoice: templateChoice,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Program _program({
  required String id,
  String title = 'Existing',
  DateTime? eventDate,
  String? venue,
  String? venueId,
  String? band,
  String? caller,
  String notes = '',
  ProgramStatus status = ProgramStatus.draft,
  int? payMinorUnits,
  String? payCurrency,
  List<ProgramSlot> slots = const [],
}) => Program(
  id: id,
  title: title,
  eventDate: eventDate,
  venue: venue,
  venueId: venueId,
  band: band,
  caller: caller,
  notes: notes,
  status: status,
  payMinorUnits: payMinorUnits,
  payCurrency: payCurrency,
  slots: slots,
  createdAt: _now,
  updatedAt: _now,
);

class _EditorHost extends StatefulWidget {
  const _EditorHost({required this.onResult, this.programId});

  final ValueChanged<Object?> onResult;
  final String? programId;

  @override
  State<_EditorHost> createState() => _EditorHostState();
}

class _EditorHostState extends State<_EditorHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final result = await Navigator.of(context).push<Object?>(
        MaterialPageRoute<Object?>(
          builder: (_) => ProgramEditorScreen(programId: widget.programId),
        ),
      );
      if (mounted) widget.onResult(result);
    });
  }

  @override
  Widget build(BuildContext context) =>
      const SizedBox(key: ValueKey('editor-sentinel'));
}

void main() {
  testWidgets('revealing something in the wide-layout picker brings it into '
      'view and keeps the Editor tab, above or below the view', (tester) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'Workshop'));
    for (var i = 0; i < 40; i++) {
      await repos.dances.create(
        _dance(id: 'd$i', title: 'Dance $i', tagIds: const ['t1']),
      );
    }
    await _pumpBuilder(tester, repos, size: const Size(1200, 700));
    final picker = find.byKey(const ValueKey('inline-picker'));
    Finder inPicker(Finder f) => find.descendant(of: picker, matching: f);
    final tabs = tester.widget<TabBar>(find.byType(TabBar)).controller!;
    expect(tabs.index, 0);
    final filters = inPicker(
      find.byKey(const ValueKey('picker-filters-panel')),
    );
    await tester.tap(filters);
    await tester.pumpAndSettle();
    final list = inPicker(
      find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    ).first; // The results list; any scroller in a panel is inside it.
    final position = tester.state<ScrollableState>(list).position;
    final view = tester.getRect(list);

    Future<void> expectRevealed(Finder target) async {
      await _reveal(tester, target);
      await tester.pumpAndSettle();
      expect(tabs.index, 0, reason: 'still on the Editor tab');
      final shown = tester.getRect(target);
      expect(shown.top, greaterThanOrEqualTo(view.top));
      expect(shown.bottom, lessThanOrEqualTo(view.bottom));
    }

    // Above the view: the open panel's tag, scrolled just past the top edge
    // (still built, inside the list's cache extent).
    final tag = inPicker(
      find.byKey(const ValueKey('tag-t1'), skipOffstage: false),
    );
    position.jumpTo(tester.getRect(tag).bottom - view.top);
    await tester.pumpAndSettle();
    expect(tester.getRect(tag).bottom, lessThanOrEqualTo(view.top));
    await expectRevealed(tag);

    // Below the view: the first dance tile that runs past its bottom edge, with
    // the panel closed so the tiles start on screen.
    await _reveal(tester, filters);
    await tester.tap(filters);
    await tester.pumpAndSettle();
    position.jumpTo(0);
    await tester.pumpAndSettle();
    final below =
        [
          for (var i = 0; i < 40; i++)
            inPicker(
              find.byKey(ValueKey('picker-tile-d$i'), skipOffstage: false),
            ),
        ].firstWhere(
          (tile) =>
              tile.evaluate().isNotEmpty &&
              tester.getRect(tile).bottom > view.bottom,
        );
    await expectRevealed(below);
  });

  testWidgets('adding dances: the picker names each filter as a chip, and a '
      'chip removes only its own (#3087)', (tester) async {
    final repos = openTestRepositories();
    for (final (id, name) in [('t1', 'Workshop'), ('t2', 'Easy')]) {
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: id, name: name));
    }
    await repos.dances.create(
      _dance(id: 'both', title: 'Both Tags', tagIds: const ['t1', 't2']),
    );
    await repos.dances.create(
      _dance(id: 'easy', title: 'Easy Only', tagIds: const ['t2']),
    );
    await repos.dances.create(_dance(id: 'none', title: 'No Tags'));
    await _pumpBuilder(tester, repos);
    final picker = find.byKey(const ValueKey('inline-picker'));
    Finder inPicker(Finder f) => find.descendant(of: picker, matching: f);
    Set<String> listed() => {
      for (final id in ['both', 'easy', 'none'])
        if (inPicker(
          find.byKey(ValueKey('picker-tile-$id')),
        ).evaluate().isNotEmpty)
          id,
    };
    expect(listed(), {'both', 'easy', 'none'});

    final filters = inPicker(
      find.byKey(const ValueKey('picker-filters-panel')),
    );
    await tester.tap(filters);
    await tester.pumpAndSettle();
    for (final id in ['t1', 't2']) {
      final tag = inPicker(find.byKey(ValueKey('tag-$id')));
      await _reveal(tester, tag);
      await tester.tap(tag);
      await tester.pumpAndSettle();
    }
    await _reveal(tester, filters);
    await tester.tap(filters);
    await tester.pumpAndSettle();
    expect(listed(), {'both'});
    expect(inPicker(find.text('Filters · 2')), findsOneWidget);
    expect(inPicker(find.text('Tag: Workshop')), findsOneWidget);
    expect(inPicker(find.text('Tag: Easy')), findsOneWidget);

    await tester.tap(inPicker(find.byKey(const ValueKey('criterion-tag-t1'))));
    await tester.pumpAndSettle();
    expect(listed(), {'both', 'easy'});
    expect(inPicker(find.text('Tag: Workshop')), findsNothing);
    expect(inPicker(find.text('Tag: Easy')), findsOneWidget);
    expect(inPicker(find.text('Filters · 1')), findsOneWidget);
  });

  testWidgets("a slot row shows Rae Fifer's dance with larks and robins", (
    tester,
  ) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.choreographers.upsert(
      Choreographer(id: 'c1', name: 'Rae Fifer'),
    );
    await repos.dances.create(
      _dance(id: 'd1', title: 'Some Dance', authorIds: ['c1']).copyWith(
        formation: const Formation(
          FormationShape.dupleImproper,
          detail: 'role1s on the left',
        ),
      ),
    );
    await repos.programs.create(
      _program(
        id: 'p1',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      repos,
      programId: 'p1',
      activeDialect: Dialect.leadsFollows,
    );

    expect(find.textContaining('larks on the left'), findsWidgets);
    expect(find.textContaining('leads on the left'), findsNothing);
  });

  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('Tier 2 event details start collapsed', (tester) async {
    final repos = openTestRepositories();
    await _pumpBuilder(tester, repos);

    expect(
      find.byKey(const ValueKey('program-more-details-tile')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('program-title')), findsOneWidget);
    expect(find.byKey(const ValueKey('pick-event-date')), findsOneWidget);
    expect(
      tester
          .widget<ExpansionTile>(
            find.byKey(const ValueKey('program-more-details-tile')),
          )
          .controller!
          .isExpanded,
      isFalse,
    );

    // Coloured like the dance editor's panels: no filled background.
    final tile = tester.widget<ExpansionTile>(
      find.byKey(const ValueKey('program-more-details-tile')),
    );
    expect(tile.backgroundColor, isNull);
    expect(tile.collapsedBackgroundColor, isNull);

    await _expandMoreDetails(tester);

    expect(
      tester
          .widget<ExpansionTile>(
            find.byKey(const ValueKey('program-more-details-tile')),
          )
          .controller!
          .isExpanded,
      isTrue,
    );
    expect(find.byKey(const ValueKey('program-venue')), findsOneWidget);
    expect(find.byKey(const ValueKey('program-band')), findsOneWidget);
    expect(find.byKey(const ValueKey('program-caller')), findsOneWidget);
    expect(find.byKey(const ValueKey('program-dancer-level')), findsOneWidget);
    expect(find.byKey(const ValueKey('program-notes')), findsOneWidget);
    expect(find.byKey(const ValueKey('program-status')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('program-hide-alternates')),
      findsOneWidget,
    );

    await tester.tap(find.text('More details'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ExpansionTile>(
            find.byKey(const ValueKey('program-more-details-tile')),
          )
          .controller!
          .isExpanded,
      isFalse,
    );
  });

  testWidgets('create requires a title', (tester) async {
    final repos = openTestRepositories();
    await _pump(tester, repos);

    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    expect(find.text('A title is required.'), findsOneWidget);
    expect(await repos.programs.listAll(), isEmpty);
  });

  testWidgets('missing program shows the no-longer-exists message', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pump(tester, repos, programId: 'does-not-exist');

    // The editor stores a language-neutral sentinel (not the resolved string)
    // for the missing case and resolves the message at build time, so a live
    // locale switch would re-localise it. In English it renders unchanged.
    expect(find.text('This program no longer exists.'), findsOneWidget);
  });

  testWidgets('create persists a new program', (tester) async {
    final repos = openTestRepositories();
    String? savedId;
    await _pump(tester, repos, onSaved: (id) => savedId = id);

    await tester.enterText(
      find.byKey(const ValueKey('program-title')),
      'Barn Dance',
    );
    await _expandMoreDetails(tester);
    await tester.enterText(
      find.byKey(const ValueKey('program-venue')),
      'The Grange',
    );
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    expect(savedId, isNotNull);
    final saved = await repos.programs.getById(savedId!);
    expect(saved!.title, 'Barn Dance');
    expect(saved.venue, 'The Grange');
    expect(saved.status, ProgramStatus.draft);
  });

  testWidgets('clean Back after auto-create returns the persisted id', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final autoCommit = ValueNotifier(true);
    final results = <Object?>[];
    addTearDown(autoCommit.dispose);
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: ProgramAutoCommitScope(notifier: autoCommit, child: child!),
        ),
        home: _EditorHost(onResult: results.add),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('program-title')),
      'Back selects me',
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    final id = (await repos.programs.listAll()).single.id;

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(results, [id]);
  });

  testWidgets('edit updates existing metadata', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(id: 'p1', title: 'Before', venue: 'Old Hall'),
    );
    await _pump(tester, repos, programId: 'p1', onSaved: (_) {});

    await tester.enterText(
      find.byKey(const ValueKey('program-title')),
      'After',
    );
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final updated = await repos.programs.getById('p1');
    expect(updated!.title, 'After');
    expect(updated.venue, 'Old Hall');
  });

  testWidgets('toggling "Hide alternates" persists the flag', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    await _pump(tester, repos, programId: 'p1', onSaved: (_) {});

    await _expandMoreDetails(tester);
    final toggle = find.byKey(const ValueKey('program-hide-alternates'));
    await _reveal(tester, toggle);
    await tester.pumpAndSettle();
    // Default is off.
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final updated = await repos.programs.getById('p1');
    expect(updated!.hideAlternates, isTrue);
  });

  testWidgets('saving keeps a dialectName the editor does not edit '
      '(issue #1554)', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(id: 'p1', title: 'Night').copyWith(dialectName: 'Leads/Follows'),
    );
    await _pump(tester, repos, programId: 'p1', onSaved: (_) {});

    await tester.enterText(
      find.byKey(const ValueKey('program-title')),
      'Renamed',
    );
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = await repos.programs.getById('p1');
    expect(saved!.title, 'Renamed');
    expect(saved.dialectName, 'Leads/Follows');
  });

  group('program dialect picker (issue #1554)', () {
    Future<DialectLibraryController> library(
      CompendiumRepositories repos,
    ) async {
      await repos.ensureMigrated();
      final controller = DialectLibraryController(repos.settings);
      await controller.load();
      await controller.upsert(Dialect.leadsFollows.copyWith(name: 'Mine'));
      addTearDown(controller.dispose);
      return controller;
    }

    Future<void> openPicker(WidgetTester tester) async {
      await _expandMoreDetails(tester);
      final field = find.byKey(const ValueKey('program-dialect'));
      await _reveal(tester, field);
      await tester.pumpAndSettle();
      await tester.tap(field);
      await tester.pumpAndSettle();
    }

    testWidgets('offers "use app dialect" plus every library dialect, saves a '
        'choice and clears it again', (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Night'));
      await _pump(
        tester,
        repos,
        programId: 'p1',
        onSaved: (_) {},
        dialectLibrary: await library(repos),
      );

      await openPicker(tester);
      // Nothing typed freehand: the options are the app-dialect entry and the
      // library (presets + the custom 'Mine').
      expect(
        find.byKey(const ValueKey('program-dialect-use-app')),
        findsWidgets,
      );
      for (final name in [for (final d in Dialect.presets) d.name, 'Mine']) {
        expect(
          find.byKey(ValueKey('program-dialect-option:$name')),
          findsWidgets,
          reason: name,
        );
      }
      // The picker offers valid input only: typing narrows the list, and a
      // name that matches no dialect is not taken as one.
      final field = find.byKey(const ValueKey('program-dialect'));
      await tester.enterText(field, 'No such dialect');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('program-dialect-option:Mine')),
        findsNothing,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(dropdownShown(tester, field), 'Use app dialect');
      await openPicker(tester);
      await tester.tap(
        find.byKey(const ValueKey('program-dialect-option:Mine')).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();
      expect((await repos.programs.getById('p1'))!.dialectName, 'Mine');

      await openPicker(tester);
      await tester.tap(
        find.byKey(const ValueKey('program-dialect-use-app')).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();
      expect((await repos.programs.getById('p1'))!.dialectName, isNull);
    });

    testWidgets('a stored name that matches no dialect shows as unavailable '
        'and is kept on save', (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(
        _program(id: 'p1', title: 'Night').copyWith(dialectName: 'Gone'),
      );
      await _pump(
        tester,
        repos,
        programId: 'p1',
        onSaved: (_) {},
        dialectLibrary: await library(repos),
      );

      await _expandMoreDetails(tester);
      await _reveal(tester, find.byKey(const ValueKey('program-dialect')));
      await tester.pumpAndSettle();
      expect(find.text('Gone (unavailable)'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Renamed',
      );
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();
      final saved = await repos.programs.getById('p1');
      expect(saved!.title, 'Renamed');
      expect(saved.dialectName, 'Gone', reason: 'not cleared by a save');
    });
  });

  testWidgets('expanded Tier 2 metadata persists on save', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    await _pump(tester, repos, programId: 'p1', onSaved: (_) {});

    await _expandMoreDetails(tester);
    await tester.enterText(
      find.byKey(const ValueKey('program-venue')),
      'Grange Hall',
    );
    await tester.enterText(
      find.byKey(const ValueKey('program-band')),
      'The Fiddleheads',
    );
    await tester.enterText(
      find.byKey(const ValueKey('program-caller')),
      'Alex Caller',
    );
    await tester.enterText(
      find.byKey(const ValueKey('program-dancer-level')),
      'All welcome',
    );
    await tester.enterText(
      find.byKey(const ValueKey('program-notes')),
      'Doors at seven.',
    );
    await tester.tap(find.byKey(const ValueKey('program-status')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finalized').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('program-hide-alternates')));
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = await repos.programs.getById('p1');
    expect(saved!.venue, 'Grange Hall');
    expect(saved.band, 'The Fiddleheads');
    expect(saved.caller, 'Alex Caller');
    expect(saved.dancerLevel, 'All welcome');
    expect(saved.notes, 'Doors at seven.');
    expect(saved.status, ProgramStatus.finalized);
    expect(saved.hideAlternates, isTrue);
  });

  group('pay (issue #1418)', () {
    Future<void> saveAndRead(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();
    }

    testWidgets('amount and currency save as minor units and reload', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Night'));
      await _pump(tester, repos, programId: 'p1', onSaved: (_) {});

      await _expandMoreDetails(tester);
      await tester.enterText(
        find.byKey(const ValueKey('program-pay')),
        '250.5',
      );
      final currency = find.byKey(const ValueKey('program-pay-currency'));
      expect(dropdownShown(tester, currency), 'USD');
      await pickDropdownEntry(tester, currency, 'EUR');
      await saveAndRead(tester);

      final saved = await repos.programs.getById('p1');
      expect(saved!.payMinorUnits, 25050);
      expect(saved.payCurrency, 'EUR');

      // Reopen: the stored value is shown back in decimal form.
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, repos, programId: 'p1', onSaved: (_) {});
      await _expandMoreDetails(tester);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('program-pay')))
            .controller!
            .text,
        '250.50',
      );
      expect(
        dropdownShown(
          tester,
          find.byKey(const ValueKey('program-pay-currency')),
        ),
        'EUR',
      );
    });

    testWidgets('an amount typed with a decimal comma saves', (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Night'));
      await _pump(tester, repos, programId: 'p1', onSaved: (_) {});

      await _expandMoreDetails(tester);
      await tester.enterText(
        find.byKey(const ValueKey('program-pay')),
        '1.250,50',
      );
      await tester.pump();
      expect(find.textContaining('Enter an amount like'), findsNothing);
      await saveAndRead(tester);

      final saved = await repos.programs.getById('p1');
      expect(saved!.payMinorUnits, 125050);
    });

    testWidgets('clearing the amount clears the stored pay', (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          payMinorUnits: 30000,
          payCurrency: 'USD',
        ),
      );
      await _pump(tester, repos, programId: 'p1', onSaved: (_) {});

      await _expandMoreDetails(tester);
      await tester.enterText(find.byKey(const ValueKey('program-pay')), '');
      await saveAndRead(tester);

      final saved = await repos.programs.getById('p1');
      expect(saved!.payMinorUnits, isNull);
      expect(saved.payCurrency, isNull);
    });

    testWidgets('an untouched pay survives an unrelated save', (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          payMinorUnits: 5000,
          payCurrency: 'JPY',
        ),
      );
      await _pump(tester, repos, programId: 'p1', onSaved: (_) {});
      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Renamed',
      );
      await saveAndRead(tester);

      final saved = await repos.programs.getById('p1');
      expect(saved!.title, 'Renamed');
      expect(saved.payMinorUnits, 5000);
      expect(saved.payCurrency, 'JPY');
    });

    testWidgets('invalid amount shows an error and blocks the save', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          payMinorUnits: 1000,
          payCurrency: 'USD',
        ),
      );
      await _pump(tester, repos, programId: 'p1', onSaved: (_) {});

      await _expandMoreDetails(tester);
      await tester.enterText(find.byKey(const ValueKey('program-pay')), 'lots');
      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Renamed',
      );
      await saveAndRead(tester);

      expect(
        find.text('Enter an amount like 250 or 250.50 in this currency.'),
        findsOneWidget,
      );
      final saved = await repos.programs.getById('p1');
      expect(saved!.title, 'Night', reason: 'nothing saved');
      expect(saved.payMinorUnits, 1000);
    });

    testWidgets('auto-commit never persists the fallback for an invalid '
        'amount, and keeps the typed text recoverable', (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          payMinorUnits: 1000,
          payCurrency: 'USD',
        ),
      );
      await _pumpBuilder(tester, repos, programId: 'p1', autoCommit: true);

      await _expandMoreDetails(tester);
      await tester.enterText(find.byKey(const ValueKey('program-pay')), 'lots');
      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Renamed',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      final saved = await repos.programs.getById('p1');
      expect(saved!.title, 'Night', reason: 'nothing auto-committed');
      expect(saved.payMinorUnits, 1000);
      final draft = await repos.settings.get('program_editor_draft:p1');
      expect(draft, isNotNull, reason: 'recovery draft must survive');
      expect(draft, contains('lots'));
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('program-pay')))
            .controller!
            .text,
        'lots',
      );
    });

    testWidgets('persisted bulk Undo keeps an intervening invalid pay', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          payMinorUnits: 1000,
          payCurrency: 'USD',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(tester, repos, programId: 'p1', autoCommit: true);

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await _expandMoreDetails(tester);
      await tester.enterText(find.byKey(const ValueKey('program-pay')), 'lots');
      await tester.pump();
      await tester.tap(find.byType(AppSnackBarAction));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('program-pay')))
            .controller!
            .text,
        'lots',
      );
      final saved = await repos.programs.getById('p1');
      expect(saved!.slots.single.performedAt, isNull);
      expect(saved.payMinorUnits, 1000);
    });

    testWidgets('persisted bulk Undo keeps a pay edit made during the live '
        'read', (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.dances.create(
        _dance(id: 'd1', title: 'Newly Called'),
      );
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          payMinorUnits: 1000,
          payCurrency: 'USD',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await _expandMoreDetails(tester);
      delayed.programs.holdNextConditionalRollback();
      await tester.tap(find.byType(AppSnackBarAction));
      await delayed.programs.conditionalRollbackStarted;
      delayed.programs.holdNextRead();
      delayed.programs.releaseConditionalRollback();
      await delayed.programs.readStarted;

      await tester.enterText(find.byKey(const ValueKey('program-pay')), 'lots');
      await tester.pump();
      delayed.programs.releaseRead();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('program-pay')))
            .controller!
            .text,
        'lots',
      );
      expect((await delayed.repos.programs.getById('p1'))!.payMinorUnits, 1000);
    });

    testWidgets(
      'invalid amount in a collapsed drawer opens it with the error',
      (tester) async {
        final repos = openTestRepositories();
        await repos.programs.create(_program(id: 'p1', title: 'Night'));
        await _pump(tester, repos, programId: 'p1', onSaved: (_) {});
        await _expandMoreDetails(tester);
        await tester.enterText(
          find.byKey(const ValueKey('program-pay')),
          '1.234',
        );
        // Collapse the drawer again, then save.
        await tester.tap(find.text('More details'));
        await tester.pumpAndSettle();
        await saveAndRead(tester);

        expect(find.byKey(const ValueKey('program-pay')), findsOneWidget);
        expect(
          find.text('Enter an amount like 250 or 250.50 in this currency.'),
          findsOneWidget,
        );
        expect((await repos.programs.getById('p1'))!.payMinorUnits, isNull);
      },
    );
  });

  testWidgets('clearing venue and event date persists as null', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Has Meta',
        eventDate: DateTime.utc(2026, 4, 4),
        venue: 'Somewhere',
      ),
    );
    await _pump(tester, repos, programId: 'p1', onSaved: (_) {});

    // Clear event date via the clear button.
    await tester.tap(find.byKey(const ValueKey('clear-event-date')));
    await tester.pumpAndSettle();
    // Clear venue text.
    await _expandMoreDetails(tester);
    await tester.enterText(find.byKey(const ValueKey('program-venue')), '');
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final updated = await repos.programs.getById('p1');
    expect(updated!.eventDate, isNull);
    expect(updated.venue, isNull);
  });

  testWidgets('duplicate creates a copy, taking nothing from the Default '
      'template (#2337)', (tester) async {
    final repos = openTestRepositories();
    await seedDefaultProgramTemplate(repos);
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Original',
        slots: [ProgramSlot(id: 's1', position: 0, text: 'Own note')],
      ),
    );
    String? navigatedTo;
    await _pump(
      tester,
      repos,
      programId: 'p1',
      onNavigateTo: (id) => navigatedTo = id,
    );

    await tester.tap(find.byKey(const ValueKey('duplicate-program')));
    await tester.pumpAndSettle();

    expect(navigatedTo, isNotNull);
    expect(navigatedTo, isNot('p1'));
    final all = await repos.programs.listAll();
    expect(all, hasLength(2));
    expect(all.map((p) => p.title), contains('Original (copy)'));
    final copy = all.singleWhere((p) => p.id == navigatedTo);
    expect(copy.slots.map((slot) => slot.text), ['Own note']);
    expect(hasSeededTemplateSlot(copy), isFalse);
  });

  testWidgets('delete with confirm ON names the dances that lose their calling '
      'history (LIFE-6)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chorus Jig'));
    await repos.dances.create(_dance(id: 'd2', title: 'Hulls Victory'));
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Doomed',
        status: ProgramStatus.draft,
        slots: [
          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
        ],
        createdAt: _now,
        updatedAt: _now,
      ),
    );
    await _pump(tester, repos, programId: 'p1', confirmBeforeDelete: true);

    await tester.tap(find.byKey(const ValueKey('delete-program')));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('2 dances will lose this program'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('confirm-delete-cancel')));
    await tester.pumpAndSettle();
    expect(await repos.programs.listAll(), hasLength(1));
  });

  testWidgets('delete soft-deletes and calls onDeleted', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', title: 'Doomed'));
    var deleted = false;
    await _pump(
      tester,
      repos,
      programId: 'p1',
      onDeleted: () => deleted = true,
    );

    await tester.tap(find.byKey(const ValueKey('delete-program')));
    await tester.pumpAndSettle();

    expect(deleted, isTrue);
    expect(await repos.programs.listAll(), isEmpty);
    expect(await repos.programs.getById('p1', includeDeleted: true), isNotNull);
  });

  testWidgets('delete saves unsaved edits first, so Undo brings them back '
      '(LIFE-14)', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', title: 'Doomed'));
    await _pump(tester, repos, programId: 'p1', onDeleted: () {});

    await tester.enterText(
      find.byKey(const ValueKey('program-title')),
      'Doomed, revised',
    );
    await tester.tap(find.byKey(const ValueKey('insert-break-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('delete-program')));
    await tester.pumpAndSettle();

    final trashed = (await repos.programs.getById('p1', includeDeleted: true))!;
    expect(trashed.deletedAt, isNotNull);
    expect(trashed.title, 'Doomed, revised');
    expect(trashed.slots, hasLength(1));
    expect(find.text('"Doomed, revised" deleted.'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    final restored = (await repos.programs.getById('p1'))!;
    expect(restored.title, 'Doomed, revised');
    expect(restored.slots.single.text, isNotNull);
  });

  testWidgets('delete with a blank title saves the other edits under the '
      'stored title (LIFE-14)', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', title: 'Doomed'));
    await _pump(tester, repos, programId: 'p1', onDeleted: () {});

    await tester.enterText(find.byKey(const ValueKey('program-title')), '');
    await tester.tap(find.byKey(const ValueKey('insert-break-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('delete-program')));
    await tester.pumpAndSettle();

    final trashed = (await repos.programs.getById('p1', includeDeleted: true))!;
    expect(trashed.deletedAt, isNotNull);
    expect(trashed.title, 'Doomed');
    expect(trashed.slots, hasLength(1));
  });

  testWidgets(
    'a second tap on delete while the first write is in flight is ignored',
    (tester) async {
      // Re-entrancy guard on `_delete`, mirroring `_saving`. Without it both
      // taps run: two soft-deletes and two `onDeleted` callbacks (two pops in
      // routed mode). Gate `softDelete` so the window is deterministic.
      final db = openWidgetTestDatabase();
      final programs = _GatedProgramRepository(db);
      final repos = CompendiumRepositories(
        db,
        contraTaxonomy,
        programs: programs,
      );
      await repos.programs.create(_program(id: 'p1', title: 'Doomed'));
      var deletedCalls = 0;
      await _pump(
        tester,
        repos,
        programId: 'p1',
        onDeleted: () => deletedCalls++,
      );

      final delete = find.byKey(const ValueKey('delete-program'));
      await tester.tap(delete);
      await tester.pump();
      // Let the queued auto-commit tail settle so the soft-delete has started.
      await tester.pump();
      expect(programs.softDeleteCalls, 1);
      await tester.tap(delete, warnIfMissed: false);
      await tester.pump();
      await tester.pump();

      programs.release();
      await tester.pumpAndSettle();

      expect(programs.softDeleteCalls, 1);
      expect(deletedCalls, 1);
      expect(tester.takeException(), isNull);
    },
  );

  // --- Phase 4.2 builder -----------------------------------------------------

  testWidgets('adds a dance slot from the inline picker', (tester) async {
    final repos = openTestRepositories();
    String? savedId;
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    await _pumpBuilder(
      tester,
      repos,
      programId: 'p1',
      onSaved: (id) => savedId = id,
    );

    await tester.tap(find.byKey(const ValueKey('picker-add-d1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('slot-d1-title')), findsNothing);
    // The slot uses a minted uuid; assert via the title text instead.
    expect(find.text('Chase the Squirrel'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    expect(savedId, 'p1');
    final saved = await repos.programs.getById('p1');
    expect(saved!.slots, hasLength(1));
    expect(saved.slots.single.danceId, 'd1');
    expect(saved.slots.single.position, 0);
  });

  testWidgets('two-pane layout splits editor and picker evenly', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    const surface = Size(1200, 2000);
    await _pumpBuilder(tester, repos, programId: 'p1', size: surface);

    final pickerFinder = find.byKey(const ValueKey('inline-picker'));
    expect(pickerFinder, findsOneWidget);

    final pickerWidth = tester.getSize(pickerFinder).width;
    final dividerWidth = tester.getSize(find.byType(VerticalDivider)).width;
    // Two equal-flex Expanded panes share the surface minus the divider.
    final expectedPaneWidth = (surface.width - dividerWidth) / 2;
    expect(pickerWidth, closeTo(expectedPaneWidth, 2));
  });

  for (final (width, twoPane) in [
    (AppBreakpoints.split - 1, false),
    (AppBreakpoints.split, true),
  ]) {
    testWidgets('the inline picker follows the split width: '
        '${width.toInt()} px two-pane $twoPane', (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Night'));
      await _pumpBuilder(
        tester,
        repos,
        programId: 'p1',
        size: Size(width, 1400),
      );
      expect(
        find.byKey(const ValueKey('inline-picker')),
        twoPane ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets(
    'holding a saved picker result temporarily previews it in editor pane',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.programs.create(_program(id: 'p1', title: 'Night'));
      await _pumpBuilder(
        tester,
        repos,
        programId: 'p1',
        size: const Size(1200, 2000),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('picker-tile-d1'))),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byKey(const ValueKey('program-preview-d1')), findsOneWidget);

      await gesture.up();
      await tester.pump();
      expect(find.byKey(const ValueKey('program-preview-d1')), findsNothing);
    },
  );

  testWidgets('closing a wide dance preview stays in the program editor', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
      ),
    );
    final results = <Object?>[];
    final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
    addTearDown(dialect.dispose);
    await tester.binding.setSurfaceSize(const Size(1200, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(notifier: dialect, child: child!),
        ),
        home: _EditorHost(onResult: results.add, programId: 'p1'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('slot-0-view-details')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('program-preview-d1')), findsOneWidget);
    expect(find.byKey(const ValueKey('program-preview-close')), findsNothing);
    expect(find.byKey(const ValueKey('dance-detail-close')), findsOneWidget);
    expect(find.byKey(const ValueKey('reimport-dance')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('dance-detail-close')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('program-preview-d1')), findsNothing);
    expect(find.byKey(const ValueKey('program-title')), findsOneWidget);
    expect(find.byKey(const ValueKey('editor-sentinel')), findsNothing);
    expect(results, isEmpty);
  });

  testWidgets(
    'holding a dance slot in compact layout opens read-only details',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(
        tester,
        repos,
        programId: 'p1',
        size: const Size(600, 2000),
      );

      await tester.longPress(find.byKey(const ValueKey('slot-s1-title')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('program-preview-sheet-d1')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('edit-dance')), findsNothing);
      expect(find.byKey(const ValueKey('reimport-dance')), findsOneWidget);
    },
  );

  testWidgets(
    'ending an older online hold does not clear a newer loading preview',
    (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Night'));
      final online = _TwoQueuedPreviewProgramOnlineService();
      await _pumpBuilder(
        tester,
        repos,
        programId: 'p1',
        callersBoxOnline: online,
        size: const Size(1200, 2000),
      );

      final picker = find.byKey(const ValueKey('inline-picker'));
      await tester.tap(
        find.descendant(
          of: picker,
          matching: find.byKey(const ValueKey('picker-online-search-enable')),
        ),
      );
      await tester.enterText(
        find.descendant(
          of: picker,
          matching: find.byKey(const ValueKey('picker-search')),
        ),
        'Preview',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      final first = await tester.startGesture(
        tester.getCenter(
          find.byKey(const ValueKey('picker-online-result-callersBox-first')),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await online.firstPreviewStarted.future;

      final second = await tester.startGesture(
        tester.getCenter(
          find.byKey(const ValueKey('picker-online-result-callersBox-second')),
        ),
        pointer: 2,
      );
      await tester.pump(const Duration(milliseconds: 600));
      await online.secondPreviewStarted.future;

      await first.up();
      online.releaseSecondPreview.complete();
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('program-online-preview-callersBox-second')),
        findsOneWidget,
      );
      await second.up();
    },
  );

  testWidgets('persistent online preview stays dismissible while loading', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    final online = _PreviewQueuedProgramOnlineService();
    await _pumpBuilder(
      tester,
      repos,
      programId: 'p1',
      callersBoxOnline: online,
      size: const Size(1200, 2000),
    );

    final picker = find.byKey(const ValueKey('inline-picker'));
    await tester.tap(
      find.descendant(
        of: picker,
        matching: find.byKey(const ValueKey('picker-online-search-enable')),
      ),
    );
    await tester.enterText(
      find.descendant(
        of: picker,
        matching: find.byKey(const ValueKey('picker-search')),
      ),
      'Imported Dance',
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('picker-online-details-callersBox-remote')),
    );
    await online.previewStarted.future;
    await tester.pump();

    expect(find.byKey(const ValueKey('program-preview-close')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('program-preview-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('inline-picker')), findsOneWidget);
  });

  testWidgets('adds a free-text slot', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('add-free-text-slot')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('free-text-slot-input')),
      'Break',
    );
    await tester.tap(find.byKey(const ValueKey('free-text-slot-add')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = await repos.programs.getById('p1');
    expect(saved!.slots, hasLength(1));
    expect(saved.slots.single.text, 'Break');
    expect(saved.slots.single.danceId, isNull);
  });

  testWidgets('free-text slot dialog: an outside tap keeps typed text', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    await _pumpBuilder(tester, repos, programId: 'p1');
    const input = ValueKey('free-text-slot-input');

    // Untouched, the barrier still closes it.
    await tester.tap(find.byKey(const ValueKey('add-free-text-slot')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byKey(input), findsNothing);

    await tester.tap(find.byKey(const ValueKey('add-free-text-slot')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(input), 'Potluck supper');
    await tester.pump();
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byKey(input), findsOneWidget);
    expect(find.text('Potluck supper'), findsOneWidget);
  });

  testWidgets('one-tap insert break adds a canonical break slot', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    await _pumpBuilder(tester, repos, programId: 'p1');

    // No dialog: a single tap appends the break with the canonical text the
    // half-derivation keys off, so the caller never hand-types "break".
    await tester.tap(find.byKey(const ValueKey('insert-break-slot')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = await repos.programs.getById('p1');
    expect(saved!.slots, hasLength(1));
    expect(saved.slots.single.text, Program.breakSlotText);
    expect(saved.slots.single.danceId, isNull);
    expect(saved.slots.single.isBreak, isTrue);
  });

  testWidgets('slot cards number primaries and mark alternates', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(id: 's0', position: 0, text: 'First'),
          ProgramSlot(id: 's1', position: 1, text: 'Alt of first', isAlt: true),
          ProgramSlot(id: 's2', position: 2, text: 'Second'),
        ],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    // Primaries carry 1-based running-order numbers; the alt in the middle is
    // grouped under its primary and shows "ALT", not its own number — so the
    // slot after it is #2, not #3.
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('slot-0-ordinal'))).data,
      '1',
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('slot-1-ordinal'))).data,
      'ALT',
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('slot-2-ordinal'))).data,
      '2',
    );
  });

  testWidgets('reorders slots via move-up keeping positions contiguous', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(id: 's0', position: 0, text: 'First'),
          ProgramSlot(id: 's1', position: 1, text: 'Second'),
        ],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('slot-1-move-up')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = await repos.programs.getById('p1');
    expect(saved!.slots.map((s) => s.text).toList(), ['Second', 'First']);
    expect(saved.slots.map((s) => s.position).toList(), [0, 1]);
  });

  // Issue #1270: the scissors button removes the slot. It is found by its
  // tooltip ("Cut …", kept by maintainer decision), not by key.
  testWidgets('scissors removes a slot and renumbers the rest (issue #1270)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(id: 's0', position: 0, text: 'First'),
          ProgramSlot(id: 's1', position: 1, text: 'Second'),
          ProgramSlot(id: 's2', position: 2, text: 'Third'),
        ],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byTooltip('Cut Second'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('slot-cut-banner')), findsNothing);
    // Renumbered in the builder's own state, before any save: every save path
    // renumbers again, so the persisted positions below cannot show this.
    expect(
      tester
          .widget<ProgramSlotListEditor>(find.byType(ProgramSlotListEditor))
          .slots
          .map((s) => s.position)
          .toList(),
      [0, 1],
    );

    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = await repos.programs.getById('p1');
    expect(saved!.slots.map((s) => s.text).toList(), ['First', 'Third']);
    expect(saved.slots.map((s) => s.position).toList(), [0, 1]);
  });

  // The report behind #1270: the same dance twice, scissors on the second.
  testWidgets('scissors on the second copy of a dance leaves the first '
      '(issue #1270)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Twice Called'));
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's1', position: 1, danceId: 'd1'),
        ],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byTooltip('Cut Twice Called').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = await repos.programs.getById('p1');
    expect(saved!.slots.map((s) => s.id).toList(), ['s0']);
    expect(saved.slots.single.position, 0);
  });

  testWidgets('scissors on the only slot leaves the empty state '
      '(issue #1270)', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's0', position: 0, text: 'Only')],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byTooltip('Cut Only'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('slots-empty')), findsOneWidget);
    // The shared empty state: a heading, and a body saying how to add a slot.
    expect(find.text('No slots yet'), findsOneWidget);
    expect(find.text('Add a dance or a note to get started.'), findsOneWidget);
  });

  // Removing a primary leaves its alternate first in the list; the editor's
  // total `_isAltAtIndex` must render that without throwing.
  testWidgets('scissors on a primary with an alternate leaves the alternate '
      '(issue #1270)', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(id: 's0', position: 0, text: 'Primary'),
          ProgramSlot(id: 's1', position: 1, text: 'Backup', isAlt: true),
          ProgramSlot(id: 's2', position: 2, text: 'Next'),
        ],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byTooltip('Cut Primary'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = await repos.programs.getById('p1');
    expect(saved!.slots.map((s) => s.text).toList(), ['Backup', 'Next']);
    expect(saved.slots.map((s) => s.position).toList(), [0, 1]);
  });

  testWidgets('toggling ALT indents the slot and persists isAlt', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(id: 's0', position: 0, text: 'Primary'),
          ProgramSlot(id: 's1', position: 1, text: 'Maybe'),
        ],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    expect(find.byKey(const ValueKey('slot-s1-alt-badge')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('slot-1-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as alternate'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('slot-s1-alt-badge')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = await repos.programs.getById('p1');
    expect(saved!.slots[1].isAlt, isTrue);
  });

  testWidgets('Swap with primary swaps a middle alternate with its nearest '
      'primary (#1236)', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(
            id: 'primary',
            position: 0,
            text: 'Primary',
            guestCaller: 'Original guest',
            danceMinutes: 8,
            performedAt: DateTime.utc(2026, 1, 1, 19),
          ),
          ProgramSlot(
            id: 'alternate-1',
            position: 1,
            text: 'Alternate 1',
            isAlt: true,
          ),
          ProgramSlot(
            id: 'alternate-2',
            position: 2,
            text: 'Alternate 2',
            isAlt: true,
          ),
          ProgramSlot(
            id: 'alternate-3',
            position: 3,
            text: 'Alternate 3',
            isAlt: true,
          ),
          ProgramSlot(id: 'next', position: 4, text: 'Next'),
        ],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('slot-2-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Swap with primary'));
    await tester.pumpAndSettle();

    final slots = tester
        .widget<ProgramSlotListEditor>(find.byType(ProgramSlotListEditor))
        .slots;
    expect(slots.map((slot) => slot.text).toList(), [
      'Alternate 2',
      'Alternate 1',
      'Primary',
      'Alternate 3',
      'Next',
    ]);
    expect(slots.map((slot) => slot.isAlt).toList(), [
      false,
      true,
      true,
      true,
      false,
    ]);
    expect(slots.map((slot) => slot.position).toList(), [0, 1, 2, 3, 4]);

    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = await repos.programs.getById('p1');
    expect(saved!.slots.map((slot) => slot.text).toList(), [
      'Alternate 2',
      'Alternate 1',
      'Primary',
      'Alternate 3',
      'Next',
    ]);
    expect(saved.slots.map((slot) => slot.isAlt).toList(), [
      false,
      true,
      true,
      true,
      false,
    ]);
    expect(saved.slots[2].guestCaller, 'Original guest');
    expect(saved.slots[2].danceMinutes, 8);
    expect(saved.slots[2].performedAt, DateTime.utc(2026, 1, 1, 19));
    expect(saved.slots.map((slot) => slot.position).toList(), [0, 1, 2, 3, 4]);
  });

  testWidgets('Swap with primary selects the nearest preceding primary', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(id: 'primary-1', position: 0, text: 'Primary 1'),
          ProgramSlot(
            id: 'alternate-1',
            position: 1,
            text: 'Alternate 1',
            isAlt: true,
          ),
          ProgramSlot(id: 'primary-2', position: 2, text: 'Primary 2'),
          ProgramSlot(
            id: 'alternate-2',
            position: 3,
            text: 'Alternate 2',
            isAlt: true,
          ),
          ProgramSlot(
            id: 'alternate-3',
            position: 4,
            text: 'Alternate 3',
            isAlt: true,
          ),
        ],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('slot-3-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Swap with primary'));
    await tester.pumpAndSettle();

    final slots = tester
        .widget<ProgramSlotListEditor>(find.byType(ProgramSlotListEditor))
        .slots;
    expect(slots.map((slot) => slot.text).toList(), [
      'Primary 1',
      'Alternate 1',
      'Alternate 2',
      'Primary 2',
      'Alternate 3',
    ]);
    expect(slots.map((slot) => slot.isAlt).toList(), [
      false,
      true,
      false,
      true,
      true,
    ]);
  });

  testWidgets('dialog promotion preserves all edited slot fields and puts '
      'the slot after its stack', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(id: 'primary-1', position: 0, text: 'Primary 1'),
          ProgramSlot(
            id: 'alternate-1',
            position: 1,
            text: 'Alternate 1',
            isAlt: true,
          ),
          ProgramSlot(id: 'primary-2', position: 2, text: 'Primary 2'),
          ProgramSlot(
            id: 'alternate-2',
            position: 3,
            text: 'Alternate 2',
            isAlt: true,
          ),
          ProgramSlot(
            id: 'alternate-3',
            position: 4,
            text: 'Alternate 3',
            isAlt: true,
          ),
        ],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('slot-3-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit slot'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('slot-edit-note')),
      'Promoted note',
    );
    await tester.enterText(
      find.byKey(const ValueKey('slot-edit-guest')),
      'Guest caller',
    );
    await tester.enterText(
      find.byKey(const ValueKey('slot-edit-dance-minutes')),
      '12',
    );
    await tester.tap(find.byKey(const ValueKey('slot-edit-alt')));
    await tester.tap(find.byKey(const ValueKey('slot-edit-save')));
    await tester.pumpAndSettle();

    final slots = tester
        .widget<ProgramSlotListEditor>(find.byType(ProgramSlotListEditor))
        .slots;
    expect(slots.map((slot) => slot.text).toList(), [
      'Primary 1',
      'Alternate 1',
      'Primary 2',
      'Alternate 3',
      'Promoted note',
    ]);
    expect(slots.map((slot) => slot.isAlt).toList(), [
      false,
      true,
      false,
      true,
      false,
    ]);
    expect(slots[4].guestCaller, 'Guest caller');
    expect(slots[4].danceMinutes, 12);

    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();
    final saved = await repos.programs.getById('p1');
    expect(saved!.slots[4].text, 'Promoted note');
    expect(saved.slots[4].guestCaller, 'Guest caller');
    expect(saved.slots[4].danceMinutes, 12);
    expect(saved.slots[4].isAlt, isFalse);
    expect(saved.slots[2].text, 'Primary 2');
    expect(saved.slots[2].isAlt, isFalse);
    expect(saved.slots.map((slot) => slot.position).toList(), [0, 1, 2, 3, 4]);
  });

  testWidgets('promoting an orphaned alternate clears its flag in place', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(id: 'orphan', position: 0, text: 'Orphan', isAlt: true),
          ProgramSlot(id: 'next', position: 1, text: 'Next'),
        ],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make primary'));
    await tester.pumpAndSettle();

    final slots = tester
        .widget<ProgramSlotListEditor>(find.byType(ProgramSlotListEditor))
        .slots;
    expect(slots.map((slot) => slot.text).toList(), ['Orphan', 'Next']);
    expect(slots.map((slot) => slot.isAlt).toList(), [false, false]);

    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();
    final saved = await repos.programs.getById('p1');
    expect(saved!.slots.map((slot) => slot.text).toList(), ['Orphan', 'Next']);
    expect(saved.slots.map((slot) => slot.isAlt).toList(), [false, false]);
  });

  // #3121 F10: "Make primary" makes an alternate a planned dance again: it
  // promotes the alternate to a planned dance of its own just after its group
  // (Program.moveAlternateOutOfGroup, the primitive #3134's drag dialog uses),
  // and the group's other alternates stay with their primary. "Swap with
  // primary" is the old #1236 swap, renamed.
  group('Make primary and Swap with primary (#3121 F10)', () {
    /// The builder's working slots as text, an alternate's marked `*`.
    List<String> order(WidgetTester tester) => [
      for (final s
          in tester
              .widget<ProgramSlotListEditor>(find.byType(ProgramSlotListEditor))
              .slots)
        s.isAlt ? '${s.text}*' : s.text!,
    ];

    List<ProgramSlot> slotsOf(List<String> spec) => [
      for (var i = 0; i < spec.length; i++)
        ProgramSlot(
          id: 'id-${spec[i].replaceAll('*', '')}',
          position: i,
          text: spec[i].replaceAll('*', ''),
          isAlt: spec[i].endsWith('*'),
        ),
    ];

    Future<void> choose(
      WidgetTester tester,
      CompendiumRepositories repos,
      List<String> spec,
      int index,
      String item,
    ) async {
      await repos.programs.create(
        _program(id: 'p1', title: 'Night', slots: slotsOf(spec)),
      );
      await _pumpBuilder(tester, repos, programId: 'p1');
      await tester.tap(find.byKey(ValueKey('slot-$index-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(item));
      await tester.pumpAndSettle();
    }

    testWidgets('Make primary puts the alternate after its group, keeping '
        'the primary and the other alternates', (tester) async {
      final repos = openTestRepositories();
      // The issue's example: 1 A · 2 B (→ C, → D) · 3 E.
      await choose(
        tester,
        repos,
        ['A', 'B', 'C*', 'D*', 'E'],
        2,
        'Make primary',
      );
      expect(order(tester), ['A', 'B', 'D*', 'C', 'E']);

      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();
      final saved = await repos.programs.getById('p1');
      expect(
        [for (final s in saved!.slots) s.isAlt ? '${s.text}*' : s.text],
        ['A', 'B', 'D*', 'C', 'E'],
      );
      expect(saved.slots.map((s) => s.position).toList(), [0, 1, 2, 3, 4]);
    });

    testWidgets('Swap with primary swaps the alternate with its primary', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await choose(
        tester,
        repos,
        ['A', 'B', 'C*', 'D*', 'E'],
        2,
        'Swap with primary',
      );
      expect(order(tester), ['A', 'C', 'B*', 'D*', 'E']);
    });

    testWidgets('Make primary in the first position', (tester) async {
      final repos = openTestRepositories();
      await choose(tester, repos, ['B', 'C*', 'D*', 'E'], 2, 'Make primary');
      expect(order(tester), ['B', 'C*', 'D', 'E']);
    });

    testWidgets('Make primary in the last position, with one alternate', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await choose(tester, repos, ['A', 'B', 'C*'], 2, 'Make primary');
      expect(order(tester), ['A', 'B', 'C']);
    });

    testWidgets('Swap with primary in the first position, with one alternate', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await choose(tester, repos, ['B', 'C*', 'E'], 1, 'Swap with primary');
      expect(order(tester), ['C', 'B*', 'E']);
    });

    // Maintainer, 2026-12-19: unticking Alternate dance in Edit slot makes
    // the alternate "a primary, below its parent's stack (its parent + any
    // other remaining alternates)", exactly as the menu's Make primary does.
    Future<void> untick(
      WidgetTester tester,
      CompendiumRepositories repos,
      List<String> spec,
      int index,
    ) async {
      await choose(tester, repos, spec, index, 'Edit slot');
      await tester.tap(find.byKey(const ValueKey('slot-edit-alt')));
      await tester.tap(find.byKey(const ValueKey('slot-edit-save')));
      await tester.pumpAndSettle();
    }

    testWidgets('unticking Alternate dance in Edit slot puts the alternate '
        'after its stack, as Make primary does', (tester) async {
      final repos = openTestRepositories();
      // The issue's example: 1 A · 2 B (→ C, → D) · 3 E.
      await untick(tester, repos, ['A', 'B', 'C*', 'D*', 'E'], 2);
      expect(order(tester), ['A', 'B', 'D*', 'C', 'E']);

      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();
      final saved = await repos.programs.getById('p1');
      expect(
        [for (final s in saved!.slots) s.isAlt ? '${s.text}*' : s.text],
        ['A', 'B', 'D*', 'C', 'E'],
      );
      expect(saved.slots.map((s) => s.position).toList(), [0, 1, 2, 3, 4]);
    });

    testWidgets('unticking Alternate dance in the first position', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await untick(tester, repos, ['B', 'C*', 'D*', 'E'], 1);
      expect(order(tester), ['B', 'D*', 'C', 'E']);
    });

    testWidgets('unticking Alternate dance in the last position, with one '
        'alternate', (tester) async {
      final repos = openTestRepositories();
      await untick(tester, repos, ['A', 'B', 'C*'], 2);
      expect(order(tester), ['A', 'B', 'C']);
    });

    testWidgets('an alternate offers both, a primary offers neither', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await choose(tester, repos, ['A', 'B*'], 1, 'Edit slot');
      await tester.tap(find.byKey(const ValueKey('slot-edit-cancel')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('slot-1-menu')));
      await tester.pumpAndSettle();
      expect(find.text('Make primary'), findsOneWidget);
      expect(find.text('Swap with primary'), findsOneWidget);
      expect(find.text('Mark as alternate'), findsNothing);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
      await tester.pumpAndSettle();
      expect(find.text('Mark as alternate'), findsOneWidget);
      expect(find.text('Make primary'), findsNothing);
      expect(find.text('Swap with primary'), findsNothing);
    });

    testWidgets('an orphaned alternate offers Make primary but nothing to '
        'swap with', (tester) async {
      final repos = openTestRepositories();
      await choose(tester, repos, ['O*', 'N'], 0, 'Edit slot');
      await tester.tap(find.byKey(const ValueKey('slot-edit-cancel')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
      await tester.pumpAndSettle();
      expect(find.text('Make primary'), findsOneWidget);
      expect(find.text('Swap with primary'), findsNothing);
    });
  });

  // #3121 F11 (maintainer: option A): a break cannot be made an alternate
  // from the builder. One that already is keeps counting as it does.
  group('a break is never offered Mark as alternate (#3121 F11)', () {
    testWidgets('the menu and the edit dialog leave it out on a break', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [
            ProgramSlot(id: 's0', position: 0, text: 'Opener'),
            ProgramSlot(id: 'br', position: 1, text: Program.breakSlotText),
            ProgramSlot(id: 's2', position: 2, text: 'Closer'),
          ],
        ),
      );
      await _pumpBuilder(tester, repos, programId: 'p1');

      await tester.tap(find.byKey(const ValueKey('slot-1-menu')));
      await tester.pumpAndSettle();
      expect(find.text('Edit slot'), findsOneWidget);
      expect(find.text('Mark as alternate'), findsNothing);
      await tester.tap(find.text('Edit slot'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('slot-edit-alt')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('slot-edit-cancel')));
      await tester.pumpAndSettle();

      // Positive control: the note above it still offers it.
      await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
      await tester.pumpAndSettle();
      expect(find.text('Mark as alternate'), findsOneWidget);
    });

    testWidgets('an alternate note edited into the break becomes a primary', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [
            ProgramSlot(id: 's0', position: 0, text: 'Opener'),
            ProgramSlot(id: 's1', position: 1, text: 'Maybe', isAlt: true),
            ProgramSlot(id: 's2', position: 2, text: 'Closer'),
          ],
        ),
      );
      await _pumpBuilder(tester, repos, programId: 'p1');
      await tester.tap(find.byKey(const ValueKey('slot-1-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit slot'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('slot-edit-note')),
        Program.breakSlotText,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('slot-edit-alt')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('slot-edit-save')));
      await tester.pumpAndSettle();
      final slots = tester
          .widget<ProgramSlotListEditor>(find.byType(ProgramSlotListEditor))
          .slots;
      expect(slots.map((s) => s.id).toList(), ['s0', 's1', 's2']);
      expect(slots[1].isBreak, isTrue);
      expect(slots.map((s) => s.isAlt).toList(), [false, false, false]);
    });

    testWidgets('an alternate break moved out of its group is not offered '
        'Make alternate of', (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [
            ProgramSlot(id: 's0', position: 0, text: 'A'),
            ProgramSlot(id: 's1', position: 1, text: 'B'),
            ProgramSlot(
              id: 'br',
              position: 2,
              text: Program.breakSlotText,
              isAlt: true,
            ),
          ],
        ),
      );
      await _pumpBuilder(tester, repos, programId: 'p1');
      await tester.tap(find.byKey(const ValueKey('slot-2-move-up')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('alt-move-out-dialog')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('alt-move-out-alternate')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('alt-move-out-primary')),
        findsOneWidget,
      );
    });

    testWidgets('an existing alternate break offers only Make primary', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [
            ProgramSlot(id: 's0', position: 0, text: 'Opener'),
            ProgramSlot(
              id: 'br',
              position: 1,
              text: Program.breakSlotText,
              isAlt: true,
            ),
            ProgramSlot(id: 's2', position: 2, text: 'Closer'),
          ],
        ),
      );
      await _pumpBuilder(tester, repos, programId: 'p1');

      await tester.tap(find.byKey(const ValueKey('slot-1-menu')));
      await tester.pumpAndSettle();
      expect(find.text('Make primary'), findsOneWidget);
      expect(find.text('Swap with primary'), findsNothing);
      await tester.tap(find.text('Make primary'));
      await tester.pumpAndSettle();
      final slots = tester
          .widget<ProgramSlotListEditor>(find.byType(ProgramSlotListEditor))
          .slots;
      expect(slots.map((s) => s.id).toList(), ['s0', 'br', 's2']);
      expect(slots.map((s) => s.isAlt).toList(), [false, false, false]);
    });
  });

  testWidgets('a leading alternate surfaces an orphaned_alt warning', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's0', position: 0, text: 'Alt', isAlt: true)],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    expect(find.byKey(const ValueKey('program-warnings-card')), findsOneWidget);
    expect(find.textContaining('has no'), findsOneWidget);
  });

  testWidgets('edits program band/caller/dancerLevel and persists', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    await _pumpBuilder(tester, repos, programId: 'p1');

    await _expandMoreDetails(tester);
    await tester.enterText(
      find.byKey(const ValueKey('program-band')),
      'The Fiddleheads',
    );
    await tester.enterText(
      find.byKey(const ValueKey('program-caller')),
      'Alex Caller',
    );
    await tester.enterText(
      find.byKey(const ValueKey('program-dancer-level')),
      'All welcome',
    );
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = await repos.programs.getById('p1');
    expect(saved!.band, 'The Fiddleheads');
    expect(saved.caller, 'Alex Caller');
    expect(saved.dancerLevel, 'All welcome');
  });

  testWidgets('edits per-slot guest caller and planned minutes', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit slot'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('slot-edit-guest')),
      'Guest Caller',
    );
    await tester.enterText(
      find.byKey(const ValueKey('slot-edit-walkthrough-minutes')),
      '3',
    );
    await tester.enterText(
      find.byKey(const ValueKey('slot-edit-dance-minutes')),
      '12',
    );
    await tester.tap(find.byKey(const ValueKey('slot-edit-save')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = await repos.programs.getById('p1');
    expect(saved!.slots.single.guestCaller, 'Guest Caller');
    expect(saved.slots.single.walkthroughMinutes, 3);
    expect(saved.slots.single.danceMinutes, 12);
  });

  // M1 (issue #964): the replacement must rebuild the slot preserving
  // everything but danceId — never as a bare `ProgramSlot(id, position,
  // danceId)`, which is the shape both `_addDanceSlot` (a brand-new slot with
  // nothing yet to preserve) and `#960`'s note→dance rebuild (which
  // deliberately drops only `text`) would produce if copied verbatim here.
  testWidgets(
    'replacing a dance keeps the slot\'s other metadata (issue #964)',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.dances.create(_dance(id: 'd2', title: 'Rory O\'Moore'));
      final performedAt = DateTime.utc(2026, 2, 2);
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [
            ProgramSlot(
              id: 's0',
              position: 0,
              danceId: 'd1',
              guestCaller: 'Guest Caller',
              walkthroughMinutes: 3,
              danceMinutes: 9,
              isAlt: true,
              performedAt: performedAt,
            ),
          ],
        ),
      );
      await _pumpBuilder(tester, repos, programId: 'p1');

      await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit slot'));
      await tester.pumpAndSettle();

      // The dialog shows the dance currently in the slot before any pick.
      // Scoped to the dialog itself: the same title also renders in the slot
      // list and (on this wide surface) the inline picker pane underneath.
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Chase the Squirrel'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('slot-edit-replace-dance')));
      await tester.pumpAndSettle();
      Finder inReplacePicker(String key) => find.descendant(
        of: find.byKey(const ValueKey('replace-picker')),
        matching: find.byKey(ValueKey(key)),
      );
      // The dance being replaced is not offered: picking it changes nothing.
      expect(inReplacePicker('picker-add-d1'), findsNothing);
      expect(inReplacePicker('picker-add-d2'), findsOneWidget);
      // Scoped to the replacement sheet's own picker: the inline picker pane
      // underneath renders a same-keyed 'picker-add-d2' row too.
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('replace-picker')),
          matching: find.byKey(const ValueKey('picker-add-d2')),
        ),
      );
      await tester.pumpAndSettle();

      // Back in the (still-open) dialog, showing the replacement.
      expect(find.byKey(const ValueKey('slot-edit-save')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Rory O\'Moore'),
        ),
        findsOneWidget,
      );

      // A second Replace… leaves out the dance the dialog now shows, and
      // offers the slot's saved dance again.
      await tester.tap(find.byKey(const ValueKey('slot-edit-replace-dance')));
      await tester.pumpAndSettle();
      expect(inReplacePicker('picker-add-d2'), findsNothing);
      expect(inReplacePicker('picker-add-d1'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('replace-picker-sheet-close')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('slot-edit-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();

      final saved = await repos.programs.getById('p1');
      final slot = saved!.slots.single;
      expect(slot.danceId, 'd2');
      expect(slot.guestCaller, 'Guest Caller');
      expect(slot.walkthroughMinutes, 3);
      expect(slot.danceMinutes, 9);
      expect(slot.isAlt, isTrue);
      expect(slot.performedAt, performedAt);
    },
  );

  // M2 (issue #964): a pick must be held in the dialog's own state, not
  // applied immediately — otherwise text typed into the note/guest/minutes
  // fields before the replacement would be lost when the pick pops the dialog
  // back open on top of a rebuilt slot.
  testWidgets(
    'in-flight dialog edits survive a dance replacement (issue #964)',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.dances.create(_dance(id: 'd2', title: 'Rory O\'Moore'));
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(tester, repos, programId: 'p1');

      await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit slot'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('slot-edit-guest')),
        'Guest Caller',
      );
      await tester.enterText(
        find.byKey(const ValueKey('slot-edit-dance-minutes')),
        '12',
      );

      await tester.tap(find.byKey(const ValueKey('slot-edit-replace-dance')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('replace-picker')),
          matching: find.byKey(const ValueKey('picker-add-d2')),
        ),
      );
      await tester.pumpAndSettle();

      // The typed fields must still show what was typed, not reset defaults.
      expect(find.widgetWithText(TextField, 'Guest Caller'), findsOneWidget);
      expect(find.widgetWithText(TextField, '12'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('slot-edit-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();

      final saved = await repos.programs.getById('p1');
      final slot = saved!.slots.single;
      expect(slot.danceId, 'd2');
      expect(slot.guestCaller, 'Guest Caller');
      expect(slot.danceMinutes, 12);
    },
  );

  testWidgets(
    'inline online add hydrates imported dance and author before adding',
    (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Night'));
      await _pumpBuilder(
        tester,
        repos,
        programId: 'p1',
        callersBoxOnline: _ProgramOnlineService(),
      );

      final picker = find.byKey(const ValueKey('inline-picker'));
      await tester.tap(
        find.descendant(
          of: picker,
          matching: find.byKey(const ValueKey('picker-online-search-enable')),
        ),
      );
      await tester.enterText(
        find.descendant(
          of: picker,
          matching: find.byKey(const ValueKey('picker-search')),
        ),
        'Imported Dance',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: picker, matching: find.byType(OnlineResultTile)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Imported Dance'), findsAtLeastNWidgets(2));
      // The author is hydrated into the builder too: its exports credit the
      // imported author without waiting for the collection to refresh.
      final export = tester.widget<ProgramExportMenu>(
        find.byType(ProgramExportMenu),
      );
      expect(
        export.choreographerFor!('imported-author')?.name,
        'Imported Author',
      );
    },
  );

  testWidgets('an online dance the program already holds asks before it goes in '
      'again', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Imported Dance'));
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      repos,
      programId: 'p1',
      callersBoxOnline: _OwnedProgramOnlineService(),
      repeatedDances: RepeatedDanceHandling.ask,
    );
    final picker = find.byKey(const ValueKey('inline-picker'));
    Finder inPicker(Finder matching) =>
        find.descendant(of: picker, matching: matching);
    int slotCount() => tester
        .widget<ProgramSlotListEditor>(find.byType(ProgramSlotListEditor))
        .slots
        .length;
    await tester.tap(
      inPicker(find.byKey(const ValueKey('picker-online-search-enable'))),
    );
    await tester.enterText(
      inPicker(find.byKey(const ValueKey('picker-search'))),
      'Imported Dance',
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    // The import's progress bar runs on under the question, so nothing settles.
    Future<void> tapResult() async {
      await tester.tap(inPicker(find.byType(OnlineResultTile)));
      final question = find.byKey(const ValueKey('add-again-dialog'));
      for (var i = 0; i < 50 && question.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pump(const Duration(milliseconds: 300));
    }

    final tick = find.byTooltip('Added Imported Dance');

    await tapResult();
    await tester.tap(find.byKey(const ValueKey('add-again-cancel')));
    await tester.pumpAndSettle();
    expect(slotCount(), 1);
    expect(tick, findsNothing);

    await tapResult();
    await tester.tap(find.byKey(const ValueKey('add-again-confirm')));
    await tester.pumpAndSettle();
    expect(slotCount(), 2);
    expect(tick, findsOneWidget);
  });

  testWidgets(
    'responsive picker replacement keeps editor locked until every import ends',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Existing Dance'));
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      final online = _QueuedProgramOnlineService();
      await _pumpBuilder(
        tester,
        repos,
        programId: 'p1',
        callersBoxOnline: online,
      );

      await _startInlineOnlineImport(tester);
      await online.committed[0].future;
      await tester.pump();

      expect(
        tester
            .widget<AppBarTextAction>(
              find.byKey(const ValueKey('save-program')),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<OnlineSearchToggle>(
              find.byKey(const ValueKey('picker-online-search-enable')),
            )
            .onChanged,
        isNull,
        reason: 'an in-flight import cannot expose a second selection flow',
      );
      for (final key in ['duplicate-program', 'delete-program']) {
        expect(
          tester.widget<IconButton>(find.byKey(ValueKey(key))).onPressed,
          isNull,
        );
      }

      await tester.binding.setSurfaceSize(const Size(600, 2000));
      await tester.pump();
      expect(find.byKey(const ValueKey('inline-picker')), findsNothing);
      await tester.binding.setSurfaceSize(const Size(1200, 2000));
      await tester.pumpAndSettle();

      online.release[0].complete();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<AppBarTextAction>(
              find.byKey(const ValueKey('save-program')),
            )
            .onPressed,
        isNotNull,
      );
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();
      final saved = await repos.programs.getById('p1');
      expect(
        saved!.slots.where((slot) => slot.danceId == 'imported'),
        hasLength(1),
      );
    },
  );

  testWidgets('online import from the picker applies the default import tags', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    final _ = await repos.tags.upsert(Tag(id: 'tag-fav', name: 'Favourite'));
    await repos.settings.set(
      kDefaultImportTagNamesKey,
      encodeDefaultImportTagNames(const ['Favourite']),
    );
    await _pumpBuilder(
      tester,
      repos,
      programId: 'p1',
      callersBoxOnline: _ProgramOnlineService(),
    );

    await _startInlineOnlineImport(tester);
    await tester.pumpAndSettle();

    final imported = await repos.dances.getById('imported');
    expect(imported!.tagIds, ['tag-fav']);
  });

  testWidgets(
    'responsive removal during preview still adds the imported dance',
    (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Night'));
      final online = _PreviewQueuedProgramOnlineService();
      await _pumpBuilder(
        tester,
        repos,
        programId: 'p1',
        callersBoxOnline: online,
      );

      await _startInlineOnlineImport(tester);
      await online.previewStarted.future;
      await tester.binding.setSurfaceSize(const Size(600, 2000));
      await tester.pump();
      expect(find.byKey(const ValueKey('inline-picker')), findsNothing);

      online.releasePreview.complete();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();

      final saved = await repos.programs.getById('p1');
      expect(saved!.slots.single.danceId, 'imported');
    },
  );

  testWidgets(
    'online replacement returns the imported dance to the slot dialog',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Original Dance'));
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(
        tester,
        repos,
        programId: 'p1',
        size: const Size(600, 2000),
        callersBoxOnline: _ProgramOnlineService(),
      );

      await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit slot'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('slot-edit-replace-dance')));
      await tester.pumpAndSettle();

      final picker = find.byKey(const ValueKey('replace-picker'));
      await tester.tap(
        find.descendant(
          of: picker,
          matching: find.byKey(const ValueKey('picker-online-search-enable')),
        ),
      );
      await tester.enterText(
        find.descendant(
          of: picker,
          matching: find.byKey(const ValueKey('picker-search')),
        ),
        'Imported Dance',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: picker, matching: find.byType(OnlineResultTile)),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Imported Dance'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('slot-edit-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();

      expect(
        (await repos.programs.getById('p1'))!.slots.single.danceId,
        'imported',
      );
    },
  );

  testWidgets('mark all performed stamps performedAt on dance slots', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's1', position: 1, text: 'Break'),
        ],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = await repos.programs.getById('p1');
    expect(saved!.slots[0].performedAt, isNotNull);
    expect(saved.slots[0].performedAt!.isUtc, isTrue);
    // Free-text slots are not stamped.
    expect(saved.slots[1].performedAt, isNull);
  });

  // #3121 P2: the builder's Mark all performed gives the same cue as the
  // summary's when a position ends with both marks.
  group('mark all performed and a position with both marks (#3121 P2)', () {
    Future<CompendiumRepositories> seed() async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Chorus Jig'));
      await repos.dances.create(_dance(id: 'd2', title: "Hull's Victory"));
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [
            // Enough rows that the position starts out of view.
            for (var i = 0; i < 40; i++)
              ProgramSlot(id: 'f$i', position: i, text: 'Note $i'),
            ProgramSlot(id: 's0', position: 40, danceId: 'd1'),
            ProgramSlot(
              id: 's1',
              position: 41,
              danceId: 'd2',
              isAlt: true,
              performedAt: DateTime.utc(2026, 1, 1, 20),
            ),
          ],
        ),
      );
      return repos;
    }

    List<String> captureAnnouncements() {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final messages = <String>[];
      messenger.setMockMessageHandler(SystemChannels.accessibility.name, (
        message,
      ) async {
        final decoded = SystemChannels.accessibility.codec.decodeMessage(
          message,
        );
        if (decoded is Map && decoded['data'] is Map) {
          final text = (decoded['data'] as Map)['message'];
          if (text is String) messages.add(text);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMessageHandler(
          SystemChannels.accessibility.name,
          null,
        ),
      );
      return messages;
    }

    final row = find.byKey(const ValueKey('slot-s0'));
    final review = find.byKey(const ValueKey('mark-all-review'));

    testWidgets('the message says so, and Review scrolls to the position', (
      tester,
    ) async {
      final announced = captureAnnouncements();
      final repos = await seed();
      await _pumpBuilder(
        tester,
        repos,
        programId: 'p1',
        size: const Size(1200, 900),
      );

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          '1 position now has both the planned dance and its alternate '
          'marked.',
        ),
        findsOneWidget,
      );
      expect(review, findsOneWidget);
      expect(row.hitTestable(), findsNothing);
      await tester.tap(review);
      await tester.pumpAndSettle();
      expect(row.hitTestable(), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
      expect(announced, contains(contains('Chorus Jig')));
    });

    // A short window leaves the whole slot list below the list's build
    // extent, so the row is not in the tree until Review steps the list down
    // to it.
    testWidgets('Review reaches a row the list has not built yet', (
      tester,
    ) async {
      final repos = await seed();
      await _pumpBuilder(
        tester,
        repos,
        programId: 'p1',
        size: const Size(1200, 700),
      );
      await _expandMoreDetails(tester);

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('slot-s0'), skipOffstage: false),
        findsNothing,
        reason: 'the row starts out unbuilt',
      );
      await tester.tap(review);
      await tester.pumpAndSettle();
      expect(row.hitTestable(), findsOneWidget);
    });

    // Mark all performed is on the Matrix tab's app bar too; Review takes the
    // person to Build, where the slots are.
    testWidgets('Review from the Matrix tab goes to Build and the position', (
      tester,
    ) async {
      final announced = captureAnnouncements();
      final repos = await seed();
      await _pumpBuilder(
        tester,
        repos,
        programId: 'p1',
        size: const Size(1200, 900),
      );
      await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
      await tester.pumpAndSettle();
      expect(row, findsNothing);

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();
      await tester.tap(review);
      await tester.pumpAndSettle();
      expect(row.hitTestable(), findsOneWidget);
      expect(announced, contains(contains('Chorus Jig')));
    });
  });

  // GIG-12 (maintainer decision 2026-10-29, with the note): Mark all
  // performed also sets the status, behind a setting that is on by default,
  // and Undo puts the marks and the status back together.
  group('mark all performed and the program status (GIG-12)', () {
    final statusField = find.byKey(const ValueKey('program-status'));

    ProgramStatus? shownStatus(WidgetTester tester) =>
        tester.state<FormFieldState<ProgramStatus>>(statusField).value;

    Future<CompendiumRepositories> seed({
      ProgramStatus status = ProgramStatus.draft,
      DateTime? performedAt,
    }) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          status: status,
          slots: [
            ProgramSlot(
              id: 's0',
              position: 0,
              danceId: 'd1',
              performedAt: performedAt,
            ),
          ],
        ),
      );
      return repos;
    }

    testWidgets('sets Performed, and Undo puts it back', (tester) async {
      final repos = await seed(status: ProgramStatus.finalized);
      await _pumpBuilder(tester, repos, programId: 'p1');
      await _expandMoreDetails(tester);

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();

      expect(shownStatus(tester), ProgramStatus.performed);
      expect(
        find.descendant(of: statusField, matching: find.text('Performed')),
        findsOneWidget,
      );
      expect(
        find.text(
          'Marked all dances performed and set the status to Performed.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.byType(AppSnackBarAction));
      await tester.pumpAndSettle();

      expect(shownStatus(tester), ProgramStatus.finalized);
      expect(
        find.descendant(of: statusField, matching: find.text('Finalized')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();
      final saved = (await repos.programs.getById('p1'))!;
      expect(saved.status, ProgramStatus.finalized);
      expect(saved.slots.single.performedAt, isNull);
    });

    testWidgets('Save keeps the status it set', (tester) async {
      final repos = await seed();
      await _pumpBuilder(tester, repos, programId: 'p1');

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();

      final saved = (await repos.programs.getById('p1'))!;
      expect(saved.status, ProgramStatus.performed);
      expect(saved.slots.single.performedAt, isNotNull);
    });

    testWidgets('sets Performed when every dance was already marked', (
      tester,
    ) async {
      final called = DateTime.utc(2025, 12, 31, 20);
      final repos = await seed(performedAt: called);
      await _pumpBuilder(tester, repos, programId: 'p1');
      await _expandMoreDetails(tester);

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();
      expect(shownStatus(tester), ProgramStatus.performed);

      await tester.tap(find.byType(AppSnackBarAction));
      await tester.pumpAndSettle();
      expect(shownStatus(tester), ProgramStatus.draft);
    });

    testWidgets('Undo keeps a status chosen since', (tester) async {
      final repos = await seed();
      await _pumpBuilder(tester, repos, programId: 'p1');
      await _expandMoreDetails(tester);

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();
      await tester.tap(statusField);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Finalized').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AppSnackBarAction));
      await tester.pumpAndSettle();

      expect(shownStatus(tester), ProgramStatus.finalized);
    });

    testWidgets('persisted Undo puts the stored status back', (tester) async {
      final repos = await seed(status: ProgramStatus.finalized);
      await _pumpBuilder(tester, repos, programId: 'p1', autoCommit: true);
      await _expandMoreDetails(tester);

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(
        (await repos.programs.getById('p1'))!.status,
        ProgramStatus.performed,
      );

      await tester.tap(find.byType(AppSnackBarAction));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      final saved = (await repos.programs.getById('p1'))!;
      expect(saved.status, ProgramStatus.finalized);
      expect(saved.slots.single.performedAt, isNull);
      expect(shownStatus(tester), ProgramStatus.finalized);
    });

    testWidgets('persisted Undo of a status-only change', (tester) async {
      final called = DateTime.utc(2025, 12, 31, 20);
      final repos = await seed(performedAt: called);
      await _pumpBuilder(tester, repos, programId: 'p1', autoCommit: true);

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(
        (await repos.programs.getById('p1'))!.status,
        ProgramStatus.performed,
      );

      await tester.tap(find.byType(AppSnackBarAction));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      final saved = (await repos.programs.getById('p1'))!;
      expect(saved.status, ProgramStatus.draft);
      expect(saved.slots.single.performedAt, called);
    });

    testWidgets('persisted status-only Undo after a later commit', (
      tester,
    ) async {
      final called = DateTime.utc(2025, 12, 31, 20);
      final repos = await seed(performedAt: called);
      await _pumpBuilder(tester, repos, programId: 'p1', autoCommit: true);
      await _expandMoreDetails(tester);

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      // A later edit that commits too moves the committed generation on, so
      // only the action token can tell Undo that the status reached the store.
      await tester.enterText(
        find.byKey(const ValueKey('program-notes')),
        'Great crowd',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AppSnackBarAction));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      final saved = (await repos.programs.getById('p1'))!;
      expect(saved.status, ProgramStatus.draft);
      expect(saved.notes, 'Great crowd');
    });

    testWidgets('leaves the status alone with the setting off', (tester) async {
      final repos = await seed();
      await _pumpBuilder(
        tester,
        repos,
        programId: 'p1',
        markAllSetsStatus: false,
      );
      await _expandMoreDetails(tester);

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();

      expect(shownStatus(tester), ProgramStatus.draft);
      expect(find.text('Marked all dances performed.'), findsOneWidget);
    });

    testWidgets('the helper text follows the setting', (tester) async {
      final repos = await seed();
      await _pumpBuilder(tester, repos, programId: 'p1');
      await _expandMoreDetails(tester);
      expect(
        find.textContaining('Mark all performed sets this status'),
        findsOneWidget,
      );

      await _pumpBuilder(
        tester,
        repos,
        programId: 'p1',
        markAllSetsStatus: false,
      );
      await _expandMoreDetails(tester);
      expect(
        find.textContaining('Mark all performed sets this status'),
        findsNothing,
      );
      expect(
        find.text(
          'Saving a change to Performed marks every unmarked dance performed, '
          'except alternates. Changing the status back keeps the marks.',
        ),
        findsOneWidget,
      );
    });
  });

  // F5: an alternate counts as called only once it is marked by hand
  // (maintainer ruling, 2026-10-28), so Mark all performed skips it and says so.
  testWidgets('mark all performed skips alternates and says so', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'chorus', title: 'Chorus Jig'));
    await repos.dances.create(_dance(id: 'hulls', title: "Hull's Victory"));
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(id: 's0', position: 0, danceId: 'chorus'),
          ProgramSlot(id: 's1', position: 1, danceId: 'hulls', isAlt: true),
        ],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Marked all dances performed except alternates, and set the status '
        'to Performed. Mark an alternate yourself if you called it.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = (await repos.programs.getById('p1'))!;
    expect(saved.slots[0].performedAt, isNotNull);
    expect(saved.slots[1].performedAt, isNull);
  });

  testWidgets('mark all performed explains an alternate left unmarked', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final called = DateTime.utc(2025, 12, 31, 20);
    await repos.dances.create(_dance(id: 'chorus', title: 'Chorus Jig'));
    await repos.dances.create(_dance(id: 'hulls', title: "Hull's Victory"));
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(
            id: 's0',
            position: 0,
            danceId: 'chorus',
            performedAt: called,
          ),
          ProgramSlot(id: 's1', position: 1, danceId: 'hulls', isAlt: true),
        ],
      ),
    );
    // With the status left alone (GIG-12's setting off) there is nothing at
    // all to do; the status-setting case is covered by the GIG-12 group.
    await _pumpBuilder(
      tester,
      repos,
      programId: 'p1',
      markAllSetsStatus: false,
    );

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pumpAndSettle();

    // Nothing to mark, so no Undo — but the tap is not silent.
    expect(
      find.text(
        'Marked all dances performed except alternates. '
        'Mark an alternate yourself if you called it.',
      ),
      findsOneWidget,
    );
    expect(find.text('Undo'), findsNothing);
    final stored = (await repos.programs.getById('p1'))!;
    expect(stored.slots.map((s) => s.performedAt), [called, null]);
  });

  testWidgets(
    'mark all performed offers Undo without clearing prior or free-text slots',
    (tester) async {
      final repos = openTestRepositories();
      final prior = DateTime.utc(2025, 12, 31, 20);
      await repos.dances.create(_dance(id: 'd1', title: 'Already Called'));
      await repos.dances.create(_dance(id: 'd2', title: 'Newly Called'));
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [
            ProgramSlot(
              id: 's0',
              position: 0,
              danceId: 'd1',
              performedAt: prior,
            ),
            ProgramSlot(id: 's1', position: 1, danceId: 'd2'),
            ProgramSlot(id: 's2', position: 2, text: 'Break'),
          ],
        ),
      );
      await _pumpBuilder(tester, repos, programId: 'p1');

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(
        await repos.settings.contains('program_editor_draft:p1'),
        isFalse,
        reason: 'Undo with no intervening edit restores the clean draft state',
      );
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();

      final saved = await repos.programs.getById('p1');
      expect(saved!.slots[0].performedAt, prior);
      expect(saved.slots[1].performedAt, isNull);
      expect(saved.slots[2].performedAt, isNull);
    },
  );

  testWidgets('bulk Undo reserves its timestamp from a manual re-mark', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await repos.programs.create(
      _program(
        id: 'p1',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1', autoCommit: true);

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    final firstStamp = tester
        .widget<ProgramSlotListEditor>(find.byType(ProgramSlotListEditor))
        .slots
        .single
        .performedAt;

    await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear performed'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark performed'));
    await tester.pump();
    final reMarkedStamp = tester
        .widget<ProgramSlotListEditor>(find.byType(ProgramSlotListEditor))
        .slots
        .single
        .performedAt;
    expect(reMarkedStamp, isNot(firstStamp));

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    final saved = await repos.programs.getById('p1');
    expect(saved!.slots.single.performedAt, reMarkedStamp);
  });

  testWidgets('Undo corrects a marked auto-commit that is already in flight', (
    tester,
  ) async {
    final delayed = openTestRepositoriesWithDelayedProgramsAndVenues();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      delayed.repos,
      programId: 'p1',
      autoCommit: true,
    );

    delayed.programs.holdNextWrite();
    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await delayed.programs.writeStarted;

    tester
        .widget<AppSnackBarAction>(find.byType(AppSnackBarAction))
        .onPressed
        .call();
    await tester.pump();
    delayed.programs.releaseWrite();
    await tester.pumpAndSettle();

    final saved = await delayed.repos.programs.getById('p1');
    expect(saved!.slots.single.performedAt, isNull);
    expect(
      await delayed.repos.settings.contains('program_editor_draft:p1'),
      isFalse,
    );
  });

  testWidgets(
    'Undo cancels a replacement auto-commit while rollback is in flight',
    (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.dances.create(
        _dance(id: 'd1', title: 'Newly Called'),
      );
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );

      delayed.programs.holdNextWrite();
      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await delayed.programs.writeStarted;
      delayed.programs.holdNextConditionalRollback();
      tester
          .widget<AppSnackBarAction>(find.byType(AppSnackBarAction))
          .onPressed
          .call();
      await tester.pump();
      delayed.programs.releaseWrite();
      await delayed.programs.conditionalRollbackStarted;

      final remote = await delayed.repos.programs.getById('p1');
      await delayed.repos.programs.update(
        remote!.copyWith(
          title: 'Remote edit',
          updatedAt: DateTime.now().toUtc(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      delayed.programs.releaseConditionalRollback();
      await tester.pumpAndSettle();

      final saved = await delayed.repos.programs.getById('p1');
      expect(saved!.title, 'Remote edit');
      expect(saved.slots.single.performedAt, isNull);
    },
  );

  testWidgets('Undo tracks a marked write with a later edit generation', (
    tester,
  ) async {
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      delayed.repos,
      programId: 'p1',
      autoCommit: true,
    );

    delayed.programs.holdNextWrite();
    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 100));
    final titleField = tester.widget<TextFormField>(
      find.byKey(const ValueKey('program-title')),
    );
    titleField.controller!.text = 'Later edit';
    titleField.onChanged!('Later edit');
    await tester.pump(const Duration(milliseconds: 600));
    await delayed.programs.writeStarted;
    tester
        .widget<AppSnackBarAction>(find.byType(AppSnackBarAction))
        .onPressed
        .call();
    delayed.programs.releaseWrite();
    await tester.pumpAndSettle();

    final saved = await delayed.repos.programs.getById('p1');
    expect(saved!.title, 'Later edit');
    expect(saved.slots.single.performedAt, isNull);
    expect(delayed.programs.conditionalRollbackCalls, 1);
  });

  testWidgets('failed marked auto-commit does not leave an inverse draft', (
    tester,
  ) async {
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      delayed.repos,
      programId: 'p1',
      autoCommit: true,
    );

    delayed.programs.failWrites = true;
    delayed.programs.holdNextWrite();
    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await delayed.programs.writeStarted;

    tester
        .widget<AppSnackBarAction>(find.byType(AppSnackBarAction))
        .onPressed
        .call();
    await tester.pump();
    delayed.programs.releaseWrite();
    await tester.pumpAndSettle();

    final saved = await delayed.repos.programs.getById('p1');
    expect(saved!.slots.single.performedAt, isNull);
    expect(
      await delayed.repos.settings.contains('program_editor_draft:p1'),
      isFalse,
    );
  });

  testWidgets('failed auto-commit reports immediately beside Undo', (
    tester,
  ) async {
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      delayed.repos,
      programId: 'p1',
      autoCommit: true,
    );

    delayed.programs.failWrites = true;
    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();

    expect(
      find.text(
        'Couldn\'t save the program. Your changes are still here. Try again.',
      ),
      findsOneWidget,
    );
    expect(find.byType(AppSnackBarAction), findsOneWidget);
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .clearSnackBars();
    await tester.pumpAndSettle();
  });

  testWidgets('expired bulk Undo is not restored after a failed Save', (
    tester,
  ) async {
    final failing = openTestRepositoriesWithFailingPrograms();
    failing.programs.failWrites = false;
    await failing.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await failing.repos.programs.create(
      _program(
        id: 'p1',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(tester, failing.repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: kUndoPromptDefaultSeconds + 1));
    await tester.pumpAndSettle();
    expect(find.byType(AppSnackBarAction), findsNothing);

    failing.programs.failWrites = true;
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Couldn\'t save the program. Your changes are still here. Try again.',
      ),
      findsOneWidget,
    );
    expect(find.byType(AppSnackBarAction), findsNothing);
  });

  testWidgets('explicit Save invalidates bulk performed Undo', (tester) async {
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(tester, delayed.repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pumpAndSettle();
    delayed.programs.holdNextWrite();
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await delayed.programs.writeStarted;
    await tester.pumpAndSettle();

    expect(find.byType(AppSnackBarAction), findsNothing);
    delayed.programs.releaseWrite();
    await tester.pumpAndSettle();

    expect(find.byType(AppSnackBarAction), findsNothing);
    final saved = await delayed.repos.programs.getById('p1');
    expect(saved!.slots.single.performedAt, isNotNull);
  });

  testWidgets('mark all performed is disabled during explicit Save', (
    tester,
  ) async {
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(tester, delayed.repos, programId: 'p1');

    delayed.programs.holdNextWrite();
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await delayed.programs.writeStarted;
    await tester.pump();

    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('mark-all-performed')))
          .onPressed,
      isNull,
    );
    delayed.programs.releaseWrite();
    await tester.pumpAndSettle();

    final saved = await delayed.repos.programs.getById('p1');
    expect(saved!.slots.single.performedAt, isNull);
  });

  testWidgets('failed explicit Save preserves bulk performed Undo', (
    tester,
  ) async {
    final failing = openTestRepositoriesWithFailingPrograms();
    failing.programs.failWrites = false;
    await failing.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await failing.repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(tester, failing.repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pumpAndSettle();
    failing.programs.failWrites = true;
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    expect(find.byType(AppSnackBarAction), findsOneWidget);
    expect(
      find.text(
        'Couldn\'t save the program. Your changes are still here. Try again.',
      ),
      findsOneWidget,
    );
    failing.programs.failWrites = false;
    await tester.tap(find.byType(AppSnackBarAction));
    await tester.pumpAndSettle();

    final saved = await failing.repos.programs.getById('p1');
    expect(saved!.slots.single.performedAt, isNull);
    expect(
      await failing.repos.settings.contains('program_editor_draft:p1'),
      isFalse,
      reason: 'Undo after a failed clean Save restores the clean draft state',
    );
  });

  testWidgets(
    'failed explicit Save after auto-commit uses conditional performed Undo',
    (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.dances.create(
        _dance(id: 'd1', title: 'Newly Called'),
      );
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );

      delayed.programs.failOnWrite = delayed.programs.writesStarted + 2;
      delayed.programs.holdNextWrite();
      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await delayed.programs.writeStarted;

      await tester.tap(find.byKey(const ValueKey('save-program')));
      delayed.programs.releaseWrite();
      await tester.pumpAndSettle();

      expect(find.byType(AppSnackBarAction), findsOneWidget);
      await tester.tap(find.byType(AppSnackBarAction));
      await tester.pumpAndSettle();

      final saved = await delayed.repos.programs.getById('p1');
      expect(saved!.slots.single.performedAt, isNull);
      expect(
        await delayed.repos.settings.contains('program_editor_draft:p1'),
        isFalse,
      );
    },
  );

  testWidgets(
    'auto-commit failure during explicit Save does not recreate Undo',
    (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.dances.create(
        _dance(id: 'd1', title: 'Newly Called'),
      );
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );

      delayed.programs.failOnWrite = delayed.programs.writesStarted + 1;
      delayed.programs.holdNextWrite();
      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await delayed.programs.writeStarted;

      await tester.tap(find.byKey(const ValueKey('save-program')));
      delayed.programs.holdNextWrite();
      delayed.programs.releaseWrite();
      await delayed.programs.writeStarted;
      await tester.pump();

      expect(find.byType(AppSnackBarAction), findsNothing);
      delayed.programs.releaseWrite();
      await tester.pumpAndSettle();
      expect(
        (await delayed.repos.programs.getById('p1'))!.slots.single.performedAt,
        isNotNull,
      );
    },
  );

  testWidgets('persisted Undo refreshes form fields before a later save', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1', autoCommit: true);
    await _expandMoreDetails(tester);

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    final remote = await repos.programs.getById('p1');
    await repos.programs.update(
      remote!.copyWith(notes: 'Remote note', updatedAt: DateTime.now().toUtc()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(AppSnackBarAction));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('program-title')),
      'Local title',
    );
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = await repos.programs.getById('p1');
    expect(saved!.title, 'Local title');
    expect(saved.notes, 'Remote note');
    expect(saved.slots.single.performedAt, isNull);
  });

  testWidgets('persisted Undo reports refresh failure after rollback succeeds', (
    tester,
  ) async {
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      delayed.repos,
      programId: 'p1',
      autoCommit: true,
    );

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    delayed.programs.failNextRead = true;
    await tester.tap(find.byType(AppSnackBarAction));
    await tester.pumpAndSettle();

    expect(
      (await delayed.repos.programs.getById('p1'))!.slots.single.performedAt,
      isNull,
      reason: 'The conditional rollback committed before the refresh failed',
    );
    expect(
      find.text(
        'Undo was saved, but the editor couldn\'t refresh. Reopen the program to see it.',
      ),
      findsOneWidget,
    );
    expect(find.byType(AppSnackBarAction), findsNothing);
    expect(find.byKey(const ValueKey('save-program')), findsNothing);
    expect(find.byKey(const ValueKey('mark-all-performed')), findsNothing);
    expect(find.byKey(const ValueKey('duplicate-program')), findsNothing);
    expect(find.byKey(const ValueKey('delete-program')), findsNothing);
  });

  testWidgets('Undo uses conditional rollback after a later auto-commit', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1', autoCommit: true);

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('program-title')),
      'Edited',
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(AppSnackBarAction));
    await tester.pump(const Duration(milliseconds: 600));

    final saved = await repos.programs.getById('p1');
    expect(saved!.title, 'Edited');
    expect(saved.slots.single.performedAt, isNull);
    expect(
      await repos.settings.contains('program_editor_draft:p1'),
      isFalse,
      reason: 'Undo after a clean later auto-commit must not create a draft',
    );
  });

  testWidgets(
    'persisted Undo preserves a slot edit made after the marked write started',
    (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.dances.create(
        _dance(id: 'd1', title: 'Newly Called'),
      );
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );

      delayed.programs.holdNextWrite();
      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await delayed.programs.writeStarted;

      final slotEditor = tester.widget<ProgramSlotListEditor>(
        find.byType(ProgramSlotListEditor),
      );
      slotEditor.onSlotChanged(
        0,
        slotEditor.slots.single.copyWith(isAlt: true),
      );
      await tester.pump();
      tester
          .widget<AppSnackBarAction>(find.byType(AppSnackBarAction))
          .onPressed
          .call();
      delayed.programs.releaseWrite();
      await tester.pumpAndSettle();

      final saved = await delayed.repos.programs.getById('p1');
      expect(saved!.slots.single.isAlt, isTrue);
      expect(saved.slots.single.performedAt, isNull);
    },
  );

  testWidgets(
    'persisted Undo refreshes the linked venue before later editing',
    (tester) async {
      final repos = openTestRepositories();
      await repos.venues.upsert(Venue(id: 'v1', name: 'Old Hall'));
      await repos.venues.upsert(Venue(id: 'v2', name: 'New Hall'));
      await repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
      await repos.programs.create(
        _program(
          id: 'p1',
          venueId: 'v1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(tester, repos, programId: 'p1', autoCommit: true);
      await _expandMoreDetails(tester);
      expect(find.textContaining('Old Hall'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      final remote = await repos.programs.getById('p1');
      await repos.programs.update(
        remote!.copyWith(venueId: 'v2', updatedAt: DateTime.now().toUtc()),
      );
      expect((await repos.programs.getById('p1'))!.venueId, 'v2');
      await tester.pumpAndSettle();

      await tester.tap(find.byType(AppSnackBarAction));
      await tester.pumpAndSettle();
      await _expandMoreDetails(tester);

      expect(find.textContaining('New Hall'), findsOneWidget);
      expect(find.textContaining('Old Hall'), findsNothing);
    },
  );

  testWidgets('the Slots heading is explained by a line of helper text', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', slots: const []));

    await _pumpBuilder(tester, repos, programId: 'p1');

    expect(
      find.text(
        'Each slot is one place in your set list: a dance, a note or a break.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('program-slots-helper')), findsOneWidget);
  });

  testWidgets('a failed program read offers Retry, and Retry loads it', (
    tester,
  ) async {
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.programs.create(_program(id: 'p1', slots: const []));
    delayed.programs.failNextRead = true;

    await _pumpBuilder(tester, delayed.repos, programId: 'p1');

    expect(
      find.text('Couldn\'t load the program. Nothing was changed. Try again.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('save-program')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('load-error-retry')).first);
    await tester.pumpAndSettle();

    expect(
      find.text('Couldn\'t load the program. Nothing was changed. Try again.'),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('save-program')), findsOneWidget);
  });

  testWidgets('a program that no longer exists offers no Retry', (
    tester,
  ) async {
    final repos = openTestRepositories();

    await _pumpBuilder(tester, repos, programId: 'gone');

    expect(find.byKey(const ValueKey('load-error-retry')), findsNothing);
    // ...but it is not a dead end: Back leaves the screen.
    expect(find.byKey(const ValueKey('load-error-back')), findsOneWidget);
  });

  testWidgets(
    'failed persisted Undo enters a safe state when recovery read fails',
    (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.dances.create(
        _dance(id: 'd1', title: 'Newly Called'),
      );
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      delayed.programs.failConditionalRollback = true;
      delayed.programs.failNextRead = true;
      await tester.tap(find.byType(AppSnackBarAction));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Couldn\'t reload the program after that undo. Go back and reopen '
          'it to see its current state.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('save-program')), findsNothing);
      expect(find.byKey(const ValueKey('mark-all-performed')), findsNothing);
      expect(find.byKey(const ValueKey('duplicate-program')), findsNothing);
      expect(find.byKey(const ValueKey('delete-program')), findsNothing);
      expect(
        (await delayed.repos.programs.getById('p1'))!.slots.single.performedAt,
        isNotNull,
      );
    },
  );

  testWidgets(
    'failed persisted Undo restores marked slots before a later save',
    (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.dances.create(
        _dance(id: 'd1', title: 'Newly Called'),
      );
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      delayed.programs.failConditionalRollback = true;
      await tester.tap(find.byType(AppSnackBarAction));
      await tester.pumpAndSettle();
      expect(
        find.text('Couldn\'t undo that. The performed marks are still saved.'),
        findsOneWidget,
      );
      expect(find.byType(AppSnackBarAction), findsNothing);

      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Saved',
      );
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();

      final saved = await delayed.repos.programs.getById('p1');
      expect(saved!.title, 'Saved');
      expect(saved.slots.single.performedAt, isNotNull);
    },
  );

  testWidgets('persisted Undo keeps edits made while rollback is in flight', (
    tester,
  ) async {
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      delayed.repos,
      programId: 'p1',
      autoCommit: true,
    );

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    delayed.programs.holdNextConditionalRollback();
    await tester.tap(find.byType(AppSnackBarAction));
    await delayed.programs.conditionalRollbackStarted;
    final titleField = tester.widget<TextFormField>(
      find.byKey(const ValueKey('program-title')),
    );
    titleField.controller!.text = 'During Undo';
    titleField.onChanged!('During Undo');
    expect(titleField.controller!.text, 'During Undo');
    delayed.programs.releaseConditionalRollback();
    await tester.pumpAndSettle();

    final saved = await delayed.repos.programs.getById('p1');
    expect(saved!.title, 'During Undo');
    expect(saved.slots.single.performedAt, isNull);
  });

  testWidgets('persisted Undo preserves a later remote performed stamp', (
    tester,
  ) async {
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      delayed.repos,
      programId: 'p1',
      autoCommit: true,
    );

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump();
    delayed.programs.holdNextConditionalRollback();
    await tester.tap(find.byType(AppSnackBarAction));
    await delayed.programs.conditionalRollbackStarted;
    final titleField = tester.widget<TextFormField>(
      find.byKey(const ValueKey('program-title')),
    );
    titleField.controller!.text = 'Keep this title';
    titleField.onChanged!('Keep this title');
    final live = await delayed.repos.programs.getById('p1');
    final laterPerformedAt = DateTime.utc(2030, 1, 1, 0, 0, 1);
    delayed.programs.holdNextRead();
    delayed.programs.releaseConditionalRollback();
    await delayed.programs.readStarted;
    await delayed.repos.programs.update(
      live!.copyWith(
        slots: [live.slots.single.copyWith(performedAt: laterPerformedAt)],
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    delayed.programs.releaseRead();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    final saved = await delayed.repos.programs.getById('p1');
    expect(saved!.title, 'Keep this title');
    expect(saved.slots.single.performedAt, laterPerformedAt);
  });

  testWidgets('persisted Undo keeps an archive made elsewhere meanwhile', (
    tester,
  ) async {
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      delayed.repos,
      programId: 'p1',
      autoCommit: true,
    );

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump();
    delayed.programs.holdNextConditionalRollback();
    await tester.tap(find.byType(AppSnackBarAction));
    await delayed.programs.conditionalRollbackStarted;
    final live = await delayed.repos.programs.getById('p1');
    final archivedAt = DateTime.utc(2030, 1, 1, 0, 0, 1);
    delayed.programs.holdNextRead();
    delayed.programs.releaseConditionalRollback();
    await delayed.programs.readStarted;
    // Another device archives the program while the Undo is merging.
    await delayed.repos.programs.update(
      live!.copyWith(archivedAt: archivedAt, updatedAt: DateTime.now().toUtc()),
    );
    delayed.programs.releaseRead();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    final saved = await delayed.repos.programs.getById('p1');
    expect(saved!.archivedAt, archivedAt);
    // The builder's own copy follows the merge too, so it offers Unarchive.
    expect(find.byTooltip('Unarchive'), findsOneWidget);
    expect(find.byTooltip('Archive'), findsNothing);
  });

  testWidgets('persisted Undo preserves a local re-mark during live read', (
    tester,
  ) async {
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      delayed.repos,
      programId: 'p1',
      autoCommit: true,
    );

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('program-title')),
      'Before Undo',
    );
    delayed.programs.holdNextConditionalRollback();
    await tester.tap(find.byType(AppSnackBarAction));
    await delayed.programs.conditionalRollbackStarted;
    delayed.programs.holdNextRead();
    delayed.programs.releaseConditionalRollback();
    await delayed.programs.readStarted;

    final localPerformedAt = DateTime.utc(2030, 1, 1, 0, 0, 2);
    final slotEditor = tester.widget<ProgramSlotListEditor>(
      find.byType(ProgramSlotListEditor),
    );
    slotEditor.onSlotChanged(
      0,
      slotEditor.slots.single.copyWith(performedAt: localPerformedAt),
    );
    await tester.pump();
    delayed.programs.releaseRead();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    final saved = await delayed.repos.programs.getById('p1');
    expect(saved!.title, 'Before Undo');
    expect(saved.slots.single.performedAt, localPerformedAt);
  });

  testWidgets(
    'persisted Undo merges remote stamp with local slot edit during live read',
    (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.dances.create(
        _dance(id: 'd1', title: 'Newly Called'),
      );
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Before Undo',
      );
      delayed.programs.holdNextConditionalRollback();
      await tester.tap(find.byType(AppSnackBarAction));
      await delayed.programs.conditionalRollbackStarted;
      final laterPerformedAt = DateTime.utc(2030, 1, 1, 0, 0, 3);
      delayed.programs.holdNextRead();
      delayed.programs.releaseConditionalRollback();
      await delayed.programs.readStarted;
      await delayed.repos.programs.update(
        _program(
          id: 'p1',
          title: 'Remote update',
          slots: [
            ProgramSlot(
              id: 's0',
              position: 0,
              danceId: 'd1',
              performedAt: laterPerformedAt,
            ),
          ],
        ),
      );

      final slotEditor = tester.widget<ProgramSlotListEditor>(
        find.byType(ProgramSlotListEditor),
      );
      slotEditor.onSlotChanged(
        0,
        slotEditor.slots.single.copyWith(isAlt: true, clearPerformedAt: true),
      );
      await tester.pump();
      delayed.programs.releaseRead();
      await tester.pumpAndSettle();
      final refreshedEditor = tester.widget<ProgramSlotListEditor>(
        find.byType(ProgramSlotListEditor),
      );
      expect(refreshedEditor.slots.single.performedAt, laterPerformedAt);
      final beforeSave = await delayed.repos.programs.getById('p1');
      expect(beforeSave!.slots.single.performedAt, laterPerformedAt);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      final saved = await delayed.repos.programs.getById('p1');
      expect(saved!.title, 'Before Undo');
      expect(saved.slots.single.isAlt, isTrue);
      expect(saved.slots.single.performedAt, laterPerformedAt);
    },
  );

  testWidgets(
    'persisted Undo merges remote program fields with a local edit during live read',
    (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.dances.create(
        _dance(id: 'd1', title: 'Newly Called'),
      );
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      delayed.programs.holdNextRead();
      await tester.tap(find.byType(AppSnackBarAction));
      await delayed.programs.readStarted;
      await tester.pump();

      final remote = await delayed.repos.programs.getById('p1');
      await delayed.repos.programs.update(
        remote!.copyWith(
          title: 'Remote update',
          updatedAt: DateTime.now().toUtc(),
        ),
      );
      final slotEditor = tester.widget<ProgramSlotListEditor>(
        find.byType(ProgramSlotListEditor),
      );
      slotEditor.onSlotChanged(
        0,
        slotEditor.slots.single.copyWith(isAlt: true),
      );
      await tester.pump();
      delayed.programs.releaseRead();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      final saved = await delayed.repos.programs.getById('p1');
      expect(saved!.title, 'Remote update');
      expect(saved.slots.single.isAlt, isTrue);
      expect(saved.slots.single.performedAt, isNull);
    },
  );

  testWidgets('persisted Undo carries a remote dialectName through the merge '
      '(issue #1554)', (tester) async {
    // Same scenario as 'persisted Undo merges remote program fields with a
    // local edit during live read': a remote write lands during the live
    // read and the user edits locally, so Undo takes `_mergeUndoProgram`.
    // The editor cannot edit dialectName, so the live value must win.
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      delayed.repos,
      programId: 'p1',
      autoCommit: true,
    );

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    delayed.programs.holdNextRead();
    await tester.tap(find.byType(AppSnackBarAction));
    await delayed.programs.readStarted;
    await tester.pump();

    final remote = await delayed.repos.programs.getById('p1');
    await delayed.repos.programs.update(
      remote!.copyWith(
        dialectName: 'Leads/Follows',
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    final slotEditor = tester.widget<ProgramSlotListEditor>(
      find.byType(ProgramSlotListEditor),
    );
    slotEditor.onSlotChanged(0, slotEditor.slots.single.copyWith(isAlt: true));
    await tester.pump();
    delayed.programs.releaseRead();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    final saved = await delayed.repos.programs.getById('p1');
    expect(saved!.slots.single.isAlt, isTrue);
    expect(saved.dialectName, 'Leads/Follows');
  });

  testWidgets('persisted Undo keeps a deleted-dance slot through the merge '
      '(pre-release audit finding GAPC-03)', (tester) async {
    // As above: an edit during the live read sends Undo through
    // `_mergeUndoSlots`, which rebuilds every slot. A slot holding the title
    // of a dance since deleted for good must come out still marked so, not
    // as a plain note.
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        slots: [
          ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
          ProgramSlot(
            id: 's1',
            position: 1,
            text: 'Long Gone Reel',
            isPurgedDance: true,
          ),
        ],
      ),
    );
    await _pumpBuilder(
      tester,
      delayed.repos,
      programId: 'p1',
      autoCommit: true,
    );

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    delayed.programs.holdNextRead();
    await tester.tap(find.byType(AppSnackBarAction));
    await delayed.programs.readStarted;
    await tester.pump();

    final slotEditor = tester.widget<ProgramSlotListEditor>(
      find.byType(ProgramSlotListEditor),
    );
    slotEditor.onSlotChanged(0, slotEditor.slots.first.copyWith(isAlt: true));
    await tester.pump();
    delayed.programs.releaseRead();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    final saved = await delayed.repos.programs.getById('p1');
    expect(saved!.slots.first.isAlt, isTrue);
    expect(saved.slots.first.performedAt, isNull);
    final purged = saved.slots.singleWhere((slot) => slot.id == 's1');
    expect(purged.danceId, isNull);
    expect(purged.text, 'Long Gone Reel');
    expect(purged.isPurgedDance, isTrue);
  });

  testWidgets('persisted Undo keeps a calendar record a remote write set '
      '(pre-release audit finding E1-01)', (tester) async {
    // As above: the editor never edits the calendar fields, so a value a
    // remote write set during the live read must survive Undo. Its write
    // takes them from the stored program (`before` in the save), which is
    // what this catches; dropping the calendar digest there would stop the
    // calendar import ever comparing the program with its calendar again.
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      delayed.repos,
      programId: 'p1',
      autoCommit: true,
    );

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    delayed.programs.holdNextRead();
    await tester.tap(find.byType(AppSnackBarAction));
    await delayed.programs.readStarted;
    await tester.pump();

    final remote = await delayed.repos.programs.getById('p1');
    await delayed.repos.programs.update(
      remote!.copyWith(
        calendarEventKey: 'a' * 64,
        calendarFeedDigest: 'c' * 64,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    final slotEditor = tester.widget<ProgramSlotListEditor>(
      find.byType(ProgramSlotListEditor),
    );
    slotEditor.onSlotChanged(0, slotEditor.slots.single.copyWith(isAlt: true));
    await tester.pump();
    delayed.programs.releaseRead();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    final saved = await delayed.repos.programs.getById('p1');
    expect(saved!.slots.single.isAlt, isTrue);
    expect(saved.calendarEventKey, 'a' * 64);
    expect(saved.calendarFeedDigest, 'c' * 64);
  });

  testWidgets('failed persisted Undo keeps edits made during live recovery', (
    tester,
  ) async {
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      delayed.repos,
      programId: 'p1',
      autoCommit: true,
    );

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    delayed.programs.failConditionalRollback = true;
    delayed.programs.holdNextRead();
    await tester.tap(find.byType(AppSnackBarAction));
    await delayed.programs.readStarted;
    final titleField = tester.widget<TextFormField>(
      find.byKey(const ValueKey('program-title')),
    );
    titleField.controller!.text = 'During Failure';
    titleField.onChanged!('During Failure');
    delayed.programs.releaseRead();
    await tester.pumpAndSettle();

    final saved = await delayed.repos.programs.getById('p1');
    expect(saved!.title, 'During Failure');
    expect(saved.slots.single.performedAt, isNotNull);
  });

  testWidgets('failed persisted Undo reschedules an edit made before Undo', (
    tester,
  ) async {
    final delayed = openTestRepositoriesWithDelayedPrograms();
    await delayed.repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
    await delayed.repos.programs.create(
      _program(
        id: 'p1',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      delayed.repos,
      programId: 'p1',
      autoCommit: true,
    );

    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('program-title')),
      'Before Undo',
    );
    final remote = await delayed.repos.programs.getById('p1');
    await delayed.repos.programs.update(
      remote!.copyWith(notes: 'Remote note', updatedAt: DateTime.now().toUtc()),
    );
    delayed.programs.failConditionalRollback = true;
    await tester.tap(find.byType(AppSnackBarAction));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    final saved = await delayed.repos.programs.getById('p1');
    expect(saved!.title, 'Before Undo');
    expect(saved.notes, 'Remote note');
    expect(saved.slots.single.performedAt, isNotNull);
  });

  testWidgets(
    'persisted Undo shows missing state after deletion during clean live refresh',
    (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.dances.create(
        _dance(id: 'd1', title: 'Newly Called'),
      );
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      delayed.programs.holdNextRead();
      await tester.tap(find.byType(AppSnackBarAction));
      await delayed.programs.readStarted;
      await delayed.repos.programs.softDelete(
        'p1',
        at: DateTime.utc(2030, 1, 1),
      );
      delayed.programs.releaseRead();
      await tester.pumpAndSettle();

      expect(find.text('This program no longer exists.'), findsOneWidget);
      expect(find.byKey(const ValueKey('save-program')), findsNothing);
    },
  );

  testWidgets(
    'persisted Undo does not resurrect a program deleted during live refresh',
    (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.dances.create(
        _dance(id: 'd1', title: 'Newly Called'),
      );
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Local edit',
      );
      delayed.programs.holdNextRead();
      await tester.tap(find.byType(AppSnackBarAction));
      await delayed.programs.readStarted;
      await delayed.repos.programs.softDelete(
        'p1',
        at: DateTime.utc(2030, 1, 1),
      );
      delayed.programs.releaseRead();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(find.text('This program no longer exists.'), findsOneWidget);
      expect(await delayed.repos.programs.getById('p1'), isNull);
      expect(
        (await delayed.repos.programs.getById(
          'p1',
          includeDeleted: true,
        ))!.deletedAt,
        isNotNull,
      );
    },
  );

  testWidgets(
    'failed persisted Undo preserves a slot edit during venue recovery',
    (tester) async {
      final delayed = openTestRepositoriesWithDelayedProgramsAndVenues();
      await delayed.repos.venues.upsert(Venue(id: 'v1', name: 'Old Hall'));
      await delayed.repos.dances.create(
        _dance(id: 'd1', title: 'Newly Called'),
      );
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          venueId: 'v1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      delayed.programs.failConditionalRollback = true;
      delayed.venues.holdNextRead();
      await tester.tap(find.byType(AppSnackBarAction));
      await delayed.venues.readStarted;

      final slotEditor = tester.widget<ProgramSlotListEditor>(
        find.byType(ProgramSlotListEditor),
      );
      slotEditor.onSlotChanged(
        0,
        slotEditor.slots.single.copyWith(isAlt: true),
      );
      await tester.pump();
      delayed.venues.releaseRead();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      final saved = await delayed.repos.programs.getById('p1');
      expect(saved!.slots.single.isAlt, isTrue);
      expect(saved.slots.single.performedAt, isNotNull);
    },
  );

  testWidgets(
    'persisted Undo merges concurrent slot membership before a local save',
    (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.dances.create(_dance(id: 'd1', title: 'First Dance'));
      await delayed.repos.dances.create(
        _dance(id: 'd2', title: 'Second Dance'),
      );
      await delayed.repos.dances.create(
        _dance(id: 'd3', title: 'Remote Dance'),
      );
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          slots: [
            ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's1', position: 1, danceId: 'd2'),
          ],
        ),
      );
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Local edit',
      );
      delayed.programs.holdNextRead();
      await tester.tap(find.byType(AppSnackBarAction));
      await delayed.programs.readStarted;
      await delayed.repos.programs.update(
        _program(
          id: 'p1',
          title: 'Remote edit',
          notes: 'Remote note',
          slots: [
            ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's2', position: 1, danceId: 'd3'),
          ],
        ),
      );
      delayed.programs.releaseRead();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      final saved = await delayed.repos.programs.getById('p1');
      expect(saved!.title, 'Local edit');
      expect(saved.notes, 'Remote note');
      expect(saved.slots.map((slot) => slot.id), ['s0', 's2']);
    },
  );

  testWidgets(
    'persisted Undo refreshes a remotely changed venue during a local edit',
    (tester) async {
      final delayed = openTestRepositoriesWithDelayedProgramsAndVenues();
      await delayed.repos.venues.upsert(Venue(id: 'v1', name: 'Old Hall'));
      await delayed.repos.venues.upsert(Venue(id: 'v2', name: 'New Hall'));
      await delayed.repos.dances.create(_dance(id: 'd1', title: 'First Dance'));
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          venueId: 'v1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );
      await _expandMoreDetails(tester);
      expect(find.textContaining('Old Hall'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Local edit',
      );
      delayed.programs.holdNextRead();
      delayed.venues.holdNextRead();
      await tester.tap(find.byType(AppSnackBarAction));
      await delayed.programs.readStarted;
      final remote = await delayed.repos.programs.getById('p1');
      await delayed.repos.programs.update(
        remote!.copyWith(venueId: 'v2', updatedAt: DateTime.now().toUtc()),
      );
      await tester.pump();
      delayed.venues.holdNextRead();
      delayed.programs.releaseRead();
      await delayed.venues.readStarted;
      delayed.venues.releaseRead();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(find.textContaining('New Hall'), findsOneWidget);
      expect(find.textContaining('Old Hall'), findsNothing);
      final saved = await delayed.repos.programs.getById('p1');
      expect(saved!.title, 'Local edit');
      expect(saved.venueId, 'v2');
    },
  );

  testWidgets(
    'persisted Undo preserves the order of a concurrent slot insertion',
    (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.dances.create(_dance(id: 'd1', title: 'First Dance'));
      await delayed.repos.dances.create(
        _dance(id: 'd2', title: 'Second Dance'),
      );
      await delayed.repos.dances.create(
        _dance(id: 'd3', title: 'Inserted Dance'),
      );
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          slots: [
            ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's1', position: 1, danceId: 'd2'),
          ],
        ),
      );
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Local edit',
      );
      delayed.programs.holdNextRead();
      await tester.tap(find.byType(AppSnackBarAction));
      await delayed.programs.readStarted;
      await delayed.repos.programs.update(
        _program(
          id: 'p1',
          title: 'Remote edit',
          slots: [
            ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's2', position: 1, danceId: 'd3'),
            ProgramSlot(id: 's1', position: 2, danceId: 'd2'),
          ],
        ),
      );
      delayed.programs.releaseRead();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      final saved = await delayed.repos.programs.getById('p1');
      expect(saved!.title, 'Local edit');
      expect(saved.slots.map((slot) => slot.id), ['s0', 's2', 's1']);
    },
  );

  testWidgets('blocks clearing a free-text slot to empty', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's0', position: 0, text: 'Break')],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit slot'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('slot-edit-note')), '');
    await tester.tap(find.byKey(const ValueKey('slot-edit-save')));
    await tester.pumpAndSettle();

    // Dialog stays open with an error; original text is preserved.
    expect(find.text('Enter some text for this slot.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('slot-edit-cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final saved = await repos.programs.getById('p1');
    expect(saved!.slots.single.text, 'Break');
  });

  testWidgets('save advances updatedAt', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Night',
        createdAt: DateTime.utc(2000),
        updatedAt: DateTime.utc(2000),
      ),
    );
    final before = (await repos.programs.getById('p1'))!.updatedAt;
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.enterText(
      find.byKey(const ValueKey('program-title')),
      'Night Revised',
    );
    await tester.tap(find.byKey(const ValueKey('save-program')));
    await tester.pumpAndSettle();

    final after = (await repos.programs.getById('p1'))!.updatedAt;
    expect(after.isAfter(before), isTrue);
  });

  testWidgets('a program that mixes forms shows each dance in its own '
      'form\'s dialect (ADR-006 S3, S5)', (tester) async {
    final repos = openTestRepositories();
    const detail = Formation(
      FormationShape.dupleImproper,
      detail: 'role1s face out',
    );
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Contra Dance',
        figures: [Figure(move: 'balance')],
      ).copyWith(formation: detail),
    );
    await repos.dances.create(
      _dance(
        id: 'd2',
        title: 'English Dance',
        figures: [Figure(move: 'ecd_honor')],
      ).copyWith(form: DanceForm.ecd, formation: detail),
    );
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Mixed night',
        slots: [
          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
        ],
      ),
    );
    final english = Dialect.canonical.copyWith(
      name: 'English test',
      moves: {'ecd_honor': 'bow and curtsey'},
    );
    await _pumpBuilder(
      tester,
      repos,
      programId: 'p1',
      dialects: DialectsByForm({
        DanceForm.contra: Dialect.larksRobins,
        DanceForm.ecd: english,
      }),
    );
    final renderer = FigureRenderer(shippedTaxonomies.anyForm);
    final contraDetail = renderer.renderFreeText(
      'role1s face out',
      Dialect.larksRobins,
    );
    final englishDetail = renderer.renderFreeText('role1s face out', english);
    // A control: the two dialects word the detail differently.
    expect(contraDetail, isNot(englishDetail));

    // Build tab: each dance names its form, since the forms are mixed.
    Finder slot(String id, String text) => find.descendant(
      of: find.byKey(ValueKey('slot-$id')),
      matching: find.textContaining(text),
    );
    expect(slot('s1', 'Contra · '), findsOneWidget);
    expect(slot('s2', 'English (ECD) · '), findsOneWidget);
    expect(slot('s1', contraDetail), findsOneWidget);
    expect(slot('s2', englishDetail), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
    await tester.pumpAndSettle();
    final table = find.byKey(const ValueKey('program-matrix-table'));
    // The English figure's column is named in the English dialect.
    expect(
      find.descendant(of: table, matching: find.text('bow and curtsey')),
      findsOneWidget,
    );
    // Each row's formation detail is in its own dance's dialect.
    expect(
      find.descendant(of: table, matching: find.textContaining(contraDetail)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: table, matching: find.textContaining(englishDetail)),
      findsOneWidget,
    );
  });

  testWidgets('a dance in Recently deleted makes no mix (ADR-006 S5)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Contra Dance',
        figures: [Figure(move: 'swing')],
      ),
    );
    await repos.dances.create(
      _dance(
        id: 'd2',
        title: 'English Dance',
        figures: [Figure(move: 'ecd_honor')],
      ).copyWith(form: DanceForm.ecd),
    );
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Contra night',
        slots: [
          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
        ],
      ),
    );
    await repos.dances.softDelete('d2', at: DateTime.utc(2026, 2));
    await _pumpBuilder(tester, repos, programId: 'p1');
    expect(find.byKey(const ValueKey('slot-s2')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('slot-s1')),
        matching: find.textContaining('Contra · '),
      ),
      findsNothing,
    );
  });

  testWidgets('a contra figure in square dances is borrowed, so its column '
      'takes contra\'s name whether only squares use it or forms mix '
      '(ADR-006 S5; ADR-010 §4.7, §9)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'sq',
        title: 'Square Dance',
        figures: [
          Figure(move: 'balance'),
          Figure(move: 'swing'),
        ],
      ).copyWith(form: DanceForm.square),
    );
    await repos.dances.create(
      _dance(
        id: 'co',
        title: 'Contra Dance',
        figures: [Figure(move: 'swing')],
      ),
    );
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Squares and a contra',
        slots: [
          ProgramSlot(id: 's1', position: 0, danceId: 'sq'),
          ProgramSlot(id: 's2', position: 1, danceId: 'co'),
        ],
      ),
    );
    final square = Dialect.canonical.copyWith(
      name: 'Square test',
      moves: {'balance': 'square balance', 'swing': 'square swing'},
    );
    await _pumpBuilder(
      tester,
      repos,
      programId: 'p1',
      dialects: DialectsByForm({
        DanceForm.contra: Dialect.canonical,
        DanceForm.square: square,
      }),
    );
    await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
    await tester.pumpAndSettle();
    final table = find.byKey(const ValueKey('program-matrix-table'));
    Finder header(String text) =>
        find.descendant(of: table, matching: find.textContaining(text));

    // Only the square dance balances. Since squares joined borrowing, a
    // contra figure in a square dance is a borrowed one, named by contra's
    // dialect with the squares' role terms (ADR-010 §4.7), so the square
    // dialect's name for it, from before squares had calls of their own, is
    // not used.
    expect(header('balance'), findsWidgets);
    expect(header('square balance'), findsNothing);
    // Both dances swing: the shared column reads in contra's.
    expect(header('swing'), findsWidgets);
    expect(header('square swing'), findsNothing);
  });

  testWidgets('a column no dance uses reads in a one-form program\'s '
      'dialect (ADR-006 S5)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'sq',
        title: 'Square Dance',
        figures: [
          Figure(move: 'swing', params: const {'who': 'partners'}),
        ],
      ).copyWith(form: DanceForm.square),
    );
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Squares',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'sq')],
      ),
    );
    final square = Dialect.canonical.copyWith(
      name: 'Square test',
      moves: {'swing': 'twirl'},
    );
    await _pumpBuilder(
      tester,
      repos,
      programId: 'p1',
      dialects: DialectsByForm({
        DanceForm.contra: Dialect.canonical,
        DanceForm.square: square,
      }),
    );
    await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
    await tester.pumpAndSettle();
    final table = find.byKey(const ValueKey('program-matrix-table'));
    Finder header(String text) =>
        find.descendant(of: table, matching: find.textContaining(text));

    // The partner swing the dance uses and the baseline neighbor swing it
    // doesn't both read in the squares' wording dialect, which, since
    // squares joined borrowing, names a contra figure as contra's dialect
    // does (ADR-010 §4.7, §9): the square dialect's own name for it is not
    // used. `matrix_column_dialect_test.dart` checks the role terms.
    expect(header('partner swing'), findsOneWidget);
    expect(header('neighbor swing'), findsOneWidget);
    expect(header('twirl'), findsNothing);
  });

  testWidgets('Matrix tab renders the programming matrix from draft slots', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Matrix Dance',
        figures: [
          Figure(move: 'swing'),
          Figure(move: 'balance'),
        ],
      ),
    );
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    // Build tab is showing first; switch to the Matrix tab.
    await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('program-matrix-table')), findsOneWidget);
    expect(find.text('Matrix Dance'), findsOneWidget);
    // Swing splits into per-role columns; the partner baseline carries the
    // no-`who` swing.
    expect(find.text('partner swing'), findsOneWidget);
    expect(find.text('balance'), findsOneWidget);
    // Save is the program's, not the tab's: it stays on the read-only Matrix
    // tab and saves from Build (#3074, the group below).
    expect(find.byKey(const ValueKey('save-program')), findsOneWidget);
  });

  // #3074: Save and Ctrl/Cmd-S on the Matrix tab switch to Build, wait for its
  // form, and run the one save Build runs. A tab switch never saves by itself.
  group('Save from the Matrix tab (#3074)', () {
    // A focused field keeps the Build page alive offstage while Matrix shows
    // (EditableText's keep-alive). With [disposeBuild] the focus goes first,
    // so Build and its form are gone, as after a tap on a slot button.
    Future<void> openMatrix(
      WidgetTester tester, {
      bool disposeBuild = false,
    }) async {
      if (disposeBuild) {
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();
      }
      await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('program-matrix-table')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('program-title')), findsNothing);
      if (disposeBuild) {
        expect(
          find.byKey(const ValueKey('program-title'), skipOffstage: false),
          findsNothing,
          reason: 'the Build form must be unmounted for this test',
        );
      }
    }

    for (final disposeBuild in [true, false]) {
      testWidgets(
        'a new program saves once, with its slots '
        '(${disposeBuild ? 'Build page disposed' : 'Build kept alive by a focused field'})',
        (tester) async {
          final delayed = openTestRepositoriesWithDelayedPrograms();
          final savedIds = <String>[];
          await _pumpBuilder(tester, delayed.repos, onSaved: savedIds.add);

          await tester.enterText(
            find.byKey(const ValueKey('program-title')),
            'Matrix Night',
          );
          await tester.tap(find.byKey(const ValueKey('insert-break-slot')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('insert-break-slot')));
          await tester.pumpAndSettle();
          await openMatrix(tester, disposeBuild: disposeBuild);
          if (!disposeBuild) {
            expect(
              find.byKey(const ValueKey('program-title'), skipOffstage: false),
              findsOneWidget,
              reason: 'the focused title keeps Build mounted offstage',
            );
          }

          await tester.tap(find.byKey(const ValueKey('save-program')));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(delayed.programs.writesStarted, 1);
          final all = await delayed.repos.programs.listAll();
          expect(all, hasLength(1));
          expect(all.single.title, 'Matrix Night');
          expect(all.single.slots, hasLength(2));
          expect(savedIds, [all.single.id]);
          // It landed on Build, where the form it validated lives.
          expect(find.byKey(const ValueKey('program-title')), findsOneWidget);
        },
      );
    }

    testWidgets('a blank title lands on Build with the error shown and '
        'focused, the slots kept and nothing stored', (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.dances.create(_dance(id: 'd1', title: 'Kept Dance'));
      await delayed.repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );
      final writesBefore = delayed.programs.writesStarted;
      await _pumpBuilder(tester, delayed.repos, programId: 'p1');

      await tester.enterText(find.byKey(const ValueKey('program-title')), '');
      await tester.tap(find.byKey(const ValueKey('insert-break-slot')));
      await tester.pumpAndSettle();
      await openMatrix(tester, disposeBuild: true);

      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final title = find.byKey(const ValueKey('program-title'));
      expect(title, findsOneWidget);
      expect(
        find.descendant(of: title, matching: find.text('A title is required.')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<EditableText>(
              find.descendant(of: title, matching: find.byType(EditableText)),
            )
            .focusNode
            .hasFocus,
        isTrue,
      );
      // The dance slot is still in Build's set list (the inline picker lists
      // the library's dances too, so look inside the slot list only).
      expect(
        find.descendant(
          of: find.byType(ProgramSlotListEditor),
          matching: find.text('Kept Dance'),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('program-slots-dance-count')),
            )
            .data,
        '1 dance',
      );
      expect(delayed.programs.writesStarted, writesBefore);
      final stored = await delayed.repos.programs.getById('p1');
      expect(stored!.title, 'Night');
      expect(stored.slots, hasLength(1));

      // Fixing the title and saving from Build keeps both slots.
      await tester.enterText(title, 'Night, fixed');
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();
      final fixed = await delayed.repos.programs.getById('p1');
      expect(fixed!.title, 'Night, fixed');
      expect(fixed.slots, hasLength(2));
    });

    testWidgets('Ctrl/Cmd-S pressed twice during the switch writes once', (
      tester,
    ) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.programs.create(_program(id: 'p1', title: 'Night'));
      final writesBefore = delayed.programs.writesStarted;
      final savedIds = <String>[];
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        onSaved: savedIds.add,
      );

      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Night, renamed',
      );
      await openMatrix(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(delayed.programs.writesStarted - writesBefore, 1);
      expect(savedIds, ['p1']);
      expect(
        (await delayed.repos.programs.getById('p1'))!.title,
        'Night, renamed',
      );
    });

    testWidgets('with auto-save on, switching tabs writes nothing by itself', (
      tester,
    ) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.programs.create(_program(id: 'p1', title: 'Night'));
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );
      final writesBefore = delayed.programs.writesStarted;

      // A clean program: the switch there and back schedules nothing.
      await openMatrix(tester);
      await tester.tap(find.byKey(const ValueKey('program-build-tab')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(delayed.programs.writesStarted, writesBefore);

      // An edit schedules its own commit; the switch adds no second one.
      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Night, edited',
      );
      await openMatrix(tester);
      await tester.tap(find.byKey(const ValueKey('program-build-tab')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(delayed.programs.writesStarted - writesBefore, 1);
      expect(
        (await delayed.repos.programs.getById('p1'))!.title,
        'Night, edited',
      );
    });

    testWidgets('Save is off on the Matrix tab while a leaving action runs', (
      tester,
    ) async {
      final db = openWidgetTestDatabase();
      final programs = _GatedProgramRepository(db);
      final repos = CompendiumRepositories(
        db,
        contraTaxonomy,
        programs: programs,
      );
      await repos.programs.create(_program(id: 'p1', title: 'Doomed'));
      var deletedCalls = 0;
      await _pump(
        tester,
        repos,
        programId: 'p1',
        onDeleted: () => deletedCalls++,
      );
      await openMatrix(tester);

      await tester.tap(find.byKey(const ValueKey('delete-program')));
      await tester.pump();
      await tester.pump();
      expect(programs.softDeleteCalls, 1);

      expect(
        tester
            .widget<AppBarTextAction>(
              find.byKey(const ValueKey('save-program')),
            )
            .onPressed,
        isNull,
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      await tester.pump();
      // Ctrl/Cmd-S did not leave Matrix for a save that cannot run.
      expect(
        find.byKey(const ValueKey('program-matrix-table')),
        findsOneWidget,
      );

      programs.release();
      await tester.pumpAndSettle();
      expect(deletedCalls, 1);
      final stored = await repos.programs.getById('p1', includeDeleted: true);
      expect(stored!.deletedAt, isNotNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('with auto-save on, a commit queued before the switch is not '
        'written again by the Save', (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.programs.create(_program(id: 'p1', title: 'Night'));
      await _pumpBuilder(
        tester,
        delayed.repos,
        programId: 'p1',
        autoCommit: true,
      );
      final writesBefore = delayed.programs.writesStarted;

      // The edit queues its auto-commit (500 ms); Save is pressed on Matrix
      // before it fires, and the switch back would outlast it.
      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Night, edited',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(delayed.programs.writesStarted, writesBefore);
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(delayed.programs.writesStarted - writesBefore, 1);
      expect(
        (await delayed.repos.programs.getById('p1'))!.title,
        'Night, edited',
      );
    });

    // Routed: `_save` pops the editor's route with the program's id.
    Future<List<String?>> pumpRouted(
      WidgetTester tester,
      CompendiumRepositories repos,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
      addTearDown(notifier.dispose);
      final results = <String?>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => RepositoriesScope(
            repositories: repos,
            child: ActiveDialectScope(notifier: notifier, child: child!),
          ),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                results.add(
                  await Navigator.of(context).push<String>(
                    MaterialPageRoute(
                      builder: (_) =>
                          const ProgramEditorScreen(programId: 'p1'),
                    ),
                  ),
                );
              },
              child: const Text('Open builder'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open builder'));
      await tester.pumpAndSettle();
      return results;
    }

    testWidgets('Back during the switch waits; the Save then leaves with the '
        'program', (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.programs.create(_program(id: 'p1', title: 'Night'));
      final results = await pumpRouted(tester, delayed.repos);
      final writesBefore = delayed.programs.writesStarted;

      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Night, edited',
      );
      await openMatrix(tester, disposeBuild: true);
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.byType(ProgramEditorScreen), findsNothing);
      expect(results, ['p1']);
      expect(delayed.programs.writesStarted - writesBefore, 1);
      expect(
        (await delayed.repos.programs.getById('p1'))!.title,
        'Night, edited',
      );
    });

    testWidgets('a dialog opened during the switch is not popped by the Save', (
      tester,
    ) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      await delayed.repos.programs.create(_program(id: 'p1', title: 'Night'));
      final results = await pumpRouted(tester, delayed.repos);

      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Night, edited',
      );
      await openMatrix(tester, disposeBuild: true);
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pump();
      unawaited(
        showDialog<void>(
          context: tester.element(find.byType(ProgramEditorScreen)),
          builder: (_) => const AlertDialog(title: Text('Probe dialog')),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Probe dialog'), findsOneWidget);
      expect(results, isEmpty, reason: 'the editor route is still open');
      expect(
        find.byType(ProgramEditorScreen, skipOffstage: false),
        findsOneWidget,
      );
    });
  });

  // Perform belongs to the program's summary; the builder is for editing.
  for (final size in [const Size(1200, 2000), const Size(360, 800)]) {
    testWidgets('the builder offers no Perform, on the bar or in ⋮ '
        '(${size.width.toInt()} wide)', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
      await repos.programs.create(
        _program(
          id: 'p1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(tester, repos, programId: 'p1', size: size);
      // MediaQuery reads the view's size, not the test surface's.
      tester.view.physicalSize = size * tester.view.devicePixelRatio;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('perform-program')), findsNothing);
      expect(find.byTooltip('Perform this program'), findsNothing);
      final overflow = find.byKey(const ValueKey('program-actions-overflow'));
      if (size.width < AppBreakpoints.compact) {
        expect(overflow, findsOneWidget);
        await tester.tap(overflow);
        await tester.pumpAndSettle();
        // The menu is open: its other entries are there, Perform is not.
        expect(find.byKey(const ValueKey('duplicate-program')), findsOneWidget);
        expect(find.byKey(const ValueKey('perform-program')), findsNothing);
        expect(find.text('Perform this program'), findsNothing);
      }
    });
  }

  for (final size in [const Size(1200, 2000), const Size(700, 1200)]) {
    testWidgets('Save is the top bar\'s last action and nothing floats over '
        'the slots (${size.width.toInt()} wide)', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Newly Called'));
      await repos.programs.create(
        _program(
          id: 'p1',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(tester, repos, programId: 'p1', size: size);

      final save = find.byKey(const ValueKey('save-program'));
      expect(
        find.descendant(of: find.byType(AppBar), matching: save),
        findsOneWidget,
      );
      // Last: right of every other action on the bar.
      final actions = find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(IconButton),
      );
      for (final action in tester.widgetList(actions)) {
        expect(
          tester.getCenter(save).dx,
          greaterThan(tester.getCenter(find.byWidget(action)).dx),
        );
      }
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('Save'), findsOneWidget);
    });
  }

  testWidgets(
    'Matrix alternate toggle is transient across tabs and responsive layouts',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Primary',
          figures: [Figure(move: 'swing')],
        ),
      );
      await repos.dances.create(
        _dance(
          id: 'd2',
          title: 'Alternate',
          figures: [Figure(move: 'balance')],
        ),
      );
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [
            ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's2', position: 1, danceId: 'd2', isAlt: true),
          ],
        ),
      );
      await _pumpBuilder(tester, repos, programId: 'p1');

      await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
      await tester.pumpAndSettle();
      expect(find.text('Primary'), findsOneWidget);
      expect(find.text('Alternate'), findsOneWidget);
      expect(find.byTooltip('Hide alternate rows'), findsOneWidget);
      expect(find.byTooltip('Show phrase labels'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('program-matrix-toggle-alternates')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Primary'), findsOneWidget);
      expect(find.text('Alternate'), findsNothing);
      expect(find.byTooltip('Show alternate rows'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('program-matrix-toggle-phrases')),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Show presence glyphs'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('program-build-tab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
      await tester.pumpAndSettle();
      expect(find.text('Alternate'), findsNothing);
      expect(find.byTooltip('Show presence glyphs'), findsOneWidget);

      await tester.binding.setSurfaceSize(const Size(360, 720));
      await tester.pumpAndSettle();
      expect(find.text('Alternate'), findsNothing);
      expect(find.byTooltip('Show presence glyphs'), findsOneWidget);

      expect((await repos.programs.getById('p1'))!.hideAlternates, isFalse);
    },
  );

  testWidgets('Matrix alternate toggle resets when the editor route closes', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Primary',
        figures: [Figure(move: 'swing')],
      ),
    );
    await repos.dances.create(
      _dance(
        id: 'd2',
        title: 'Alternate',
        figures: [Figure(move: 'balance')],
      ),
    );
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's2', position: 1, danceId: 'd2', isAlt: true),
        ],
      ),
    );

    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) =>
            RepositoriesScope(repositories: repos, child: child!),
        home: const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> openEditor() async {
      navigatorKey.currentState!.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const ProgramEditorScreen(programId: 'p1'),
        ),
      );
      await tester.pumpAndSettle();
    }

    await openEditor();
    await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('program-matrix-toggle-alternates')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Alternate'), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('program-matrix-toggle-phrases')),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Show presence glyphs'), findsOneWidget);

    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    await openEditor();
    await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
    await tester.pumpAndSettle();
    expect(find.text('Alternate'), findsOneWidget);
    expect(find.byTooltip('Show phrase labels'), findsOneWidget);
  });

  // Issue #1413: a primary and its alternates are one choice for a single
  // program position, so the matrix must not treat them as consecutive dances.
  // Program: Dance1, Dance2a, Dance2b (alternate for Dance2a's position), Dance3.
  Future<void> pumpAlternateCollisionProgram(
    WidgetTester tester, {
    required String move1,
    required String move2a,
    required String move2b,
    required String move3,
  }) async {
    final repos = openTestRepositories();
    for (final (id, title, move) in [
      ('d1', 'Dance1', move1),
      ('d2a', 'Dance2a', move2a),
      ('d2b', 'Dance2b', move2b),
      ('d3', 'Dance3', move3),
    ]) {
      await repos.dances.create(
        _dance(
          id: id,
          title: title,
          figures: [testFigure(move: move, params: const {})],
        ),
      );
    }
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's2', position: 1, danceId: 'd2a'),
          ProgramSlot(id: 's3', position: 2, danceId: 'd2b', isAlt: true),
          ProgramSlot(id: 's4', position: 3, danceId: 'd3'),
        ],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');
    await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
    await tester.pumpAndSettle();
  }

  Finder collidingCell(String dance, String move) => find.bySemanticsLabel(
    RegExp('^$dance, .*$move: present, shares beats with an adjacent dance'),
  );

  testWidgets(
    'Matrix flags a repeat between a dance and the alternate that follows '
    'its neighbour (#1413)',
    (tester) async {
      final handle = tester.ensureSemantics();
      // Dance1 and Dance2b share `circle`; Dance2a sits between them in the
      // flat row order but is not the alternative that repeats it.
      await pumpAlternateCollisionProgram(
        tester,
        move1: 'circle',
        move2a: 'balance',
        move2b: 'circle',
        move3: 'promenade',
      );

      expect(collidingCell('Dance1', 'circle'), findsOneWidget);
      expect(collidingCell('Dance2b', 'circle'), findsOneWidget);
      handle.dispose();
    },
  );

  testWidgets(
    'Matrix does not flag a repeat between alternates of the same slot (#1413)',
    (tester) async {
      final handle = tester.ensureSemantics();
      await pumpAlternateCollisionProgram(
        tester,
        move1: 'circle',
        move2a: 'balance',
        move2b: 'balance',
        move3: 'promenade',
      );

      expect(collidingCell('Dance2a', 'balance'), findsNothing);
      expect(collidingCell('Dance2b', 'balance'), findsNothing);
      // The cells are still there and present — only the collision is gone.
      expect(
        find.bySemanticsLabel(RegExp('^Dance2a, .*balance: present')),
        findsOneWidget,
      );
      handle.dispose();
    },
  );

  testWidgets('Matrix tab exposes an enabled export/print PDF control', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Matrix Dance',
        figures: [
          Figure(move: 'swing'),
          Figure(move: 'balance'),
        ],
      ),
    );
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
    await tester.pumpAndSettle();

    final control = find.byKey(const ValueKey('program-matrix-export-pdf'));
    expect(control, findsOneWidget);
    expect(find.byTooltip('Export or print matrix as PDF'), findsOneWidget);
    // Actionable: the button has an onPressed callback.
    expect(tester.widget<IconButton>(control).onPressed, isNotNull);

    // Assistive-tech reachable: the control exposes an enabled, tappable button
    // with the expected accessible label in the semantics tree (not colour/icon
    // alone).
    final handle = tester.ensureSemantics();
    final semantics = tester.getSemantics(control).getSemanticsData();
    expect(semantics.hasAction(SemanticsAction.tap), isTrue);
    expect(semantics.tooltip, 'Export or print matrix as PDF');
    handle.dispose();

    // Keyboard-reachable: the enabled button establishes a focus node that can
    // accept focus and, once requested, becomes the primary focus. Resolved via
    // Focus.of from a descendant (the icon) with scopeOk: false, so it returns
    // the IconButton's own (non-scope) focus node and cannot silently fall back
    // to a surrounding FocusScope — exercising the real focus path a keyboard/Tab
    // user relies on.
    final iconContext = tester.element(
      find.descendant(
        of: control,
        matching: find.byIcon(Icons.picture_as_pdf_outlined),
      ),
    );
    final focusNode = Focus.of(iconContext, scopeOk: false);
    expect(focusNode.canRequestFocus, isTrue);
    focusNode.requestFocus();
    await tester.pump();
    expect(focusNode.hasPrimaryFocus, isTrue);
  });

  testWidgets('matrix PDF export is laid out landscape on the paper the print '
      'dialog chose, not A4 (OUT-4)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Matrix Dance',
        figures: [
          Figure(move: 'swing'),
          Figure(move: 'balance'),
        ],
      ),
    );
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
      ),
    );
    LayoutCallback? captured;
    String? jobName;
    await _pumpBuilder(
      tester,
      repos,
      programId: 'p1',
      pdfLayouter: ({required name, required onLayout}) async {
        jobName = name;
        captured = onLayout;
      },
    );
    await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('program-matrix-export-pdf')));
    await tester.pumpAndSettle();

    expect(captured, isNotNull);
    expect(pdfMediaBox(await captured!(PdfPageFormat.letter)), (792, 612));
    // Its own job name, so saving it beside the set-list PDF does not collide.
    expect(jobName, 'Night_Programming_matrix');
  });

  testWidgets('matrix PDF export shows a snackbar and logs when the layouter '
      'throws', (tester) async {
    final sink = _RecordingSink();
    installCaughtErrorLog(sink);
    addTearDown(resetCaughtErrorLogForTesting);
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Matrix Dance',
        figures: [
          Figure(move: 'swing'),
          Figure(move: 'balance'),
        ],
      ),
    );
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      repos,
      programId: 'p1',
      pdfLayouter: ({required name, required onLayout}) async =>
          throw StateError('no printer'),
    );
    await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('program-matrix-export-pdf')));
    await tester.pumpAndSettle();

    expect(
      find.text("Couldn't export this set list. Try again."),
      findsOneWidget,
    );
    expect(sink.sources, ['program_editor_screen._exportMatrixPdf']);
  });

  test('_exportMatrixPdf reads no BuildContext or state inside onLayout', () {
    final src = File(
      'lib/src/screens/program_editor_screen.dart',
    ).readAsStringSync();
    final start = src.indexOf('Future<void> _exportMatrixPdf(');
    expect(start, isNonNegative);
    final onLayout = src.indexOf('onLayout:', start);
    expect(onLayout, isNonNegative);
    // Walk the parens of the `onLayout: (format) => buildProgramMatrixPdf(`
    // call to its close, rather than windowing by lines.
    final open = src.indexOf('buildProgramMatrixPdf(', onLayout);
    expect(open, isNonNegative);
    var depth = 0;
    var end = -1;
    for (var i = open + 'buildProgramMatrixPdf'.length; i < src.length; i++) {
      if (src[i] == '(') depth++;
      if (src[i] == ')' && --depth == 0) {
        end = i;
        break;
      }
    }
    expect(end, greaterThan(open));
    final body = src.substring(onLayout, end);
    expect(body, isNot(contains('.of(context)')));
    expect(body, isNot(contains('_dialect')));
    expect(body, isNot(contains('_matrixColumnConfig')));
    expect(body, isNot(contains('_eventDate')));
    // The program's times reach the header (#2350), resolved before the
    // callback like the date.
    expect(body, contains('times: times,'));
  });

  testWidgets('Matrix export control is disabled for an empty matrix', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // A dances-free program (only a free-text slot) yields an empty matrix:
    // no dance rows means no columns at all, not even the swing baseline.
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's1', position: 0, text: 'Welcome & notes')],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
    await tester.pumpAndSettle();

    final control = find.byKey(const ValueKey('program-matrix-export-pdf'));
    expect(control, findsOneWidget);
    expect(tester.widget<IconButton>(control).onPressed, isNull);
  });

  group('hide/reset matrix columns (#669)', () {
    Future<void> pumpMatrixTab(
      WidgetTester tester,
      CompendiumRepositories repos,
    ) async {
      await _pumpBuilder(tester, repos, programId: 'p1');
      await tester.tap(find.byKey(const ValueKey('program-matrix-tab')));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'reset control starts disabled, enables once a column is hidden, and '
      'restores it on tap',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(
          _dance(
            id: 'd1',
            title: 'Matrix Dance',
            figures: [
              Figure(move: 'swing'),
              Figure(move: 'balance'),
            ],
          ),
        );
        await repos.programs.create(
          _program(
            id: 'p1',
            title: 'Night',
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
        );
        await pumpMatrixTab(tester, repos);

        final reset = find.byKey(
          const ValueKey('program-matrix-reset-hidden-columns'),
        );
        expect(reset, findsOneWidget);
        expect(find.byTooltip('Show all columns'), findsOneWidget);
        expect(tester.widget<IconButton>(reset).onPressed, isNull);
        expect(find.text('balance'), findsOneWidget);

        await tester.tap(find.byTooltip('Hide balance column'));
        await tester.pumpAndSettle();

        expect(find.text('balance'), findsNothing);
        expect(tester.widget<IconButton>(reset).onPressed, isNotNull);

        await tester.tap(reset);
        await tester.pumpAndSettle();

        expect(find.text('balance'), findsOneWidget);
        expect(tester.widget<IconButton>(reset).onPressed, isNull);
      },
    );

    testWidgets(
      'the reset control is keyboard-reachable and its accessible label '
      'matches its visible tooltip',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(
          _dance(
            id: 'd1',
            title: 'Matrix Dance',
            figures: [
              Figure(move: 'swing'),
              Figure(move: 'balance'),
            ],
          ),
        );
        await repos.programs.create(
          _program(
            id: 'p1',
            title: 'Night',
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
        );
        await pumpMatrixTab(tester, repos);

        await tester.tap(find.byTooltip('Hide balance column'));
        await tester.pumpAndSettle();

        final reset = find.byKey(
          const ValueKey('program-matrix-reset-hidden-columns'),
        );
        final handle = tester.ensureSemantics();
        final semantics = tester.getSemantics(reset).getSemanticsData();
        expect(semantics.hasAction(SemanticsAction.tap), isTrue);
        expect(semantics.tooltip, 'Show all columns');
        handle.dispose();

        final iconContext = tester.element(
          find.descendant(of: reset, matching: find.byIcon(Icons.visibility)),
        );
        final focusNode = Focus.of(iconContext, scopeOk: false);
        expect(focusNode.canRequestFocus, isTrue);
        focusNode.requestFocus();
        await tester.pump();
        expect(focusNode.hasPrimaryFocus, isTrue);
      },
    );

    testWidgets(
      'PDF/print export keeps the full matrix even while a column is hidden '
      'on-screen',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(
          _dance(
            id: 'd1',
            title: 'Matrix Dance',
            figures: [
              Figure(move: 'swing'),
              Figure(move: 'balance'),
            ],
          ),
        );
        await repos.programs.create(
          _program(
            id: 'p1',
            title: 'Night',
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
        );
        await pumpMatrixTab(tester, repos);

        await tester.tap(find.byTooltip('Hide balance column'));
        await tester.pumpAndSettle();
        expect(find.text('balance'), findsNothing);

        // Export/print stays enabled and unaffected by the on-screen hide —
        // the host always builds `_exportMatrixPdf` from the full,
        // unfiltered matrix regardless of `_hiddenMatrixColumns` (#669).
        final export = find.byKey(const ValueKey('program-matrix-export-pdf'));
        expect(tester.widget<IconButton>(export).onPressed, isNotNull);
      },
    );
  });

  testWidgets('G.3: new program prefills caller/band from saved defaults', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.settings.set(kDefaultProgramCallerKey, 'Folk Process');
    await repos.settings.set(kDefaultProgramBandKey, 'The Syncopators');

    await _pump(tester, repos);
    await _expandMoreDetails(tester);

    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('program-caller')))
          .controller
          ?.text,
      'Folk Process',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('program-band')))
          .controller
          ?.text,
      'The Syncopators',
    );
  });

  testWidgets('G.3: existing program is not overridden by saved defaults', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.settings.set(kDefaultProgramCallerKey, 'Folk Process');
    await repos.settings.set(kDefaultProgramBandKey, 'The Syncopators');
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        caller: 'Grace Hopper',
        band: 'The Debuggers',
      ),
    );

    await _pumpBuilder(tester, repos, programId: 'p1');
    await _expandMoreDetails(tester);

    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('program-caller')))
          .controller
          ?.text,
      'Grace Hopper',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('program-band')))
          .controller
          ?.text,
      'The Debuggers',
    );
  });

  testWidgets('G.3: new program opens blank when no defaults are saved', (
    tester,
  ) async {
    final repos = openTestRepositories();

    await _pump(tester, repos);
    await _expandMoreDetails(tester);

    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('program-caller')))
          .controller
          ?.text,
      isEmpty,
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('program-band')))
          .controller
          ?.text,
      isEmpty,
    );
  });

  group('slot rules (#2338)', () {
    String? lastSaved;
    setUp(() => lastSaved = null);

    // Three dances: d1 tagged Family and Bouncey, d2 tagged Family, d3 with
    // neither, so a search on Family finds d1 and d2, a search on both finds
    // d1, and an unfiltered picker lists all three.
    Future<void> seedDances(CompendiumRepositories repos) async {
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 'family', name: 'Family'));
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 'bouncey', name: 'Bouncey'));
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Chase the Squirrel',
          tagIds: const ['family', 'bouncey'],
        ),
      );
      await repos.dances.create(
        _dance(id: 'd2', title: 'Rory O More', tagIds: const ['family']),
      );
      await repos.dances.create(_dance(id: 'd3', title: 'Hull\'s Victory'));
    }

    Future<SavedSearch> saveSearch(
      CompendiumRepositories repos,
      String name,
      List<String> tagIds,
    ) {
      final state = CollectionPanelState();
      for (final id in tagIds) {
        state.facets.setTag(id, selected: true);
      }
      return repos.savedSearches.create(
        name: name,
        spec: SavedSearchSpec.fromPanelState(
          state,
          today: DateTime.utc(2026, 11, 22),
        ).value!,
      );
    }

    Future<void> seedRuleTemplate(
      CompendiumRepositories repos,
      String savedSearchId,
    ) async {
      await saveProgramTemplate(
        repos.settings,
        ProgramTemplate(
          id: 'family',
          name: 'Family dance',
          entries: [
            const ProgramTemplateEntry(text: 'Waltz'),
            ProgramTemplateEntry.rule(
              savedSearchId: savedSearchId,
              label: 'Easy family opener',
            ),
          ],
        ),
      );
      await saveProgramTemplateDefault(repos.settings, 'family');
    }

    Finder inFillPicker(String key) => find.descendant(
      of: find.byKey(const ValueKey('replace-picker')),
      matching: find.byKey(ValueKey(key)),
    );

    Future<String> saveAs(WidgetTester tester, String title) async {
      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        title,
      );
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();
      expect(lastSaved, isNotNull);
      return lastSaved!;
    }

    testWidgets('a template without a slot rule shows no placeholder and no '
        'Fill, and makes exactly the slots it did before', (tester) async {
      final repos = openTestRepositories();
      await seedDances(repos);
      await saveProgramTemplate(
        repos.settings,
        const ProgramTemplate(
          id: 'plain',
          name: 'Plain',
          entries: [
            ProgramTemplateEntry(danceId: 'd1', text: 'Guest caller'),
            ProgramTemplateEntry(text: 'Waltz'),
          ],
        ),
      );
      await saveProgramTemplateDefault(repos.settings, 'plain');
      await _pump(tester, repos, onSaved: (id) => lastSaved = id);

      expect(find.text('Waltz'), findsOneWidget);
      expect(find.text('Placeholder'), findsNothing);
      expect(find.byKey(const ValueKey('slot-1-fill')), findsNothing);
      expect(find.text('Fill'), findsNothing);

      final id = await saveAs(tester, 'Plain night');
      final saved = (await repos.programs.getById(id))!;
      expect(
        [
          for (final s in saved.slots)
            (s.danceId, s.text, s.placeholderSearchId),
        ],
        [('d1', 'Guest caller', null), (null, 'Waltz', null)],
      );
    });

    testWidgets('a slot rule is a placeholder with its label and Fill; Fill '
        'loads its saved search in the picker, and the dance chosen fills '
        'it', (tester) async {
      final repos = openTestRepositories();
      await seedDances(repos);
      final family = await saveSearch(repos, 'Family dances', ['family']);
      await seedRuleTemplate(repos, family.id);
      await _pump(tester, repos, onSaved: (id) => lastSaved = id);

      expect(find.text('Easy family opener'), findsOneWidget);
      expect(find.text('Placeholder'), findsOneWidget);
      expect(find.byKey(const ValueKey('slot-1-fill')), findsOneWidget);
      // Only the placeholder offers Fill; the plain note does not.
      expect(find.byKey(const ValueKey('slot-0-fill')), findsNothing);

      // Saved unfilled, it keeps its label as text and its saved search.
      final id = await saveAs(tester, 'Family night');
      var saved = (await repos.programs.getById(id))!;
      expect(saved.slots[1].danceId, isNull);
      expect(saved.slots[1].text, 'Easy family opener');
      expect(saved.slots[1].placeholderSearchId, family.id);

      await tester.tap(find.byKey(const ValueKey('slot-1-fill')));
      await tester.pumpAndSettle();
      expect(find.text('Fill "Easy family opener"'), findsOneWidget);
      // The saved search is in the picker's Filters: Family dances only.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('replace-picker')),
          matching: find.text('Filters · 1'),
        ),
        findsOneWidget,
      );
      expect(inFillPicker('picker-add-d1'), findsOneWidget);
      expect(inFillPicker('picker-add-d2'), findsOneWidget);
      expect(inFillPicker('picker-add-d3'), findsNothing);
      expect(
        find.byKey(const ValueKey('placeholder-fill-notice')),
        findsNothing,
      );

      await tester.tap(inFillPicker('picker-add-d2'));
      await tester.pumpAndSettle();

      // Now an ordinary dance slot: the dance, no label, no Fill.
      expect(find.text('Rory O More'), findsOneWidget);
      expect(find.text('Easy family opener'), findsNothing);
      expect(find.byKey(const ValueKey('slot-1-fill')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();
      saved = (await repos.programs.getById(id))!;
      expect(saved.slots[1].danceId, 'd2');
      expect(saved.slots[1].text, isNull);
      expect(saved.slots[1].placeholderSearchId, isNull);
    });

    testWidgets('a placeholder saved unfilled still offers Fill with the same '
        'search when the program is opened again', (tester) async {
      final repos = openTestRepositories();
      await seedDances(repos);
      final both = await saveSearch(repos, 'Bouncey family', [
        'family',
        'bouncey',
      ]);
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Later',
          slots: [
            ProgramSlot(
              id: 's1',
              position: 0,
              text: 'Bouncey one',
              placeholderSearchId: both.id,
            ),
          ],
        ),
      );
      await _pump(tester, repos, programId: 'p1');

      expect(find.text('Bouncey one'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('slot-0-fill')));
      await tester.pumpAndSettle();
      expect(inFillPicker('picker-add-d1'), findsOneWidget);
      expect(inFillPicker('picker-add-d2'), findsNothing);
      expect(inFillPicker('picker-add-d3'), findsNothing);
    });

    testWidgets('a rule whose saved search names a deleted tag stays a '
        'placeholder with its label and Fill; Fill shows every dance and '
        'names the tag, never the rest of the search alone', (tester) async {
      final repos = openTestRepositories();
      await seedDances(repos);
      final both = await saveSearch(repos, 'Bouncey family', [
        'family',
        'bouncey',
      ]);
      await repos.tags.delete('bouncey');
      await seedRuleTemplate(repos, both.id);
      await _pump(tester, repos, onSaved: (id) => lastSaved = id);

      final id = await saveAs(tester, 'Family night');
      final slot = (await repos.programs.getById(id))!.slots[1];
      expect(slot.danceId, isNull);
      expect(slot.text, 'Easy family opener');

      await tester.tap(find.byKey(const ValueKey('slot-1-fill')));
      await tester.pumpAndSettle();
      final notice = find.byKey(const ValueKey('placeholder-fill-notice'));
      expect(notice, findsOneWidget);
      expect(
        find.descendant(
          of: notice,
          matching: find.text('The tag Bouncey, which was deleted'),
        ),
        findsOneWidget,
      );
      // Unfiltered: Family alone (the search without its missing leaf) would
      // leave out d3.
      expect(inFillPicker('picker-add-d1'), findsOneWidget);
      expect(inFillPicker('picker-add-d2'), findsOneWidget);
      expect(inFillPicker('picker-add-d3'), findsOneWidget);
    });

    testWidgets('a rule whose saved search is gone stays a placeholder with '
        'its label and Fill; Fill shows every dance and says the search was '
        'deleted', (tester) async {
      final repos = openTestRepositories();
      await seedDances(repos);
      await seedRuleTemplate(repos, 'deleted-search');
      await _pump(tester, repos);

      expect(find.text('Easy family opener'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('slot-1-fill')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'The saved search for "Easy family opener" was deleted, so every '
          'dance is shown.',
        ),
        findsOneWidget,
      );
      expect(inFillPicker('picker-add-d1'), findsOneWidget);
      expect(inFillPicker('picker-add-d2'), findsOneWidget);
      expect(inFillPicker('picker-add-d3'), findsOneWidget);
    });

    testWidgets('a saved search that is stored but unreadable is named as one '
        "that can't be opened, not as deleted", (tester) async {
      final repos = openTestRepositories();
      await seedDances(repos);
      // What a newer version might write: kept, listed under Needs attention.
      await repos.settings.set('saved_search:newer', {'v': 2, 'name': 'Newer'});
      await seedRuleTemplate(repos, 'newer');
      await _pump(tester, repos);

      expect(find.byKey(const ValueKey('slot-1-fill')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('slot-1-fill')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'The saved search for "Easy family opener" can\'t be opened: it '
          'was saved by a newer version of the app, or it is damaged. Every '
          'dance is shown.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('was deleted'), findsNothing);
      expect(inFillPicker('picker-add-d1'), findsOneWidget);
      expect(inFillPicker('picker-add-d3'), findsOneWidget);
    });

    Future<void> expectUnreadableNotice(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('slot-1-fill')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'The saved search for "Easy family opener" can\'t be opened: it '
          'was saved by a newer version of the app, or it is damaged. Every '
          'dance is shown.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('was deleted'), findsNothing);
      expect(inFillPicker('picker-add-d3'), findsOneWidget);
    }

    testWidgets("a saved search stored as JSON null is one that can't be "
        'opened, not a deleted one', (tester) async {
      final repos = openTestRepositories();
      await seedDances(repos);
      await repos.settings.set('saved_search:nulled', null);
      await seedRuleTemplate(repos, 'nulled');
      await _pump(tester, repos);
      await expectUnreadableNotice(tester);
    });

    testWidgets("a saved search whose stored value cannot be decoded is one "
        "that can't be opened, not a deleted one", (tester) async {
      final repos = openTestRepositories();
      await seedDances(repos);
      await repos.settings.set('saved_search:broken', {'v': 1});
      await repos.db.customStatement(
        "UPDATE settings SET value_json = '{not json' "
        "WHERE key = 'saved_search:broken'",
      );
      await expectLater(
        repos.savedSearches.get('broken'),
        throwsA(isA<FormatException>()),
      );
      await seedRuleTemplate(repos, 'broken');
      await _pump(tester, repos);
      await expectUnreadableNotice(tester);
    });

    testWidgets('one picker at a time across the program: Fill on two '
        'placeholders in quick succession opens one sheet', (tester) async {
      final repos = openTestRepositories();
      await seedDances(repos);
      final family = await saveSearch(repos, 'Family dances', ['family']);
      await saveProgramTemplate(
        repos.settings,
        ProgramTemplate(
          id: 'two',
          name: 'Two rules',
          entries: [
            ProgramTemplateEntry.rule(
              savedSearchId: family.id,
              label: 'First opener',
            ),
            ProgramTemplateEntry.rule(
              savedSearchId: family.id,
              label: 'Second opener',
            ),
          ],
        ),
      );
      await saveProgramTemplateDefault(repos.settings, 'two');
      await _pump(tester, repos);

      await tester.tap(find.byKey(const ValueKey('slot-0-fill')));
      await tester.tap(find.byKey(const ValueKey('slot-1-fill')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('replace-picker')), findsOneWidget);
      expect(find.text('Fill "First opener"'), findsOneWidget);
      expect(find.text('Fill "Second opener"'), findsNothing);
    });

    testWidgets('two quick taps on Fill open one sheet, and the slot takes the '
        'dance chosen in it', (tester) async {
      final repos = openTestRepositories();
      await seedDances(repos);
      final family = await saveSearch(repos, 'Family dances', ['family']);
      await seedRuleTemplate(repos, family.id);
      await _pump(tester, repos);

      final fillButton = find.byKey(const ValueKey('slot-1-fill'));
      // Both taps land before the saved search is read and the sheet opens.
      await tester.tap(fillButton);
      await tester.tap(fillButton);
      await tester.pumpAndSettle();
      final sheets = find
          .byKey(const ValueKey('replace-picker'))
          .evaluate()
          .length;

      // Choose Rory O More in the top sheet, then Chase the Squirrel in any
      // sheet still open: the slot keeps the first dance chosen.
      await tester.tap(inFillPicker('picker-add-d2').last);
      await tester.pumpAndSettle();
      while (find
          .byKey(const ValueKey('replace-picker'))
          .evaluate()
          .isNotEmpty) {
        await tester.tap(inFillPicker('picker-add-d1').last);
        await tester.pumpAndSettle();
      }
      expect(find.text('Rory O More'), findsOneWidget);
      expect(find.text('Chase the Squirrel'), findsNothing);
      expect(find.byKey(const ValueKey('slot-1-fill')), findsNothing);
      expect(sheets, 1, reason: 'the second tap must not open a second sheet');
    });
  });

  group('program templates (#2337)', () {
    Future<void> seedTwoTemplates(CompendiumRepositories repos) async {
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.dances.create(_dance(id: 'd2', title: 'Rory O More'));
      await saveProgramTemplate(
        repos.settings,
        const ProgramTemplate(
          id: 'family',
          name: 'Family',
          entries: [ProgramTemplateEntry(danceId: 'd1')],
        ),
      );
      await saveProgramTemplate(
        repos.settings,
        const ProgramTemplate(
          id: 'saturday',
          name: 'Saturday',
          entries: [
            ProgramTemplateEntry(danceId: 'd2'),
            ProgramTemplateEntry(text: 'Waltz'),
          ],
        ),
      );
      await saveProgramTemplateOrder(repos.settings, ['family', 'saturday']);
      await saveProgramTemplateDefault(repos.settings, 'family');
    }

    testWidgets('a new program starts from the chosen template', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await seedTwoTemplates(repos);
      await _pump(
        tester,
        repos,
        templateChoice: const ProgramTemplateChoice.template('saturday'),
      );
      expect(find.text('Rory O More'), findsOneWidget);
      expect(find.text('Waltz'), findsOneWidget);
      expect(find.text('Chase the Squirrel'), findsNothing);
    });

    testWidgets('with no choice made, a new program starts from the default', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await seedTwoTemplates(repos);
      await _pump(tester, repos);
      expect(find.text('Chase the Squirrel'), findsOneWidget);
      expect(find.text('Rory O More'), findsNothing);
    });

    testWidgets('Blank program starts with no slots', (tester) async {
      final repos = openTestRepositories();
      await seedTwoTemplates(repos);
      await _pump(
        tester,
        repos,
        templateChoice: const ProgramTemplateChoice.blank(),
      );
      expect(find.text('Chase the Squirrel'), findsNothing);
      expect(find.text('Rory O More'), findsNothing);
    });

    testWidgets('opening an existing program never applies a template', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await seedTwoTemplates(repos);
      await repos.programs.create(_program(id: 'p1', title: 'Existing'));
      await _pump(tester, repos, programId: 'p1');
      expect(find.text('Chase the Squirrel'), findsNothing);
    });
  });

  testWidgets(
    'an upgraded Starting program seeds valid entries with fresh slots',
    (tester) async {
      final repos = openTestRepositories();
      String? savedId;
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.settings.set(
        kDefaultStartingProgramKey,
        encodeStartingProgramTemplate([
          const ProgramTemplateEntry(danceId: 'd1', text: 'Guest caller'),
          const ProgramTemplateEntry(danceId: 'missing'),
          const ProgramTemplateEntry(text: Program.breakSlotText),
        ]),
      );

      await _pump(tester, repos, onSaved: (id) => savedId = id);
      await tester.pumpAndSettle();

      expect(find.text('Chase the Squirrel'), findsOneWidget);
      expect(find.text(Program.breakSlotText), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'Template test',
      );
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();
      expect(savedId, isNotNull);
      final saved = await repos.programs.getById(savedId!);
      expect(saved, isNotNull);
      expect(saved!.slots, hasLength(2));
      expect(saved.slots.map((slot) => slot.position), [0, 1]);
      expect(saved.slots.map((slot) => slot.id).toSet(), hasLength(2));
      expect(saved.slots.first.danceId, 'd1');
      expect(saved.slots.first.text, 'Guest caller');
      expect(saved.slots.last.text, Program.breakSlotText);
    },
  );

  // Pins the two feedback channels #796 must not disturb. The picker's new
  // row-level confirmation exists because the modal *sheet* covers the
  // SnackBar; outside the sheet — the two-pane inline picker, which
  // `_pumpBuilder`'s default 1200x2000 surface engages — both the SnackBar and
  // the announcement were always visible and correct, and must stay so.
  testWidgets('adding from the inline picker still shows the SnackBar and '
      'announces the add (#796)', (tester) async {
    final TestDefaultBinaryMessenger messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final List<Map<Object?, Object?>> announcements = [];
    messenger.setMockMessageHandler(SystemChannels.accessibility.name, (
      ByteData? message,
    ) async {
      final decoded = SystemChannels.accessibility.codec.decodeMessage(message);
      if (decoded is Map) announcements.add(decoded.cast());
      return null;
    });
    addTearDown(
      () => messenger.setMockMessageHandler(
        SystemChannels.accessibility.name,
        null,
      ),
    );

    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    await _pumpBuilder(tester, repos, programId: 'p1');

    expect(find.byKey(const ValueKey('inline-picker')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('picker-add-d1')));
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(SnackBar, 'Added "Chase the Squirrel".'),
      findsOneWidget,
    );

    final messages = announcements
        .map((a) => a['data'])
        .whereType<Map<Object?, Object?>>()
        .map((data) => data['message'])
        .toList();
    expect(messages, contains('Added Chase the Squirrel to program.'));
  });

  // --- Already-in-program counts (#796) --------------------------------------

  Map<String, int> countsOf(WidgetTester tester, String pickerKey) => tester
      .widget<CollectionPicker>(find.byKey(ValueKey(pickerKey)))
      .addedDanceCounts;

  testWidgets('the inline picker sees the program contents, and sees them '
      'change as dances are added (#796)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.dances.create(_dance(id: 'd2', title: 'Petronella Reel'));
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    await _pumpBuilder(tester, repos, programId: 'p1');

    expect(countsOf(tester, 'inline-picker'), isEmpty);

    await tester.tap(find.byKey(const ValueKey('picker-add-d1')));
    await tester.pumpAndSettle();
    expect(countsOf(tester, 'inline-picker'), {'d1': 1});

    // A dance may legitimately appear twice, so this is a count, not a flag.
    await tester.tap(find.byKey(const ValueKey('picker-add-d1')));
    await tester.pumpAndSettle();
    expect(countsOf(tester, 'inline-picker'), {'d1': 2});
  });

  testWidgets('the sheet picker sees the counts change while the sheet stays '
      'open (#796)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    // Narrow: the picker is the modal bottom sheet, not the inline pane.
    await _pumpBuilder(
      tester,
      repos,
      programId: 'p1',
      size: const Size(600, 2000),
    );

    await tester.tap(find.byKey(const ValueKey('add-dance-slot')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sheet-picker')), findsOneWidget);
    expect(countsOf(tester, 'sheet-picker'), isEmpty);

    // The sheet deliberately stays open so several dances can be added, so its
    // picker must observe each add — it is a separate Navigator route, and the
    // screen's setState does not rebuild it.
    await tester.tap(find.byKey(const ValueKey('picker-add-d1')));
    await tester.pumpAndSettle();
    expect(countsOf(tester, 'sheet-picker'), {'d1': 1});
  });

  testWidgets('adding a dance from the sheet leaves the Title unfocused '
      'after the sheet closes', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    await _pumpBuilder(
      tester,
      repos,
      programId: 'p1',
      size: const Size(600, 2000),
    );

    // Focus the Title field, as a caller typing a name would have.
    await tester.tap(find.byKey(const ValueKey('program-title')));
    await tester.pumpAndSettle();
    final titleFocus = Focus.of(
      tester.element(find.byKey(const ValueKey('program-title'))),
    );
    expect(titleFocus.hasFocus, isTrue, reason: 'precondition: Title focused');

    await tester.tap(find.byKey(const ValueKey('add-dance-slot')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('picker-add-d1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('picker-sheet-close')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('picker-sheet-close')), findsNothing);
    expect(titleFocus.hasFocus, isFalse);
    expect(
      FocusManager.instance.primaryFocus?.context?.widget,
      isNot(isA<EditableText>()),
    );
  });

  // --- The picker's program context (#2343) ----------------------------------

  PickerProgramContext? contextOf(WidgetTester tester, String pickerKey) =>
      tester
          .widget<CollectionPicker>(find.byKey(ValueKey(pickerKey)))
          .programContext;

  testWidgets('the add-dance pickers get the program, its venue and the end '
      "of it; Replace dance gets the program and the slot's place (#2343, "
      '#2344)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.dances.create(_dance(id: 'd2', title: 'Petronella Reel'));
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        venue: 'The Grange',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(tester, repos, programId: 'p1');

    var context = contextOf(tester, 'inline-picker');
    expect(context?.programId, 'p1');
    expect(context?.venue, 'The Grange');
    expect(context?.venueLabel, 'The Grange');
    expect(context?.position?.slotsBefore.map((s) => s.danceId), ['d1']);
    expect(context?.position?.slotsAfter, isEmpty);

    await tester.tap(find.byKey(const ValueKey('picker-add-d2')));
    await tester.pumpAndSettle();
    context = contextOf(tester, 'inline-picker');
    expect(context?.position?.slotsBefore.map((s) => s.danceId), ['d1', 'd2']);

    await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit slot'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('slot-edit-replace-dance')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('replace-picker')), findsOneWidget);
    context = contextOf(tester, 'replace-picker');
    expect(context?.programId, 'p1');
    expect(context?.venue, 'The Grange');
    // The first slot's place: nothing before it, d2 after, d1 left out.
    expect(context?.position?.slotsBefore, isEmpty);
    expect(context?.position?.slotsAfter.map((s) => s.danceId), ['d2']);
  });

  testWidgets('the sheet picker gets the program and its end (#2343)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Night',
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
      ),
    );
    await _pumpBuilder(
      tester,
      repos,
      programId: 'p1',
      size: const Size(600, 2000),
    );

    await tester.tap(find.byKey(const ValueKey('add-dance-slot')));
    await tester.pumpAndSettle();
    final context = contextOf(tester, 'sheet-picker');
    expect(context?.programId, 'p1');
    expect(context?.venue, isNull);
    expect(context?.position?.slotsBefore.map((s) => s.danceId), ['d1']);
    expect(context?.position?.slotsAfter, isEmpty);
  });

  testWidgets('free-text and break slots contribute no dance counts (#796)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    await _pumpBuilder(tester, repos, programId: 'p1');

    await tester.tap(find.byKey(const ValueKey('insert-break-slot')));
    await tester.pumpAndSettle();

    expect(countsOf(tester, 'inline-picker'), isEmpty);
  });

  // --- Already-in-program visual marker (#796) -------------------------------

  testWidgets('the in-program marker appears on a row after the dance is added, '
      'and is absent before (#796)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.dances.create(_dance(id: 'd2', title: 'Petronella Reel'));
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    await _pumpBuilder(tester, repos, programId: 'p1');

    // Before any add: no marker. We verify this finder would succeed below, so
    // this is not a vacuous findsNothing (AGENTS.md §Tests).
    expect(find.byKey(const ValueKey('picker-in-program-d1')), findsNothing);
    expect(find.byKey(const ValueKey('picker-in-program-d2')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('picker-add-d1')));
    await tester.pumpAndSettle();

    // The marker now appears for d1 — same finder that was absent above.
    expect(find.byKey(const ValueKey('picker-in-program-d1')), findsOneWidget);
    // d2 was not added, so it still has no marker.
    expect(find.byKey(const ValueKey('picker-in-program-d2')), findsNothing);
  });

  testWidgets('the in-program marker shows a count when the dance appears more '
      'than once (#796)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    await _pumpBuilder(tester, repos, programId: 'p1');

    // Add once: marker present, no count badge.
    await tester.tap(find.byKey(const ValueKey('picker-add-d1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('picker-in-program-d1')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('picker-in-program-d1')),
        matching: find.text('1'),
      ),
      findsNothing,
    );

    // Add again: count badge "2" appears alongside the marker.
    await tester.tap(find.byKey(const ValueKey('picker-add-d1')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('picker-in-program-d1')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the sheet picker renders the in-program marker while the sheet '
      'stays open (#796)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.programs.create(_program(id: 'p1', title: 'Night'));
    // Narrow layout: picker is the modal sheet.
    await _pumpBuilder(
      tester,
      repos,
      programId: 'p1',
      size: const Size(600, 2000),
    );

    await tester.tap(find.byKey(const ValueKey('add-dance-slot')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sheet-picker')), findsOneWidget);

    // No marker yet — verified against the positive case below.
    expect(find.byKey(const ValueKey('picker-in-program-d1')), findsNothing);

    // Add d1 while the sheet is still open.
    await tester.tap(find.byKey(const ValueKey('picker-add-d1')));
    await tester.pumpAndSettle();

    // The marker must render in the sheet without closing and reopening it.
    // This test would fail if the sheet's CollectionPicker were wired with a
    // plain read of _danceSlotCounts() at construction time rather than through
    // the ValueNotifier + ValueListenableBuilder: showModalBottomSheet pushes a
    // separate Navigator route, so setState in the screen never rebuilds it,
    // and the marker would stay absent no matter how many dances were added.
    expect(find.byKey(const ValueKey('picker-in-program-d1')), findsOneWidget);
    expect(find.byKey(const ValueKey('sheet-picker')), findsOneWidget);
  });

  group('create a dance from a note slot (issue #881)', () {
    testWidgets(
      'the menu item appears only on a qualifying note slot — not a dance '
      'slot, not a break, not a blank note',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Chorus Jig'));
        await repos.programs.create(
          _program(
            id: 'p1',
            title: 'Night',
            slots: [
              ProgramSlot(id: 's0', position: 0, text: 'Petronella'),
              ProgramSlot(id: 's1', position: 1, danceId: 'd1'),
              ProgramSlot(id: 's2', position: 2, text: Program.breakSlotText),
            ],
          ),
        );
        await _pumpBuilder(tester, repos, programId: 'p1');

        // s0: a qualifying note slot — the item is offered.
        await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('slot-menu-create-dance')),
          findsOneWidget,
        );
        await tester.tapAt(const Offset(5, 5)); // dismiss without selecting
        await tester.pumpAndSettle();

        // s1: a dance slot — never offered.
        await tester.tap(find.byKey(const ValueKey('slot-1-menu')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('slot-menu-create-dance')),
          findsNothing,
        );
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        // s2: the structural break token — never offered (it has nothing to
        // seed a title from, and offering it would mint a dance called
        // "Break").
        await tester.tap(find.byKey(const ValueKey('slot-2-menu')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('slot-menu-create-dance')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'converts the note slot to reference the newly created dance and '
      'clears its text',
      (tester) async {
        final repos = openTestRepositories();
        await repos.programs.create(
          _program(
            id: 'p1',
            title: 'Night',
            slots: [ProgramSlot(id: 's0', position: 0, text: 'Petronella')],
          ),
        );
        await _pumpBuilder(tester, repos, programId: 'p1');

        await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('slot-menu-create-dance')));
        await tester.pumpAndSettle();

        // The dance editor is open, seeded from the note text.
        expect(
          find.widgetWithText(TextFormField, 'Petronella'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('save-dance')));
        await tester.pumpAndSettle();

        // Back on the program editor: the slot now shows the new dance's
        // title immediately (the created-dance overlay, not the stream
        // snapshot, which may not have caught up yet), and the leftover note
        // text is gone rather than surviving as a redundant "Note: …"
        // subtitle (Isaac decided: the note only ever stood in for the
        // missing dance).
        expect(
          tester.widget<Text>(find.byKey(const ValueKey('slot-s0-title'))).data,
          'Petronella',
        );
        expect(find.textContaining('Note:'), findsNothing);

        await tester.tap(find.byKey(const ValueKey('save-program')));
        await tester.pumpAndSettle();

        final saved = await repos.programs.getById('p1');
        final slot = saved!.slots.single;
        expect(slot.danceId, isNotNull);
        expect(slot.text, isNull);

        final createdDance = await repos.dances.getById(slot.danceId!);
        expect(createdDance!.title, 'Petronella');
      },
    );

    testWidgets(
      'cancelling the dance editor leaves the slot exactly as it was',
      (tester) async {
        final repos = openTestRepositories();
        await repos.programs.create(
          _program(
            id: 'p1',
            title: 'Night',
            slots: [ProgramSlot(id: 's0', position: 0, text: 'Petronella')],
          ),
        );
        await _pumpBuilder(tester, repos, programId: 'p1');

        await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('slot-menu-create-dance')));
        await tester.pumpAndSettle();

        expect(find.text('New dance'), findsOneWidget);

        // Back out without saving. The seed alone does not mark the
        // controller dirty, so this is a plain (unconfirmed) pop.
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Still on the program editor, slot untouched: still a note, same
        // text, no dance created.
        expect(find.byKey(const ValueKey('slot-s0-title')), findsOneWidget);
        expect(find.text('Petronella'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('save-program')));
        await tester.pumpAndSettle();

        final saved = await repos.programs.getById('p1');
        final slot = saved!.slots.single;
        expect(slot.danceId, isNull);
        expect(slot.text, 'Petronella');
        expect(await repos.dances.listAll(), isEmpty);
      },
    );
  });

  /// GIG-3: after a commit the builder must hold the program as stored, not
  /// the copy it wrote.
  group('stale program copies (GIG-3)', () {
    Future<void> setStatusPerformed(WidgetTester tester) async {
      await _expandMoreDetails(tester);
      await _reveal(tester, find.byKey(const ValueKey('program-status')));
      await tester.tap(find.byKey(const ValueKey('program-status')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Performed').last);
      await tester.pumpAndSettle();
    }

    Future<CompendiumRepositories> seed() async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.dances.create(_dance(id: 'd2', title: 'Hull’s Victory'));
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [
            ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's1', position: 1, danceId: 'd2'),
          ],
        ),
      );
      return repos;
    }

    testWidgets('Performed stamps survive a later auto-commit', (tester) async {
      final repos = await seed();
      await _pumpBuilder(tester, repos, programId: 'p1', autoCommit: true);

      await setStatusPerformed(tester);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      final stamped = await repos.programs.getById('p1');
      expect(stamped!.status, ProgramStatus.performed);
      expect(stamped.slots.map((s) => s.performedAt), everyElement(isNotNull));

      await tester.enterText(
        find.byKey(const ValueKey('program-notes')),
        'Great crowd',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      final saved = await repos.programs.getById('p1');
      expect(saved!.notes, 'Great crowd');
      expect(
        saved.slots.map((s) => s.performedAt),
        stamped.slots.map((s) => s.performedAt),
        reason: 'the second commit must not write back unstamped slots',
      );
    });

    testWidgets('Performed stamps survive an edit made while their commit '
        'was in flight', (tester) async {
      final delayed = openTestRepositoriesWithDelayedPrograms();
      final repos = delayed.repos;
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Night',
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        ),
      );
      await _pumpBuilder(tester, repos, programId: 'p1', autoCommit: true);

      delayed.programs.holdNextWrite();
      await setStatusPerformed(tester);
      await tester.pump(const Duration(milliseconds: 600));
      await delayed.programs.writeStarted;
      // Overtakes the held commit, which therefore is not the latest state.
      await tester.enterText(
        find.byKey(const ValueKey('program-notes')),
        'Great crowd',
      );
      delayed.programs.releaseWrite();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      final saved = await repos.programs.getById('p1');
      expect(saved!.notes, 'Great crowd');
      expect(saved.status, ProgramStatus.performed);
      expect(saved.slots.single.performedAt, isNotNull);
    });

    testWidgets('Performed stamps survive a second explicit Save', (
      tester,
    ) async {
      final repos = await seed();
      await _pumpBuilder(tester, repos, programId: 'p1');

      await setStatusPerformed(tester);
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();
      final stamped = await repos.programs.getById('p1');
      expect(stamped!.slots.map((s) => s.performedAt), everyElement(isNotNull));

      await tester.enterText(
        find.byKey(const ValueKey('program-notes')),
        'Great crowd',
      );
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();

      final saved = await repos.programs.getById('p1');
      expect(saved!.notes, 'Great crowd');
      expect(
        saved.slots.map((s) => s.performedAt),
        stamped.slots.map((s) => s.performedAt),
      );
    });
  });
}

/// A [ProgramRepository] whose [softDelete] suspends on a gate until [release]
/// is called, so a test can land a second tap inside the write's window.
class _GatedProgramRepository extends ProgramRepository {
  _GatedProgramRepository(super.db);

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

/// Records the `source` of every logged caught error.
class _RecordingSink implements CrashLogSink {
  final List<String> sources = [];

  @override
  void record(Object error, StackTrace? stack, {required String source}) =>
      sources.add(source);
}
