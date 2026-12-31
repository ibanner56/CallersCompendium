// The dance editor on a dance with no figures, with the lines a caller has
// explained (ADR-015).
import 'dart:convert';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/keep_remarks.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/data/shorthand_mappings_controller.dart';
import 'package:compendium_app/src/data/shorthand_mappings_scope.dart';
import 'package:compendium_app/src/data/show_custom_figures_scope.dart';
import 'package:compendium_app/src/data/wording_lessons_controller.dart';
import 'package:compendium_app/src/data/wording_lessons_scope.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n_harness.dart';
import 'test_repositories.dart';

/// Lessons that can't be kept: [teach] fails with [error], unless it is null, and
/// waits for [after] first.
class UnkeptLessons extends WordingLessonsController {
  UnkeptLessons(super.repository, this.error, {this.after, super.keepRemarks});

  final Object? error;
  final Future<void>? after;

  @override
  Future<TaughtLesson> teach({
    required String text,
    required List<Figure> figures,
    required DanceForm form,
    bool exactOnly = false,
    bool isCorrection = false,
  }) async {
    await after;
    if (error case final error?) throw error;
    return super.teach(
      text: text,
      figures: figures,
      form: form,
      exactOnly: exactOnly,
      isCorrection: isCorrection,
    );
  }
}

/// Opens the editor with [lessons], each a line and its figures. With a
/// [keepError], no other can be kept; with [keepAfter], not before that. [ownToken] is the caller's shorthand for a
/// figure of their own.
Future<CompendiumRepositories> pumpLessonsEditor(
  WidgetTester tester, {
  Map<String, List<Figure>> lessons = const {},
  DanceForm lessonsForm = DanceForm.contra,
  bool scope = true,
  DanceForm form = DanceForm.contra,
  String phraseStructure = '',
  Object? keepError,
  Future<void>? keepAfter,
  bool keepRemarks = false,
  Dialect? dialect,
  ShorthandMapping? shorthand,
  String? ownToken,
  Map<String, Map<String, Object?>>? moveDefaults,
}) async {
  final repos = openTestRepositories();
  if (moveDefaults != null) {
    await repos.settings.set(
      kDefaultMoveParamOverridesKey,
      jsonEncode(moveDefaults),
    );
  }
  final at = DateTime.utc(2026, 1, 1);
  await repos.dances.create(
    Dance(
      id: 'd1',
      title: 'Two Heys',
      form: form,
      phraseStructure: phraseStructure,
      figures: const [],
      createdAt: at,
      updatedAt: at,
    ),
  );
  final controller = UnkeptLessons(
    repos.wordingLessons,
    keepError,
    after: keepAfter,
    keepRemarks: ValueNotifier(keepRemarks),
  );
  addTearDown(controller.dispose);
  for (final MapEntry(key: text, value: figures) in lessons.entries) {
    await controller.teach(text: text, figures: figures, form: lessonsForm);
  }
  await tester.binding.setSurfaceSize(const Size(1200, 3600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final active = ValueNotifier<Dialect>(dialect ?? Dialect.larksRobins);
  addTearDown(active.dispose);
  final ownFigures = ValueNotifier<bool>(ownToken != null);
  addTearDown(ownFigures.dispose);
  final shorthands = ShorthandMappingsController(repos.settings);
  addTearDown(shorthands.dispose);
  if (shorthand != null) await shorthands.upsert(shorthand);
  if (ownToken != null) {
    await repos.userGlossary.upsert(
      UserGlossaryEntry(
        id: 'zoom-id',
        kindName: UserGlossaryEntryKind.customFigure.name,
        name: 'zoom',
        definition: 'A zoom.',
        description: '',
        payload: const {
          'template': '{move}',
          'defaultBeats': 8,
          'params': <Object?>[],
        },
        createdAt: at,
      ),
    );
    await shorthands.upsertUserFigure(
      UserFigureShorthand(
        token: ownToken,
        figureId: 'zoom-id',
        figureName: 'zoom',
        args: const {},
      ),
    );
  }
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(
          notifier: active,
          child: ShowCustomFiguresScope(
            notifier: ownFigures,
            child: ShorthandMappingsScope(
              controller: shorthands,
              child: scope
                  ? KeepRemarksScope(
                      notifier: controller.keepRemarks,
                      child: WordingLessonsScope(
                        controller: controller,
                        child: child!,
                      ),
                    )
                  : child!,
            ),
          ),
        ),
      ),
      home: const DanceEditorScreen(danceId: 'd1'),
    ),
  );
  await tester.pumpAndSettle();
  return repos;
}

/// Saves the dance, and returns the figures it was stored with.
Future<List<Figure>> saveLessonsDance(
  WidgetTester tester,
  CompendiumRepositories repos,
) async {
  await tester.tap(find.byKey(const ValueKey('save-dance')));
  await tester.pumpAndSettle();
  final dance = (await repos.dances.getById('d1'))!;
  return (dance.figuresSource as DecodedFigures).figures;
}
