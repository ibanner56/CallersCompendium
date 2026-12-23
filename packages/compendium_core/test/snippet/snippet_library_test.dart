import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

void main() {
  group('WalkthroughSnippetLibrary', () {
    test('withSnippet stores and resolves by signature', () {
      final lib = WalkthroughSnippetLibrary.empty.withSnippet(
        'swing(who=partners)',
        'Swing your partner.',
      );
      expect(lib.resolve('swing(who=partners)'), 'Swing your partner.');
      expect(lib.resolve('unknown'), isNull);
      expect(lib.resolve(null), isNull);
    });

    test('blank text removes the entry', () {
      final lib = WalkthroughSnippetLibrary.empty
          .withSnippet('a', 'text')
          .withSnippet('a', '   ');
      expect(lib.contains('a'), isFalse);
      expect(lib.isEmpty, isTrue);
    });

    test('soft-clamps overly long snippet text', () {
      final long = 'x' * (kMaxWalkthroughSnippetLength + 500);
      final lib = WalkthroughSnippetLibrary.empty.withSnippet('a', long);
      expect(lib.resolve('a')!.length, kMaxWalkthroughSnippetLength);
    });

    test('is immutable — withSnippet returns a new instance', () {
      final base = WalkthroughSnippetLibrary.empty;
      final next = base.withSnippet('a', 'text');
      expect(base.isEmpty, isTrue);
      expect(next.contains('a'), isTrue);
      expect(identical(base, next), isFalse);
    });

    test('caps entry count on ingest, keeping first sorted keys', () {
      final raw = <String, String>{
        for (var i = 0; i < kMaxSnippetLibraryEntries + 10; i++)
          i.toString().padLeft(6, '0'): 'snippet $i',
      };
      final lib = WalkthroughSnippetLibrary.fromJson({'snippets': raw});
      expect(lib.length, kMaxSnippetLibraryEntries);
      expect(lib.contains('000000'), isTrue);
    });

    test('caps conflict keys and values on ingest', () {
      final lib = WalkthroughSnippetLibrary.fromJson({
        'snippets': {'a': 'selected'},
        'conflicts': {
          for (var i = 0; i < kMaxSnippetLibraryEntries + 10; i++)
            'key-$i': [
              for (var j = 0; j < kMaxSnippetConflictValues + 10; j++)
                'value-$j',
            ],
        },
      });
      expect(lib.conflicts.length, kMaxSnippetLibraryEntries);
      expect(lib.conflicts['key-0']!.length, kMaxSnippetConflictValues);
    });

    test('withSnippet ignores a new key past the cap but allows updates', () {
      final raw = <String, String>{
        for (var i = 0; i < kMaxSnippetLibraryEntries; i++)
          i.toString().padLeft(6, '0'): 'snippet $i',
      };
      final full = WalkthroughSnippetLibrary.fromJson({'snippets': raw});
      final withNew = full.withSnippet('zzz-new', 'text');
      expect(withNew.contains('zzz-new'), isFalse);
      expect(withNew.length, kMaxSnippetLibraryEntries);
      final updated = full.withSnippet('000000', 'changed');
      expect(updated.resolve('000000'), 'changed');
    });

    test('JSON round-trip preserves entries', () {
      final lib = WalkthroughSnippetLibrary.empty
          .withSnippet('swing(who=partners)', 'Swing your partner.')
          .withSnippet('allemande(hand=left,turn=1.5,who=neighbors)', 'Alle.');
      final restored = WalkthroughSnippetLibrary.fromJson(lib.toJson());
      expect(restored, lib);
    });

    test('v1 signature collisions retain the selected and losing values', () {
      final lib = WalkthroughSnippetLibrary.fromJson({
        'version': 1,
        'snippets': {
          'allemande(hand=left,turn=1)': 'Zed wording',
          'allemande(hand=left,travel=1)': 'Alpha wording',
        },
      });
      expect(lib.resolve('allemande(hand=left,travel=1)'), 'Alpha wording');
      expect(
        lib.conflicts['allemande(hand=left,travel=1)'],
        containsAll(<String>['Zed wording', 'Alpha wording']),
      );
      expect(
        WalkthroughSnippetLibrary.fromJson(lib.toJson()).conflicts,
        lib.conflicts,
      );
    });

    test('fromJson is tolerant of malformed input', () {
      expect(WalkthroughSnippetLibrary.fromJson({}), isEmpty);
      expect(
        WalkthroughSnippetLibrary.fromJson({'snippets': 'not a map'}),
        isEmpty,
      );
      final lib = WalkthroughSnippetLibrary.fromJson({
        'snippets': {'a': 'ok', 'b': 42, 'c': '  ', 'd': null},
      });
      expect(lib.length, 1);
      expect(lib.resolve('a'), 'ok');
    });

    test('sanitizes control/bidi spoofing chars on ingest (OWASP)', () {
      // A hostile backup blob with an embedded control byte + RLO override.
      final lib = WalkthroughSnippetLibrary.fromJson({
        'snippets': {'swing(who=partners)': 'Swing\u0007 them.\u202E'},
      });
      expect(lib.resolve('swing(who=partners)'), 'Swing them.');
      // Legitimate newlines survive.
      final multiline = WalkthroughSnippetLibrary.empty.withSnippet(
        'a',
        'line1\nline2',
      );
      expect(multiline.resolve('a'), 'line1\nline2');
      // A snippet that is nothing but spoofing chars is dropped entirely.
      final blanked = WalkthroughSnippetLibrary.empty.withSnippet(
        'b',
        '\u202E\u200B',
      );
      expect(blanked.contains('b'), isFalse);
    });

    test('dropsConflicts says whether the limits cut any version, not counting '
        'blank ones or repeats', () {
      WalkthroughSnippetLibrary holding(Map<String, List<String>> conflicts) =>
          WalkthroughSnippetLibrary(const {}, conflicts: conflicts);
      final fullKeys = {
        for (var i = 0; i < kMaxSnippetLibraryEntries; i++) 'key-$i': ['A'],
      };
      final fullValues = [
        for (var i = 0; i < kMaxSnippetConflictValues; i++) 'version $i',
      ];

      expect(
        holding({
          ...fullKeys,
          'z': [' '],
        }).dropsConflicts,
        isFalse,
      );
      expect(
        holding({
          ...fullKeys,
          'z': ['A'],
        }).dropsConflicts,
        isTrue,
      );
      expect(
        holding({
          'a': [...fullValues, 'version 0', ' '],
        }).dropsConflicts,
        isFalse,
      );
      expect(
        holding({
          'a': [...fullValues, 'more'],
        }).dropsConflicts,
        isTrue,
      );
    });
  });
}
