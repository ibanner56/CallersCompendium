// Shipped glossary text for the square taxonomy's calls (ADR-007 §9, phase
// 4): every call and alias of square taxonomy v2.
//
// Written in our own words. No definition text, styling text or diagram is
// copied from any source (ADR-007 §4.2). The facts were checked against these
// CALLERLAB documents, none of which is quoted:
// - Mainstream Dance Program Definitions, revised March 29, 2026 ("MS").
// - Timing, CALLERLAB (New) Mainstream Program, revised July 5, 2026,
//   effective September 1, 2026 ("MS Timing").
// - Plus Definitions, revised August 25, 2026, and Timing, the CALLERLAB (New)
//   Plus Program, revised July 5, 2026, for See Saw alone.
// Also read, and not relied on for any statement below: Plus
// Definitions, revised August 20, 2025; Advanced Definitions, August 27,
// 2026; Basic Challenge (C-1) Definitions, March 14, 2026; Extended Challenge
// (C-2) Definitions, August 15, 2026; Extended Challenge (C-3A) Definitions,
// September 1, 2024; Standard Mainstream Applications, revised May 2020;
// Standard Basic Applications, revised August 2022; Standard Plus
// Applications, revised February 22, 2021; Definition Guide for
// Basic/Mainstream, February 7, 2011; Timing the CALLERLAB Advanced 1 (A-1)
// Program, revised June 12, 2025; the Advanced Dancing booklet (undated); the
// (New) Plus Program Suggested Teaching Order, effective September 1, 2026;
// and the Plus Dance Program Supplement Teaching Guide, August 13, 2026.
// Taminations was not consulted (ADR-007 §4.3).
//
// The pilot's calls are traditional squares' (ADR-007 §5.2), and several
// differ from the modern western call of the same name. The text describes
// the call the taxonomy models, params and default beats included, and a
// "Note:" comment records each difference from CALLERLAB. A call CALLERLAB
// does not list (a hey, a shoulder round, a pass by) rests on ADR-007 §7.1
// and on the facts behind contra's entry for its namesake.
//
// Role words are written as the canonical tokens role1/role1s/role2/role2s,
// which the dialect renderer turns into the user's terms at display time.
// CALLERLAB names the two roles with gendered words; where a section title
// below would show one, the token stands in square brackets.
// figure_glossary_test.dart holds every entry, and this file's comments, to
// that rule.

import 'figure_glossary.dart' show FigureDefinition;

/// The shipped definitions for [squareTaxonomy]'s calls, keyed by move or
/// alias id. Every glossary call has an entry; figure_glossary_test.dart
/// fails the build when one is missing.
const Map<String, FigureDefinition> squareFigureDefinitions = {
  // MS "Swing"; MS Timing (variable, at least 4); ADR-007 §7.1 (8, and 16
  // with a balance).
  // Note: CALLERLAB's swing has no balance and no fixed length. The taxonomy's
  // `prefix` puts a balance before the swing as one call of 16 beats, as the
  // traditional sources print it.
  'sq_swing': FigureDefinition(
    definition:
        'Two dancers take a ballroom-style hold and turn clockwise together around a point between them.',
    description:
        'The dancers stand a little to the left of face to face and turn with a walking step or a buzz step. The call names who swings and whom: partners, corners, opposites, or the one they face. A plain swing usually takes 8 beats. A balance and swing is one call, the balance first, and fills 16. The pair ends side by side, the role1 on the left and the role2 on the right, usually facing the center of the set.',
  ),
  // MS "Promenade Family" (couples, single file, star and wrong way); MS
  // Timing (a quarter 4, half 8, three quarters 12, full 16; a star promenade
  // full 12).
  // Note: CALLERLAB's wrong way promenade is a call of its own; the taxonomy
  // stores it as `direction: clockwise` (ADR-007 §12.4). CALLERLAB has no
  // call for an outside promenade: named couples go round the outside unless
  // told otherwise. CALLERLAB counts a full star promenade 12, and four
  // dancers in single file on the inside 8; the taxonomy's count goes by
  // `fraction` alone, so every variant's full is 16. CALLERLAB's "home" is
  // the role1's home; the taxonomy has `home` and `role1Place` as two values.
  'sq_promenade': FigureDefinition(
    definition:
        'Dancers walk around the set, usually as couples side by side and counterclockwise, to a named place or for a named distance.',
    description:
        'A couple walks side by side with hands joined, the role1 usually nearer the center, and turns to face in when it arrives. The call can name where the promenade ends (home, the role1\'s place or the role2\'s place) or how far it goes: a quarter of the way round takes 4 beats, half 8, three quarters 12, and all the way 16. It travels counterclockwise unless the call says clockwise, which callers know as a wrong way promenade. In a single file promenade dancers walk one behind another; an outside promenade goes around the outside of the set; and in a star promenade the inside dancers keep a star in the center, each with an arm around the dancer beside them.',
  ),
  // MS "Arm Turn Family", a. Right/Left Arm Turn; MS Timing (half 4, three
  // quarters 4 to 6, full 6 to 8); ADR-007 §7.1 and Q8.
  // Note: CALLERLAB turns by a forearm hold. The traditional sources turn by
  // the hand, and the taxonomy has no param for the grip: an elbow or forearm
  // turn says so in the line's note (ADR-007 §7.4). The taxonomy's default is
  // 8 beats however far the turn goes.
  'sq_hand_turn': FigureDefinition(
    definition:
        'Two dancers take right or left hands and turn each other around, both walking forward.',
    description:
        'The call names who turns whom, the hand, and how far: halfway, once around, once and a half, or twice. Traditional squares usually turn by the hand; modern western dancers hold forearms, and some squares turn by the elbow, which the line\'s note can say. A turn usually fills 8 beats, though once around can take as few as 4. Allemande left and allemande right are the same call with the hand already chosen.',
  ),
  // MS "Circle Family" (eight dancers, four, and two as a "Single Circle");
  // MS Timing (eight: full 16, three quarters 12, half 8, a quarter 4; four:
  // full 8, three quarters 6, half 4, a quarter 2); ADR-007 §7.1.
  // Note: CALLERLAB counts a circle of four three quarters round as 6; the
  // taxonomy keeps the traditional 8. CALLERLAB reads a circle with no
  // direction as a circle left; the taxonomy stores an unstated direction as
  // unstated, and the editor starts a new line on left. CALLERLAB counts a
  // circle of two 7 once around and 5 for three quarters; the taxonomy's
  // default for both is 8. The taxonomy's counts go by `size`, so all eight
  // dancers get 16 only when the size is stated. Rings of three and six have
  // no CALLERLAB entry.
  'sq_circle': FigureDefinition(
    definition:
        'Dancers join hands in a ring and walk around together, to the left or to the right.',
    description:
        'Circling left travels clockwise and circling right counterclockwise. The call names who circles, how many dancers are in the ring (two, three, four, six or all eight), the direction, and how far around. A ring of eight takes 16 beats to go once around and 8 to go halfway. A ring of four takes 8 beats for once around or for three quarters, and 4 for halfway.',
  ),
  // MS "Forward and Back" (under Descriptive Terminology); MS Timing (lines
  // close together 4, all others 8); ADR-007 §7.1 and §12.4.
  // Note: CALLERLAB allows 4 beats for lines close together; the taxonomy's
  // only typical count for a forward and back is 8. A forward without the
  // back (`goBack` off, 4 beats) is the taxonomy's, not a CALLERLAB call.
  'sq_forward_and_back': FigureDefinition(
    definition:
        'Dancers walk forward toward the center of the set, or toward the dancers facing them, and back to place.',
    description:
        'It takes 8 beats, four going in and four coming out, each way three steps and a pause; dancers standing side by side usually hold hands. The call names who goes, such as everyone, the heads or the sides. When the call is set to go forward only, the dancers take 4 beats and the next call starts from the middle, as when a dance says to go forward again and swing.',
  ),
  // MS "Pass Thru"; MS Timing (facing dancers 2, heads or sides from a
  // static square 4); ADR-007 §7.1 (4).
  // Note: the default of 4 is the held squares'; CALLERLAB counts 2 for
  // dancers who start face to face.
  'sq_pass_through': FigureDefinition(
    definition:
        'Dancers facing each other walk forward, passing right shoulders, and end back to back in each other\'s places.',
    description:
        'No hands are taken and nobody turns, so the dancers finish facing away from the ones they passed. The call names who passes through, most often two facing couples such as the heads. It usually takes 4 beats across the set, or 2 when the dancers start close together.',
  ),
  // MS "[Role2s] Chain Family" (two, four, three quarters, and down the
  // line); MS Timing (two from facing couples 6, from a static square 8; four
  // 8, three quarters 10; down the line 8); ADR-007 §7.1.
  // Note: CALLERLAB counts two chaining from facing couples as 6; the
  // taxonomy's default is 8. CALLERLAB's chain is the role2s', courtesy
  // turned by the role1s;
  // the taxonomy's `who` takes any dancers, and the editor starts a new line
  // on the role2s. CALLERLAB has no single call for over and back (it is the
  // chain called twice); the taxonomy's `fraction: full` is one line of 16.
  // The power turn is Fuerst's, not CALLERLAB's. CALLERLAB's chain down the
  // line starts from a line whose centers hold right hands; the taxonomy's
  // `where: alongTheLine` records only where the chain goes.
  'sq_chain': FigureDefinition(
    definition:
        'Dancers of one role cross the set by the right hand and are each turned into place by the dancer waiting there.',
    description:
        'Most often the role2s chain. Two of them pull by right hands across the set; when four chain, all four make a right-hand star in the center instead. Each is met by the dancer waiting there, a role1 when the role2s chain, with a courtesy turn, the pair wheeling around side by side to face back in. The call can say where the chain goes, across or along the line, and how far: half is across to the opposite, three quarters is three places round the star, and full is over and back. A power turn is a courtesy turn with an extra half turn. A chain across takes 8 beats, three quarters 10, and over and back 16.',
  ),
  // MS "Star Right / Star Left"; MS Timing (four dancers: full 8, three
  // quarters 6, half 4, a quarter 2; eight dancers: full 16).
  // Note: CALLERLAB counts a star of eight once around as 16; the taxonomy's
  // count goes by `fraction` alone, so a full star is 8 whatever its size.
  'sq_star': FigureDefinition(
    definition:
        'Dancers put the same hand into the center and walk forward around it, usually four dancers.',
    description:
        'A right-hand star travels clockwise and a left-hand star counterclockwise. The call names who stars, how many dancers, the hand, and how far around: once around usually takes 8 beats, three quarters 6, and halfway 4. Hands meet in the center, palms together and held high; in some communities each dancer takes the wrist of the one in front.',
  ),
  // MS "Ocean Wave Family", b. Balance; MS Timing (4); ADR-007 §7.1.
  // Note: CALLERLAB's balance is danced only with hands joined in a wave or a
  // ring of alternating facing. The taxonomy's also covers a balance in place
  // with a named dancer and a balance in a ring facing in, as the traditional
  // sources use it.
  'sq_balance': FigureDefinition(
    definition:
        'Dancers step forward and back on the spot, toward another dancer or with hands joined in a wave or a ring.',
    description:
        'A balance takes 4 beats: a step forward and a touch, then a step back and a touch. The call names who balances, and can name whom they balance with or where: in place, in a wave (a line with hands joined, each dancer facing the opposite way from the next) or in the ring. A balance right before a swing is not this call; it is part of the swing.',
  ),
  // MS "Dosado"; MS Timing (across the set from a static square 8, otherwise
  // 6); ADR-007 §7.1 (8, and once and a half).
  // Note: CALLERLAB's dosado goes once around, and counts 6 unless it
  // crosses a static square; the taxonomy's default is 8. Once and a half is
  // the traditional sources'. CALLERLAB has a dosado that ends in a wave as a
  // call of its own (MS "Ocean Wave Family", d., 6 beats); the taxonomy
  // stores it as a dosido with its `travel`.
  'sq_do_si_do': FigureDefinition(
    definition:
        'Two dancers face each other, walk forward passing right shoulders, go back to back, and back up to place.',
    description:
        'Each dancer keeps facing the same way throughout, and no hands are taken. The call names who goes around whom and how far: once around usually takes 8 beats, and a dosido can also go once and a half, or a little more than once to end in a wave. The shoulder is the right unless the call says left; the left-shoulder version is the seesaw.',
  ),
  // MS "Separate Family" (a. Separate; b. around one or two to a line; c.
  // around one or two and into the middle); MS Timing (2 plus the time to
  // travel; with the pass through before it, around one 8, around two 10 to a
  // line or 12 into the middle); ADR-007 §7.1 (8).
  // Note: CALLERLAB's counts include the pass through before the separate;
  // the taxonomy's 8 is for the separate alone. CALLERLAB allows going around
  // more than two; the taxonomy offers one or two. Ending at home is a
  // CALLERLAB example, not one of its three named forms.
  'sq_separate': FigureDefinition(
    definition:
        'The two dancers of a couple turn their backs on each other and walk away around the outside of the set.',
    description:
        'Each goes their own way around the outside, usually after the couple has passed through the set to face out. The call names who separates, how many standing dancers each one goes around (one or two), and where they finish: squeezed into a line with the dancers they went around, back in the middle of the set, or at home. The standing dancers make room as the others pass. It usually takes 8 beats.',
  ),
  // MS "Right and Left Thru" (a right pull by and a courtesy turn; "Full
  // Turn" ends back to back); MS "Courtesy Turn"; MS Timing (facing couples
  // 6, heads or sides from a static square 8); ADR-007 §7.1 (8, and 12 with a
  // full courtesy turn).
  // Note: CALLERLAB counts 6 from facing couples; the taxonomy's default is
  // 8. CALLERLAB gives no count for the full turn; 12 is a held square's.
  // The taxonomy's `whom` is the couple the dancers dance it with, where
  // CALLERLAB names only who is active.
  'sq_right_left_through': FigureDefinition(
    definition:
        'Two facing couples cross to each other\'s places, then each couple wheels around side by side to face back in.',
    description:
        'Each dancer pulls by the one they face with the right hand; some communities pass by the right shoulder without hands. Then each couple makes a courtesy turn: staying side by side, the pair pivots about the point between them, the dancer on the left going backward, until they face the other couple again. The call names who dances it and can name the couple they dance it with, such as the sides. It usually takes 8 beats. With a full turn the courtesy turn goes all the way around, the couples end back to back, and it takes 12.',
  ),
  // MS "Lead Right / Lead Left"; MS Timing (4); ADR-007 §7.1.
  'sq_lead': FigureDefinition(
    definition:
        'A couple travels as a pair, curving a quarter turn to the right or the left, to stand facing the next couple.',
    description:
        'The couple stays side by side with hands joined and turns a quarter as it travels, ending in front of the couple that stood beside it. Most often the heads go to the right from a squared set, ready to circle with the sides. The call names who goes and which way. It takes 4 beats.',
  ),
  // MS "Face Left / Right / In / Out" (under Descriptive Terminology);
  // ADR-007 §7.1 (0 beats) and §12.6.
  // Note: CALLERLAB's four are quarter turns in place. The taxonomy's call
  // also faces the heads or the sides, however far that turns a dancer, and
  // has no value for facing a partner: the facing before a grand square is
  // stored with its direction unstated (ADR-007 §12.6).
  'sq_face': FigureDefinition(
    definition:
        'Dancers turn on the spot to face a new direction, without traveling.',
    description:
        'The call names who turns and which way: in toward the center of the set, out away from it, to their own left or right, or toward the heads or the sides. It takes no beats of its own unless the dance gives it some, because dancers usually turn as the call before it ends.',
  ),
  // Not a CALLERLAB call; MS "Passing Rule" (right shoulders unless told
  // otherwise); ADR-007 §7.1 (2).
  // Note: the taxonomy leaves an unstated shoulder unstated, where
  // CALLERLAB's rule makes it the right.
  'sq_pass_by': FigureDefinition(
    definition:
        'Two dancers walk past each other by a shoulder, without taking hands.',
    description:
        'It is a single pass, often one step of a longer path, as when dancers pass their partner to swing the next. The call names who passes whom and can name the shoulder; when none is named, dancers usually pass right shoulders. It takes 2 beats.',
  ),
  // MS "Pull By" (under Descriptive Terminology); ADR-007 §7.1 (2).
  'sq_pull_by': FigureDefinition(
    definition:
        'Two facing dancers take right or left hands, pull gently past each other, and let go.',
    description:
        'They pass on the side of the joined hand and carry on forward, ending back to back unless the next call takes them elsewhere. The call names who pulls by whom and the hand. It usually takes 2 beats.',
  ),
  // Not a CALLERLAB call; ADR-007 §7.1 (a hey for four, 16). The path is the
  // one contra's hey entry describes.
  'sq_hey': FigureDefinition(
    definition:
        'Four dancers weave past one another along a figure-eight path, passing alternate shoulders.',
    description:
        'A call traditional squares share with contra dance; it is not a modern western call. Two dancers pass in the middle while the other two come in from the ends, then each dancer passes the next by the other shoulder, looping around at each end, until everyone is home. The call names who dances it, the shoulder of the first pass, and whether the hey runs along the line or in the center of the set. It usually takes 16 beats.',
  ),
  // MS "Turn Back Family", a. U-Turn Back; MS Timing (2); ADR-007 §7.1 (an
  // about-face on the spot, after Parkes's glossary; 4, a held square's
  // count).
  // Note: CALLERLAB counts 2; the taxonomy's default is the traditional 4.
  'sq_turn_alone': FigureDefinition(
    definition:
        'Each dancer turns around on the spot to face the opposite way.',
    description:
        'Dancers let go of any hands and each turns halfway round alone, usually toward their partner. The call names who turns. It takes 4 beats unless the dance says otherwise; modern western timing gives it 2. U-turn back is another name for it, and a backtrack is stored as one.',
  ),
  // Not a CALLERLAB call; ADR-007 §7.1 and Q11 (8, the maintainer's answer of
  // 23 November 2026). The action is the one contra's entry describes.
  'sq_shoulder_round': FigureDefinition(
    definition:
        'Two dancers walk around each other face to face, without touching.',
    description:
        'A call traditional squares share with contra dance; it is not a modern western call. By the right shoulder the pair turns clockwise, and by the left counterclockwise; the shoulder is the right unless the call says left. The call names who goes around whom and how far. Once around usually takes 8 beats.',
  ),
  // MS "Sweep a Quarter"; MS Timing (two couples 2, all four couples 4);
  // ADR-007 §12.5.
  // Note: CALLERLAB starts it from facing couples only; the taxonomy's `who`
  // takes any dancers, and gives 2 beats only to a `who` that names two
  // couples.
  'sq_sweep_a_quarter': FigureDefinition(
    definition:
        'Facing couples keep turning a quarter more around the point between them, the way the call before turned them.',
    description:
        'It only comes after a call that leaves couples wheeling around a shared center, and has no direction of its own: the dancers carry on the same way for another quarter of a circle. Each couple keeps its own hands joined, and the two couples stay apart. The call names who sweeps: when it names two couples, such as the heads or the sides, it takes 2 beats, and otherwise 4, the count for all four couples.',
  ),
  // MS "Grand Square" (32 counts, each dancer walking the sides of a small
  // square and then back); MS Timing (32); ADR-007 §12.6.
  // Note: CALLERLAB's grand square is one call of 32 that includes the way
  // back. The taxonomy's is one leg of 16, with `reverse` for the leg that
  // retraces it (the maintainer's ruling of 13 December 2026, ADR-007 §12.6).
  // CALLERLAB makes facing the partner part of the call; the taxonomy stores
  // it as a face call before this one and has no `who`. A stated number of
  // steps is not modelled.
  'sq_grand_square': FigureDefinition(
    definition:
        'All eight dancers walk the sides of small squares at the same time, four steps to a side, and return home.',
    description:
        'Before it starts, one pair of couples, often the sides, turns to face their partners; the dance writes that as a face call first. Then the couples facing across the set walk four steps in while the dancers facing their partners back four steps away. On the fourth step everyone turns a quarter, and the pattern repeats. Four sides of four steps bring everyone home in 16 beats, and a half grand square is two sides in 8. A grand square reverse retraces those steps the other way, in the same counts. Modern western dancers count a grand square and its reverse together as one call of 32 beats.',
  ),
  // MS "Arm Turn Family", b. Allemande Left / Allemande Right; MS Timing
  // (half 4 to 6, three quarters 6 to 8, full 8); ADR-007 Q8.
  // Note: CALLERLAB's allemande left is mostly kept for the corner, turns at
  // least halfway, and ends by stepping past them. The taxonomy's alias is a
  // hand turn with
  // the hand chosen and nothing else: `whom` stays unstated unless the line
  // states it (the editor starts a new line on the corner), and the default
  // is 8 beats.
  'sq_allemande_left': FigureDefinition(
    definition: 'A hand turn by the left, most often with the corner.',
    description:
        'Two dancers join left hands, or left forearms in modern western dancing, and turn each other around, both walking forward. The call names who turns whom and how far. It usually fills 8 beats, and a half turn can take as few as 4.',
  ),
  // MS "Arm Turn Family", b. Allemande Left / Allemande Right; MS Timing
  // (as allemande left).
  // Note: as for allemande left. CALLERLAB's examples turn the partner by
  // the right; the editor starts every new hand turn on the corner.
  'sq_allemande_right': FigureDefinition(
    definition: 'A hand turn by the right.',
    description:
        'Two dancers join right hands, or right forearms in modern western dancing, and turn each other around, both walking forward. It often comes straight after an allemande left, as a turn with the partner. The call names who turns whom and how far. It usually fills 8 beats, and a half turn can take as few as 4.',
  ),
  // Plus Definitions (25 August 2026) "See Saw"; Plus Timing (8); MS
  // "Dosado", comments (a dosado that starts by the left is a "Left
  // Dosado"); ADR-007 §7.1.
  // Note: CALLERLAB's See Saw today is a walk around another dancer keeping
  // left shoulders close, usually after Walk Around the Corner, and CALLERLAB
  // asks callers to say "Left Dosado" for the back-to-back action. The
  // taxonomy's alias is that older use, a dosido by the left shoulder, as
  // contra's seesaw is. Its program label is therefore Mainstream, where
  // CALLERLAB covers the left dosado, not Plus, where it lists the name.
  'sq_see_saw': FigureDefinition(
    definition:
        'A dosido by the left shoulder: two dancers pass left shoulders, go back to back, and back up to place.',
    description:
        'Each dancer keeps facing the same way throughout. The call names who goes around whom and how far; once around usually takes 8 beats. Modern western callers now call this a left dosido, and keep the name seesaw for walking around a dancer by the left shoulder.',
  ),
  // MS "Turn Back Family", a. U-Turn Back; MS Timing (2).
  // Note: CALLERLAB counts 2; the alias takes turn alone's default of 4.
  'sq_u_turn_back': FigureDefinition(
    definition:
        'The modern western name for a turn alone: each dancer turns around on the spot to face the opposite way.',
    description:
        'Each dancer usually turns to the side their partner is on. The call names who turns. It takes 4 beats unless the dance says otherwise, as a turn alone does; modern western timing gives it 2.',
  ),
  // MS "Turn Back Family", b. Backtrack; MS Timing (2).
  // Note: CALLERLAB's backtrack is not a turn on the spot: from a promenade
  // or a star, the named dancers curve out and walk the other way round the
  // outside. The taxonomy makes it a plain alias of turn alone, with no param
  // of its own, so the text describes CALLERLAB's action and says how it is
  // stored.
  'sq_backtrack': FigureDefinition(
    definition:
        'A turn alone made while promenading: the named dancers curl out and walk back the other way.',
    description:
        'From a promenade, a single file promenade or a star promenade, the named dancers peel away from the center, come about, and walk on the opposite way round, while the others carry on. It is stored as a turn alone, with the same parameters. It takes 4 beats unless the dance says otherwise; modern western timing gives it 2.',
  ),
};
