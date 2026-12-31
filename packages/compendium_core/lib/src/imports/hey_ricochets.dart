import '../dialect/canonicalize.dart' show canonicalizeText;
import '../dialect/dialect.dart';
import '../model/figure.dart';
import 'figure_parser.dart' show resolveDancerSetPhrase;
import 'contradb_figure_dialect.dart' show heyRicochetSlot;

/// A ricochet that a line names the dancers of: its [words], [who] ricochets,
/// and at which of their times in the middle, or null where it doesn't say.
typedef NamedRicochet = ({String words, String who, Set<int>? times});

/// [line] without the ricochets that it names the dancers of (`…, larks
/// ricochet`, `(robins ricochet second time)`), and those. Null when it has none,
/// or one that says more than who and when (`larks ricochet back to partner`).
({String rest, List<NamedRicochet> ricochets})? takeNamedRicochets(
  String line, {
  Dialect? dialect,
}) {
  final matches = _ricochet.allMatches(line).toList();
  if (matches.isEmpty) return null;
  final ricochets = <NamedRicochet>[];
  final rest = StringBuffer();
  var from = 0;
  for (final match in matches) {
    final before = match.group(1)!;
    final words = _word.allMatches(before).toList();
    String? who;
    late String said;
    // The most words that name dancers: `other larks` and not `larks`.
    for (var count = words.length; count > 0 && who == null; count--) {
      final first = words[words.length - count].group(0)!.toLowerCase();
      if (first == 'a' || first == 'the') continue;
      said = before.substring(words[words.length - count].start).trim();
      who = resolveDancerSetPhrase(
        canonicalizeText(said, dialect ?? Dialect.canonical).toLowerCase(),
      );
    }
    if (who == null) return null;
    final start = match.start + before.lastIndexOf(said);
    var lead = line.substring(from, start).replaceFirst(_leadIn, '');
    var end = match.end;
    // Brackets around just this go with it.
    if (_openAtEnd.hasMatch(lead) &&
        _closeAtStart.hasMatch(line.substring(end))) {
      lead = lead.replaceFirst(_openAtEnd, '');
      end += _closeAtStart.firstMatch(line.substring(end))!.end;
    }
    rest.write(lead.replaceFirst(_separatorAtEnd, ''));
    from = end;
    ricochets.add((
      words: line.substring(start, match.end).trim(),
      who: who,
      times: switch (match.group(2)?.toLowerCase()) {
        null => null,
        'first' || '1st' => const {1},
        'second' || '2nd' => const {2},
        _ => const {1, 2},
      },
    ));
  }
  rest.write(line.substring(from));
  final text = rest.toString().trim();
  return text.isEmpty ? null : (rest: text, ricochets: ricochets);
}

/// The params of [hey] that [ricochets] set, one list for each, or null where
/// they don't fit it or leave something open: a hey that doesn't say how long it
/// is or which role starts it, and one in which those dancers meet twice, where
/// the line doesn't say at which time.
///
/// As in an import (#1975), only a role's hey: the flags count its passes through
/// the middle.
List<List<String>>? ricochetParamsOf(
  Figure hey,
  List<NamedRicochet> ricochets,
) {
  final pass1 = hey.params['pass1'];
  final length = hey.params['length'];
  if (hey.move != 'hey' ||
      length is! String ||
      pass1 is! String ||
      !_roles.contains(pass1)) {
    return null;
  }
  final set = <String>{};
  final all = <List<String>>[];
  for (final (words: _, :who, :times) in ricochets) {
    if (!_roles.contains(who)) return null;
    // Each role is in the middle once in half a hey.
    final once = length == 'half' || length == 'lessThanHalf';
    if (times == null && !once) return null;
    final params = <String>[];
    for (final time in times ?? const {1}) {
      final slot = heyRicochetSlot(who, pass1, length, (time - 1) * 2);
      if (slot == null) return null;
      final param = 'rico$slot';
      if (hey.params[param] == true || !set.add(param)) return null;
      params.add(param);
    }
    all.add(params);
  }
  return all;
}

/// [figures], read from a line without its [ricochets], with them. Null where
/// that isn't one hey that [ricochetParamsOf] can set them on.
List<Figure>? withNamedRicochets(
  List<Figure> figures,
  List<NamedRicochet> ricochets,
) {
  if (figures.length != 1) return null;
  final params = ricochetParamsOf(figures.single, ricochets);
  if (params == null) return null;
  return [
    figures.single.copyWith(
      params: {
        ...figures.single.params,
        for (final param in params.expand((params) => params)) param: true,
      },
    ),
  ];
}

const Set<String> _roles = {'role1s', 'role2s'};

/// Up to four words, `ricochet`, and at which time. Something has to end it, so
/// that no word after it is passed over.
final RegExp _ricochet = RegExp(
  r"((?:[\w'’]+[ \t]+){1,4})ricochet(?:s|ing)?"
  r'(?:[ \t]+(?:the[ \t]+)?(first|1st|second|2nd|both)[ \t]+times?)?'
  r'(?=\s*(?:$|[,;.)\](\[]|(?:and|&)\s))',
  caseSensitive: false,
);
final RegExp _word = RegExp(r"[\w'’]+");

/// What joins it to the words before it.
final RegExp _leadIn = RegExp(
  r'(?:^|(?<=[\s,;(\[]))(?:(?:and|&)\s+)?(?:with\s+)?(?:(?:a|the)\s+)?$',
  caseSensitive: false,
);
final RegExp _separatorAtEnd = RegExp(r'\s*[,;:–—-]?\s*$');
final RegExp _openAtEnd = RegExp(r'\s*[(\[]\s*$');
final RegExp _closeAtStart = RegExp(r'^\s*[)\]]');
