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

/// A balance in a long wave or a wave of four whose codes no wave move holds:
/// everyone's balance, with the shape and the codes as its note (the maintainer,
/// 25 December 2026).
const waveBalanceNoteLines = <String>[
  // An unknown dancer, a mixer partner, `ON2`.
  'Balance wave of four (PL,?R)',
  'Balance wave of four (PR,?L)',
  'Balance wave of four (NR,?L)',
  'Balance wave of four (ON2R,WL)',
  'Balance long wave (P9R,P10L, role2s face in)',
  'Balance long wave (P0L,P-1R, role2s face in)',
  // A contra corner (dances 2091 and 3691).
  'Balance wave of four (2CCL,1R)',
  'Balance long wave (1CCR, twos face in)',
  // A role's code is a wave's centre, never a hold along the side.
  'Balance long wave (PR,WL)',
  'Balance long wave (PR,ML)',
  // `SRN` is read as a wave of four's sides only.
  'Balance long wave (SRNR,C2L)',
  // A second parenthetical.
  'Balance wave of four (N2L,MR) (L;R)',
  'Balance long wave (P1R, role2s face in) (L;R)',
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
