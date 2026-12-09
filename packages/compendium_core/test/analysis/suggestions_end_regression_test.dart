import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import 'suggestions_end_fixture.dart';

/// Adding at the end ranks exactly as it did before the scorer learned to
/// rank for a point inside the program (#2344).
///
/// [_pinned] was first printed by the #2343 scorer (main at 6826cf5), before
/// any #2344 change, from the fixture in suggestions_end_fixture.dart: every
/// candidate's place, score and reasons (kind, side, weighted effect), for
/// five variants. A change that alters any of them for the end of the
/// program fails here.
///
/// Reprinted once since, on purpose, when formation balance moved to typical
/// contra shares (duple improper about two thirds, Becket a third, a less
/// common formation once or twice an evening): only formation reasons, and
/// the scores and places they move, changed.
void main() {
  String line(RankedSuggestion s) {
    final reasons = s.reasons
        .map(
          (x) =>
              '${x.kind.name}'
              '${x.neighbor == null ? '' : '/${x.neighbor!.name}'}'
              ':${x.effect.toStringAsFixed(4)}',
        )
        .join(', ');
    return '${s.danceId} ${s.score.toStringAsFixed(4)} | $reasons';
  }

  for (final entry in endFixtureVariants.entries) {
    test('adding at the end ranks as before (${entry.key})', () {
      final ranking = rankSuggestions(entry.value());
      expect([for (final s in ranking.order) line(s)], _pinned[entry.key]);
    });
  }
}

// dart format off
const _pinned = <String, List<String>>{
  'defaults': [
    'c-new-moves 2.6000 | newMoves:1.2000, neverCalledHere:0.9000, fitsCurve:0.5000',
    'c-becket 0.9700 | neverCalledHere:0.9000, fitsCurve:0.5000, sameFormationAsNeighbor/previous:-0.3000, formationCommonTonight:-0.1300',
    'c-overlap 0.1987 | neverCalledHere:0.9000, harderThanCurve:-0.7013',
    'c-no-level 0.0000 | noFactorApplied:0.0000',
    'c-fresh -0.1000 | easierThanCurve:-1.0000, neverCalledHere:0.9000',
    'c-proper -0.1000 | easierThanCurve:-1.0000, neverCalledHere:0.9000',
    'c-square -0.9000 | beatOverlap/previous:-1.8000, neverCalledHere:0.9000',
    'c-triplet -1.6000 | beatOverlap/previous:-3.0000, neverCalledHere:0.9000, fitsCurve:0.5000',
    'c-long-ago -1.6013 | beatOverlap/previous:-1.8000, notCalledHereSince:0.9000, harderThanCurve:-0.7013',
    'c-recent -3.7013 | calledHereRecently:-3.0000, harderThanCurve:-0.7013',
    'c-english 0.0000 | englishNotCovered:0.0000',
    'p-b -20.0000 | alreadyInProgram:-20.0000',
  ],
  'phrase rule': [
    'c-new-moves 2.6000 | newMoves:1.2000, neverCalledHere:0.9000, fitsCurve:0.5000',
    'c-becket 0.9700 | neverCalledHere:0.9000, fitsCurve:0.5000, sameFormationAsNeighbor/previous:-0.3000, formationCommonTonight:-0.1300',
    'c-overlap 0.1987 | neverCalledHere:0.9000, harderThanCurve:-0.7013',
    'c-no-level 0.0000 | noFactorApplied:0.0000',
    'c-fresh -0.1000 | easierThanCurve:-1.0000, neverCalledHere:0.9000',
    'c-proper -0.1000 | easierThanCurve:-1.0000, neverCalledHere:0.9000',
    'c-triplet -0.4000 | phraseOverlap/previous:-1.8000, neverCalledHere:0.9000, fitsCurve:0.5000',
    'c-square -0.9000 | phraseOverlap/previous:-1.8000, neverCalledHere:0.9000',
    'c-long-ago -1.6013 | phraseOverlap/previous:-1.8000, notCalledHereSince:0.9000, harderThanCurve:-0.7013',
    'c-recent -3.7013 | calledHereRecently:-3.0000, harderThanCurve:-0.7013',
    'c-english 0.0000 | englishNotCovered:0.0000',
    'p-b -20.0000 | alreadyInProgram:-20.0000',
  ],
  'even curve, no venue': [
    'c-new-moves 1.7000 | newMoves:1.2000, fitsCurve:0.5000, venueSkippedNoVenue:0.0000',
    'c-becket 0.0700 | fitsCurve:0.5000, sameFormationAsNeighbor/previous:-0.3000, formationCommonTonight:-0.1300, venueSkippedNoVenue:0.0000',
    'c-no-level 0.0000 | noFactorApplied:0.0000, venueSkippedNoVenue:0.0000',
    'c-overlap -1.0000 | harderThanCurve:-1.0000, venueSkippedNoVenue:0.0000',
    'c-fresh -1.0000 | easierThanCurve:-1.0000, venueSkippedNoVenue:0.0000',
    'c-recent -1.0000 | harderThanCurve:-1.0000, venueSkippedNoVenue:0.0000',
    'c-proper -1.0000 | easierThanCurve:-1.0000, venueSkippedNoVenue:0.0000',
    'c-square -1.8000 | beatOverlap/previous:-1.8000, venueSkippedNoVenue:0.0000',
    'c-triplet -2.5000 | beatOverlap/previous:-3.0000, fitsCurve:0.5000, venueSkippedNoVenue:0.0000',
    'c-long-ago -2.8000 | beatOverlap/previous:-1.8000, harderThanCurve:-1.0000, venueSkippedNoVenue:0.0000',
    'c-english 0.0000 | englishNotCovered:0.0000',
    'p-b -20.0000 | alreadyInProgram:-20.0000',
  ],
  'a long evening': [
    'c-becket 1.8000 | neverCalledHere:0.9000, fitsCurve:0.5000, formationBelowTypicalShare:0.4000',
    'c-triplet 1.4000 | neverCalledHere:0.9000, fitsCurve:0.5000',
    'c-square 0.9000 | neverCalledHere:0.9000',
    'c-proper -0.1000 | easierThanCurve:-1.0000, neverCalledHere:0.9000',
    'c-no-level -0.6000 | formationCommonTonight:-0.6000',
    'c-fresh -0.7000 | easierThanCurve:-1.0000, neverCalledHere:0.9000, formationCommonTonight:-0.6000',
    'c-overlap -0.7000 | harderThanCurve:-1.0000, neverCalledHere:0.9000, formationCommonTonight:-0.6000',
    'c-long-ago -0.7000 | harderThanCurve:-1.0000, notCalledHereSince:0.9000, formationCommonTonight:-0.6000',
    'c-new-moves -1.0000 | beatOverlap/previous:-1.8000, neverCalledHere:0.9000, formationCommonTonight:-0.6000, fitsCurve:0.5000',
    'c-recent -4.6000 | calledHereRecently:-3.0000, harderThanCurve:-1.0000, formationCommonTonight:-0.6000',
    'c-english 0.0000 | englishNotCovered:0.0000',
    'p-b -20.0000 | alreadyInProgram:-20.0000',
  ],
  'every factor a lot': [
    'c-new-moves 3.6000 | fitsCurve:1.5000, newMoves:1.2000, neverCalledHere:0.9000',
    'c-becket 1.1100 | fitsCurve:1.5000, sameFormationAsNeighbor/previous:-0.9000, neverCalledHere:0.9000, formationCommonTonight:-0.3900',
    'c-no-level 0.0000 | noFactorApplied:0.0000',
    'c-triplet -0.6000 | beatOverlap/previous:-3.0000, fitsCurve:1.5000, neverCalledHere:0.9000',
    'c-square -0.9000 | beatOverlap/previous:-1.8000, neverCalledHere:0.9000',
    'c-overlap -1.2039 | harderThanCurve:-2.1039, neverCalledHere:0.9000',
    'c-fresh -2.1000 | easierThanCurve:-3.0000, neverCalledHere:0.9000',
    'c-proper -2.1000 | easierThanCurve:-3.0000, neverCalledHere:0.9000',
    'c-long-ago -3.0039 | harderThanCurve:-2.1039, beatOverlap/previous:-1.8000, notCalledHereSince:0.9000',
    'c-recent -5.1039 | calledHereRecently:-3.0000, harderThanCurve:-2.1039',
    'c-english 0.0000 | englishNotCovered:0.0000',
    'p-b -20.0000 | alreadyInProgram:-20.0000',
  ],
};
// dart format on
