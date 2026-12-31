import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';

import '../diagnostics/error_log.dart';

/// The lines the caller has explained (ADR-015), live for the widget tree.
///
/// Backed by [WordingLessonRepository]. A change made here is written before it
/// is shown, and [load] picks up those that a sync or a restore made.
class WordingLessonsController extends ChangeNotifier {
  WordingLessonsController(this._lessons);

  final WordingLessonRepository _lessons;

  List<TaughtLesson> _taught = const [];
  final Map<DanceForm, LearnedWordings> _wordings = {};
  int _loads = 0;
  bool _disposed = false;

  /// The lessons this version can read, in the order they were taught.
  List<TaughtLesson> get taught => _taught;

  /// What the lessons of dances of [form] teach. Built at its first use after a
  /// change, since a caller may have many lessons and never type a line.
  LearnedWordings wordingsFor(DanceForm form) =>
      _wordings[form] ??= LearnedWordings(
        lessonsFor(form),
        taxonomy: shippedTaxonomies.forForm(form),
      );

  /// The [taught] lessons of dances of [form].
  List<WordingLesson> lessonsFor(DanceForm form) => [
    for (final taught in _taught)
      if (taught.form == form) taught.lesson,
  ];

  /// The lesson for the line [text], in canonical role words, in a dance of
  /// [form], or null.
  WordingLesson? lessonFor(String text, DanceForm form) {
    final line = WordingLesson(id: '', text: text, figures: const []);
    return lessonsFor(
      form,
    ).where((lesson) => areForSameLine(lesson, line)).lastOrNull;
  }

  Future<void> load() => _load();

  /// [load], and whether it showed what it read.
  Future<bool> _load() async {
    final load = ++_loads;
    final stored = await _lessons.list();
    // One started later has the newer lessons.
    if (load != _loads) return false;
    _show(stored.map((lesson) => lesson.taught).nonNulls);
    return true;
  }

  void _show(Iterable<TaughtLesson> lessons) {
    if (_disposed) return;
    _taught = List.unmodifiable(lessons);
    _wordings.clear();
    notifyListeners();
  }

  /// Keeps that [text] means [figures] in a dance of [form]. [text] is in
  /// canonical role words. Throws what [WordingLessonRepository.teach] does,
  /// and nothing is kept then.
  Future<TaughtLesson> teach({
    required String text,
    required List<Figure> figures,
    required DanceForm form,
    bool exactOnly = false,
  }) async {
    final taught = await _lessons.teach(
      text: text,
      figures: figures,
      form: form,
      exactOnly: exactOnly,
    );
    var shown = false;
    try {
      shown = await _load();
    } catch (error, stack) {
      // It is kept, so this mustn't read as a failure to keep it.
      logCaughtError(error, stack, source: 'wording lessons: read after teach');
    }
    if (!shown) {
      // Until a read that is still going has it too.
      _show([
        ..._taught.where((other) => other.lesson.id != taught.lesson.id),
        taught,
      ]);
    }
    return taught;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
