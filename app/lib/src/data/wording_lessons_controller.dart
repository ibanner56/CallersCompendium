import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';

import '../diagnostics/error_log.dart';

/// The lines the caller has explained (ADR-015), live for the widget tree.
///
/// Backed by [WordingLessonRepository]. A change made here is written before it
/// is shown, and [load] picks up those that a sync or a restore made.
class WordingLessonsController extends ChangeNotifier {
  WordingLessonsController(this._lessons, {ValueNotifier<bool>? keepRemarks})
    : keepRemarks = keepRemarks ?? ValueNotifier(false) {
    this.keepRemarks.addListener(_keepRemarksChanged);
  }

  final WordingLessonRepository _lessons;

  /// Whether words in brackets that end a line are kept as a note without asking
  /// ([LearnedWordings]), as the caller may choose.
  final ValueNotifier<bool> keepRemarks;

  void _keepRemarksChanged() {
    _wordings.clear();
    notifyListeners();
  }

  List<TaughtLesson> _taught = const [];
  Map<bool, List<TaughtLesson>>? _heldNow;
  List<LessonEntry>? _entries;
  int _unreadable = 0;
  final Map<DanceForm, LearnedWordings> _wordings = {};
  int _loads = 0;
  bool _disposed = false;

  /// The lessons this version can read, in the order they were taught.
  List<TaughtLesson> get taught => _taught;

  /// The [taught] lessons that say what their line means, in the same order: not
  /// one that a later one replaces, as two devices can each have added, nor one
  /// that this version can't use ([unreadable]).
  List<TaughtLesson> get inForce => _held[true] ?? const [];

  /// The lessons [inForce] as entries, those that overlap as one, in the order of
  /// their first lines.
  List<LessonEntry> get entries => _entries ??= lessonEntries(inForce);

  /// The [taught] lessons that no later one replaces, by whether this version can
  /// use them.
  Map<bool, List<TaughtLesson>> get _held => _heldNow ??= _findHeld();

  Map<bool, List<TaughtLesson>> _findHeld() {
    final ids = {
      for (final form in {for (final taught in _taught) taught.form})
        for (final lesson in lessonsInForce(lessonsFor(form))) lesson.id,
    };
    final held = <bool, List<TaughtLesson>>{};
    for (final taught in _taught) {
      if (ids.contains(taught.id)) (held[taught.isUsable] ??= []).add(taught);
    }
    return held;
  }

  /// How many lessons this version can't read, or can't use since they have a
  /// figure or a value it doesn't know.
  int get unreadable => _unreadable + (_held[false]?.length ?? 0);

  /// What the lessons of dances of [form] teach. Built at its first use after a
  /// change, since a caller may have many lessons and never type a line.
  LearnedWordings wordingsFor(DanceForm form) =>
      _wordings[form] ??= LearnedWordings(
        lessonsFor(form),
        taxonomy: shippedTaxonomies.forForm(form),
        keepRemarks: keepRemarks.value,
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
    final taught = [...stored.map((lesson) => lesson.taught).nonNulls];
    _show(taught, unreadable: stored.length - taught.length);
    return true;
  }

  void _show(Iterable<TaughtLesson> lessons, {int? unreadable}) {
    if (_disposed) return;
    _unreadable = unreadable ?? _unreadable;
    _taught = List.unmodifiable(lessons);
    _heldNow = null;
    _entries = null;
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
    bool isCorrection = false,
  }) async {
    final taught = await _lessons.teach(
      text: text,
      figures: figures,
      form: form,
      exactOnly: exactOnly,
      isCorrection: isCorrection,
    );
    await _reload(
      'teach',
      () => [..._taught.where((other) => other.id != taught.id), taught],
    );
    return taught;
  }

  /// Deletes [taught], one of those [inForce], and with it what it taught.
  Future<void> delete(TaughtLesson taught) async {
    await _lessons.delete(taught.id);
    await _reload(
      'delete',
      () => _taught.where(
        (other) =>
            other.id != taught.id &&
            // One that it replaced goes with it.
            (other.form != taught.form ||
                !areForSameLine(other.lesson, taught.lesson)),
      ),
    );
  }

  /// Puts a lesson back that [delete] deleted.
  Future<void> restore(TaughtLesson taught) async {
    await _lessons.save(taught);
    await _reload(
      'restore',
      () =>
          [..._taught.where((other) => other.id != taught.id), taught]
            ..sort((a, b) => a.taughtAt.compareTo(b.taughtAt)),
    );
  }

  /// Reads the lessons again after [change], or shows [expected] where that
  /// fails: the change is kept, so this mustn't read as a failure to keep it.
  /// Also until a read that is still going has the change too.
  /// [expected] is asked then, since a later read may have shown more by then.
  Future<void> _reload(
    String change,
    Iterable<TaughtLesson> Function() expected,
  ) async {
    var shown = false;
    try {
      shown = await _load();
    } catch (error, stack) {
      logCaughtError(
        error,
        stack,
        source: 'wording lessons: read after $change',
      );
    }
    if (!shown) _show(expected());
  }

  @override
  void dispose() {
    _disposed = true;
    keepRemarks.removeListener(_keepRemarksChanged);
    super.dispose();
  }
}
