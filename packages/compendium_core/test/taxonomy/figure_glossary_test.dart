import 'dart:io';

import 'package:compendium_core/compendium_core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../test_package_root.dart';

void main() {
  group('figureGlossaryEntries', () {
    final entries = figureGlossaryEntries(contraTaxonomy);

    test('lists every move and alias except the free-text custom move', () {
      expect(entries.map((e) => e.id), [
        for (final id in contraTaxonomy.moves.keys)
          if (id != customMoveId) id,
        ...contraTaxonomy.aliases.keys,
      ]);
    });

    test('an alias resolves to its target and omits the params it pins', () {
      final seeSaw = entries.singleWhere((e) => e.id == 'see_saw');
      final alias = contraTaxonomy.aliases['see_saw']!;
      expect(seeSaw.isAlias, isTrue);
      expect(seeSaw.targetMoveId, alias.targetMove);
      expect(alias.pinnedParams.keys, isNotEmpty);
      for (final pinned in alias.pinnedParams.keys) {
        expect(seeSaw.params, isNot(contains(pinned)));
      }
      expect(seeSaw.params, [
        for (final k in contraTaxonomy.moves[alias.targetMove]!.params.keys)
          if (!alias.pinnedParams.containsKey(k)) k,
      ]);
    });

    test('a move is its own target and keeps all its params', () {
      final swing = entries.singleWhere((e) => e.id == 'swing');
      expect(swing.isAlias, isFalse);
      expect(swing.params, contraTaxonomy.moves['swing']!.params.keys);
    });

    test('attaches a definition by id, and none when there is none', () {
      const def = FigureDefinition(definition: 'd', description: 'x');
      final withDef = figureGlossaryEntries(
        contraTaxonomy,
        definitions: const {'swing': def},
      );
      expect(withDef.singleWhere((e) => e.id == 'swing').definition, def);
      expect(withDef.singleWhere((e) => e.id == 'chain').definition, isNull);
    });
  });

  test('a taxonomy takes the shipped definitions of its own form', () {
    expect(shippedFigureDefinitions(DanceForm.contra), contraFigureDefinitions);
    expect(shippedFigureDefinitions(DanceForm.ecd), ecdFigureDefinitions);
    // Squares ship none yet, so a square call says it has no definition.
    expect(shippedFigureDefinitions(DanceForm.square), isEmpty);
    final english = figureGlossaryEntries(ecdTaxonomy);
    expect(
      english.singleWhere((e) => e.id == 'ecd_siding').definition,
      ecdFigureDefinitions['ecd_siding'],
    );
    // An alias has its own entry, not its target's.
    expect(
      english.singleWhere((e) => e.id == 'ecd_swat_the_flea').definition,
      ecdFigureDefinitions['ecd_swat_the_flea'],
    );
    expect(
      figureGlossaryEntries(
        contraTaxonomy,
      ).singleWhere((e) => e.id == 'swing').definition,
      contraFigureDefinitions['swing'],
    );
  });

  for (final shipped in _shippedDefinitions) {
    final taxonomy = shipped.taxonomy;
    final definitions = shipped.definitions;

    group('${shipped.name} figure definitions', () {
      final ids = {...taxonomy.moves.keys, ...taxonomy.aliases.keys}
        ..remove(customMoveId);

      test('define only figures the glossary lists', () {
        for (final id in definitions.keys) {
          expect(ids, contains(id), reason: '"$id" is not a glossary figure');
        }
      });

      // Every listed figure ships a definition, so a figure added to the
      // taxonomy has to arrive with one.
      test('define every figure the glossary lists', () {
        expect(ids, isNotEmpty);
        for (final id in ids) {
          expect(
            definitions.keys,
            contains(id),
            reason: '"$id" has no shipped definition',
          );
        }
      });

      test('keep a definition to one short sentence', () {
        for (final MapEntry(key: id, value: def) in definitions.entries) {
          final words = def.definition.trim().split(RegExp(r'\s+')).length;
          expect(words, lessThanOrEqualTo(25), reason: '"$id": $words words');
          expect(
            RegExp(r'[.!?]\s').hasMatch(def.definition.trim()),
            isFalse,
            reason: '"$id" definition is more than one sentence',
          );
        }
      });

      // Shipped text is rendered through the user's dialect, so it must carry
      // the canonical role tokens rather than any dialect's role words, and
      // must not use a term the app flags as discouraged.
      test('use role tokens, never role words or discouraged terms', () {
        for (final MapEntry(key: id, value: def) in definitions.entries) {
          for (final text in [def.definition, def.description]) {
            expect(text.trim(), isNotEmpty, reason: '"$id" has empty text');
            expect(
              offendingWords(text),
              isEmpty,
              reason: '"$id": write role tokens (role1, role2s…) instead',
            );
          }
        }
      });

      // The text is canonical and only becomes role words at display time:
      // under every shipped dialect that names roles, no role token survives
      // rendering (a misspelt token such as "role 2s" would).
      test('every role token translates at display time', () {
        final renderer = FigureRenderer(taxonomy);
        for (final dialect in Dialect.presets.where(
          (d) => d.roles.isNotEmpty,
        )) {
          for (final MapEntry(key: id, value: def) in definitions.entries) {
            for (final text in [def.definition, def.description]) {
              final shown = renderer
                  .renderFreeText(text, dialect)
                  .toLowerCase();
              expect(
                RegExp(r'role\s*[12]').hasMatch(shown),
                isFalse,
                reason: '"$id" under ${dialect.name}: $shown',
              );
            }
          }
        }
      });

      // Stricter than the role-word check above, and over the whole source
      // file, comments included: the shipped text is written for the
      // canonical dialect, so no dialect's role words (not even "follow" as
      // a verb, which a Leads/Follows reader would trip on), no discouraged
      // term and no gendered word appear anywhere in it. A figure's own name
      // ("mad robin") is allowed. Contra's file keeps "lead" out too;
      // English dancing has a figure of that name, so its file may use the
      // word for the figure and the action, but still not "leader".
      test('the source names no role word, even in comments', () async {
        final root = await packageRootPath();
        final source = File(
          p.join(root, 'lib', 'src', 'taxonomy', shipped.sourceFile),
        ).readAsStringSync().toLowerCase().replaceAll('mad robin', ' ');
        final banned = RegExp(
          r"\b(gents?|gentlemen|gentlespoons?|ladies|lady|ladles?|men|women|"
          r"man|woman|male|female|larks?|robins?|ravens?|"
          "${shipped.hasLeadFigure ? '' : 'leads?|leading|led|'}"
          r"leaders?|follows?|following|followed|followers?|gypsy|gyre)\b",
        );
        expect([
          for (final m in banned.allMatches(source)) m.group(0),
        ], isEmpty);
      });
    });
  }

  // The checker the test above runs over the shipped map, exercised on fixed
  // text so it can be seen to fail before any definition ships.
  group('offendingWords', () {
    test('flags role words, discouraged terms and their possessives', () {
      expect(offendingWords('Larks turn robins.'), ['larks', 'robins']);
      expect(offendingWords('The gent swings the lady.'), ['gent', 'lady']);
      expect(
        offendingWords("The robin's right hand goes to the lark's left."),
        ['robin', 'lark'],
      );
      expect(offendingWords("The gent's partner and the ladies' line."), [
        'gent',
        'ladies',
      ]);
      expect(offendingWords('Walk around a gypsy or gyre.'), ['gypsy', 'gyre']);
    });

    test('accepts role tokens, figure names, and lead/follow as verbs', () {
      expect(offendingWords('Role2s cross; the role1s turn them in.'), isEmpty);
      expect(offendingWords("The role1's right hand."), isEmpty);
      expect(offendingWords('Ends in a mad robin.'), isEmpty);
      expect(
        offendingWords('Usually follows a balance; role1s lead role2s in.'),
        isEmpty,
      );
    });
  });
}

/// Each form's shipped definitions, with the taxonomy they describe and the
/// file under `lib/src/taxonomy/` that holds them. A form that gains
/// definitions is added here, and is then held to every rule above.
final _shippedDefinitions =
    <
      ({
        String name,
        Taxonomy taxonomy,
        Map<String, FigureDefinition> definitions,
        String sourceFile,
        bool hasLeadFigure,
      })
    >[
      (
        name: 'contra',
        taxonomy: contraTaxonomy,
        definitions: contraFigureDefinitions,
        sourceFile: 'contra_figure_definitions.dart',
        hasLeadFigure: false,
      ),
      (
        name: 'English',
        taxonomy: ecdTaxonomy,
        definitions: ecdFigureDefinitions,
        sourceFile: 'ecd_figure_definitions.dart',
        hasLeadFigure: true,
      ),
    ];

/// Words in [text] that are a dialect's role word or a discouraged term,
/// lowercased and stripped of a possessive ending.
///
/// "lead(s)" and "follow(s)" are left out: they are the Leads/Follows preset's
/// role words, but also everyday verbs ("a balance usually follows"), and a
/// checker that cannot tell the two apart would reject ordinary prose. Text
/// that uses them as nouns for dancers has to be caught in review.
List<String> offendingWords(String text) {
  const verbs = {'lead', 'leads', 'follow', 'follows'};
  final flagged = <String>{
    for (final d in Dialect.presets)
      for (final term in d.roles.values) ...[term.singular, term.plural],
    ...Dialect.defaultDiscouragedTerms,
  }.map((w) => w.toLowerCase()).where((w) => !verbs.contains(w)).toSet();
  // A role word inside a figure's own name ("mad robin") names the figure,
  // not a dancer. Longest names first, so a long name is removed whole.
  final figureNames = [
    for (final shipped in _shippedDefinitions) ...[
      for (final m in shipped.taxonomy.moves.values)
        m.displayName.toLowerCase(),
      for (final a in shipped.taxonomy.aliases.values)
        a.displayName.toLowerCase(),
    ],
  ]..sort((a, b) => b.length.compareTo(a.length));
  var prose = text.toLowerCase();
  for (final name in figureNames) {
    prose = prose.replaceAll(name, ' ');
  }
  return [
    for (final m in RegExp(r"[a-z][a-z'’-]*").allMatches(prose))
      if (m.group(0)!.replaceFirst(RegExp(r"['’]s?$"), '') case final word
          when flagged.contains(word))
        word,
  ];
}
