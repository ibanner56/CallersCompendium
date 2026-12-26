import 'package:compendium_core/compendium_core.dart';

/// The Caller's Box balance-wave lines of survey family T2 (#3023), shared by
/// the import's reading ([shortWaveLines], [longWaveLines], [waveOfTwoLines],
/// pinned in `callersbox_wave_balance_codes_test.dart`) and the parity ratchet
/// across import, typed entry and Re-check (`wave_balance_surfaces_test.dart`),
/// so the two cannot list different lines.
const _unspecified = ParamVocab.unspecified;

/// Short waves: `(<sides code><hand>,<centre code><hand>)`.
const shortWaveLines = <(String, Map<String, Object?>)>[
  (
    'Balance wave of four (SRNL,1R)',
    {'sides': 'sameRoles', 'center': 'ones', 'centerHand': 'right'},
  ),
  (
    'Balance wave of four (SRNR,1CL)',
    {'sides': 'sameRoles', 'center': 'firstCorners', 'centerHand': 'left'},
  ),
  (
    'Balance wave of four (SRNL,2CR)',
    {'sides': 'sameRoles', 'center': 'secondCorners', 'centerHand': 'right'},
  ),
  (
    'Balance wave of four (PL,1CR)',
    {'sides': 'partners', 'center': 'firstCorners', 'centerHand': 'right'},
  ),
];

/// Long waves: who faces in, or a couple holding a hand.
const longWaveLines = <(String, Map<String, Object?>)>[
  ('Balance long wave (twos face in)', {'who': 'twos'}),
  ('Balance long wave (ones face in)', {'who': 'ones'}),
  (
    'Balance long wave (1R)',
    {'whom': 'ones', 'whomHand': 'right', 'who': _unspecified},
  ),
  (
    'Balance long wave (2R)',
    {'whom': 'twos', 'whomHand': 'right', 'who': _unspecified},
  ),
  // Not in the survey's table: a couple's hold with a facing, by the same
  // decoder (the agent's call, noted in docs/design/imports.md).
  (
    'Balance long wave (1R, twos face in)',
    {'whom': 'ones', 'whomHand': 'right', 'who': 'twos'},
  ),
];

/// A wave of two is a balance by that pair with the code's hand (maintainer,
/// 2026-12-13); the line's own words stay as the note.
const waveOfTwoLines = <(String, String, String, String)>[
  ('Balance wave of two (PR)', 'partners', 'right', 'wave of two'),
  ('Balance wave of two (PL)', 'partners', 'left', 'wave of two'),
  (
    'Balance wave of two (P1R, role2s face cw)',
    'partners',
    'right',
    'wave of two; role2s face cw',
  ),
  (
    'Balance wave of two (P1L, role2s face cw)',
    'partners',
    'left',
    'wave of two; role2s face cw',
  ),
  (
    'Balance wave of two (P2L, role2s face cw)',
    'nextPartners',
    'left',
    'wave of two; role2s face cw',
  ),
  (
    'Balance wave of two (P3R, role2s face cw)',
    'thirdPartners',
    'right',
    'wave of two; role2s face cw',
  ),
  ('Balance wave of two (OL)', 'oppositeNeighbors', 'left', 'wave of two'),
  (
    'Balance wave of two (PR, role1s face in)',
    'partners',
    'right',
    'wave of two; role1s face in',
  ),
  (
    'Balance wave of two (PR, ones face out)',
    'partners',
    'right',
    'wave of two; ones face out',
  ),
  (
    'Balance wave of two (PL, twos face ccw)',
    'partners',
    'left',
    'wave of two; twos face ccw',
  ),
];

/// A balance that says more than the wave figure's fields hold: what they do hold is
/// in them, and only the rest is the note (the maintainer, 26 December 2026). Each
/// is in the dance named.
const waveInPartLines = <(String, String, Map<String, Object?>, String?)>[
  // 3691: a contra corner's hand, which no field holds.
  (
    'Balance long wave (1CCR, twos face in)',
    'form_long_waves',
    {'who': 'twos'},
    '1CCR',
  ),
  // 8160 and 8137: a hold with no facing.
  (
    'Balance long wave (NR)',
    'form_long_waves',
    {'whom': 'neighbors', 'whomHand': 'right', 'who': _unspecified},
    null,
  ),
  (
    'Balance long wave (P2L)',
    'form_long_waves',
    {'whom': 'nextPartners', 'whomHand': 'left', 'who': _unspecified},
    null,
  ),
  // 12378: a role's hold, and the same-role neighbor's.
  (
    'Balance long wave (PR,ML)',
    'form_long_waves',
    {
      'whom': 'partners',
      'whomHand': 'right',
      'whom2': 'role1s',
      'who': _unspecified,
    },
    null,
  ),
  (
    'Balance long wave (SRNR,C2L)',
    'form_long_waves',
    {
      'whom': 'sameRoles',
      'whomHand': 'right',
      'whom2': 'opposites',
      'who': _unspecified,
    },
    null,
  ),
  // 12454, 11821 and 187: a dancer the app has no name for.
  (
    'Balance long wave (P0L,P-1R, role2s face in)',
    'form_long_waves',
    {'whom': 'prevPartners', 'whomHand': 'left', 'who': 'role2s'},
    'P-1R',
  ),
  (
    'Balance long wave (P9R,P10L, role2s face in)',
    'form_long_waves',
    {'who': 'role2s'},
    'P9R, P10L',
  ),
  (
    'Balance long wave (NR,N0/N2L, twos face in)',
    'form_long_waves',
    {'whom': 'neighbors', 'whomHand': 'right', 'who': 'twos'},
    'N0/N2L',
  ),
  // 14536: nobody named faces in.
  (
    'Balance long wave (SR, someone face in)',
    'form_long_waves',
    {'whom': 'shadows', 'whomHand': 'right', 'who': _unspecified},
    'someone face in',
  ),
  // 1122, 10246, 10139 and 2357: the first and the second corners.
  (
    'Balance long wave (SRN2R, M1+W2 face in)',
    'form_long_waves',
    {'who': 'firstCorners'},
    'SRN2R',
  ),
  (
    'Balance long wave (SRN1R, W1+M2 face in)',
    'form_long_waves',
    {'who': 'secondCorners'},
    'SRN1R',
  ),
  (
    'Balance long wave (SRNR, role1 one and role2 two face in)',
    'form_long_waves',
    {'whom': 'sameRoles', 'whomHand': 'right', 'who': 'firstCorners'},
    null,
  ),
  (
    'Balance long wave (SRN2L, role2 one and role1 two face in)',
    'form_long_waves',
    {'who': 'secondCorners'},
    'SRN2L',
  ),
  // 11168, 11950, 5236, 16332 and 2941: words in a second bracket.
  (
    'Balance long wave (P1R, role2s face in) (L;R)',
    'form_long_waves',
    {'whom': 'partners', 'whomHand': 'right', 'who': 'role2s'},
    '(L;R)',
  ),
  (
    'Balance wave of four (N2L,MR) (L;R)',
    'form_short_waves',
    {'sides': 'nextNeighbors', 'center': 'role1s', 'centerHand': 'right'},
    '(L;R)',
  ),
  (
    'Balance wave of four (NR,ML) (all facing reverse direction)',
    'form_short_waves',
    {'sides': 'neighbors', 'center': 'role1s', 'centerHand': 'left'},
    'all facing reverse direction',
  ),
  (
    'Balance wave of four (SL,WR) [with N2, shadow]',
    'form_short_waves',
    {'sides': 'shadows', 'center': 'role2s', 'centerHand': 'right'},
    'with N2, shadow',
  ),
  (
    'Balance right diagonal wave of four (N2R,ML) (L;R)',
    'form_short_waves',
    {
      'axis': 'rightDiagonal',
      'sides': 'nextNeighbors',
      'center': 'role1s',
      'centerHand': 'left',
    },
    '(L;R)',
  ),
];

/// A balance in a wave of four whose dancers don't all read: everyone's balance,
/// with the shape and the codes as its note (the maintainer, 25 December 2026),
/// since the app shows a wave of four that doesn't state its centre or its sides
/// with the usual ones.
const waveBalanceNoteLines = <String>[
  // An unknown dancer, `ON2`, a contra corner (dance 2091).
  'Balance wave of four (PL,?R)',
  'Balance wave of four (PR,?L)',
  'Balance wave of four (NR,?L)',
  'Balance wave of four (ON2R,WL)',
  'Balance wave of four (2CCL,1R)',
];

/// What no reading holds yet: the import keeps each as custom text, whole, and
/// typed entry and Re-check give it no wave reading (they read it as the shared
/// grammar always did).
const waveBalanceTextLines = <String>[
  'Balance wave of two (PhR)',
  'Balance wave of two (P0R)',
  'Balance wave of two (P4L)',
  'Balance wave of two (P9R)',
  'Balance wave of two (P-1R)',
  'Balance wave of two (NR)',
  'Balance wave of two (SR)',
  'Balance wave of two (?R)',
  'Balance wave of two (ON2R)',
  'Balance wave of two (PR) (L;R)',
  'Balance wave of two (PR, role2s face sideways)',
  // A shape the move lacks an axis or a name for, and that the balance's note
  // ruling leaves out: its shape is not one the app has *(which shapes those
  // are: agent's call)*.
  'Balance circular wave of four (PR,NL, role1s face in)',
  'Balance circular wave of four (PR,NL, role2s face in)',
  'Balance diagonal wave of four (N1/N2L,1R)',
  'Balance diagonal wave of four (2CCL,1R)',
  'Balance diagonal wave of four (SRNL,1R) [with ones, M2, and N2 W2]',
  // `for all in center`: the 2026-11-23 ruling, re-affirmed 2026-12-11.
  'Balance long wave for all in center',
  'Balance long wave for all in center (PR)',
  // A phantom, or dancers who are not everyone (dances 17266 and 3442).
  'Balance wave of four (Phantom R, phantoms L in center) [with partner]; face '
      'partner',
  '[Ones and twos] Balance wave of four (NL,1R)',
  // A bare balance names nothing but the shape (dances 8160 and 10634).
  'Balance long wave',
  // `TB` names a dancer by the dance's formation, which these records state
  // none of (a stated one reads: see the trail buddy group).
  'Balance wave of two (TBL)',
];
