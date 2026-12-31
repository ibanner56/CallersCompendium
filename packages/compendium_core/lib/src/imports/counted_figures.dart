import 'package:collection/collection.dart';

import '../model/figure.dart';
import '../taxonomy/dance_vocabulary.dart' show dancerWords, fillerWords;
import '../taxonomy/param_change_rules.dart' show canonicalBeatsFor;
import '../taxonomy/param_types.dart' show ParamKind, ParamSpec, ParamVocab;
import '../taxonomy/taxonomy_registry.dart' show shippedTaxonomies;
import 'borrowed_figure_reading.dart' show leavesLineUnread, leavesWordsOver;
import 'callers_companion_comma_split.dart' show foldBalance;
import 'callersbox_figure_dialect.dart'
    show hasTopLevelSeparator, splitTopLevel;
import 'figure_text_scrub.dart';
import 'typed_figure_names.dart' show bracketedAmount;

/// Most figures one line is split into. More than a line of a card holds.
const int maxCountedFigures = 8;

/// The longest line that is split, which bounds what reading its figures costs.
/// Longer than a line of a card is.
const int maxCountedLineLength = 300;

/// Most beats the taxonomy lets a figure have.
const int _maxBeats = 64;

/// The beats of a phrase of most dances.
const int _phraseBeats = 16;

/// A number in brackets, or several (`(1-4)`, `(4,12)`), and the unit a count
/// can have.
final RegExp _number = RegExp(
  r'[(\[]([\d\s,.+/–—-]*\d[\d\s,.+/–—-]*)(beats?|bars?)?\s*[)\]]',
  caseSensitive: false,
);

/// A word after a number that says what else it counts.
final RegExp _countsElse = RegExp('\\s*$countedWords', caseSensitive: false);

/// The words after a bracketed number that say it counts something other
/// than beats, as a pattern: hands, places, steps, doubles, dancers and the
/// like, or the half or quarter of a turn. The words added for steps and
/// dancers leave out those that start figures: a dancer word (`(4) Ladies
/// cross`) and the singular of a step (`(8) Slip left`, `(8) Double figure
/// eight`, `(4) Step right`). Some of the older words can start one too
/// (`Hands across`, `Change places`, `Couples cross`), so a count before such a
/// figure can't be told from a number of something else.
const String countedWords =
    r'(?:hands?|places?|times?|couples?|bars?|beats?|changes?|steps|slips'
    r'|doubles|singles|dancers?|people|persons?|rounds|circuits?'
    r'|and\s+(?:a\s+)?(?:half|quarter))\b';

/// A dancer whose number may follow in brackets: `Neighbor (1) swing`.
final RegExp _numberedDancer = RegExp(
  r'(?:^|\s)(?:neighbou?rs?|n|shadows?|sh)$',
  caseSensitive: false,
);

/// Whether [words] only name dancers, so that no figure ends there: `with your
/// next neighbor`, `ladies`.
bool _areOnlyDancers(String words) {
  final names = _words(words).where((word) => !_besideDancers.contains(word));
  return names.isNotEmpty && names.every(dancerWords.containsKey);
}

Iterable<String> _words(String text) => scrubFigureText(
  text.replaceAll('w/', 'with '),
).toLowerCase().split(RegExp('[^a-z0-9]+')).where((word) => word.isNotEmpty);

const Set<String> _besideDancers = {
  ...fillerWords,
  'with',
  'next',
  'new',
  'same',
  'and',
};

/// A word of a phrase that goes on after it, so that no figure ends there:
/// `lines of (4) down the hall`.
final RegExp _goesOn = RegExp(
  r'\b(?:of|or|the|an?|your)$',
  caseSensitive: false,
);

/// A word that goes on with what is before it, so that no figure starts there:
/// `partner swing (8) or neighbor swing (8)`.
final RegExp _wentOn = RegExp(r'^(?:of|or)\b', caseSensitive: false);

/// These too where each count is after its figure. Where it is before it, a
/// count starts a figure: `(6) circle left 3/4 to (4) with shadow, swat the
/// flea`.
final RegExp _goesOnToCount = RegExp(
  r'\b(?:with|w/|to|for|from|into|until)$',
  caseSensitive: false,
);
final RegExp _wentOnFromCount = RegExp(
  r'^(?:w/|(?:with|to|by|into|until)\b)',
  caseSensitive: false,
);

/// A remark between a count and the next figure's words may go with either:
/// `partner swing (8) (end facing down) ladies chain (8)`.
final RegExp _startsInBrackets = RegExp(r'^[(\[]');

/// A count written another way: `circle left 8 beats`, `circle left (8
/// counts)`, `circle left {8}`.
final RegExp _otherCount = RegExp(
  r'\d\s*(?:beats?|counts?|cts?|bts?|b)\b'
  r'|[(\[{]\s*\d+\s*steps?\s*[)\]}]|\{\s*\d+\s*\}',
  caseSensitive: false,
);

/// A number or a range in front of a figure's words, but for `4 in line` and
/// the like: `16 partner swing`, `1-4 partners set`, `2. partner swing`.
final RegExp _bareCount = RegExp(
  r'^(?:\d+\s*[–—-]\s*\d+\b'
  '|\\d+[.):]\\s|[1-9]\\d?\\s+(?!\\d|(?:in|$countedWords)\\b))',
  caseSensitive: false,
);

/// What a figure's words don't start or end with: a sign that sets them against
/// those of another, as in `partner swing (8) / neighbor swing (8)`. A `*` may
/// mark a remark.
final RegExp _oddEdge = RegExp(
  r'''^[^\p{L}\p{N}("'“‘\[*]|[^\p{L}\p{N})"'”’\].!?*]$''',
  unicode: true,
);

/// What says that the figures on either side of a count are danced at once.
const String _atOnce =
    r'(?:whiles?|as|meanwhile|(?:in\s+the\s+)?meantime|simultaneously'
    r'|concurrently|at\s+(?:the\s+)?same\s+time)';
final RegExp _bracketAtEdge = RegExp(r'^[(\[]\s*|\s*[)\]]$');
final RegExp _startsAtOnce = RegExp('^$_atOnce\\b', caseSensitive: false);
final RegExp _endsAtOnce = RegExp('\\b$_atOnce\$', caseSensitive: false);

/// Signs that the figures of a line aren't danced one after the other.
final RegExp _notInTurn = RegExp(r'\|\||//');

/// Punctuation that joins two figures of a line besides the count.
final RegExp _punctuation = RegExp(r'^[\s,;.]+|[\s,;]+$');

/// Punctuation that may end a line.
final RegExp _end = RegExp(r'^[\s,;.!]*$');

/// Words and signs that join two figures: `(8) and partner swing`.
final RegExp _joint = RegExp(
  r'^(?:[\s,&+–—-]|(?:and|then)\s)+|(?:[\s,&+–—-](?:and|then)?)+$',
  caseSensitive: false,
);

/// The word that joins a figure to the one before it.
final RegExp _startsJoined = RegExp(r'^(?:and|then)\s+', caseSensitive: false);

/// `circle left (8) and (8) star left`: a count for no figure.
final RegExp _onlyJoint = RegExp(r'^(?:and|then)$', caseSensitive: false);
final RegExp _letter = RegExp('[a-z]', caseSensitive: false);

/// The words of one figure of a line, `given` with the punctuation around them,
/// and the count that is its own: `inBeats` when it says so (`(8 beats)`), and
/// `apart` when a `;` divides the figure from the one before it.
typedef CountedFigure = ({
  String text,
  String given,
  int beats,
  bool inBeats,
  bool apart,
});

/// A line divided at its counts ([splitCountedFigures]), and whether they are
/// before their figures ([leads]) or after them.
typedef CountedLine = ({List<CountedFigure> figures, bool leads});

/// The figures' words of a [line] that gives several figures a count each, with
/// the count written before every one of them (`(4) balance the ring (4)
/// petronella`) or after (`circle left (8) partner swing (8)`), each with its
/// own; or null for any other line.
///
/// Only a line that leaves no doubt about whose each count is. So none of these
/// is divided:
///
/// - One that neither starts nor ends with a count (`circle left (8) partner
///   swing`), or does both, or has a `;` after the count of a figure that
///   follows it (`(12) balance (4); swing`), or one between two figures with
///   one count: `(8) circle left; star left (8) partner swing`.
/// - One whose first count, where they lead, or whose last, where they follow,
///   may be the whole line's: `(16) promenade across (8) ladies chain`
///   ([_mayBeTheLines]).
/// - One with three counts or more that only rise, which may count on through
///   the line: `circle left (8) star left (16) partner swing (24)`. But counts
///   that make a phrase are its figures' own: `(2) slide left (6) circle left
///   3/4 (8) neighbor swing`.
/// - One with only its last count in `beats`, as this app's card writes a figure
///   it kept as text, whose first count it puts at the end: `(8) partner do si do
///   (12) partner swing` is `partner do si do (12) partner swing (8 beats)` there.
/// - One whose figures are danced at once (`||`, `while` beside a count), or with
///   a sign beside a count that joins them in another way: `partner swing (8) //
///   neighbor swing (8)`.
/// - One with a number that may be no count of beats: another word after it
///   says what it counts ([countedWords]), it is a range, or it is out of place
///   (`circle left 8 beats`, `circle left (8 counts)`). A dancer's own number
///   (`neighbor (1) swing`) and a turn's amount (`(1 1/2)`) stay in the words.
/// - One over [maxCountedLineLength], or of more than [maxCountedFigures].
///
/// Whether a small number after a figure is its count or says how far it goes
/// depends on the figure: [_haveOtherNumber].
CountedLine? splitCountedFigures(String line) {
  final text = line.trim();
  if (text.length > maxCountedLineLength || _notInTurn.hasMatch(text)) {
    return null;
  }
  final counts = <({int start, int end, int beats, bool inBeats})>[];
  final numbers = _number.allMatches(text).toList();
  if (numbers.length < 2) return null;
  final leads = numbers.first.start == 0;
  for (final number in numbers) {
    if (_isNested(text, number.start) ||
        bracketedAmount.matchAsPrefix(text, number.start) != null) {
      continue;
    }
    final beats = int.tryParse(number[1]!.trim());
    final before = text
        .substring(counts.lastOrNull?.end ?? 0, number.start)
        .trimRight();
    if (beats != null && beats < 4 && number[2] == null) {
      // A dancer's number. Behind `swing neighbor`, a 2 or 3 can be that or the
      // count of the figure.
      if (_numberedDancer.hasMatch(before)) {
        if (beats == 1 || _areOnlyDancers(before)) continue;
        return null;
      }
      // No figure takes one beat: it is once round, or the line's own number.
      if (beats == 1) return null;
    }
    if (beats == null ||
        beats == 0 ||
        (number[2]?.toLowerCase().startsWith('bar') ?? false) ||
        beats > _maxBeats ||
        counts.length == maxCountedFigures ||
        _countsElse.matchAsPrefix(text, number.end) != null) {
      return null;
    }
    counts.add((
      start: number.start,
      end: number.end,
      beats: beats,
      inBeats: number[2] != null,
    ));
  }
  if (counts.length < 2 ||
      !leads && counts.last.inBeats && counts.any((c) => !c.inBeats)) {
    return null;
  }
  if (!leads && !_end.hasMatch(text.substring(counts.last.end))) return null;
  final total = counts.fold(0, (sum, count) => sum + count.beats);
  if (_mayBeTheLines(
    leads ? counts.first.beats : counts.last.beats,
    total: total,
  )) {
    return null;
  }
  if (counts.length > 2 &&
      total != _phraseBeats &&
      counts.map((count) => count.beats).isSorted((a, b) => a < b ? -1 : 1)) {
    return null;
  }

  final parts = <CountedFigure>[];
  var apart = false;
  for (final (i, count) in counts.indexed) {
    final words = leads
        ? text.substring(
            count.end,
            counts.elementAtOrNull(i + 1)?.start ?? text.length,
          )
        : text.substring(i == 0 ? 0 : counts[i - 1].end, count.start);
    // The `;` that ends a figure is after its words, or after their count.
    final ends = words.replaceAll(_joint, '').trimRight().endsWith(';');
    final starts = words.trimLeft().startsWith(';');
    if (leads ? starts : ends) return null;
    final part = words.replaceAll(_punctuation, '');
    final joined = _withoutJoint(part);
    final bare = joined.replaceAll(_bracketAtEdge, '');
    if (!_letter.hasMatch(joined) ||
        _onlyJoint.hasMatch(joined) ||
        _otherCount.hasMatch(part) ||
        _bareCount.hasMatch(part) ||
        hasTopLevelSeparator(joined, ';') ||
        _oddEdge.hasMatch(joined) ||
        _startsAtOnce.hasMatch(bare) ||
        _endsAtOnce.hasMatch(bare) ||
        _wentOn.hasMatch(joined) ||
        (!leads || i + 1 < counts.length) && _goesOn.hasMatch(joined) ||
        _areOnlyDancers(joined) ||
        !leads &&
            (_startsInBrackets.hasMatch(joined) ||
                _goesOnToCount.hasMatch(joined) ||
                _wentOnFromCount.hasMatch(joined))) {
      return null;
    }
    parts.add((
      text: part,
      given: words.trim(),
      beats: count.beats,
      inBeats: count.inBeats,
      apart: leads ? apart : starts,
    ));
    apart = ends;
  }
  return (figures: parts, leads: leads);
}

/// Whether [test] holds for the words of one of the figures that
/// [splitCountedFigures] divides [line], or a part of it between two `;`s, into.
/// A reader that knows more words than the one those are read with can leave such
/// a line whole.
bool anyCountedFigure(String line, bool Function(String words) test) =>
    {line, ...splitTopLevel(line, ';')}
        .expand(
          (part) =>
              splitCountedFigures(part)?.figures ?? const <CountedFigure>[],
        )
        .any((f) => {f.given, ..._unjoined(f.text)}.any(test));

/// [words], one count's, as they are and without what may join them to those of
/// another figure: first only an `and`, as `ps+` may be a shorthand of the
/// caller's beside `ps`.
Set<String> _unjoined(String words) => {
  words,
  words.replaceFirst(_startsJoined, ''),
  _withoutJoint(words),
};

/// [words] without what may join them to those of another figure.
String _withoutJoint(String words) =>
    words.replaceAll(_joint, '').replaceAll(_punctuation, '');

/// Whether [beats], the count at the edge of a line whose counts come to
/// [total], may be the whole line's and not that of the figure beside it: it is
/// a phrase or half of one, and more than the others together. The `(8)` in
/// `(16) promenade across (8) ladies chain` may be a part of the 16 or follow
/// it, as in `promenade across (8) ladies chain (16)`.
bool _mayBeTheLines(int beats, {required int total}) =>
    beats % 8 == 0 && beats * 2 > total;

/// Whether a number of [line], whose figures read as [figures], may be no count
/// of beats but how far or how often the figure before it is danced: `square
/// through (4)`, `ladies chain (2)`, `(8) balance the ring (8) circle left (3)
/// neighbor swing`. Not where the counts come before their figures and make
/// phrases or halves of one, as they would not with another number among them,
/// unless it is an odd one after a figure that can take it: `(13) circle left (3)
/// partner swing`.
bool _haveOtherNumber(CountedLine line, List<List<Figure>> figures) {
  final parts = line.figures;
  final makePhrases = parts.fold(0, (sum, p) => sum + p.beats) % 8 == 0;
  return figures.indexed.any((read) {
    final (i, figures) = read;
    final after = line.leads ? parts.elementAtOrNull(i + 1) : parts[i];
    if (after == null || after.inBeats) return false;
    if (line.leads &&
        makePhrases &&
        (after.beats.isEven || leavesLineUnread(figures))) {
      return false;
    }
    return figures.any(
      (figure) => _mayTake(
        after.beats,
        figure,
        words: parts[i].text,
        orHalf: !line.leads && !makePhrases,
      ),
    );
  });
}

/// Whether [number] after [figure] may say how far or how often it is danced:
/// up to 4, when it isn't the beats that the figure usually takes, and either
/// the figure can go a number of places and its [words] don't say how many, as
/// those of `cast off` don't, or it usually takes more than twice as long. With
/// [orHalf], also when it usually takes just twice as long: the 2 in `box
/// circulate (2) neighbor swing (12)`, whose counts make no phrase as those of
/// `down the hall (6) turn alone (2)` do. After a hey, a 3 or 4 may be how many
/// dance it: `hey (4)`.
bool _mayTake(
  int number,
  Figure figure, {
  required String words,
  required bool orHalf,
}) {
  // Figures danced at once read with a count that is their usual one.
  if (number > 4 || figure.isContainer) return false;
  final taxonomy = shippedTaxonomies.anyForm;
  final def = taxonomy.resolve(figure.move);
  if (def == null || figure.isCustom) return true;
  final usual = canonicalBeatsFor(taxonomy, figure.move, figure.params) ?? 0;
  return number != usual &&
      (usual > number * 2 ||
          orHalf && usual == number * 2 ||
          figure.move == 'hey' ||
          def.params.entries.any(
            (param) =>
                param.value.kind == ParamKind.places &&
                (!figure.params.containsKey(param.key) ||
                    !_howMany.hasMatch(words)),
          ));
}

/// Words that say how far a figure goes.
final RegExp _howMany = RegExp(
  r'[\d½¼¾]|\b(?:one|two|three|four|five|six|half|halfway|quarters?|thirds?|all'
  r'|full|once|whole)\b',
  caseSensitive: false,
);

/// What a [line] of a dance's figures reads as, in groups that belong together:
/// where it gives several of them a count each ([splitCountedFigures]), those
/// figures ([readCountedParts]), and else [own], what it reads as undivided.
///
/// [own] stands where the counts leave a doubt, or one of the figures leaves
/// open who dances it ([leaveDancersOpen]) or words of its own over, which may
/// say who dances it or when: `(with partner)`, `(at the same time)`. And
/// [whole], or an [own] with more figures that are read, leaves none as text.
///
/// [read] reads one figure's words with its count in front, as a line of its
/// own: a count ends a figure as a `;` does.
List<List<Figure>> readCountedFigures(
  String line,
  List<Figure> Function(String line) read, {
  required List<Figure> own,
  bool whole = false,
}) {
  final counted = splitCountedFigures(line);
  final parts = counted == null ? null : readCountedParts(counted, read);
  if (parts == null) return [own];
  final figures = [for (final part in parts) ...part.figures];
  final keepsText = !whole && _readsOf(own) <= _readsOf(figures);
  if (!keepsText && leavesLineUnread(figures) ||
      leavesWordsOver(figures) ||
      leaveDancersOpen(parts)) {
    return [own];
  }
  return [for (final part in parts) part.figures];
}

/// How many figures of [figures] were read, and aren't text.
int _readsOf(List<Figure> figures) =>
    _leaves(figures).where((figure) => !leavesLineUnread([figure])).length;

/// What one part of a divided line reads as: its words, its figures and their
/// beats, and the lines that were read for them, which are two for a move with
/// its balance.
typedef CountedPart = ({
  String text,
  List<Figure> figures,
  int beats,
  List<String> lines,
});

/// The figures of [line], each read by [read] with its count in front, with
/// those that are one put together; or null when a figure leaves its count
/// over, a number may be no count ([_haveOtherNumber]), or a figure's own count
/// says that it has the balance before it, which isn't folded into it: `(4)
/// balance the ring (8) square through`.
///
/// An `and` or `then` that joins the figures is passed over where only the rest
/// reads, and kept in the text of one that doesn't. Then a balance is folded
/// into the move after it when that move carries one, as at a comma
/// ([foldBalance]), with the counts of both: the neighbors of `(4) neighbor
/// right hand balance (4) box the gnat` box the gnat with their balance in 8
/// beats, where the move's own words name nobody. Not across a `;`, which says
/// that they are two.
///
/// Where a part doesn't read, nor the one before it unless that is a balance, the
/// words of the two together may be one figure, with both counts: `(4) balance the
/// ring (4) spin to the right` is a petronella in 8 beats. After any other figure
/// they may well be two: `partners siding (8) left shoulder (8)`.
List<CountedPart>? readCountedParts(
  CountedLine line,
  List<Figure> Function(String line) read,
) {
  final parts = <CountedPart>[];
  // What each of the line's parts reads as, or nothing for two that read as one
  // only together: the counts of both are the one's.
  final each = <List<Figure>>[];
  for (final (:text, given: _, :beats, inBeats: _, :apart) in line.figures) {
    var given = '($beats) $text';
    var figures = read(given);
    for (final words in _unjoined(text).skip(1)) {
      if (!leavesLineUnread(figures) && !leavesWordsOver(figures)) break;
      final line = '($beats) $words';
      final alone = read(line);
      if (leavesLineUnread(alone)) continue;
      given = line;
      figures = alone;
    }
    each.add(figures);
    final before = parts.lastOrNull;
    final both = (before?.beats ?? 0) + beats;
    if (before != null && both <= _maxBeats) {
      final words = '${before.text} $text';
      var lines = [...before.lines, given];
      var one = apart ? null : _folded(before.figures, figures, text);
      // No balance takes longer than the move it is for: the 12 in `(12)
      // balance (4) swing` is no count of the balance.
      if (one != null &&
          (before.beats > beats ||
              _isOpenBalance(
                before.figures.single,
                after: parts.length > 1,
                move: figures.single,
              ))) {
        return null;
      }
      if (one == null &&
          leavesLineUnread(figures) &&
          (_isBalance(before.figures) || leavesLineUnread(before.figures))) {
        lines = ['($both) $words'];
        one = _oneFigure(read(lines.single));
        if (one != null) each.fillRange(each.length - 2, each.length, const []);
      }
      if (one == null &&
          _isBalance(before.figures) &&
          figures.length == 1 &&
          _supposesBalance(figures.single, text)) {
        return null;
      }
      if (one != null) {
        final counted = one.copyWith(params: {...one.params, 'beats': both});
        parts.last = (
          text: words,
          figures: [counted],
          beats: both,
          lines: lines,
        );
        continue;
      }
    }
    parts.add((text: text, figures: figures, beats: beats, lines: [given]));
  }
  return parts.any((part) => _beatsOf(part.figures) != part.beats) ||
          _haveOtherNumber(line, each)
      ? null
      : parts;
}

int _beatsOf(List<Figure> figures) =>
    figures.fold(0, (sum, figure) => sum + figure.beats);

/// The one figure that a lone balance and the move after it are, or null. A
/// move whose [words] have no balance takes this one, though it may be read
/// with a balance for its count alone: `(4) balance (8) square through`.
Figure? _folded(List<Figure> first, List<Figure> second, String words) {
  if (first.length != 1 || second.length != 1) return null;
  final move = second.single;
  return foldBalance(
    first.single,
    _supposesBalance(move, words)
        ? move.copyWith(params: {...move.params}..remove('balance'))
        : move,
  );
}

/// Whether it is in doubt whose [balance] is, or who dances the [move] that it
/// goes into: it names nobody and comes [after] another figure, whose dancers or
/// wave it may be for (`ladies form a long wave (4) balance (4) partner swing
/// (8)`), or it names one role or couple and the move nobody (`women balance (4)
/// swing (12)`).
bool _isOpenBalance(
  Figure balance, {
  required bool after,
  required Figure move,
}) {
  if (balance.move == 'balance_the_ring') return false;
  final who = _statedIn(balance)['who'];
  return who == null
      ? after
      : !_isPair.hasMatch(who) && !_statedIn(move).containsKey('who');
}

/// Whether [move] has a balance that its [words] don't name.
bool _supposesBalance(Figure move, String words) =>
    move.params['balance'] == true && !_balanceWord.hasMatch(words);

bool _isBalance(List<Figure> figures) =>
    figures.isNotEmpty && _balances.contains(figures.last.move);

const Set<String> _balances = {
  'balance',
  'balance_the_ring',
  'ecd_balance',
  'ecd_balance_ring',
};

final RegExp _balanceWord = RegExp(r'\bbal', caseSensitive: false);

/// The figure that [figures] are when it is one that was read with no words
/// left over, and not several danced at once.
Figure? _oneFigure(List<Figure> figures) =>
    figures.length == 1 &&
        !figures.single.isContainer &&
        figures.single.note == null &&
        !leavesLineUnread(figures)
    ? figures.single
    : null;

/// Whether one of [parts] leaves open who dances it, or with whom, when the line
/// names dancers that it may go for.
///
/// Where a figure's words don't say, the app takes its usual dancers: everyone
/// for a circle, partners for a swing, the robins for a chain, larks and their
/// partners for a roll away. Those stand only when the line names no others whom
/// the figure may go for:
///
/// - For everyone, any role or couple that danced a figure before, or words that
///   the app can't read, which may name some. The `circle left` after `ones down
///   the hall (8)` may be the ones'. A chain ends with everyone in a courtesy
///   turn, so it leaves no doubt.
/// - For partners or neighbors, those named last, and the next partner or neighbor
///   after the figure. The `swing` after `neighbor gypsy (4)` may well be the
///   neighbors', and in `men roll away (4) neighbor swing (12)` it is the
///   neighbor who is rolled away. Those who swung last may well dance the next
///   figure too, whomever they go to after it: `partner swing (8) promenade (8)
///   neighbor swing (8)`.
/// - For one role or couple, any other named before. The `chain` after `men chain
///   (8)` may be the men's, whatever is between the two. So may a figure whose
///   dancers the app marks as assumed go for a partner or neighbor named last.
bool leaveDancersOpen(List<CountedPart> parts) {
  final taxonomy = shippedTaxonomies.anyForm;
  // The dancers named so far, and those named last: the last partner or
  // neighbor and any after.
  final named = <String>{};
  var last = const <String>{};
  // Whether a figure so far was danced by some dancers, and not everyone.
  var onlySome = false;
  for (final (i, (:text, :figures, beats: _, lines: _)) in parts.indexed) {
    if (leavesLineUnread(figures)) {
      onlySome = true;
      final said = {..._dancersIn(text), _anyone};
      named.addAll(said);
      last = said.any(_isPair.hasMatch) ? said : last.union(said);
      continue;
    }
    final saysEveryone = _dancersIn(text).contains(_everyone);
    final next = parts
        .skip(i + 1)
        .map(_namedIn)
        .map((who) => who.where(_isPair.hasMatch))
        .firstWhereOrNull((pairs) => pairs.isNotEmpty);
    for (final figure in _leaves(figures)) {
      final stated = _statedIn(figure);
      final spec = taxonomy.resolve(figure.move)?.params ?? const {};
      final effective = taxonomy.effectiveParams(figure);
      final usual = [
        for (final MapEntry(key: param, value: ParamSpec(:kind))
            in spec.entries)
          if (_dancerKinds.contains(kind) && !stated.containsKey(param))
            (param, _dancers(effective[param] ?? ParamVocab.unspecified)),
      ];
      // Everyone dances a figure that has no param for who does.
      if (!spec.containsKey('who') &&
          !spec.keys.any(
            (param) =>
                _dancerKinds.contains(spec[param]!.kind) &&
                _dancers(effective[param] ?? '') != ParamVocab.unspecified,
          )) {
        usual.add(('who', _everyone));
      }
      for (final (param, who) in usual) {
        final open = switch (who) {
          ParamVocab.unspecified =>
            param == 'who' &&
                named.isNotEmpty &&
                !taxonomy.unstatedRequiredParams(figure).contains(param),
          _everyone => onlySome && !saysEveryone,
          _ when _isPair.hasMatch(who) =>
            last.any(
                  (other) =>
                      other != who &&
                      (param == 'who' ||
                          other == _anyone ||
                          _isPair.hasMatch(other)),
                ) ||
                !(param == 'who' && last.contains(who)) &&
                    !(next?.contains(who) ?? true),
          // The woman of the ones is one of them.
          _ =>
            named.any(
                  (other) => !_isPair.hasMatch(other) && !who.startsWith(other),
                ) ||
                figure.assumedSubject &&
                    last.any((other) => !who.startsWith(other)),
        };
        if (open) return true;
      }
      final said = stated.values.toSet();
      named.addAll(said);
      if (said.isNotEmpty) {
        last = said.any(_isPair.hasMatch) ? said : last.union(said);
      }
      if (said.contains(_anyone) ||
          figure.move != 'chain' &&
              !_mayBeEveryone.hasMatch(
                _dancers(effective['who'] ?? _everyone),
              )) {
        onlySome = true;
      }
    }
  }
  return false;
}

/// The dancers whom [part] names.
Set<String> _namedIn(CountedPart part) => leavesLineUnread(part.figures)
    ? _dancersIn(part.text)
    : {for (final figure in _leaves(part.figures)) ..._statedIn(figure).values};

/// The dancers that the words of [figure] name, by the param that has them, and
/// [_anyone] for one that is text. The app writes `everyone` where they don't say,
/// too.
Map<String, String> _statedIn(Figure figure) {
  final spec =
      shippedTaxonomies.anyForm.resolve(figure.move)?.params ?? const {};
  return {
    for (final MapEntry(key: param, value: ParamSpec(:kind)) in spec.entries)
      if (figure.params[param] case final value?)
        if (kind == ParamKind.text && value != '')
          param: _anyone
        else if (_dancerKinds.contains(kind) &&
            !(param == 'who' && figure.assumedSubject))
          if (_dancers(value) case final who
              when who != _everyone && who != ParamVocab.unspecified)
            param: who,
  };
}

/// The dancers that a param's [value] is, which an English dance's lists.
String _dancers(Object value) =>
    value is List ? value.join(' ') : value as String;

const Set<ParamKind> _dancerKinds = {
  ParamKind.dancerSet,
  ParamKind.dancerPair,
  ParamKind.dancerList,
};

const String _everyone = 'everyone';

/// The dancers that [text] names, as a figure's `who` has them.
Set<String> _dancersIn(String text) => {
  ..._words(text).map((word) => dancerWords[word]).nonNulls,
};

/// Those that words the app can't read may name.
const String _anyone = 'anyone';

/// Dancers that everyone in the line may be one of, as a figure's `who` has them.
final RegExp _mayBeEveryone = RegExp(
  '^(?:$_everyone|${ParamVocab.unspecified}|couples|$_pairs)\$',
  caseSensitive: false,
);

/// Those whom one dancer dances with.
final RegExp _isPair = RegExp('^(?:$_pairs)\$', caseSensitive: false);

const String _pairs =
    r'opposites|trailBuddies|\w*(?:partners|neighbors|shadows)';

Iterable<Figure> _leaves(List<Figure> figures) => figures.expand(
  (figure) => figure.isContainer ? _leaves(figure.subFigures) : [figure],
);

/// Whether [at] in [text] is inside brackets.
bool _isNested(String text, int at) {
  var depth = 0;
  for (var i = 0; i < at; i++) {
    final c = text[i];
    if (c == '(' || c == '[') depth++;
    if ((c == ')' || c == ']') && depth > 0) depth--;
  }
  return depth > 0;
}
