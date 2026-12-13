import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// `danceBodyBeatsPerBarForTwins` reads a dance body's bar the way a save of
/// the dance the archive codec decodes from that body reads it
/// (`danceBeatsPerBarForTwins`), so dedupe and sync's tie rule compare
/// figures as a save stores them (ADR-010 §4.6).
void main() {
  Map<String, Object?> baseBody(DanceForm form) {
    final root = archiveToJson(
      CompendiumArchive(
        exportedAt: DateTime.utc(2026),
        dances: [
          Dance(
            id: 'd1',
            title: 'Test',
            form: form,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        ],
      ),
    );
    return Map.of(
      (root['dances']! as List<Object?>).single! as Map<String, Object?>,
    );
  }

  /// The dance the archive codec decodes from [body], or null when it
  /// refuses it.
  Dance? decoded(Map<String, Object?> body) {
    final root = archiveToJson(
      CompendiumArchive(exportedAt: DateTime.utc(2026)),
    )..['dances'] = [body];
    final dances = archiveFromJson(root).archive.dances;
    return dances.isEmpty ? null : dances.single;
  }

  // A meter of 104 characters: cut to kMaxMusicLabelLength it states 3/4;
  // whole, it names two meters and so states none.
  final longMeter = '${'x' * 96} 3/4 2/4';

  // Each case: the dance's form, the body's keys, and the bar both read.
  final cases = <String, (DanceForm, Map<String, Object?>, int?)>{
    'beatsPerBar stated in range': (
      DanceForm.ecd,
      {'meter': '4/4', 'beatsPerBar': 3},
      3,
    ),
    'beatsPerBar 0': (DanceForm.ecd, {'meter': '3/4', 'beatsPerBar': 0}, 3),
    'beatsPerBar out of range': (
      DanceForm.ecd,
      {'meter': '3/4', 'beatsPerBar': 13},
      3,
    ),
    'beatsPerBar not an int': (
      DanceForm.ecd,
      {'meter': '3/4', 'beatsPerBar': '3'},
      null,
    ),
    'beatsPerBar a double': (
      DanceForm.ecd,
      {'meter': '3/4', 'beatsPerBar': 3.0},
      null,
    ),
    'phraseStructure 4*8*3': (DanceForm.ecd, {'phraseStructure': '4*8*3'}, 3),
    'mixed-meter structure': (
      DanceForm.ecd,
      {'phraseStructure': '2*8*3 + 2*8*2', 'meter': '3/4'},
      null,
    ),
    'a meter longer than kMaxMusicLabelLength': (
      DanceForm.ecd,
      {'meter': longMeter},
      3,
    ),
    'a meter needing sanitising': (DanceForm.ecd, {'meter': '3\u200B/4'}, 3),
    'missing keys': (DanceForm.ecd, {}, 2),
    'form contra, with a meter and beatsPerBar': (
      DanceForm.contra,
      {'meter': '3/4', 'beatsPerBar': 3},
      null,
    ),
  };

  test('controls: the long meter is past the cap, and its cut matters; the '
      'unsanitised meter states none', () {
    expect(ecdBeatsPerBar('3\u200B/4').stated, isFalse);
    expect(longMeter.length, greaterThan(kMaxMusicLabelLength));
    expect(
      ecdBeatsPerBar(longMeter.substring(0, kMaxMusicLabelLength)).stated,
      isTrue,
    );
    expect(ecdBeatsPerBar(longMeter).stated, isFalse);
  });

  for (final MapEntry(key: name, value: (form, overrides, expected))
      in cases.entries) {
    test('agrees with the decoded dance: $name', () {
      final body = {...baseBody(form), ...overrides};
      for (final key in ['meter', 'phraseStructure', 'beatsPerBar']) {
        if (!overrides.containsKey(key)) body.remove(key);
      }
      final dance = decoded(body);
      final fromBody = danceBodyBeatsPerBarForTwins(body, form);
      if (dance == null) {
        expect(fromBody, isNull, reason: 'the codec refuses this body');
      } else {
        expect(dance.form, form, reason: 'control');
        expect(fromBody, danceBeatsPerBarForTwins(dance));
      }
      // Pinned, so a case cannot agree by both sides going wrong together.
      expect(fromBody, expected);
    });
  }
}
