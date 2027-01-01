import 'package:meta/meta.dart';

import '../model/enums.dart';
import '../serialization/figure_codec.dart';
import '../storage/shareable_text.dart'
    show
        ShareableJsonKeyCollision,
        normalizeShareableJson,
        sanitizeShareableJson;
import '../taxonomy/taxonomy_registry.dart' show shippedTaxonomies;
import 'free_text_entry.dart' show maxFreeTextEntryLength;
import 'learned_wordings.dart'
    show WordingLesson, canBeTaught, figureOfLesson, hasLessonWords;
import 'shorthand_mappings.dart'
    show ShorthandMappings, maxShorthandTargetFigures;

/// The settings-key prefix of the caller's lessons (ADR-015 §6): one value per
/// lesson, `wording_lesson:<id>`, so two devices that each teach one while
/// offline keep both.
const String wordingLessonKeyPrefix = 'wording_lesson:';

/// The settings-key prefix of when each of the caller's lessons last read a line
/// (ADR-015 §6): `wording_lesson_used:<id>`, for the lesson of that id. It is apart
/// from the lesson, so that using one on a device can't undo a correction made on
/// another.
const String wordingLessonUsedKeyPrefix = 'wording_lesson_used:';

/// The value stored for a lesson that read a line on the day of [at]: that date
/// alone, in UTC (`2026-12-31`).
String wordingLessonUsedValue(DateTime at) =>
    at.toUtc().toIso8601String().substring(0, 10);

/// The date that a value stored under [wordingLessonUsedKeyPrefix] is, or null for
/// one that is no date.
DateTime? readWordingLessonUsed(Object? value) {
  if (value is! String || !_date.hasMatch(value)) return null;
  final date = DateTime.tryParse('${value}T00:00:00Z');
  // A day that the month doesn't have is taken for one of the next.
  return date != null && wordingLessonUsedValue(date) == value ? date : null;
}

final RegExp _date = RegExp(r'^\d{4}-\d\d-\d\d$');

/// The format version this build writes and reads.
const int wordingLessonFormatVersion = 1;

const Set<String> _keys = {
  'v',
  'text',
  'figures',
  'form',
  'taughtAt',
  'exactOnly',
};

/// A [WordingLesson] as it is kept: with the dance form it was taught in, which
/// is the form whose lines it is for, and when, which orders the lessons the
/// same way on every device.
@immutable
final class TaughtLesson {
  /// [taughtAt] is kept in UTC.
  TaughtLesson({
    required this.lesson,
    required this.form,
    required DateTime taughtAt,
  }) : taughtAt = taughtAt.toUtc();

  final WordingLesson lesson;
  final DanceForm form;
  final DateTime taughtAt;

  String get id => lesson.id;

  /// The settings key this lesson is kept under.
  String get settingsKey => '$wordingLessonKeyPrefix$id';

  /// Whether the learner can learn from the lesson: its line has words
  /// ([hasLessonWords]) and every figure is one it can use ([canBeTaught]). One
  /// taught on a newer build can have a figure that this one doesn't know.
  bool get isUsable =>
      hasLessonWords(lesson.text) &&
      lesson.figures.isNotEmpty &&
      lesson.figures.every(
        (figure) => canBeTaught(
          figureOfLesson(figure),
          shippedTaxonomies.forForm(form),
        ),
      );

  /// The value to store for this lesson. The id is the key's, not the value's.
  Map<String, Object?> toJson() => {
    'v': wordingLessonFormatVersion,
    'text': lesson.text,
    'figures': [for (final figure in lesson.figures) figureToJson(figure)],
    'form': form.name,
    'taughtAt': taughtAt.toIso8601String(),
    if (lesson.exactOnly) 'exactOnly': true,
  };

  /// Reads [json] as it will be once the settings store has normalized it
  /// (Unicode composition, and the removal of invisible characters), which is
  /// what a peer or a restored backup is then read as. Never throws.
  static TaughtLessonDecoded decodeAsStored(String id, Object? json) {
    Object? stored;
    try {
      try {
        stored = normalizeShareableJson(json);
      } on ShareableJsonKeyCollision {
        // The store keeps such a value whole and only sanitizes it.
        stored = sanitizeShareableJson(json);
      }
    } on Object {
      return const TaughtLessonDecoded.bad('not a value the store can keep');
    }
    return decode(id, stored);
  }

  /// Reads the value stored for [id]. Never throws.
  ///
  /// A value with something that this build doesn't know is not read, since
  /// writing it back would lose that: one of a newer format, or with an unknown
  /// key or dance form ([TaughtLessonDecoded.mayBeNewer]). A figure whose move
  /// this build doesn't know is read ([isUsable] is false then), since the
  /// lesson still says that the caller explained its line.
  static TaughtLessonDecoded decode(String id, Object? json) {
    // The id is the key's suffix, so a key with none names no lesson.
    if (id.trim().isEmpty) return const TaughtLessonDecoded.bad('no id');
    if (json is! Map) return const TaughtLessonDecoded.bad('not an object');
    final version = json['v'];
    if (version is int && version > wordingLessonFormatVersion) {
      return const TaughtLessonDecoded.newer('v: newer than this build');
    }
    if (version != wordingLessonFormatVersion) {
      return const TaughtLessonDecoded.bad('v: missing or invalid');
    }
    if (!_keys.containsAll(json.keys)) {
      return const TaughtLessonDecoded.newer('an unknown key');
    }
    final text = json['text'];
    if (text is! String ||
        text.trim().isEmpty ||
        text.length > maxFreeTextEntryLength) {
      return const TaughtLessonDecoded.bad('text: missing or invalid');
    }
    final rawFigures = json['figures'];
    if (rawFigures is! List ||
        rawFigures.isEmpty ||
        rawFigures.length > maxShorthandTargetFigures) {
      return const TaughtLessonDecoded.bad('figures: missing or invalid');
    }
    if (unsupportedFigurePath(rawFigures) != null) {
      return const TaughtLessonDecoded.newer(
        'figures: one with an unknown key',
      );
    }
    final figures = ShorthandMappings.readWhole(rawFigures);
    if (figures == null) {
      return const TaughtLessonDecoded.bad('figures: one that cannot be read');
    }
    final rawForm = json['form'];
    final form = DanceForm.values.asNameMap()[rawForm];
    if (form == null) {
      return rawForm is String
          ? const TaughtLessonDecoded.newer('form: unknown')
          : const TaughtLessonDecoded.bad('form: missing or invalid');
    }
    final rawTaughtAt = json['taughtAt'];
    final taughtAt = rawTaughtAt is String
        ? DateTime.tryParse(rawTaughtAt)
        : null;
    // Without a zone it would be another time on each device.
    if (taughtAt == null || !taughtAt.isUtc) {
      return const TaughtLessonDecoded.bad('taughtAt: missing or invalid');
    }
    final exactOnly = json['exactOnly'] ?? false;
    if (exactOnly is! bool) {
      return const TaughtLessonDecoded.bad('exactOnly: not a bool');
    }
    return TaughtLessonDecoded.ok(
      TaughtLesson(
        lesson: WordingLesson(
          id: id,
          text: text,
          figures: figures,
          exactOnly: exactOnly,
        ),
        form: form,
        taughtAt: taughtAt,
      ),
    );
  }
}

/// The outcome of reading a stored lesson: the lesson, or why it can't be read.
@immutable
final class TaughtLessonDecoded {
  const TaughtLessonDecoded.ok(TaughtLesson this.value)
    : problem = null,
      mayBeNewer = false;
  const TaughtLessonDecoded.bad(String this.problem)
    : value = null,
      mayBeNewer = false;
  const TaughtLessonDecoded.newer(String this.problem)
    : value = null,
      mayBeNewer = true;

  final TaughtLesson? value;
  final String? problem;

  /// Whether what stops this build from reading the value is something a newer
  /// one may have written, so the value has to be kept.
  final bool mayBeNewer;

  bool get isOk => value != null;
}
