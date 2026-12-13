import 'dart:async';

import '../model/formation.dart';

/// The formations in which a four-face-four relationship exists (taxonomy
/// v41, #2907): the four-face-four, and the three-face-three the maintainer's
/// ruling calls a "similar formation". `FormationShape` has no other shape of
/// lines facing lines *(implementer's call; rejected: `grid`, which has no
/// couple travelling with you)*.
const Set<FormationShape> fourFaceFourShapes = {
  FormationShape.fourFaceFour,
  FormationShape.threeFaceThree,
};

/// The zone key [withDanceFormation] sets.
final Object _danceFormationKey = Object();

/// What a reader knows about the formation of the dance a line belongs to.
final class _DanceFormation {
  const _DanceFormation(this.shape, {this.ownWording = false});
  final FormationShape? shape;

  /// The line is the app's own wording ([withOwnWording]), not a source's.
  final bool ownWording;
}

/// Runs [body] with [shape] as the formation of the dance whose lines it
/// reads, so a word whose meaning depends on the formation reads in it
/// ([trailBuddyDancerSet]). A null [shape] is a dance that states none, which
/// reads as no formation at all.
///
/// A zone value rather than a parameter, as the Caller's Box reader's other
/// per-call switches are: the word is read deep inside the shared grammar,
/// under every front-end and recognizer.
R withDanceFormation<R>(FormationShape? shape, R Function() body) =>
    runZoned(body, zoneValues: {_danceFormationKey: _DanceFormation(shape)});

/// Runs [body] reading the app's own wording, in a dance of formation
/// [shape]: what a person types into a figure, or the app's display of a
/// figure read back (free-text entry). There the words "trail buddies" are
/// the `trailBuddies` token's own name, so they read as that token in any
/// formation: the dance's formation decides which tokens the figure editor
/// offers ([offerableDancerSets]), not what typed words mean *(implementer's
/// call; rejected: reading typed words by the dance's formation, which would
/// turn a stored `trailBuddies`, displayed and typed back, into `shadows`)*.
/// The Caller's Box code `TB` is that source's notation, not the app's
/// wording, so a pasted code still reads by [shape].
///
/// Inside a source's own reading ([withDanceFormation], as an importer that
/// reads its lines through free-text entry sets it) the source's formation
/// rule stands, and this changes nothing.
R withOwnWording<R>(FormationShape? shape, R Function() body) =>
    Zone.current[_danceFormationKey] != null
    ? body()
    : runZoned(
        body,
        zoneValues: {
          _danceFormationKey: _DanceFormation(shape, ownWording: true),
        },
      );

/// The dancer set "trail buddy" names in the dance being read (taxonomy v41,
/// #2907, the maintainer's ruling):
///
/// - in a four-face-four or three-face-three ([fourFaceFourShapes]),
///   `trailBuddies`: The Caller's Box's sense, "the opposite gender role
///   person in the couple traveling with you";
/// - in any other stated formation, `shadows`: what the word means in other
///   sources, as The Caller's Box's glossary says;
/// - with no formation stated, or a formation the app records only as
///   `other` (which may be lines facing lines it does not model), none: the
///   line stays as written rather than guessing *(implementer's call;
///   rejected: reading it as `shadows`)*.
///
/// In the app's own wording ([withOwnWording]) the words are always
/// `trailBuddies`; a [code] (`TB`) still reads by the formation. With neither
/// set, as on Re-check of a dance from any source but The Caller's Box, none.
String? trailBuddyDancerSet({bool code = false}) {
  final context = Zone.current[_danceFormationKey] as _DanceFormation?;
  if (context != null && context.ownWording && !code) return 'trailBuddies';
  final shape = context?.shape;
  if (shape == null || shape == FormationShape.other) return null;
  return fourFaceFourShapes.contains(shape) ? 'trailBuddies' : 'shadows';
}

/// How a trail buddy is written, plural first so it reads ahead of the
/// singular. The readers that match whole dancer phrases (the ContraDB
/// wording's subject, a typed `<dancer> <move>`) try these and take the set
/// from [trailBuddyDancerSet]; the shared grammar also reads `trail-buddy`.
const List<String> trailBuddyPhrases = ['trail buddies', 'trail buddy'];
