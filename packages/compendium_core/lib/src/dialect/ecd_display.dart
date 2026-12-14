import '../taxonomy/ecd_taxonomy.dart';
import '../taxonomy/mirror_figures.dart'
    show ecdAwayFromPartner, ecdTowardPartner, mirrorSide;
import '../taxonomy/param_types.dart';

/// How an English Country Dance movement's template becomes a line (ADR-006
/// §6.3, §6.4). `FigureRenderer` computes each `{param}` slot as it does for
/// contra, then hands ECD moves (IDs with the `ecd_` prefix) to this file to
/// word the ECD-only values and expand the template's optional groups.
/// Contra templates hold no optional group and never reach it.
///
/// The notation, from §6.3:
///
/// - `{param}` is the parameter's words;
/// - `[ ... ]` is dropped when any value inside it renders as nothing (not
///   stated, or absent), and kept, brackets removed, otherwise;
/// - `{?flag}` adds no words, and keeps its group only while `flag` is set.
///
/// The ADR's `{a | b}` choices are worded by [ecdSlotWords] instead: a
/// destination's "to"/"back to", right and left through's "with" or
/// "without" hands, and a cast's "back", "back left", "up" or "down".
const String ecdMovePrefix = 'ecd_';

final RegExp _group = RegExp(r'\[([^\[\]]*)\]');
final RegExp _slot = RegExp(r'\{(\??)(\w+)\}');

/// The English figures whose name takes an "a": "with a mad robin" as a
/// modifier's child, and "a mad robin" typed back as a line. The modifier
/// wording (`FigureRenderer`) puts the article before exactly these, and the
/// ECD line reader (`parseEcdFigureLine`) skips an article before exactly
/// these, so one list serves both and a figure added to it is read as it is
/// worded. Each is a movement's ID without [ecdMovePrefix], which is also the
/// reader's rule name for it, so every alias of the movement is covered.
/// Rights and lefts is not here: it reads "with rights and lefts".
const Set<String> ecdArticledFigures = {
  'mad_robin',
  'petronella',
  'circular_hey',
  'figure_eight',
  'dolphin_hey',
  'hey_for_three',
  'hey_for_four',
  'hey_for_five',
  'hey_for_six',
  'mirror_hey',
  'grand_chain',
  'right_left_through',
  'back_to_back',
  'california_twirl',
  'courtesy_turn',
  'chevron',
};

/// Whether [moveId] names an ECD movement, whose template this file expands.
bool isEcdMove(String moveId) => moveId.startsWith(ecdMovePrefix);

/// [template] expanded with [slots] (each parameter's words) and [params]
/// (for `{?flag}`), with spaces collapsed and no space left before a comma
/// or colon, or a comma or colon left at either end.
String expandEcdTemplate(
  String template,
  Map<String, String> slots,
  Map<String, Object?> params,
) {
  bool filled(Match m) =>
      m[1] == '?' ? params[m[2]] == true : (slots[m[2]] ?? '').isNotEmpty;
  String fill(String text) =>
      text.replaceAllMapped(_slot, (m) => m[1] == '?' ? '' : slots[m[2]] ?? '');
  final grouped = template.replaceAllMapped(_group, (group) {
    final inner = group[1]!;
    return _slot.allMatches(inner).every(filled) ? fill(inner) : '';
  });
  return fill(grouped)
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAllMapped(RegExp(r' ([,:])'), (m) => m[1]!)
      .replaceAll(RegExp(r'([,:])(?=[,:])'), '')
      .replaceAll(RegExp(r'^[\s,:]+|[\s,:]+$'), '');
}

/// The words of a stated `destination` (§6.4): "back to place" for `place`,
/// "ending improper"/"ending proper" for the two ending states, "into" before
/// a set shape, and "to" before every other place. Nothing for an unstated
/// one.
///
/// [params] are the figure's, for a `custom` destination's words
/// ([ecdDestinationTextParam], ECD v2, #2860). A line of four's facing is the
/// movement's `endFacing`, which its own slot shows ("and face up, into a line
/// of four"), in the default line and in every wording alike.
/// [placeOfWords] are the words of a `placeOf` destination's selector
/// as the dialect names it ("first corners"). A `placeOf` or `custom` that
/// does not yet say whose place or which words reads as nothing, as an
/// unstated destination does.
String ecdDestinationPhrase(
  Object? value, {
  Map<String, Object?> params = const {},
  String placeOfWords = '',
}) => switch (value) {
  'place' => 'back to place',
  'allImproper' => 'ending improper',
  'allProper' => 'ending proper',
  'partnersPlace' => "to partner's place",
  'neighborsPlace' => "to neighbor's place",
  'diagonalsPlace' => "to diagonal's place",
  // A cast's ends of the set (§9.4), worded as contra's cast words them.
  'top' => 'to the top',
  'bottom' => 'to the bottom',
  'placeOf' =>
    placeOfWords.isEmpty ? '' : 'to ${_possessive(placeOfWords)} place',
  'custom' => switch (params[ecdDestinationTextParam]) {
    final String text when text.trim().isNotEmpty => 'to ${text.trim()}',
    _ => '',
  },
  'lineOfFour' => 'into a line of four',
  'square' => 'into a square',
  'diamond' => 'into a diamond',
  'becket' => 'into Becket formation',
  final String place when place != ParamVocab.unspecified =>
    'to ${_words(place)}',
  _ => '',
};

/// [words] as a possessive: "first corners'" for words ending in s, "prev
/// neighbor's" otherwise.
String _possessive(String words) =>
    words.endsWith('s') ? "$words'" : "$words's";

/// The ECD-only words of slot [name] of ECD move [moveId] with [params], or
/// null to keep the words `FigureRenderer` gave it. [forCanonical] is the
/// search and dedupe text, which keeps a stated value that the display
/// leaves unsaid (a set to the right).
///
/// [placeOfWords] are the words of a `placeOf` destination's selector, which
/// the caller names through the dialect ([ecdDestinationPhrase]).
/// [endFacingWords] are, likewise, the words of the selector a
/// [ecdEndFacingDancer] facing faces ("first corners"), ECD v2, #2861.
String? ecdSlotWords(
  String moveId,
  String name,
  Map<String, Object?> params, {
  required bool forCanonical,
  String placeOfWords = '',
  String endFacingWords = '',
}) {
  final value = params[name];
  final move = moveId.substring(ecdMovePrefix.length);
  switch (name) {
    // A cast already says "back" unless it goes up or down, so its return
    // to place reads "cast back to place", not "cast back back to place".
    case 'destination' when move == 'cast' && value == 'place':
      return 'to place';
    case 'destination':
      return ecdDestinationPhrase(
        value,
        params: params,
        placeOfWords: placeOfWords,
      );
    // A dancer faced reads as the dialect names them ("and face first
    // corners"), and a `custom` facing as its own words; either reads as
    // nothing until it says whom or what (ECD v2, #2861).
    case 'endFacing' when value == ecdEndFacingDancer:
      return endFacingWords;
    case 'endFacing' when value == ecdEndFacingCustom:
      return switch (params[ecdEndFacingTextParam]) {
        final String text when text.trim().isNotEmpty => text.trim(),
        _ => '',
      };
    case 'withHands':
      return switch (value) {
        'yes' => 'with hands',
        'no' => 'without hands',
        _ => '',
      };
    // A count of changes, bare: the template says "changes of".
    case 'changes':
      return value is int ? '$value' : '';
    case 'move' when move == 'circle':
      // With a stated step, the step word replaces "circle" (§7.3).
      return switch (params['step']) {
        'slipping' => 'slip',
        'skipping' => 'skip',
        _ => null,
      };
    case 'hand' when move == 'change_places':
      return switch (value) {
        'right' => 'by the right',
        'left' => 'by the left',
        'none' => 'without hands',
        _ => '',
      };
    // The poussette's `who` push unless the figure says they draw (§9.3):
    // "role2s push". A stated style with no `who` stands after a comma.
    case 'style' when move == 'poussette':
      final whoStated = _statesWho(params['who']);
      final word = switch (value) {
        'draw' => 'draw',
        'push' => 'push',
        _ => whoStated || params['switchPush'] == true ? 'push' : '',
      };
      return word.isEmpty || whoStated ? word : ', $word';
    // "Cloverleaf turn single" (§9.3): the variant leads.
    case 'shoulder' when move == 'turn_single' && value == 'cloverleaf':
      return '';
    case 'move'
        when move == 'turn_single' && params['shoulder'] == 'cloverleaf':
      return 'cloverleaf turn single';
    // A turn single toward or away from the partner (ECD v2, #2829): a
    // mirror turn, worded relative to the partner rather than by a side.
    // Partners turning as the subject turn "away from each other", not
    // "partner turn single away from partner".
    case 'shoulder'
        when move == 'turn_single' &&
            (value == ecdTowardPartner || value == ecdAwayFromPartner):
      final whom = _onlyPartners(params['who']) ? 'each other' : 'partner';
      return value == ecdTowardPartner ? 'toward $whom' : 'away from $whom';
    // A cast is always worded by its direction (§7.5): "cast back" when the
    // figure states none, "cast back left" or "cast back right" for the
    // shoulder turned over, "cast up" or "cast down".
    case 'direction' when move == 'cast':
      return switch (value) {
        'left' || 'right' => 'back $value',
        'up' || 'down' => '$value',
        _ => 'back',
      };
    // A set's side is shown only when it is not right (§7.1), unless the set
    // goes to the right only (#2850): "set right" is then all that says so.
    case 'direction' when move == 'set' && !forCanonical:
      return value == 'right' && params[ecdSetBothSidesParam] != false
          ? ''
          : null;
    // A set to both sides names the second side after the first ("set left
    // and right"); a set to the right and back reads plain "set", as a set
    // states its usual right-and-left by saying nothing (#2850). A set to
    // one side that names no side says only that.
    case ecdSetBothSidesParam when move == 'set' && !forCanonical:
      return switch ((value, params['direction'])) {
        (false, 'right' || 'left') => '',
        (false, _) => 'to one side',
        (_, 'left') => 'and right',
        _ => '',
      };
  }
  if (!forCanonical && value == 'counterclockwise') return 'counter-clockwise';
  return null;
}

/// The words of an English set's [ecdSetBothSidesParam] when a dialect's
/// wording forces it (`{!bothSides}`), which the plain line can leave unsaid:
/// the second side after the first ("and left" after a set to the right),
/// "to both sides" with no side, "to one side" for a set to one side that
/// names none, and nothing for a set to a named side only, whose side already
/// says it (#2850).
String ecdSetBothSidesForcedWords(Map<String, Object?> params) =>
    switch ((params[ecdSetBothSidesParam] != false, params['direction'])) {
      (true, 'left') => 'and right',
      (true, 'right') => 'and left',
      (true, _) => 'to both sides',
      (false, 'left' || 'right') => '',
      (false, _) => 'to one side',
    };

/// [template], the template of ECD move [moveId], as [params] need it
/// worded: a run of changes that states no count reads "a circular hey",
/// "a slow circular hey", "rights and lefts", not "changes of", and a
/// forward and back that states no direction names the movement rather than
/// leaving a bare "a double",
/// a forward and back on a right or left diagonal says "forward on the
/// right diagonal" (#2968),
/// a double figure eight that names only who crosses or who casts says that
/// alone, and a hey that states whom its starters pass but not who they are reads
/// "hey for four, pass neighbor".
String ecdTemplateFor(
  String moveId,
  String template,
  Map<String, Object?> params,
) {
  final move = moveId.substring(ecdMovePrefix.length);
  if (params['changes'] is! int &&
      const {
        'circular_hey',
        'rights_and_lefts',
        'grand_chain',
      }.contains(move)) {
    // A slow one with no count reads "a slow circular hey", not "slow a
    // circular hey" (#2945 follow-up).
    return template
        .replaceFirst('[{changes}] ', '')
        .replaceFirst(_slowChangesOfA, 'a [{?slow}slow] ')
        .replaceFirst('changes of ', '');
  }
  // A hey's passer and passed are each shown alone; with no `who`, the
  // comma or colon that led it leads "pass {whom}" instead.
  if (!_statesWho(params['who'])) {
    template = template.replaceFirstMapped(
      RegExp(r'\[([,:]) \{who\}\] \[pass \{whom\}\]'),
      (m) => '[${m[1]} pass {whom}]',
    );
  }
  // A mirror arm turn (ECD v2, #2829): the template words the move as
  // "arm", with no {move} for the renderer to put "mirror" before, so it
  // says it here ("partners mirror arm"), and the hand slot stays empty.
  if (move == 'arm_turn' && params['hand'] == mirrorSide) {
    template = template.replaceFirst('{who} arm ', '{who} $mirrorSide arm ');
  }
  // A forward and back on a diagonal (#2968) names the diagonal after
  // "forward": the template's own `{where} a {distance}` would read "right
  // diagonal a double". The reader reads this wording back (the forward and
  // back verbs in `ecd_figure_parser.dart`).
  if (move == 'forward_and_back' &&
      (params['where'] == 'rightDiagonal' ||
          params['where'] == 'leftDiagonal')) {
    return '{who} [{formation}] forward on the {where} a {distance} '
        '[{?goBack}and back]';
  }
  if (move == 'forward_and_back' && !_stated(params['where'])) {
    return '{who} [{formation}] forward and back, a {distance}';
  }
  // A double figure eight that names only who crosses, or only who casts,
  // says that alone (#2863); the template's group needs both.
  if (move == 'figure_eight') {
    final crosses = _stated(params[ecdFigureEightCrossesParam]);
    final casts = _stated(params[ecdFigureEightCastsParam]);
    if (crosses != casts) {
      template = template.replaceFirst(
        ecdFigureEightStartGroup,
        crosses
            ? '[{?double}, {crosses} cross to start]'
            : '[{?double}, {casts} cast to start]',
      );
    }
  }
  return template;
}

const String _slowChangesOfA = '[{?slow}slow] changes of a ';

bool _stated(Object? value) => value != null && value != ParamVocab.unspecified;

/// Whether [who] names partners and no one else.
bool _onlyPartners(Object? who) =>
    who is List && who.length == 1 && who.single == 'partners';

bool _statesWho(Object? who) =>
    who is List && who.any((t) => t != ParamVocab.unspecified);

/// The words of a star that returns to place by [hand] as the last step of
/// a sequence: "back by the left", so the line reads "right hands across
/// and back by the left" (§7.3). Null for a star that states no hand.
String? ecdStarReturn(Object? hand) =>
    hand == 'right' || hand == 'left' ? 'back by the $hand' : null;

String _words(String token) => token
    .replaceAllMapped(RegExp('(?<=[a-z])(?=[A-Z])'), (_) => ' ')
    .toLowerCase();

final RegExp _flagGroup = RegExp(r'\[([^\[\]]*)\{\?(\w+)\}([^\[\]]*)\]');

/// [template], an ECD display template, as a wording a caller can edit and
/// save: each group kept by a switch, `[{?flag}words]`, becomes the wording
/// condition `[if flag then words]` that says the same. A wording drops a
/// `[ ... ]` group whose slots are empty, so a group of one slot, as every
/// other ECD group is, stays as it is.
String ecdTemplateAsWording(String template) => template
    .replaceAllMapped(
      _flagGroup,
      (m) => '[if ${m[2]} then ${('${m[1]}${m[3]}').trim()}]',
    )
    // The wording form of [ecdTemplateFor]'s choices: a run of changes
    // with no count (a slow circular hey's "slow" after the "a"), a hey
    // with no `who`, a double figure eight that names only who crosses or
    // who casts, and a forward and back with no direction or on a right or
    // left diagonal.
    .replaceFirst(' changes of ', ' [if changes then changes of] ')
    .replaceFirst(
      ' [if slow then slow] [if changes then changes of] a ',
      ' [if changes then [if slow then slow] changes of a '
          'else a [if slow then slow]] ',
    )
    .replaceFirstMapped(
      RegExp(r'\[([,:]) \{who\}\] \[pass \{whom\}\]'),
      (m) =>
          '[${m[1]} {who}] [if who then [pass {whom}] '
          'else [${m[1]} pass {whom}]]',
    )
    .replaceFirst(
      '[if double then , {crosses} cross and {casts} cast to start]',
      '[if double and crosses and casts then , {crosses} cross and {casts} '
          'cast to start else [if double and crosses then , {crosses} cross '
          'to start] [if double and casts then , {casts} cast to start]]',
    )
    .replaceFirst(
      '{where} a {distance} [if goBack then and back]',
      '[if where is in (right diagonal, left diagonal) then forward on the '
          '{where} else [if where then {where} else forward and back,]] '
          'a {distance} [if where and goBack then and back]',
    );

/// [line], an ECD movement's line read through a dialect's wording, with no
/// space left before a comma or colon, as [expandEcdTemplate] leaves the
/// default line: "swing, back to place" where an empty group stood between.
String ecdWordingLine(String line) =>
    line.replaceAllMapped(RegExp(r' +([,:])'), (m) => m[1]!);
