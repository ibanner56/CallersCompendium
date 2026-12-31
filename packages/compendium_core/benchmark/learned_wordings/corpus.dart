// Invented lessons and lines for measuring `LearnedWordings` and for comparing
// two versions of it. Everything here is made up from the seed.
import 'dart:math';

import 'package:compendium_core/compendium_core.dart';

/// One lesson or line, before it is given to either version.
typedef Item = ({String id, String text, List<Figure> figures, bool exactOnly});

/// A way of writing a figure: words with places for values.
typedef Template = ({String text, List<String> moves});

final taxonomy = contraTaxonomy;
final dialect = Dialect.larksRobins;

const _values = <String, List<(Object, List<String>)>>{
  'who': [
    ('partners', ['partner', 'ptr']),
    ('neighbors', ['neighbor', 'nbr']),
    ('shadows', ['shadow', 'shad']),
    ('role1s', ['larks']),
    ('role2s', ['robins']),
    ('ones', ['ones', '1s']),
    ('twos', ['twos', '2s']),
    ('nextNeighbors', ['next neighbor', 'new neighbor']),
  ],
  'side': [
    ('left', ['left', 'L']),
    ('right', ['right', 'R']),
  ],
  'travel': [
    (0.5, ['1/2', 'half']),
    (0.75, ['3/4']),
    (1.0, ['once', '1x']),
    (1.25, ['1 1/4']),
    (1.5, ['1 1/2', '1.5', 'once and a half']),
    (1.75, ['1 3/4']),
    (2.0, ['twice']),
  ],
  'places': [
    (2, ['1/2', 'halfway']),
    (3, ['3/4', '3 places']),
    (4, ['once', '4 places']),
  ],
  'length': [
    ('half', ['half', '1/2']),
    ('full', ['full']),
  ],
};

/// The moves that lines are about: what each has places for, by the kind of
/// value.
const _moves = <String, Map<String, String>>{
  'swing': {'who': 'who'},
  'allemande': {'who': 'who', 'hand': 'side', 'travel': 'travel'},
  'circle': {'direction': 'side', 'places': 'places'},
  'hey': {'pass1': 'who', 'length': 'length', 'shoulder': 'side'},
  'chain': {'who': 'who'},
  'do_si_do': {'who': 'who', 'travel': 'travel'},
  'star': {'hand': 'side', 'places': 'places'},
  'shoulder_round': {'who': 'who', 'shoulder': 'side', 'travel': 'travel'},
  'box_the_gnat': {'who': 'who'},
  'california_twirl': {'who': 'who'},
  'promenade': {'who': 'who'},
};

/// The wordings a caller with few ways of writing has, with the app's own names
/// of the moves in most.
const _names = <String, List<String>>{
  'swing': ['swing', 'sw', 'swing your', 'big swing'],
  'allemande': ['alle', 'allemande', 'al', 'turn by'],
  'circle': ['circ', 'circle', 'ring go', 'circle to the'],
  'hey': ['hey', 'heyy', 'weave a hey', 'hey for four'],
  'chain': ['ch', 'chain', 'chain over', 'chn'],
  'do_si_do': ['dsd', 'do si do', 'back to back', 'dosido'],
  'star': ['st', 'star', 'hands across', 'wheel'],
  'shoulder_round': ['sh rnd', 'shoulder round', 'walk round', 'eyes'],
  'box_the_gnat': ['btg', 'box the gnat', 'gnat'],
  'california_twirl': ['cal twirl', 'california twirl', 'twirl'],
  'promenade': ['prom', 'promenade', 'stroll'],
};

class Corpus {
  Corpus(int seed) : random = Random(seed);
  final Random random;

  T pick<T>(List<T> from) => from[random.nextInt(from.length)];

  late final List<String> _invented = () {
    const start = ['z', 'kr', 'v', 'bl', 'qu', 'dr', 'sn', 'w', 'gl', 'thr'];
    const middle = ['a', 'o', 'i', 'u', 'oo', 'ee'];
    const end = [
      'mp',
      'nk',
      'zzle',
      'rf',
      'bble',
      'x',
      'dge',
      'lk',
      'ng',
      'st',
    ];
    return [
      for (final a in start)
        for (final b in middle)
          for (final c in end) '$a$b$c',
    ]..shuffle(random);
  }();

  String invented() => pick(_invented);

  /// Few wordings, all for the commonest moves: the lessons differ in their
  /// values.
  List<Template> alike(int count) => [
    for (var i = 0; i < count; i++)
      () {
        final move = _moves.keys.elementAt(i % _moves.length);
        final names = _names[move]!;
        return _template([move], names[(i ~/ _moves.length) % names.length]);
      }(),
  ];

  /// Wordings that each have an invented word or two, some of two figures.
  List<Template> varied(int count) => [
    for (var i = 0; i < count; i++)
      () {
        final move = pick([..._moves.keys]);
        final words = switch (random.nextInt(4)) {
          0 => invented(),
          1 => '${invented()} ${invented()}',
          2 => '${invented()} ${pick(_names[move]!)}',
          _ => 'the ${invented()} and ${invented()}',
        };
        final first = _template([move], words);
        if (random.nextInt(8) > 0) return first;
        final then = pick([..._moves.keys]);
        final second = _template([then], '${invented()} ', figure: 1);
        return (
          text:
              '${first.text}${pick([',', ' and', ';', ' then'])} ${second.text}',
          moves: [move, then],
        );
      }(),
  ];

  Template _template(List<String> moves, String name, {int figure = 0}) {
    final places = [
      for (final param in _moves[moves.single]!.keys) '{$figure.$param}',
    ]..shuffle(random);
    places.insert(random.nextInt(places.length + 1), name);
    return (text: places.join(' '), moves: moves);
  }

  /// [template] with values of its own.
  ({String text, List<Figure> figures}) write(Template template) {
    var text = template.text;
    final figures = <Figure>[];
    for (final (i, move) in template.moves.indexed) {
      final params = taxonomy.entryParams(move);
      var picked = move;
      for (final MapEntry(key: param, value: kind) in _moves[move]!.entries) {
        final spec = taxonomy.resolve(move)!.params[param]!;
        final (value, words) = pick(
          _values[kind]!.where((v) => spec.validate(v.$1)).toList(),
        );
        picked = applyParamChange(
          taxonomy,
          move: picked,
          params: params,
          key: param,
          value: value,
          beatsTouched: false,
          aggressiveBeats: false,
        );
        text = text.replaceAll('{$i.$param}', pick(words));
      }
      figures.add(Figure(move: picked, params: params));
    }
    return (text: text.replaceAll(RegExp(' +'), ' ').trim(), figures: figures);
  }

  /// [count] lessons for different lines written with [templates].
  ///
  /// With [awkward], some have a count, a remark, a note, another meaning than
  /// their wording has elsewhere, or are for their line only, and some are for
  /// the line of an earlier one.
  List<Item> lessons(
    List<Template> templates,
    int count, {
    bool awkward = false,
  }) {
    final items = <String, Item>{};
    final all = <Item>[];
    for (var tries = 0; all.length < count && tries < count * 60; tries++) {
      var (:text, :figures) = write(pick(templates));
      var exactOnly = false;
      if (awkward) {
        final beats = figures
            .map(
              (f) => switch (f.params['beats']) {
                final int beats => beats,
                _ => 8,
              },
            )
            .fold(0, (a, b) => a + b);
        switch (random.nextInt(14)) {
          case 0:
            text = '$text ($beats)';
          case 1:
            text = '$text (${pick([4, 8, 12, 16])})';
          case 2:
            text = '$beats beats $text';
          case 3:
            final remark = pick(['smile', 'with a bounce', 'no balance']);
            text = '$text ($remark)';
            figures = [
              ...figures.take(figures.length - 1),
              figures.last.copyWith(note: remark),
            ];
          case 4:
            // A correction of a figure that others have the wording of.
            figures = write(pick(templates)).figures;
          case 5:
            exactOnly = true;
          case 6:
            figures = [
              ...figures.take(figures.length - 1),
              figures.last.copyWith(note: invented()),
            ];
          case 7 when all.isNotEmpty:
            // For the line of an earlier one, which it replaces.
            text = pick(all).text;
          case 8:
            figures = [
              figures.first.copyWith(
                params: {
                  ...figures.first.params,
                  'beats': pick([4, 6, 8, 16]),
                },
              ),
              ...figures.skip(1),
            ];
        }
      }
      text = canonicalizeText(text, dialect);
      if (!awkward && items.containsKey(text)) continue;
      final item = (
        id: 'l${all.length}',
        text: text,
        figures: figures,
        exactOnly: exactOnly,
      );
      items[text] = item;
      all.add(item);
    }
    return all;
  }

  /// A line written with [templates], altered in one of the ways that a caller's
  /// lines differ.
  String line(List<Template> templates, {bool altered = true}) {
    final text = write(pick(templates)).text;
    if (!altered) return text;
    return switch (random.nextInt(16)) {
      0 => '$text (${pick([4, 8, 16])})',
      1 => '${pick([8, 12, 16])} beats $text',
      2 => '$text (${invented()} ${invented()})',
      3 => '$text (no balance)',
      4 => '$text ${invented()}',
      5 => '${invented()} $text',
      6 => '$text; ${write(pick(templates)).text}',
      7 =>
        '$text (${pick([4, 8, 16])}) ${write(pick(templates)).text} '
            '(${pick([4, 8, 16])})',
      8 => text.split(' ').reversed.join(' '),
      9 => (text.split(' ')..removeAt(0)).join(' '),
      10 => text.toUpperCase(),
      11 => '4 $text',
      12 => '$text (8) (${invented()})',
      _ => text,
    };
  }
}
