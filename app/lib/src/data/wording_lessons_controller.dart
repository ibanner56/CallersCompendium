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
    _forgetWordings();
    notifyListeners();
  }

  List<TaughtLesson> _taught = const [];
  Map<bool, List<TaughtLesson>>? _heldNow;
  List<LessonEntry>? _entries;
  int _unreadable = 0;
  final Map<DanceForm, LearnedWordings> _wordings = {};
  Map<String, DateTime> _lastUsed = const {};
  int? _heldEntries;

  /// The last [_wordings] before a change, to build the next from: a change is
  /// mostly of one lesson.
  final Map<DanceForm, LearnedWordings> _earlier = {};

  void _forgetWordings() {
    _earlier.addAll(_wordings);
    _wordings.clear();
  }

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
        previous: _earlier.remove(form),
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
    final lastUsed = await _lessons.lastUsed();
    // One started later has the newer lessons.
    if (load != _loads) return false;
    _lastUsed = lastUsed;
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
    _heldEntries = null;
    _forgetWordings();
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

  /// How long after its last use an entry may be offered for deletion
  /// ([longUnused]). One that no later line has used may be at any time.
  static const Duration unusedAfter = Duration(days: 365);

  /// How many entries count toward [wordingLessonMaxCount].
  int get held => _heldEntries ??= lessonEntries(_taught).length + _unreadable;

  /// How many lines count toward [wordingLessonMaxLines].
  int get heldLines => _taught.length + _unreadable;

  /// Whether so many entries or lines are held that the caller is offered to
  /// delete some.
  bool get isNearlyFull =>
      held >= wordingLessonMaxCount * 9 ~/ 10 ||
      heldLines >= wordingLessonMaxLines * 9 ~/ 10;

  /// Whether it is the lines that are nearer to their limit.
  bool get isNearlyFullOfLines =>
      isNearlyFull &&
      heldLines * wordingLessonMaxCount > held * wordingLessonMaxLines;

  /// The day that [taught] last read a line on, to within a week, or null where it
  /// has read no line but the one it was taught for.
  DateTime? lastUsedOf(TaughtLesson taught) => _lastUsed[taught.id];

  /// The day that a line of [entry] was last used on, or null where none was.
  ///
  /// A date over a week after [now] is from a clock that was wrong, and says
  /// nothing. One less far ahead may be from another device's, and passes soon.
  DateTime? lastUsedOfEntry(LessonEntry entry, {DateTime? now}) {
    final ahead = (now ?? DateTime.now()).add(
      const Duration(days: wordingLessonUsedEveryDays),
    );
    return entry.lessons
        .map(lastUsedOf)
        .nonNulls
        .where((day) => !day.isAfter(ahead))
        .fold(null, _later);
  }

  /// The latest day that a line of [entry] was taught on.
  DateTime taughtOnOf(LessonEntry entry) =>
      entry.lessons.map((taught) => taught.taughtAt).reduce(_later);

  static DateTime _later(DateTime? a, DateTime b) =>
      a != null && a.isAfter(b) ? a : b;

  /// The [entries] none of whose lines a later one has used, or none for
  /// [unusedAfter] before [now], the longest unused first.
  ///
  /// With [singleLines] also each such line of an entry that has others in use, as
  /// an entry of its own, but for one that several others add to: without it each of
  /// those would be an entry. Without [singleLines] only whole ones, since only that
  /// makes room for another entry: each counts once, whatever its lines.
  List<UnusedEntry> longUnused({DateTime? now, required bool singleLines}) {
    final today = now ?? DateTime.now();
    final since = today.subtract(unusedAfter);
    DateTime? usedOn(LessonEntry entry) => lastUsedOfEntry(entry, now: today);
    DateTime usedOrTaught(LessonEntry entry) =>
        usedOn(entry) ?? taughtOnOf(entry);
    bool isUnused(LessonEntry entry) => usedOn(entry)?.isBefore(since) ?? true;
    return [
      for (final entry in entries)
        if (isUnused(entry))
          (entry: entry, isFigureInUse: false)
        else if (singleLines)
          for (final line in [
            if (entry.additions.length == 1) entry.lesson,
            for (final added in entry.additions) added.lesson,
          ])
            if (LessonEntry(line, const []) case final single
                when isUnused(single))
              (entry: single, isFigureInUse: true),
    ]..sort((a, b) => usedOrTaught(a.entry).compareTo(usedOrTaught(b.entry)));
  }

  /// Keeps that the lessons [ids] read a line of a dance now. A failure is only
  /// logged: the caller's line is read all the same.
  ///
  /// It tells no listener, since it changes nothing that a line is read as.
  Future<void> markUsed(Iterable<String> ids) async {
    final now = DateTime.now().toUtc();
    final taught = {for (final taught in _taught) taught.id};
    final due = [
      for (final id in ids.toSet())
        if (taught.contains(id) && isWordingLessonUseDue(_lastUsed[id], now))
          id,
    ];
    if (due.isEmpty) return;
    try {
      await _lessons.markUsed(due, at: now);
      _lastUsed = {
        ..._lastUsed,
        for (final id in due)
          id: readWordingLessonUsed(wordingLessonUsedValue(now))!,
      };
    } on Object catch (error, stack) {
      logCaughtError(error, stack, source: 'wording lessons: mark used');
    }
  }

  /// Gathers the lessons that read lines from here on, to keep once those are
  /// saved.
  LessonUses uses() => LessonUses._(this);

  /// Deletes [taught], one of those [inForce], and with it what it taught.
  Future<void> delete(TaughtLesson taught) => deleteAll([taught]);

  /// [delete] for each of [lessons], all or none.
  Future<void> deleteAll(List<TaughtLesson> lessons) async {
    await _lessons.deleteAll(lessons.map((taught) => taught.id));
    await _reload(
      'delete',
      () => _taught.where(
        (other) => !lessons.any(
          (taught) =>
              other.id == taught.id ||
              // One that it replaced goes with it.
              other.form == taught.form &&
                  areForSameLine(other.lesson, taught.lesson),
        ),
      ),
    );
  }

  /// Puts lessons back that [deleteAll] deleted, with the day that each was
  /// [lastUsed] on, by its id.
  Future<void> restoreAll(
    List<TaughtLesson> lessons, {
    Map<String, DateTime> lastUsed = const {},
  }) async {
    await _lessons.saveAll(lessons, lastUsed: lastUsed);
    final ids = {for (final taught in lessons) taught.id};
    await _reload(
      'restore',
      () =>
          [..._taught.where((other) => !ids.contains(other.id)), ...lessons]
            ..sort((a, b) => a.taughtAt.compareTo(b.taughtAt)),
    );
  }

  /// The days that [lessons] were last used on, by their ids, to give back to
  /// [restoreAll].
  Map<String, DateTime> lastUsedOfAll(List<TaughtLesson> lessons) => {
    for (final taught in lessons) taught.id: ?lastUsedOf(taught),
  };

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

/// Learned lines that are long unused ([WordingLessonsController.longUnused]): a
/// whole entry, or one line of an entry that has others in use.
typedef UnusedEntry = ({LessonEntry entry, bool isFigureInUse});

/// The lessons that read some lines ([WordingLessonsController.uses]).
///
/// One taught since this was made says what its own line means, which is no use of
/// it: a line the caller answers for is read again with the answer.
class LessonUses {
  LessonUses._(this._lessons)
    : _known = {for (final taught in _lessons._taught) taught.id};

  final WordingLessonsController _lessons;
  final Set<String> _known;
  final Set<String> _ids = {};

  void add(LearnedReading reading) => _ids.addAll(
    reading.kind == LearnedReadingKind.exact
        ? reading.lessonIds.where(_known.contains)
        : reading.lessonIds,
  );

  /// Keeps that they read a line now ([WordingLessonsController.markUsed]).
  Future<void> save() => _lessons.markUsed(_ids);
}
