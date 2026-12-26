import 'package:meta/meta.dart';

import '../dialect/renderer.dart';
import '../model/enums.dart';
import '../model/figure.dart';
import '../model/step_marks.dart';
import '../validation/validation.dart';
import 'param_change_rules.dart';
import 'glossary_names.dart';
import 'param_types.dart';
import 'taxonomy.dart';
import 'user_figure_definition.dart';
import 'user_figure_use.dart';

/// The shipped move or alias named [name] (#1023, maintainer decision 5): the
/// figure a later version of the app brought that now has the name of one of
/// the user's own. Names compare as glossary names do
/// ([normalizeGlossaryName]), against a move's or alias's display name or id,
/// as [glossaryNameCollisions] reports [GlossaryNameSource.shippedFigure].
/// Moves are tried before aliases, each in id order, so the answer never
/// depends on the taxonomy's map order. Null when none has it; a search
/// keyword is not a name.
String? shippedFigureNamed(String name, Taxonomy taxonomy) {
  final wanted = normalizeGlossaryName(name);
  if (wanted.isEmpty) return null;
  bool same(String other) => normalizeGlossaryName(other) == wanted;
  final moves = taxonomy.moves.values.toList()
    ..sort((a, b) => a.id.compareTo(b.id));
  for (final move in moves) {
    if (move.id == customMoveId) continue;
    if (same(move.displayName) || same(move.id)) return move.id;
  }
  final aliases = taxonomy.aliases.values.toList()
    ..sort((a, b) => a.id.compareTo(b.id));
  for (final alias in aliases) {
    if (same(alias.displayName) || same(alias.id)) return alias.id;
  }
  return null;
}

/// How the uses of one of the user's figures become uses of the shipped
/// figure [target] (#1023, maintainer decision 5: "switch"): which of the
/// target's parameters each of the user's takes ([params], by key), and which
/// of the target's values each of a choice's values becomes ([choices], by
/// parameter key, then choice id).
///
/// Built by the mapping editor for one switch and never stored.
@immutable
final class UserFigureSwitch {
  UserFigureSwitch({
    required this.target,
    Map<String, String> params = const {},
    Map<String, Map<String, String>> choices = const {},
  }) : params = Map.unmodifiable(params),
       choices = Map.unmodifiable({
         for (final MapEntry(:key, :value) in choices.entries)
           key: Map<String, String>.unmodifiable(value),
       });

  /// The shipped move or alias id the uses become.
  final String target;

  /// The target's parameter each of the user's parameters maps to.
  final Map<String, String> params;

  /// For each of the user's choice parameters, the target's value each of its
  /// choice ids maps to.
  final Map<String, Map<String, String>> choices;
}

/// The words [spec] takes as values, or null when it takes something else:
/// a number, a flag or free text. A spec's own list where it has one, else
/// its kind's shared vocabulary, as [ParamSpec.validate] reads them.
List<String>? _wordValues(ParamSpec spec) => switch (spec.kind) {
  ParamKind.dancerSet ||
  ParamKind.dancerPair => spec.choices ?? ParamVocab.dancerSets,
  ParamKind.handedness ||
  ParamKind.shoulder => spec.choices ?? ParamVocab.sides,
  ParamKind.spinDirection => spec.choices ?? ParamVocab.spins,
  ParamKind.fraction => spec.choices ?? ParamVocab.fractions,
  ParamKind.direction => spec.choices ?? ParamVocab.directions,
  ParamKind.choice => spec.choices ?? const [],
  ParamKind.rotation ||
  ParamKind.places ||
  ParamKind.number ||
  ParamKind.beats ||
  ParamKind.text ||
  ParamKind.flag ||
  ParamKind.dancerList => null,
};

/// Whether every value a parameter of kind [from] can hold is a value of
/// kind [to] too, so that a use maps across unchanged: places (1 to 10) onto
/// a plain number (0 to 99), for a figure of your own whose count was places
/// switching to `starburst.travel` (taxonomy v39). The value is kept as it
/// is; only its wording changes, from "2 places" to "2". Not the other way
/// round: 0 and 11 to 99 are no places.
bool _widens(ParamKind from, ParamKind to) =>
    from == ParamKind.places && to == ParamKind.number;

/// The parameters of [target] that [param] can map to in a switch
/// ([UserFigureSwitch]), in the move's order:
/// - a choice, to any that takes words ([userFigureSwitchValues] not
///   empty), value by value;
/// - any other kind, to one of the same kind that takes every value [param]
///   can hold, so that no use is lost to a narrower list (a dancer set onto a
///   "who" that only takes role1s or role2s is not offered, nor places onto
///   `zig_zag.places`, which stops at 5). A dancer set is
///   measured against contra's groups whatever form the figure is for, since
///   a shipped figure it switches to is always contra's: a use that holds a
///   group only an English figure has (`ends`) cannot move across, and is
///   frozen as its wording instead ([switchUserFigureUsesIn]);
/// - places, also to a plain number, which takes every count places can hold
///   ([_widens]).
///
/// Never the target's beats, whose count each use carries apart, nor a
/// parameter an alias pins (a "meltdown swing" is always a meltdown): a
/// value mapped there would contradict the alias. Empty when [target] is not
/// a move or alias here.
List<String> userFigureSwitchTargets(
  UserFigureParam param,
  String target,
  Taxonomy taxonomy,
) {
  final def = taxonomy.resolve(target);
  if (def == null) return const [];
  final pinned = taxonomy.aliases[target]?.pinnedParams.keys ?? const [];
  // The target is always one of contra's figures, so what the parameter can
  // hold is what it holds in contra, not in the figure's own form (#2294).
  final mine = _wordValues(param.specIn(DanceForm.contra.name));
  bool takes(ParamSpec spec) {
    if (param.kind == ParamKind.choice) {
      return (_wordValues(spec) ?? const []).any(
        (value) => value != ParamVocab.unspecified,
      );
    }
    if (spec.kind != param.kind) return _widens(param.kind, spec.kind);
    // A places param with a lower maximum (`zig_zag.places`, 1 to 5, taxonomy
    // v41) cannot hold every count the user's 1 to 10 can.
    if (spec.kind == ParamKind.places) {
      return spec.placesMax >= param.specIn(DanceForm.contra.name).placesMax;
    }
    if (mine == null) return true;
    final theirs = _wordValues(spec) ?? const [];
    return mine.every(theirs.contains);
  }

  return [
    for (final MapEntry(:key, value: spec) in def.params.entries)
      if (spec.kind != ParamKind.beats && !pinned.contains(key) && takes(spec))
        key,
  ];
}

/// The values a choice of the user's can map to in [target]'s parameter
/// [targetKey]: the words it takes ([ParamSpec.validate]), but "not stated",
/// which is never a value to pick. Empty when it takes none.
List<String> userFigureSwitchValues(
  String target,
  String targetKey,
  Taxonomy taxonomy,
) => [
  for (final value
      in switch (taxonomy.resolve(target)?.params[targetKey]) {
            final spec? => _wordValues(spec),
            null => null,
          } ??
          const <String>[])
    if (value != ParamVocab.unspecified) value,
];

/// What is missing or wrong in [mapping] for switching the uses of
/// [definition] to its target, one line per problem, for the caller to test
/// for emptiness: complete only when the target is a shipped move or alias,
/// and every one of the figure's parameters maps to a different parameter of
/// it that can take it ([userFigureSwitchTargets]), and every value of each
/// choice maps to a value that parameter has ([userFigureSwitchValues]).
/// Maintainer decision 5: a switch maps *every* parameter and *every* choice
/// value before it can be saved.
List<String> userFigureSwitchProblems(
  UserFigureDefinition definition,
  UserFigureSwitch mapping,
  Taxonomy taxonomy,
) {
  if (taxonomy.resolve(mapping.target) == null ||
      mapping.target == customMoveId) {
    return ['no shipped figure "${mapping.target}"'];
  }
  final problems = <String>[];
  final taken = <String>{};
  for (final param in definition.params) {
    final to = mapping.params[param.key];
    if (to == null) {
      problems.add('"${param.key}" is not mapped');
      continue;
    }
    if (!userFigureSwitchTargets(
      param,
      mapping.target,
      taxonomy,
    ).contains(to)) {
      problems.add('"${param.key}" cannot map to "$to"');
      continue;
    }
    if (!taken.add(to)) {
      problems.add('"$to" is mapped twice');
      continue;
    }
    if (param.kind != ParamKind.choice) continue;
    final values = userFigureSwitchValues(mapping.target, to, taxonomy);
    final byChoice = mapping.choices[param.key] ?? const {};
    for (final choice in param.choices) {
      final value = byChoice[choice.id];
      if (value == null) {
        problems.add('"${param.key}" choice "${choice.id}" is not mapped');
      } else if (!values.contains(value)) {
        problems.add(
          '"${param.key}" choice "${choice.id}" cannot map to "$value"',
        );
      }
    }
  }
  return problems;
}

/// [figures] with each use of the user's figure [id] (#1023), inside
/// containers too, switched to the shipped figure [mapping] names
/// (maintainer decision 5), [mapping] being complete for [definition]
/// ([userFigureSwitchProblems]). The same list when nothing uses it.
///
/// An attached use becomes a figure of the target: each argument (or the
/// parameter's default, where the use states none: an argument stated as
/// null stays unstated, as the renderer reads it) under the target parameter
/// it maps to, a choice's as the value its choice maps to. A parameter with
/// no value is left to the target's own default. Its beats are always
/// stated, the use's own or the figure's default, as the editor states a
/// built-in figure's: a dance's sections are counted from a figure's stated
/// beats, so its timing never changes. Its note, progression and walkthrough
/// are kept.
///
/// A use that can't become one is frozen as plain text, as deleting the
/// figure freezes it ([freezeUserFigureUsesIn]), with the line it renders to
/// through [renderer] now, or its stored line: a detached use, which is plain
/// text already (plan C2); a use whose argument is no longer one of the
/// figure's values; and a result the taxonomy would refuse, which a complete
/// mapping never makes.
List<Figure> switchUserFigureUsesIn(
  List<Figure> figures,
  String id,
  UserFigureDefinition definition,
  UserFigureSwitch mapping,
  Taxonomy taxonomy,
  FigureRenderer renderer,
) => mapFigureLeaves(figures, (figure) {
  final use = userFigureUseOf(figure);
  if (use == null || use.id != id) return figure;
  Figure freeze() => detachUserFigureUse(
    figure,
    text: use.attached ? renderer.renderUserFigureCanonical(figure) : null,
  );
  if (!use.attached) return freeze();
  if (taxonomy.resolve(mapping.target) == null) return freeze();
  final params = <String, Object?>{};
  for (final param in definition.params) {
    final to = mapping.params[param.key];
    if (to == null) return freeze();
    final value = use.args.containsKey(param.key)
        ? use.args[param.key]
        : param.defaultValue;
    if (value == null) continue;
    if (!param.specIn(definition.form).validate(value)) return freeze();
    final Object? mapped;
    if (param.kind == ParamKind.choice) {
      mapped = (mapping.choices[param.key] ?? const {})[value];
    } else {
      mapped = value;
    }
    if (mapped == null) return freeze();
    params[to] = mapped;
  }
  params['beats'] = switch (figure.params['beats']) {
    final int stated => stated,
    _ => definition.defaultBeats,
  };
  final switched = figure
      .copyWith(
        move: mapping.target,
        params: params,
        customOrigin: CustomOrigin.userEntered,
        wordingOverride: null,
      )
      .withMarksOf(figure);
  final refused = taxonomy
      .validateFigure(switched)
      .any((issue) => issue.severity == ValidationSeverity.error);
  if (refused) return freeze();
  // A switch to forward and back in long lines is a long lines, stored
  // without the formation it pins (taxonomy v39): shorthands and default
  // lists are not routed on write the way dances are, and a build before
  // v39 reads neither `forward_and_back` nor `formation`.
  // Likewise a switch to pass through with the pass type `by` is a pass by
  // (v40), keeping what the params it leaves out meant
  // ([keepOmittedMeaning]); and one that stays a pass through stores no
  // `passType: through`, which a v39 build rejects.
  final stored = taxonomy.resolvedMoveId(switched);
  if (!(taxonomy.aliases[stored]?.listedAsMove ?? false)) {
    final kept = taxonomy.withoutListedAliasPins(
      switched.move,
      switched.params,
    );
    return identical(kept, switched.params)
        ? switched
        : switched.copyWith(params: kept);
  }
  final routed = Map<String, Object?>.of(switched.params);
  if (stored != switched.move) {
    keepOmittedMeaning(taxonomy, switched.move, stored, routed);
  }
  return switched.copyWith(
    move: stored,
    params: taxonomy.withoutListedAliasPins(stored, routed),
  );
});
