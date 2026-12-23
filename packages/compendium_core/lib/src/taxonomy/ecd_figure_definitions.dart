// Shipped glossary text for the English country dance taxonomy's figures.
//
// Written in our own words. The facts were checked against these references,
// none of which is quoted. Each was fetched on 2026-12-22:
// - "UAD": Up A Double, "English Country Dance Basics, a Tutorial",
//   https://www.upadouble.info/ecdTutorial.php
// - "Stewart": Hugh Stewart, "Elements of English Country Dance",
//   https://round.soc.srcf.net/node/51 (the Country Dance and Song Society
//   points to it from
//   https://cdss.org/resources/audience/callers/elements-of-country-dance).
// - "VG": the Village Green English Dancers' dance manual, 3rd edition, as
//   the Country Dance and Song Society hosts it,
//   https://cdss.org/wp-content/uploads/resources/Village-Green-English-Dancers-dance-manual-3rd-Edition.pdf
// - "Hume": Colin Hume's caller training notes and essays,
//   https://colinhume.com/session2.htm, https://colinhume.com/depoussette.htm
//   and https://colinhume.com/hey.htm
// - "WP": Wikipedia, "Glossary of country dance terms",
//   https://en.wikipedia.org/wiki/Glossary_of_country_dance_terms
// - "PDM": the glossary of "Playford's Dancing Master: The Compleat Dance
//   Guide", https://playforddances.com/glossary/
// - "SCDD": the Scottish Country Dancing Dictionary,
//   https://www.scottish-country-dancing-dictionary.com/set-and-link.html and
//   https://www.scottish-country-dancing-dictionary.com/set-and-link-for-2-couples.html
// - "TCB": The Caller's Box glossary, for figures English dancing shares with
//   contra, https://www.ibiblio.org/contradance/thecallersbox/Glossary.htm
// Where a reference and the taxonomy disagree, the text matches the taxonomy
// (it has to describe the figure the app actually models) and a "Note:"
// comment records the disagreement. Nothing is settled here: a note that
// cites no ruling is a point for the maintainer.
//
// "ADR-006" is docs/adr/006-english-country-dance-canonical-grammar.md, whose
// section 7 is the registry these entries describe and whose section 9
// records who decided each shape.
//
// Role words are written as the canonical tokens role1/role1s/role2/role2s,
// which the dialect renderer turns into the user's terms at display time.
// figure_glossary_test.dart holds every entry to that rule. Several
// references name their entries with role words or a discouraged term; those
// entries are cited here by the figure's name in this taxonomy instead.
//
// Lengths are given in walking steps, which is how the references count
// them. An English dance is entered in bars (ADR-006 section 5.5), and how
// many steps a bar holds depends on the tune. Counting in steps is the
// author's call.
//
// Three entries are the exception to all of this: turn as couples, the
// California twirl and the courtesy turn carry contra's text word for word,
// its lengths in beats and its references included (the maintainer's ruling,
// ADR-006 section 9.9). The references cited above those three are what the
// Notes there were checked against, not the text's sources.

import 'figure_glossary.dart' show FigureDefinition;

/// The shipped definitions for [ecdTaxonomy]'s figures, keyed by move or
/// alias id. Every glossary figure has an entry; figure_glossary_test.dart
/// fails the build when one is missing.
const Map<String, FigureDefinition> ecdFigureDefinitions = {
  // UAD "Set"; Stewart "Set"; WP "set"; PDM "Set"; ADR-006 section 7.1
  // (direction, bothSides, where, whom).
  // Note: UAD, Stewart and WP start to the right; PDM starts to the left, as
  // the earliest sources did (Hume says the same of them). The taxonomy
  // leaves the side unstated unless the dance states it.
  'ecd_set': FigureDefinition(
    definition:
        'A small step to one side and then to the other, danced as a courtesy to another dancer.',
    description:
        'Each half is a step to the side and a close. A set usually goes right and then left, and takes about 4 steps of music. The figure can name the side it starts on, and a set to one side only, such as a set left. It can also name whom the dancers set to, the line they set along, or a set that moves forward toward the other dancer.',
  ),
  // UAD "Hono(u)r"; Stewart "Honour"; VG "Honour / Set and honour"; Hume
  // "Set (step) and honour"; ADR-006 section 7.1 (shown as "step and honor").
  // Note: the references differ on its length. UAD gives an honor 2 steps;
  // Stewart, VG and Hume describe a step and honor to the right and another
  // to the left filling a whole phrase. The taxonomy starts it at 4 beats.
  'ecd_honor': FigureDefinition(
    definition:
        'A bow or curtsy to another dancer, usually after a small step to the side.',
    description:
        'An honor acknowledges a partner or another dancer. In a step and honor the dancers step to one side and honor, and often repeat it to the other side. The figure names who honors and whom they honor. How deep and how slow it is depends on the music it has to fill.',
  ),
  // UAD "Clap"; PDM "Clap right and left"; ADR-006 section 7.1.
  'ecd_clap': FigureDefinition(
    definition: 'Dancers clap in time with the music.',
    description:
        'Usually each dancer claps their own hands; some dances have dancers clap hands with a partner in a short pattern. It usually takes a step or two of music. Who claps with whom can be kept as a note on the figure.',
  ),
  // SCDD "Set and link" and "Set and link for 2 couples"; WP "set and link";
  // UAD "Less Common Figures" (a Scottish figure sometimes found in English
  // dances); ADR-006 section 7.1 (no parameters: everyone does both).
  // Note: SCDD also describes a version for lines of three and a rare
  // reverse set and link, which the taxonomy cannot tell apart from the
  // two-couple figure; ADR-006 section 9.7 leaves how it is danced to a note.
  // Note: SCDD gives it four bars, two to set and two to link; the text
  // states the taxonomy's starting length of 4 beats and no more.
  'ecd_set_and_link': FigureDefinition(
    definition:
        'Two dancers side by side set to the dancers facing them, then trade places with each other along their own line.',
    description:
        'A figure borrowed from Scottish country dancing, usually danced by two couples at once. Everyone sets. Then, in each line, the dancer on the left turns to the right and moves into the place of the dancer beside them, while the dancer on the right casts out around them into the left-hand place. The figure starts at 4 steps of music, and a dance can give it more. The figure has no details to set, since everyone dances both parts.',
  ),
  // UAD "Turn Single"; Stewart "Turn Single"; VG "Turn single"; Hume "Set
  // and turn single"; WP "turn single"; ADR-006 section 7.2 (shoulder:
  // right, left, cloverleaf, toward or away from partner).
  // Note: UAD also has a turn single "up" and "down", named by the way the
  // dancer first turns; the taxonomy's sides do not include them.
  'ecd_turn_single': FigureDefinition(
    definition:
        'Each dancer walks a small circle alone, ending where they started.',
    description:
        'It is a walked loop of about 4 steps, not a spin on the spot. A turn single right goes clockwise and a turn single left counterclockwise; when a dance says neither, clockwise is usual. The figure can also name a turn toward or away from the partner, or a cloverleaf, in which every dancer turns away from the center of their group of four. A turn single can travel, ending in a named place or facing a named way.',
  ),
  // TCB "Turn alone"; Stewart "Lead Down in Line of Four" (the turn at the
  // end); ADR-006 section 7.2 (a separate movement from turn single).
  'ecd_turn_alone': FigureDefinition(
    definition:
        'Each dancer lets go and turns around individually to face the other way.',
    description:
        'Unlike a turn single, it is a change of facing, not a loop back to the same facing. Which way to turn depends on the figures around it, and a dance can add a note about how. It is most often used when a line that has led one way comes back.',
  ),
  // UAD "Right/Left/Two Hand Turn"; Stewart "Turn"; VG "Turns"; WP "turn by
  // right"; ADR-006 section 7.2 (hand, travel; a mirror hand).
  // Note: the references call a square dance allemande a hand turn (Stewart)
  // and describe a different English allemande (UAD, VG); the taxonomy has
  // no English allemande, and does not find a hand turn by that name.
  'ecd_hand_turn': FigureDefinition(
    definition:
        'Two dancers join right hands, or left hands, and walk around each other.',
    description:
        'The joined hands stay between the dancers as the point they turn about, with a little weight given. A right-hand turn goes clockwise and a left-hand turn counterclockwise. The figure names the hand and how far to turn: half way, once around, once and a half. Once around usually takes about 8 steps. In a mirror hand turn two pairs turn by opposite hands at the same time.',
  ),
  // UAD "Right/Left/Two Hand Turn"; Stewart "Turn"; VG "Two-hand turns"; WP
  // "turn both-hands"; PDM "Turn Two-Hands"; ADR-006 section 7.2 (travel,
  // direction).
  'ecd_two_hand_turn': FigureDefinition(
    definition:
        'Two dancers face each other, join both hands, and walk around each other.',
    description:
        'The dancers and their arms make a rough circle. It goes clockwise unless the dance says otherwise, and the figure can name the direction. It also names how far to turn: half way changes places, once around comes home. Once around usually takes about 8 steps.',
  ),
  // UAD "Arming"; Stewart "Arming"; VG "Arming (right and left)"; Hume
  // "Arming"; WP "arm right (or left)"; ADR-006 section 7.2 (hand, travel; a
  // mirror hand).
  'ecd_arm_turn': FigureDefinition(
    definition:
        'Two dancers link right arms, or left arms, at the elbow and walk around each other.',
    description:
        'Dancers come forward, link arms, go around, usually once, and fall back to place. It is one of the three traditional introductions, with up a double and siding, and is often danced first by the right, then by the left. Each takes about 8 steps. The figure names the arm and can name how far to turn. In a mirror arm turn two pairs turn by opposite arms.',
  ),
  // UAD's, Stewart's, VG's and WP's entries for this figure, each under a
  // name the app treats as discouraged or its older spelling; ADR-006
  // section 7.2 (shoulder, travel; a mirror shoulder).
  // Note: VG now calls the figure a "rhapsody", a name the taxonomy does not
  // find it by.
  'ecd_shoulder_round': FigureDefinition(
    definition:
        'Two dancers walk around each other face to face, without touching, keeping eye contact.',
    description:
        'It is a hand turn without the hand. By the right shoulder the dancers go clockwise, by the left counterclockwise; with no shoulder named, the right is usual. The figure names the shoulder and how far to go, and once around usually takes about 8 steps. In a mirror shoulder round two pairs go around by opposite shoulders. Some groups call the figure a rhapsody.',
  ),
  // Stewart "Swing"; VG "Swing"; WP "swing"; ADR-006 section 7.2 (rare in
  // English dancing, and with no balance of its own).
  'ecd_swing': FigureDefinition(
    definition:
        'Two dancers take hold of each other and turn clockwise together around a shared center.',
    description:
        'Dancers stand slightly offset, right side to right side, in a ballroom hold or with crossed hands, and turn with a walking step or a faster pivoting step for as long as the music allows. It is rare in English country dances and comes from the traditional and contra repertoire. A balance before a swing is a figure of its own.',
  ),
  // Stewart "Box the Gnat"; TCB "Box the gnat"; UAD "Less Common Figures"
  // (an old move with a new name); ADR-006 section 7.2 (hand, balance).
  'ecd_box_the_gnat': FigureDefinition(
    definition:
        'Two dancers facing each other join right hands and trade places, one turning under the raised hands.',
    description:
        'Usually the role2 turns under the joined hands while the role1 walks around, and the pair ends facing each other in swapped places, still holding hands. It takes about 4 steps, or 8 when it starts with a balance. By the left hand it is swat the flea.',
  ),
  // Stewart "Lead Down in Line of Four" (turning as couples); VG "Down the
  // middle and back", variation 3b; TCB "Turn as couples"; ADR-006 section
  // 7.2 (also read as "wheel around").
  // The text is contra's, by the maintainer's ruling (ADR-006 section 9.9),
  // here and for the California twirl and the courtesy turn below.
  // Note: walking down the hall is contra's; in an English dance a line of
  // four goes down as a lead.
  'ecd_turn_as_couples': FigureDefinition(
    definition:
        'Two dancers side by side turn around together to face the opposite direction.',
    description:
        'The dancers choose the mechanics: a courtesy turn, a California twirl, or a hand cast all work. It is the usual way for a line of four to change direction, most often at the end of a walk down the hall. It usually takes 4 beats.',
  ),
  // Stewart "California Twirl"; TCB "California twirl"; UAD "Less Common
  // Figures" (drawn from square dancing); ADR-006 section 7.2 (no hand: the
  // roles say who goes under). The text is contra's (section 9.9).
  'ecd_california_twirl': FigureDefinition(
    definition:
        'Two dancers side by side raise their joined hands and trade places, the role2 turning under, to face the other way.',
    description:
        'The role1\'s right hand holds the role2\'s left. The role2 turns counterclockwise under the arch while the role1 walks around clockwise, so the pair ends facing the opposite direction. It usually takes 4 beats, most often with partners.',
  ),
  // Stewart "Courtesy Turn"; TCB "Courtesy turn"; VG "Turns", variation 3
  // (the assisted turn); ADR-006 section 7.2 (whom, direction; the rotation
  // is unstated until a source states it, unlike contra's). The text is
  // contra's (section 9.9).
  // Note: "usually" counterclockwise is contra's practice; the taxonomy
  // still leaves an English courtesy turn's direction unstated. Contra's
  // "wheel around" is also, in English, a name the taxonomy reads as turn as
  // couples.
  'ecd_courtesy_turn': FigureDefinition(
    definition:
        'Two dancers side by side wheel around together, as a unit, to face the opposite way.',
    description:
        'The usual hold joins left hands in front, with the role1\'s right hand at the role2\'s back. They usually pivot counterclockwise around a point between them, the left-hand dancer stepping backward and the right-hand dancer forward. After a role1s\' chain the turn is mirrored and goes clockwise. It most often finishes a chain, a right and left through, or a promenade across, and usually takes 4 beats.',
  ),
  // UAD "Gate"; Stewart "Gate"; Hume "Gates"; VG "Turns", variation 2; TCB
  // "Gate"; ADR-006 section 7.2 (who backs up, whom goes forward, pair,
  // direction, travel).
  // Note: UAD and TCB have the pair turn about a point between the two
  // dancers, both traveling; ADR-006 sections 4 and 7.2 model one dancer
  // pivoting in place while the other travels around. The text keeps to the
  // ADR.
  'ecd_gate': FigureDefinition(
    definition:
        'Two dancers side by side, holding near hands, turn like a swinging gate: one backs up in place while the other walks around them.',
    description:
        'The dancer who backs up is the hinge and hardly travels; the other is the end of the gate and covers the ground. Typically one couple goes forward through the middle and around the couple beside them, each helped around by the neighbor who backs up. The figure names the dancers who back up and the dancers who go forward, and can name the pairing, the direction and how far. Once around usually takes about 8 steps.',
  ),
  // TCB "Orbit"; ADR-006 section 7.2 (evidence: "orbit outside" in The
  // Shrewsbury Lasses).
  // Note: no English glossary among the references defines an orbit; the
  // text keeps to TCB and the taxonomy.
  'ecd_orbit': FigureDefinition(
    definition:
        'Some dancers walk around the outside of others, who usually dance something else in the middle.',
    description:
        'The orbiting dancers travel a wide circle around the dancers they go around, often while those dancers turn each other. The figure names who orbits, whom they go around, the direction, and how far. It usually takes about 8 steps.',
  ),
  // WP "Mad Robin figure" (one couple dances around their neighbors, with a
  // later version for all four); UAD "Mad Robin"; Stewart "Mad Robin";
  // ADR-006 section 7.2 (who moves round whom; double).
  // Note: UAD and Stewart describe the figure as everyone moving, which the
  // taxonomy calls a double mad robin; the maintainer ruled that in English
  // dancing the standard figure has one couple moving round the other
  // (ADR-006 section 9.7), as WP describes first. The text keeps to the
  // taxonomy.
  'ecd_mad_robin': FigureDefinition(
    definition:
        'Dancers slide around the neighbor beside them, as in a back-to-back, while facing their partner across the set.',
    description:
        'The moving dancers keep facing their partners: one passes in front of a neighbor and behind them back to place, while their partner does the opposite. In English dancing one couple usually moves around the other, who stand still; in a double mad robin both couples move. The figure names who moves, whom they go around, the direction, and how far. Once around usually takes about 8 steps.',
  ),
  // Stewart "Balance"; PDM "Balance", "Balance Back"; WP "balance"; ADR-006
  // section 7.3 (where, hand, formation).
  'ecd_balance': FigureDefinition(
    definition:
        'Dancers step toward someone and back again, or from side to side, without traveling.',
    description:
        'A balance is a livelier cousin of a set and takes about 4 steps. Dancers may balance forward and back, or start by stepping back. The figure can name the direction, a hand that is held, and the shape the dancers balance in: a ring, a line of four, a square, a diamond, a Becket formation, or a shape written in words.',
  ),
  // Stewart "Petronella Turn"; TCB "Petronella turn"; ADR-006 section 7.3
  // (places, direction).
  'ecd_petronella': FigureDefinition(
    definition:
        'From a ring of four, each dancer moves one place around the ring, turning single as they go.',
    description:
        'Usually everyone moves one place to the right, turning clockwise on the way, and ends facing the center. A set or a balance in the ring usually comes first, and the turn itself takes about 4 steps. The figure can name who dances it, how many places they move, and whether they go to the right or the left.',
  ),
  // UAD "Circle"; Stewart "Circles"; VG "Circle, three / four / six / eight
  // hands round"; WP "hands three, four etc.", "slipping circle"; ADR-006
  // section 7.3 (direction, places, singleFile, step).
  'ecd_circle': FigureDefinition(
    definition:
        'Dancers join hands in a ring and travel around together, to the left or the right.',
    description:
        'Circling left goes clockwise and circling right counterclockwise; left is usual when no direction is named. The figure counts how far in places, so half way around a ring of four is two places. It can name the step, slipping or skipping. Once around usually takes about 8 steps. In a single-file circle, also called a chase, dancers go one behind another without hands, clockwise or counterclockwise.',
  ),
  // UAD "Hands Across"; Stewart "Stars"; VG "Hands across / Star"; WP "hands
  // across"; PDM "Right hands across"; ADR-006 section 7.3 (hand, places; no
  // grip, since English stars are hands across).
  'ecd_star': FigureDefinition(
    definition:
        'Dancers join the same hand across the middle of their group and walk around together.',
    description:
        'In a group of four each dancer takes the hand of the dancer diagonally opposite, one pair\'s hands above the other\'s. Right hands across goes clockwise and left hands across counterclockwise, and one is often danced right after the other. The figure names the hand and counts how far in places. Once around usually takes about 8 steps.',
  ),
  // Stewart "Balance" (balance in line; a line of four facing alternate
  // ways); TCB "Wave of four"; ADR-006 section 7.3 (as contra).
  'ecd_form_short_wave': FigureDefinition(
    definition:
        'Four dancers form a short wave: a line with hands joined, each dancer facing the opposite way from the next.',
    description:
        'The figure can say whether the wave runs along or across the set, who is in the center and which hand they hold there, and who is at the ends. It can include a balance in the wave. As a formation it takes no time of its own; with a balance it takes about 4 steps.',
  ),
  // Stewart "Balance" (balance in line); TCB "Balance long wave"; ADR-006
  // section 7.3 (as contra).
  'ecd_form_long_wave': FigureDefinition(
    definition:
        'Dancers along the set join hands in long waves, each facing the opposite way from the dancers beside them.',
    description:
        'The figure can name who forms the waves, whom they take by a named hand, and whether the wave balances. As a formation it takes no time of its own; with a balance it takes about 4 steps.',
  ),
  // UAD "Circular Hey for 4 with no hands"; Stewart "Circular Heys"; VG
  // "Circular Heys"; WP "circular hey"; ADR-006 section 7.4 (changes, whom,
  // shoulder, where, slow).
  'ecd_circular_hey': FigureDefinition(
    definition:
        'Dancers weave around their ring without hands, passing one dancer by one shoulder and the next by the other.',
    description:
        'Usually two couples dance it: partners pass right shoulders, then neighbors pass left, and so on. Each pass is a change, and four changes bring a group of four home. The figure counts the changes and can name who passes first, by which shoulder, and along which line. Four changes usually take about 16 steps, and three are often fitted into 8. A hey marked slow takes its changes at a more leisurely pace.',
  ),
  // UAD "Rights and Lefts (or a Circular Hey for 4 with hands)"; WP "changes
  // of right and left"; PDM "Right and Left"; VG "Circular Heys"; Hume
  // "Wakefield Hunt" (three changes with hands); ADR-006 section 7.4.
  'ecd_rights_and_lefts': FigureDefinition(
    definition:
        'A circular hey with hands: dancers give right and left hands in turn as they pass around their ring.',
    description:
        'Usually partners change places giving right hands, then neighbors giving left, and so on. Each pass is a change, and four changes bring two couples home. The figure counts the changes and can name who starts, the first hand, along which line, and whether it is slow. Four changes usually take about 16 steps. It is not the right and left through of contra dancing.',
  ),
  // Stewart's, UAD's, VG's and WP's entries for the chain danced by the
  // role2s, and UAD's for its open form; ADR-006 section 7.4 (hand, where,
  // open).
  // Note: Stewart, UAD and VG distinguish a half chain, which takes the
  // chaining dancers across, from a full chain, which brings them back. The
  // taxonomy's chain goes one way, and a full chain is two of them (the
  // maintainer's ruling, ADR-006 section 9.7).
  'ecd_chain': FigureDefinition(
    definition:
        'Two dancers cross the set giving one hand to each other, then turn the dancer they meet by the other hand.',
    description:
        'Most often the role2s cross by the right hand and turn the dancer on the far side by the left. That turn is a courtesy turn in the American style, or a plain hand turn, which makes it an open chain, as older English dances have it. The figure names who chains, the hand they cross by, the line they cross along, and whether the chain is open. Crossing and turning usually take about 8 steps. A full chain, over and back, is written as two chains.',
  ),
  // UAD "Half Figure Eight", "Double Full Figure Eight"; Stewart "Figure
  // Eight"; VG "Figure of eight"; WP "figure of 8"; PDM "Go the Figure";
  // ADR-006 section 7.4 (whom, where, fraction, the dancer who crosses first,
  // double, crosses, casts).
  'ecd_figure_eight': FigureDefinition(
    definition:
        'Dancers weave a figure-eight path around two standing dancers, crossing between them.',
    description:
        'In a half figure eight a couple crosses between the couple above or below and each goes around one of them, ending in the partner\'s place, in about 8 steps; a full figure eight does it twice and comes home. One dancer crosses in front of the other, by custom the role2. The figure names whom the dancers go around, whether they go up, down or across, how much of it, and who crosses first. In a double figure eight both couples move, one starting with the cross and the other with a cast, and the figure can name each.',
  ),
  // UAD "Dolphin Hey"; Stewart "Dolphin Reels"; VG "Hey", variation 5; TCB
  // "Dolphin hey"; ADR-006 section 7.4.
  'ecd_dolphin_hey': FigureDefinition(
    definition:
        'A hey for three in which two dancers weave as one, one behind the other, trading the front place at each end.',
    description:
        'The pair dances as a single dancer of the hey. Each time it turns at an end, the dancer in front goes a little wide and the dancer behind takes over the front place. The figure names the pair, whom they pass first and by which shoulder, the line of the hey, how much of it, and which way the dancers face at the end. A whole dolphin hey usually takes about 16 steps.',
  ),
  // UAD "Hey for 3 on the side of the set"; Stewart "Straight Heys"; VG
  // "Straight hey for three"; WP "straight hey for three"; ADR-006 section
  // 7.4 (who passes whom first, shoulder, where, fraction).
  // Note: UAD gives this hey 8 steps where the other references and the
  // taxonomy's starting length give a whole hey 16.
  'ecd_hey_for_three': FigureDefinition(
    definition:
        'Three dancers weave past one another along a line, each tracing a figure eight.',
    description:
        'Two dancers begin by passing each other, and from then on each dancer passes the next by the other shoulder, turning at the ends of the line to come back in. A whole hey brings everyone home, usually in about 16 steps; in half a hey the end dancers trade places. The figure names who starts, whom they pass first and by which shoulder, the line of the hey, and how much of it. It is also called a reel of three.',
  ),
  // UAD "Hey for 4 across the set"; VG "Straight hey for four"; WP "straight
  // hey for four"; Stewart "Heys"; ADR-006 section 7.4.
  'ecd_hey_for_four': FigureDefinition(
    definition:
        'Four dancers weave past one another along a line, alternating shoulders, and turn at the ends to come back.',
    description:
        'Dancers pass by one shoulder at the ends of the line and by the other in the middle. A whole hey brings everyone home, usually in about 16 steps; half a hey reverses the order of the line. The figure names who starts, whom they pass first and by which shoulder, the line of the hey, and how much of it. It is also called a reel of four.',
  ),
  // VG "Straight hey for four" (the same pattern for larger numbers); ADR-006
  // section 7.4 (added in taxonomy v2, shaped as the hey for six).
  // Note: no reference describes a hey for five dancers by name; the text
  // extends the heys for three and four, as the taxonomy does.
  'ecd_hey_for_five': FigureDefinition(
    definition:
        'Five dancers weave past one another along a line, alternating shoulders, and turn at the ends to come back.',
    description:
        'It is the pattern of a hey for three or four with more dancers in the line. A whole hey brings everyone home. The figure names who starts, whom they pass first and by which shoulder, the line of the hey, and how much of it.',
  ),
  // VG "Straight hey for four" (the same pattern for six or eight dancers);
  // Stewart "Heys"; ADR-006 section 7.4 (from a caller's "hey for 6
  // halfway").
  'ecd_hey_for_six': FigureDefinition(
    definition:
        'Six dancers weave past one another along a line, alternating shoulders, and turn at the ends to come back.',
    description:
        'It is the pattern of a hey for four with more dancers in the line, and is often danced only half way, which reverses the order of the line. The figure names who starts, whom they pass first and by which shoulder, the line of the hey, and how much of it.',
  ),
  // Stewart "Shetland Reels"; VG "Hey", variation 4 (the Shetland hey);
  // ADR-006 section 7.4 (the name and parameters are the ADR's).
  // Note: both references call this a Shetland reel or hey, which the
  // taxonomy finds as another name for a tandem reel; whether the two are
  // one figure is an open question in ADR-006 section 9.8.
  'ecd_tandem_reel': FigureDefinition(
    definition:
        'A hey in which each couple weaves as one, one partner close behind the other.',
    description:
        'Usually three couples dance the path of a hey for three, each pair staying together the whole way, the same dancer in front. Unlike a dolphin hey, the partners do not trade the front place. The figure names who dances it and with whom, the first shoulder, and the line of the reel. A whole reel usually takes about 16 steps.',
  ),
  // Stewart "Grimstock Hey"; Hume "Grimstock"; VG "Straight hey for three"
  // (mirror heys), and variations 1 and 2; UAD "Crossover Mirror Hey";
  // ADR-006 section 7.4 (who splits whom; always along the set).
  // Note: VG calls a Morris hey, where the ends cast to start, a mirror hey
  // too, and Stewart calls it the same path danced the other way; the
  // taxonomy's mirror hey is the one a couple starts by going between
  // another (ADR-006 section 9.8 leaves the Morris hey open).
  'ecd_mirror_hey': FigureDefinition(
    definition:
        'Two heys danced side by side along the set as mirror images, partners moving in and out together.',
    description:
        'Usually three couples dance it. One couple comes between the next couple to start, who separate around them, and the two lines weave on in mirror image, so partners meet in the middle and part again. The figure names the couple that splits and the couple they split, and how much of the hey is danced. A whole one usually takes about 16 steps. It is also called a Grimstock hey.',
  ),
  // Stewart "Grand Chain"; WP "grand chain"; VG "Circular Heys" (rights and
  // lefts for six or more dancers); ADR-006 section 7.4 (changes, whom,
  // hand).
  'ecd_grand_chain': FigureDefinition(
    definition:
        'Dancers travel around a ring of three or more couples, giving right and left hands in turn to each dancer they meet.',
    description:
        'Partners usually face and give right hands to start, half the dancers going one way around the ring and half the other. Each pass is a change. The figure counts the changes and can name who starts and the first hand. Without hands the same path is a circular hey.',
  ),
  // UAD "Cross or Change"; Stewart "Corners Cross", "Cross and Cast"; VG
  // "Change places / Cross"; WP "cross over"; ADR-006 section 7.5 (shoulder,
  // where).
  // Note: UAD and VG treat cross and change places as one figure; the
  // taxonomy keeps them apart (the maintainer's answer, ADR-006 Q6).
  'ecd_cross': FigureDefinition(
    definition:
        'Dancers walk across to each other\'s places, passing by a shoulder, usually the right.',
    description:
        'No hands are taken. Partners cross the set; corners cross on the diagonal. The figure names who crosses and can name the shoulder they pass by, the line they cross along, and which way they face at the end. It usually takes about 4 steps.',
  ),
  // Stewart "Right and Left Through"; TCB "Right and left through"; VG
  // "Circular Heys", variation 2; ADR-006 section 7.5 (who, whom, where,
  // withHands).
  'ecd_right_left_through': FigureDefinition(
    definition:
        'Two pairs of dancers facing each other cross to the other side, and each pair turns together to face back in.',
    description:
        'An American figure. Dancers pass the one they face by the right, with or without giving right hands, then the two who crossed side by side turn as a pair, often with a courtesy turn. The figure names the four dancers, the line they cross along, whether hands are given, and who is courtesy turned. It usually takes about 8 steps.',
  ),
  // UAD "Fall Back"; WP "fall back"; PDM "Fall Back"; ADR-006 section 7.5
  // (whom, where, distance).
  'ecd_fall_back': FigureDefinition(
    definition: 'Dancers walk backward, away from the dancers they face.',
    description:
        'Often dancers take hands with the dancer beside them as they go. The figure can name whom they fall back with, the direction, and the distance: a double, which is three steps and a close, or a single, one step and a close.',
  ),
  // UAD "Up a double, and back"; Stewart "Up a Double and Back"; VG "Up a
  // double and back"; Hume "Up a double and back"; WP "up a double and
  // back"; ADR-006 section 7.5 (where, formation, distance, goBack).
  'ecd_forward_and_back': FigureDefinition(
    definition:
        'Dancers go forward a double together and fall back a double to place.',
    description:
        'A double is three steps and a close, so forward and back takes about 8 steps. Up a double is the same figure danced up the set, usually with the partner\'s hand, and is one of the three traditional introductions, with siding and arming. The figure names the direction: up, down, forward, or forward on the right or left diagonal. It can also name lines or a ring that go together, a single in place of a double, and whether the dancers come back.',
  ),
  // UAD "Back to Back"; Stewart "Back to Back (do-si-do)"; VG "Back to
  // back"; WP "back to back"; PDM "Back to Back"; ADR-006 section 7.5
  // (shoulder, travel, where; a mirror shoulder).
  'ecd_back_to_back': FigureDefinition(
    definition:
        'Two dancers facing each other pass by one shoulder, go around each other back to back, and return to place.',
    description:
        'Dancers face the same way throughout: forward past each other, a step to the side, and backward to place. It usually starts by the right shoulder and takes about 8 steps. The figure can name the shoulder, how far to go, and whether it is danced across or along the set. In a mirror back-to-back two pairs pass opposite shoulders.',
  ),
  // UAD "Siding", "Sharp Siding or Swirly Siding"; Stewart "Siding"; VG
  // "Siding: gentle and full"; Hume "Siding"; WP "siding"; PDM "Siding";
  // ADR-006 section 7.5 (shoulder, where, style: straight or swirly).
  // Note: every reference that names the two styles gives Cecil Sharp's name
  // to the curving one (UAD, Stewart, Hume and WP; VG calls it full siding).
  // ADR-006 has "Sharp siding" as the swirly style by the maintainer's
  // ruling, and "Playford siding" as the straight one by the implementer's
  // call (section 9.7); no reference here uses the second name.
  'ecd_siding': FigureDefinition(
    definition:
        'Two dancers go forward to meet side by side, shoulder to shoulder, and fall back to place.',
    description:
        'One of the three traditional introductions, with up a double and arming, usually danced once to each shoulder, about 8 steps each time. In the straight style dancers go forward a double until right shoulders, or left, are level, and fall back. In the swirly style, also called Sharp siding, they curve past each other by the left shoulder, turning to keep facing, and come back along the same track. The figure can name the shoulder, the style, and whether it is danced across or along the set. In a mirror siding two pairs side by opposite shoulders.',
  ),
  // Stewart "Pass Through"; TCB "Pass through"; ADR-006 section 7.5 (where,
  // shoulder).
  'ecd_pass_through': FigureDefinition(
    definition:
        'Dancers in facing lines walk forward past the dancer they face, usually by the right shoulder.',
    description:
        'No hands are taken, and dancers go on to whatever is in front of them. The figure can name who passes, the line they pass along, and the shoulder. It usually takes about 4 steps.',
  ),
  // Stewart "Promenade"; VG "Promenade"; TCB "Promenade"; ADR-006 section
  // 7.5 (where, direction, fraction, places, singleFile).
  'ecd_promenade': FigureDefinition(
    definition:
        'Two dancers walk side by side with hands joined, traveling together along a named path.',
    description:
        'Usually right hands are joined above left. A promenade may go around a ring or the whole set, or half way to change places with another couple. The figure can name the path, the direction around, and how far: a fraction for couples, a number of places in a single-file promenade, where dancers go one behind another.',
  ),
  // UAD "Half Poussette", "Half Draw Poussette"; Stewart "Poussette"; Hume
  // "Poussette"; VG "Poussette"; WP "poussette"; ADR-006 section 7.5 (who
  // pushes, whom, fraction, direction, style, switchPush).
  'ecd_poussette': FigureDefinition(
    definition:
        'Two dancers holding both hands travel as a pair around another pair, one going forward as the other backs up.',
    description:
        'In a half poussette each pair moves out on a diagonal and back in to the other pair\'s place, in about 8 steps; a whole poussette goes on around to home. The figure names the dancers who push, or push first when the pushing changes part way, the dancers they hold, how much of it, the direction, and the style. In the draw style the same dancers back up the whole way and the pair turns as it goes, so each dancer ends on the other side of the set.',
  ),
  // Stewart "Dip and Dive" (an arch made by a couple); Hume "Upon a
  // Summer's Day" (arch with neighbor); ADR-006 section 7.5 (who only).
  'ecd_arch': FigureDefinition(
    definition:
        'Two dancers lift their joined hands into an arch that others pass under.',
    description:
        'The figure names who makes the arch. What the other dancers do, such as leading through it, is written as a figure of its own.',
  ),
  // TCB "Roll away"; ADR-006 section 7.5 (who, whom, where, halfSashay).
  // Note: no English glossary among the references defines a roll away; the
  // text keeps to TCB and the taxonomy.
  'ecd_rollaway': FigureDefinition(
    definition:
        'Two dancers side by side trade places, one drawing the other across in front with a full turn.',
    description:
        'The rolled dancer turns once around as they cross, never turning their back on the other, and both end facing the way they started. The figure names who does the rolling and who is rolled, and can name the direction. With a half sashay the first dancer sidesteps into the other\'s place at the same time. It usually takes about 4 steps.',
  ),
  // UAD "Cross or Change"; VG "Change places / Cross"; PDM "Change Places";
  // ADR-006 section 7.5 (whom, hand, where). "Pass by the right
  // shoulder" is stored as the right hand: the parameter names the side the
  // dancers pass by, as the comment on this figure's rule in
  // ecd_figure_parser.dart records.
  'ecd_change_places': FigureDefinition(
    definition: 'Two dancers move into each other\'s places.',
    description:
        'They may pass by the right or the left, giving that hand or passing by that shoulder, or change without hands. The figure names who changes, with whom, the hand or side, and the line they change along. It usually takes about 4 steps.',
  ),
  // TCB "Pull by"; UAD "Rights and Lefts" (each change is a pull by);
  // ADR-006 section 7.5 (from a caller's notes).
  'ecd_pull_by': FigureDefinition(
    definition:
        'Two dancers take hands and pull past each other, letting go as they pass.',
    description:
        'It is one change of rights and lefts on its own. The figure can name the hand, the dancers who pull by, whom they pull by, and the line they travel along. It usually takes about 2 steps.',
  ),
  // Stewart "Turn Contra Corners"; TCB "Contra corners"; VG "Corner,
  // partner, corner, partner"; ADR-006 section 7.5 (its own movement, by the
  // maintainer's answer).
  // Note: VG's sequence starts with the first corner and ends with the
  // partners turning; Stewart's and TCB's starts with the partners. The text
  // keeps to Stewart and TCB, whose name the taxonomy uses.
  'ecd_contra_corners': FigureDefinition(
    definition:
        'The active dancers turn each other, then each of their two corners in turn, in a run of hand turns.',
    description:
        'For a dancer in the middle of a line of three, the first corner is on the right diagonal across the set and the second on the left. The active couple turns by the right hand, each turns a first corner by the left, they turn each other by the right again, and each turns a second corner by the left. It usually takes about 16 steps. The figure names the dancers who turn their corners, usually the ones.',
  ),
  // UAD "Lead"; VG "Lead", "Down the middle and back"; WP "lead"; PDM "Lead
  // Up/Down", "Lead out to the wall"; Stewart "Lead Down and Back and Cast";
  // ADR-006 section 7.5 (where, whom as the route) and section 9.6 (its
  // shape is an open question).
  'ecd_lead': FigureDefinition(
    definition:
        'Dancers take hands and walk forward together in a named direction.',
    description:
        'Usually partners join near hands, or right hand in right. The figure names who leads and where: up or down the set, out to the walls, to the middle, or back. It can name dancers they lead between, and where they end. How long it takes depends on how far the dancers go.',
  ),
  // UAD "Cast"; Stewart "Cast"; Hume "Cast"; VG "Cast"; WP "cast"; PDM "Cast
  // Up/Down"; ADR-006 sections 7.5 and 9.4 (direction, places, whom,
  // destination; left and right are the shoulder turned over).
  'ecd_cast': FigureDefinition(
    definition:
        'A dancer turns out, away from the other line, and travels around the outside of the set to a new place.',
    description:
        'To cast down, a dancer usually turns up and out the long way, then goes down the outside; often a couple casts while the next couple moves into their place. The figure can name the direction, up or down, or the shoulder the dancer turns over, and how many places, whom the dancer goes around, and where they end. A cast off is a cast down one place. A cast of one place takes about 4 steps, or 8 when the music allows a wider sweep.',
  ),
  // Hume "Black Nag" (couples slipping up and down with two hands joined);
  // TCB "Sashay" (the fast slipping step taken as a couple); ADR-006 section
  // 7.5 (where, goBack; a movement, not a style of travel).
  'ecd_galop': FigureDefinition(
    definition:
        'A couple, usually facing each other with both hands joined, slips sideways along the set.',
    description:
        'Dancers travel with a quick slipping step, side leading. The figure names who goes and the direction, up, down, along or across, and whether they come back.',
  ),
  // ADR-006 sections 7.5 and 9.7 (inOut, direction, travel; the maintainer's
  // ruling of 11 December 2026).
  // Note: no reference describes a spiral; the text keeps to the taxonomy.
  'ecd_spiral': FigureDefinition(
    definition:
        'The whole set travels single file around a ring, winding in toward the center or back out of it.',
    description:
        'Dancers go one behind another. The figure can say whether the spiral winds in or out, whether it turns clockwise or counterclockwise, and how far around it goes. A fall back after a spiral is written as a figure of its own.',
  ),
  // UAD "Chevron"; ADR-006 section 7.5 (the maintainer's definition, Q10d:
  // who crosses, shoulder, whom casts, castShoulder).
  // Note: the taxonomy finds this figure by the name "pothooks" too. Stewart
  // "Pot Hooks" describes a different figure, in which both pairs of corners
  // cross and everyone backs into progressed places with nobody casting.
  // Whether the two are one figure is open in ADR-006 section 9.8; the text
  // describes the chevron alone.
  'ecd_chevron': FigureDefinition(
    definition:
        'One pair of dancers crosses and backs into the other pair\'s places, while that pair casts into theirs.',
    description:
        'Usually the pairs are the two pairs of corners in a group of four. The crossing pair passes by a named shoulder and, without turning, backs up into the other pair\'s places as those dancers cast into the places the first pair left. The figure names the pair that crosses and their shoulder, and the pair that casts and the shoulder they turn over. It usually takes about 8 steps.',
  ),
  // ADR-006 sections 7.5 and 9.7 (a facing step of its own, the maintainer's
  // ruling).
  // Note: no reference lists facing as a figure; the text keeps to the
  // taxonomy.
  'ecd_face': FigureDefinition(
    definition:
        'Dancers turn where they stand to face a named direction or dancer.',
    description:
        'It is a step for instructions such as all face up, or turn to face your partner. The figure names who turns and what they face: up, down, in, out, a named dancer, or a facing written in words. It takes a step or two of music.',
  ),
  // Stewart "Lead Down in Line of Four" (bend the line); TCB "Bend the
  // line"; ADR-006 section 7.5 (used as the modifier of another figure, never
  // as a line on its own).
  'ecd_bend_line': FigureDefinition(
    definition:
        'A line of dancers bends in the middle, its two halves turning to face each other.',
    description:
        'The ends of the line come forward while the middle hangs back. In English dances it describes how another figure ends, as in up a double and back, bending the line, so it is added to that figure. It takes no time of its own.',
  ),
  // Stewart "Box the Gnat" (the left-hand variant); TCB "Swat the flea";
  // ecd_taxonomy.dart alias `ecd_swat_the_flea` -> ecd_box_the_gnat
  // {hand: left}.
  'ecd_swat_the_flea': FigureDefinition(
    definition:
        'A box the gnat with left hands: two dancers trade places, one turning under the raised hands.',
    description:
        'Usually the role2 turns under the joined left hands while the role1 walks around, and the pair ends facing each other in swapped places. It takes about 4 steps, or 8 when it starts with a balance.',
  ),
  // Stewart "Petronella Turn" (the balance in and out in a ring); TCB
  // "Balance ring"; ecd_taxonomy.dart alias `ecd_balance_ring` -> ecd_balance
  // {who: everyone, formation: ring}.
  'ecd_balance_ring': FigureDefinition(
    definition:
        'Everyone in a ring, hands joined, steps in toward the center and back out together.',
    description:
        'The ring stays where it is while the dancers balance in and out. It takes about 4 steps and often comes right before a petronella or a circle.',
  ),
  // TCB "Hand cast" and "Gate", each of which calls the other very similar;
  // VG "Cast", variation 2 (the assisted cast); ecd_taxonomy.dart alias
  // `ecd_hand_cast` -> ecd_gate, the maintainer's decision of 2026-11-19
  // (ADR-006 section 9.4).
  'ecd_hand_cast': FigureDefinition(
    definition:
        'A cast helped by a neighbor: the casting dancer and the dancer beside them pivot together as a gate.',
    description:
        'The pair keeps near hands, or an arm behind each other, and turns as a gate does: the casting dancer walks forward around the outside while the helper backs up nearly in place. It often finishes a lead down the middle and back. The figure takes the same details as a gate, and the same starting length of 8 steps, though a hand cast into the next place is often danced in 4.',
  ),
};
