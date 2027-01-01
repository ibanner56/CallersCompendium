import '../../imports/learned_wordings.dart'
    show WordingLesson, areForSameLine, figureOfLesson, wordsOfLine;
import '../../imports/lesson_entries.dart';
import '../../imports/taught_lesson.dart';
import '../../model/enums.dart';
import '../../model/figure.dart';
import '../../util/uuid.dart';
import 'settings_repository.dart';

/// Most entries ([lessonEntries]) that [WordingLessonRepository.teach] will let a
/// device hold, counting every lesson it can see, those a peer synced and, one
/// each, those it can't read. Each lesson is one synced settings value, and what
/// they teach is worked out again at every change of them. It limits adding only:
/// reading is never limited, a peer may hold more, teaching a line again or one
/// that joins an entry does not count, and a correction is kept all the same.
const int wordingLessonMaxCount = 1000;

/// Most lessons that [WordingLessonRepository.teach] will let a device hold,
/// whatever entries they are in: a line that joins one doesn't count toward
/// [wordingLessonMaxCount], but is compared with the others all the same. It limits
/// what that does, otherwise.
const int wordingLessonMaxLines = 2000;

/// How many days a lesson's date of last use may lag behind: a use is written only
/// where the one before is as old as that, so that a caller who types all day
/// doesn't sync a change for every line.
const int wordingLessonUsedEveryDays = 7;

/// Whether a use on the day of [now] is to be written over [last]. A day that is
/// yet to come is from a clock that was wrong, and would hold every later use back.
bool isWordingLessonUseDue(DateTime? last, DateTime now) {
  if (last == null) return true;
  final days = readWordingLessonUsed(
    wordingLessonUsedValue(now),
  )!.difference(last).inDays;
  return days < 0 || days >= wordingLessonUsedEveryDays;
}

/// Teaching another line would pass [wordingLessonMaxCount], or with [ofLines]
/// [wordingLessonMaxLines].
final class WordingLessonLimitReached implements Exception {
  const WordingLessonLimitReached({this.ofLines = false});

  final bool ofLines;

  @override
  String toString() => 'WordingLessonLimitReached';
}

/// A stored lesson: readable, or kept in the list as needing attention.
final class StoredWordingLesson {
  const StoredWordingLesson.readable(TaughtLesson this.taught)
    : _id = null,
      problem = null;

  const StoredWordingLesson.unreadable(String id, String this.problem)
    : _id = id,
      taught = null;

  final String? _id;
  final TaughtLesson? taught;

  /// Why it cannot be read, for an unreadable one.
  final String? problem;

  String get id => taught?.id ?? _id!;
}

/// The lines the caller has explained (ADR-015), one settings value each under
/// [wordingLessonKeyPrefix]. They are the caller's own configuration and sync
/// behind the `wordingLessons.v1` capability.
///
/// Deleting tombstones the key (a state change a peer must learn of), and a
/// later [save] of the same id revives it, which is how an Undo restores one.
class WordingLessonRepository {
  WordingLessonRepository(this._settings);

  final SettingsRepository _settings;

  /// Every live lesson, readable or not, in the order they were taught
  /// (unreadable ones last), ties broken by id so the order is the same on
  /// every device.
  Future<List<StoredWordingLesson>> list() async {
    final stored = <StoredWordingLesson>[];
    for (final key in await _settings.keysWithPrefix(wordingLessonKeyPrefix)) {
      final id = key.substring(wordingLessonKeyPrefix.length);
      final read = TaughtLesson.decode(id, await _settings.get(key));
      stored.add(
        read.value != null
            ? StoredWordingLesson.readable(read.value!)
            : StoredWordingLesson.unreadable(id, read.problem!),
      );
    }
    return stored..sort((a, b) {
      final (first, second) = (a.taught, b.taught);
      final byTime = first != null && second != null
          ? first.taughtAt.compareTo(second.taughtAt)
          : (first == null ? 1 : 0).compareTo(second == null ? 1 : 0);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
  }

  /// The lessons taught in dances of [form], in the order they were taught:
  /// what `LearnedWordings` is built from for a line of such a dance.
  Future<List<WordingLesson>> lessonsFor(DanceForm form) async => [
    for (final stored in await list())
      if (stored.taught case final taught? when taught.form == form)
        taught.lesson,
  ];

  /// Keeps that the line [text] means [figures] in a dance of [form], and
  /// returns the lesson as it is stored. [exactOnly] is the caller's "only this
  /// line". [text] is in canonical role words, as `WordingLesson.text` is.
  ///
  /// A line has one lesson: teaching it again ([areForSameLine]) replaces what
  /// it meant, and removes any other lesson for it, which two devices can each
  /// have added. A figure is kept without what says where it stood in its dance
  /// ([figureOfLesson]).
  ///
  /// Throws [ArgumentError] for a line or a figure that can't be taught, such
  /// as a line that is only a count or one of the caller's own figures
  /// ([TaughtLesson.isUsable]), and [WordingLessonLimitReached] when this device
  /// already holds [wordingLessonMaxCount] or [wordingLessonMaxLines], unless [isCorrection]: the line was
  /// read as something else, and would be again. Nothing is written then.
  Future<TaughtLesson> teach({
    required String text,
    required List<Figure> figures,
    required DanceForm form,
    bool exactOnly = false,
    bool isCorrection = false,
    DateTime? at,
  }) => _settings.transaction(() async {
    final taughtAt = at ?? DateTime.now();
    TaughtLesson withId(String id) => _asStored(
      TaughtLesson(
        lesson: WordingLesson(
          id: id,
          text: text.trim(),
          figures: [...figures.map(figureOfLesson)],
          exactOnly: exactOnly,
        ),
        form: form,
        taughtAt: taughtAt,
      ),
    );
    final added = withId(uuidV4());
    if (!added.isUsable) {
      // Without the line, which is the caller's own words.
      throw ArgumentError('a line or a figure that can\'t be taught');
    }
    final held = await list();
    final replaced = _replacedBy(added, held);
    if (!isCorrection &&
        replaced.isEmpty &&
        held.length >= wordingLessonMaxCount) {
      final readable = [...held.map((stored) => stored.taught).nonNulls];
      final others = held.length - readable.length;
      final before = lessonEntries(readable).length + others;
      final entries = lessonEntries([...readable, added]);
      final after = entries.length + others;
      // One that overlaps another can always be taught, also where that parts
      // two that were in one entry.
      final joins = entries.any(
        (entry) =>
            entry.additions.isNotEmpty &&
            (entry.lesson == added ||
                entry.additions.any((line) => line.lesson == added)),
      );
      if (after > wordingLessonMaxCount && after > before && !joins) {
        throw const WordingLessonLimitReached();
      }
      if (held.length >= wordingLessonMaxLines) {
        throw const WordingLessonLimitReached(ofLines: true);
      }
    }
    final taught = replaced.isEmpty ? added : withId(replaced.first.id);
    await save(taught, at: at);
    for (final other in replaced.skip(1)) {
      await _remove(other.id, at: at);
    }
    return taught;
  });

  /// The day each lesson last read a line on, by its id. None for one that has
  /// read no line but its caller's answer.
  Future<Map<String, DateTime>> lastUsed() async => {
    for (final key in await _settings.keysWithPrefix(
      wordingLessonUsedKeyPrefix,
    ))
      key.substring(wordingLessonUsedKeyPrefix.length): ?readWordingLessonUsed(
        await _settings.get(key),
      ),
  };

  /// Keeps that the lessons [ids] read a line now, or [at], for those whose last
  /// use isn't within [wordingLessonUsedEveryDays] of it. One that isn't there any
  /// more has no use to keep.
  Future<void> markUsed(Iterable<String> ids, {DateTime? at}) =>
      _settings.transaction(() async {
        final now = at ?? DateTime.now();
        for (final id in ids.toSet()) {
          final key = '$wordingLessonUsedKeyPrefix$id';
          final last = readWordingLessonUsed(await _settings.get(key));
          if (!isWordingLessonUseDue(last, now) ||
              await _settings.get('$wordingLessonKeyPrefix$id') == null) {
            continue;
          }
          await _settings.set(key, wordingLessonUsedValue(now), at: at);
        }
      });

  /// Writes [taught] under its own id: an edit, or the revival of a deleted
  /// lesson (an Undo). The value is checked as the store will keep it, so one
  /// this format cannot read throws [ArgumentError] rather than being stored.
  Future<void> save(TaughtLesson taught, {DateTime? at}) async {
    final stored = _asStored(taught);
    await _settings.set(stored.settingsKey, stored.toJson(), at: at);
  }

  /// [save] for each of [lessons], all or none, with the days that they last read a
  /// line on ([lastUsed]): an Undo.
  Future<void> saveAll(
    Iterable<TaughtLesson> lessons, {
    Map<String, DateTime> lastUsed = const {},
    DateTime? at,
  }) => _settings.transaction(() async {
    for (final taught in lessons) {
      await save(taught, at: at);
      if (lastUsed[taught.id] case final day?) {
        await _settings.set(
          '$wordingLessonUsedKeyPrefix${taught.id}',
          wordingLessonUsedValue(day),
          at: at,
        );
      }
    }
  });

  /// Deletes the lesson [id] (a tombstone, so the deletion syncs). What it
  /// taught goes with it: every rule is worked out from the lessons. So does
  /// any earlier lesson that it replaced, which another device can have added:
  /// that one was not in use, and would be again.
  Future<void> delete(String id, {DateTime? at}) => deleteAll([id], at: at);

  /// [delete] for each of [ids], all or none.
  Future<void> deleteAll(
    Iterable<String> ids, {
    DateTime? at,
  }) => _settings.transaction(() async {
    final given = ids.toSet();
    final deleted = {...given};
    final held = await list();
    // Only those with the same words can be for one line, so not every two of
    // them are compared.
    final earlier = <String, List<StoredWordingLesson>>{};
    for (final stored in held) {
      final taught = stored.taught;
      final words = taught == null ? null : wordsOfLine(taught.lesson);
      if (taught == null || words == null) continue;
      final same = earlier[words] ??= [];
      if (given.contains(stored.id)) {
        deleted.addAll(_replacedBy(taught, same).map((other) => other.id));
      }
      same.add(stored);
    }
    for (final id in deleted) {
      await _remove(id, at: at);
    }
  });

  Future<void> _remove(String id, {DateTime? at}) async {
    await _settings.remove('$wordingLessonKeyPrefix$id', at: at);
    if (await _settings.get('$wordingLessonUsedKeyPrefix$id') != null) {
      await _settings.remove('$wordingLessonUsedKeyPrefix$id', at: at);
    }
  }

  /// The lessons of [earlier] that [taught] replaces, the last one first: those
  /// for its line, and those that one of these had replaced already
  /// ([areForSameLine] can hold between them and not for [taught]).
  static List<TaughtLesson> _replacedBy(
    TaughtLesson taught,
    Iterable<StoredWordingLesson> earlier,
  ) {
    final replaced = <TaughtLesson>[];
    for (final stored in earlier.toList().reversed) {
      final other = stored.taught;
      if (other != null &&
          other.form == taught.form &&
          [
            taught,
            ...replaced,
          ].any((later) => areForSameLine(later.lesson, other.lesson))) {
        replaced.add(other);
      }
    }
    return replaced;
  }

  static TaughtLesson _asStored(TaughtLesson taught) {
    final read = TaughtLesson.decodeAsStored(taught.id, taught.toJson());
    return read.value ??
        (throw ArgumentError.value(taught.id, 'taught', read.problem));
  }
}
