import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:flutter/rendering.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';

/// Host that wires the #411 per-figure walkthrough-snippet callbacks against an
/// in-memory [WalkthroughSnippetLibrary], mirroring what the dance editor form
/// does, so the learn-on-first-entry + divergence-prompt flow can be tested.
class _Host extends StatefulWidget {
  const _Host({
    required this.drafts,
    required this.library,
    this.commitEnabled = true,
    this.libraryEnabled = true,
    this.locale = const Locale('en'),
    this.textScale = 1,
  });

  final List<FigureDraft> drafts;
  final WalkthroughSnippetLibrary library;
  final bool commitEnabled;
  final bool libraryEnabled;
  final Locale locale;
  final double textScale;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late WalkthroughSnippetLibrary _library = widget.library;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: widget.locale,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(widget.textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          child: FigureListEditor(
            drafts: widget.drafts,
            taxonomy: contraTaxonomy,
            phraseStructure: PhraseStructure.standard,
            onChanged: () => setState(() {}),
            onAdd: () {},
            onDelete: (_) {},
            onReorder: (_, _) {},
            snippetLibraryDefaultFor: !widget.libraryEnabled
                ? null
                : (draft) {
                    final figure = draft.toFigure();
                    if (figure == null) return null;
                    return _library.resolve(
                      figureSnippetSignature(figure, contraTaxonomy),
                    );
                  },
            onSnippetCommitted: !widget.commitEnabled
                ? null
                : (draft) async {
                    final figure = draft.toFigure();
                    if (figure == null) return;
                    final signature = figureSnippetSignature(
                      figure,
                      contraTaxonomy,
                    );
                    final text = (draft.walkthroughOverride ?? '').trim();
                    if (signature == null || text.isEmpty) return;
                    final existing = _library.resolve(signature);
                    if (existing == null) {
                      // Learn-on-first-entry.
                      setState(() {
                        _library = _library.withSnippet(signature, text);
                        draft.walkthroughOverride = null;
                      });
                    }
                  },
          ),
        ),
      ),
    );
  }

  WalkthroughSnippetLibrary get library => _library;
}

Future<void> _pump(
  WidgetTester tester,
  _Host host, {
  double width = 1200,
}) async {
  await tester.binding.setSurfaceSize(Size(width, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(host);
  await tester.pumpAndSettle();
}

Future<void> _openFigure(WidgetTester tester, int index) async {
  await tester.tap(find.byKey(ValueKey('figure-$index-summary')));
  await tester.pumpAndSettle();
}

String _helperText(TextField field) =>
    ((field.decoration!.helper! as ExcludeSemantics).child as Text).data!;

void main() {
  for (final locale in testSupportedLocales) {
    testWidgets('guidance wraps at enlarged text in $locale', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        _Host(
          drafts: [
            FigureDraft.fromFigure(
              Figure(move: 'swing', params: {'who': 'partners'}),
            ),
          ],
          library: WalkthroughSnippetLibrary.empty,
          locale: locale,
        ),
      );
      await _openFigure(tester, 0);
      final add = find.byKey(const ValueKey('figure-0-add-walkthrough'));
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('figure-0-walkthrough'));
      final decoration = tester.widget<TextField>(field).decoration!;
      final helper = _helperText(tester.widget<TextField>(field));
      final l10n = AppLocalizations.of(tester.element(field));
      expect(helper, contains(l10n.settingsWalkthroughSnippetsTitle));
      expect(
        tester.getSemantics(field).getSemanticsData().hint,
        contains(helper),
      );
      // Isolate this field's actual decoration from unrelated figure controls
      // that have their own narrow-layout constraints.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: SizedBox(
                width: 320,
                child: TextField(decoration: decoration),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final helperFinder = find.text(helper);
      await tester.ensureVisible(helperFinder);
      await tester.pumpAndSettle();
      final paragraph = tester.renderObject<RenderParagraph>(helperFinder);
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(tester.getSize(helperFinder).width, lessThan(320));
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }

  testWidgets('only eligible writable figures promise a reusable default', (
    tester,
  ) async {
    for (final move in ['custom', 'unknown_move', 'swing']) {
      final host = _Host(
        drafts: [
          FigureDraft.fromFigure(
            move == 'custom'
                ? Figure(move: 'custom', params: {'text': 'An improvised step'})
                : Figure(move: move),
          ),
        ],
        library: WalkthroughSnippetLibrary.empty,
        commitEnabled: move != 'swing',
      );
      await _pump(tester, host);
      await _openFigure(tester, 0);
      await tester.tap(find.byKey(const ValueKey('figure-0-add-walkthrough')));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('figure-0-walkthrough')),
      );
      expect(
        _helperText(field),
        'This step stays with this dance; leaving this field does not save a reusable default.',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }
    await _pump(
      tester,
      _Host(
        drafts: [FigureDraft.fromFigure(Figure(move: 'swing'))],
        library: WalkthroughSnippetLibrary.empty,
        libraryEnabled: false,
      ),
    );
    await _openFigure(tester, 0);
    expect(
      find.byKey(const ValueKey('figure-0-add-walkthrough')),
      findsNothing,
    );
  });

  testWidgets('default and differing local wording have distinct guidance', (
    tester,
  ) async {
    final figure = Figure(move: 'swing', params: {'who': 'partners'});
    final draft = FigureDraft.fromFigure(figure);
    await _pump(
      tester,
      _Host(
        drafts: [draft],
        library: WalkthroughSnippetLibrary.empty.withSnippet(
          figureSnippetSignature(figure, contraTaxonomy)!,
          'Turn together.',
        ),
      ),
    );
    await _openFigure(tester, 0);
    final field = find.byKey(const ValueKey('figure-0-walkthrough'));
    String helper() => _helperText(tester.widget<TextField>(field));
    expect(helper(), startsWith('Matching figures use your reusable default.'));
    await tester.enterText(field, 'A different instruction.');
    await tester.pump();
    expect(helper(), startsWith('This wording differs'));
    expect(helper(), contains('Dismissing keeps it local.'));
    await tester.enterText(field, ' Turn together. ');
    await tester.pump();
    expect(helper(), startsWith('Matching figures use your reusable default.'));
    await tester.enterText(field, '');
    await tester.pump();
    expect(helper(), isNot(contains('differs')));
  });

  testWidgets('first instruction explains blur timing before typing', (
    tester,
  ) async {
    await _pump(
      tester,
      _Host(
        drafts: [
          FigureDraft.fromFigure(
            Figure(move: 'swing', params: {'who': 'partners'}),
          ),
        ],
        library: WalkthroughSnippetLibrary.empty,
      ),
    );
    await _openFigure(tester, 0);
    await tester.tap(find.byKey(const ValueKey('figure-0-add-walkthrough')));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('figure-0-walkthrough')),
    );
    final helper = _helperText(field);
    expect(helper, contains('leave this field'));
    expect(helper, contains('without saving this dance'));
    expect(helper, contains('Walkthrough snippets'));
  });

  testWidgets(
    'per-figure walkthrough field pre-fills from the library default',
    (tester) async {
      final swing = Figure(move: 'swing', params: {'who': 'partners'});
      final signature = figureSnippetSignature(swing, contraTaxonomy)!;
      final library = WalkthroughSnippetLibrary.empty.withSnippet(
        signature,
        'Swing your partner.',
      );
      final drafts = [FigureDraft.fromFigure(swing)];

      await _pump(tester, _Host(drafts: drafts, library: library));
      await _openFigure(tester, 0);

      // The snippet field is shown pre-populated (no "Add walkthrough step"
      // button, because a default resolves).
      expect(find.text('Swing your partner.'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('figure-0-add-walkthrough')),
        findsNothing,
      );
    },
  );

  testWidgets('learn-on-first-entry stores a new snippet on blur', (
    tester,
  ) async {
    final swing = Figure(move: 'swing', params: {'who': 'partners'});
    final signature = figureSnippetSignature(swing, contraTaxonomy)!;
    final drafts = [FigureDraft.fromFigure(swing)];
    final host = _Host(
      drafts: drafts,
      library: WalkthroughSnippetLibrary.empty,
    );

    await _pump(tester, host);
    await _openFigure(tester, 0);

    // No default yet: the field is behind the reveal button.
    final addButton = find.byKey(const ValueKey('figure-0-add-walkthrough'));
    expect(addButton, findsOneWidget);
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('figure-0-walkthrough')),
      'Balance and swing.',
    );
    // Blur the field to trigger the commit (learn-on-first-entry).
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    final state = tester.state<State<_Host>>(find.byType(_Host)) as _HostState;
    expect(state.library.resolve(signature), 'Balance and swing.');
    // The learned snippet is the library default, so no per-dance override.
    expect(drafts.single.walkthroughOverride, isNull);
  });
}
