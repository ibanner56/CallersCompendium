// The Settings search index and its matching (Ctrl/Cmd-F on the Settings tab).
// The shell-level routing lives in `desktop_shortcuts_test.dart`; these tests
// pin the index's coverage and the matching rules.
import 'dart:convert';
import 'dart:io';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/date_format_scope.dart';
import 'package:compendium_app/src/data/regional_formats.dart';
import 'package:compendium_app/src/screens/settings/settings_search.dart';
import 'package:compendium_app/src/screens/settings/settings_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppLocalizations l10n;
  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('settingsSearchIndex', () {
    test('has a unique id per entry', () {
      final ids = settingsSearchIndex.map((e) => e.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('lists its entries in section (sidebar) order', () {
      // The index documents its order as section order, and `searchSettings`
      // returns results in index order without sorting, so a block sitting in
      // the wrong place reorders every result list it appears in. Checking the
      // whole index (not one query) means a block moved out of place fails
      // whichever sections its entries share a query with.
      final sections = [for (final entry in settingsSearchIndex) entry.section];
      for (var i = 1; i < sections.length; i++) {
        expect(
          sections[i].index,
          greaterThanOrEqualTo(sections[i - 1].index),
          reason:
              'entry #$i (${settingsSearchIndex[i].id}) is in '
              'SettingsSection.${sections[i].name}, which comes before the '
              'previous entry\'s SettingsSection.${sections[i - 1].name} in '
              'the sidebar',
        );
      }
    });

    test('covers every Settings section', () {
      for (final section in SettingsSection.values) {
        expect(
          settingsSearchIndex.where((entry) => entry.section == section),
          isNotEmpty,
          reason:
              'SettingsSection.${section.name} has settings but no search '
              'entry, so Ctrl/Cmd-F cannot find them',
        );
      }
    });

    test('covers every row title the Settings panes show', () {
      // The index is hand-maintained (see [settingsSearchIndex]), and it has
      // drifted each time a row was added or moved. This reads every pane's
      // source and fails on a `title:` row title that is neither indexed nor
      // named in [_notIndexed], so a new row of that shape is indexed or
      // excused on purpose, and on an indexed key no pane shows.
      final indexed = _indexedKeys();
      expect(
        indexed,
        hasLength(settingsSearchIndex.length),
        reason: 'every entry should name one ARB key as `(l) => l.key`',
      );
      final keys = <String>{
        for (final file in _paneSources())
          for (final match in _rowTitle.allMatches(file.readAsStringSync()))
            if (match.group(1) == null) match.group(2)!,
      };
      expect(keys, isNotEmpty, reason: 'the pane sources were not found');
      final missing = [
        for (final key in keys)
          if (!indexed.contains(key) && !_notIndexed.containsKey(key)) key,
      ]..sort();
      expect(
        missing,
        isEmpty,
        reason:
            'These row titles appear in a Settings pane but not in '
            'settingsSearchIndex: index each one, or add it to _notIndexed '
            'with the reason it is not a setting a user would search for',
      );
      // The other direction: an entry whose row is gone, or whose title is
      // not a `title:` (a heading, a field label, a button), still has to
      // name a key some pane shows.
      final paneText = [
        for (final file in _paneSources()) file.readAsStringSync(),
      ].join('\n');
      final gone = [
        for (final key in indexed)
          if (!paneText.contains('l10n.$key')) key,
      ]..sort();
      expect(
        gone,
        isEmpty,
        reason: 'settingsSearchIndex names keys no Settings pane shows',
      );
      final stale = [
        for (final key in _notIndexed.keys)
          if (!keys.contains(key)) key,
      ]..sort();
      expect(
        stale,
        isEmpty,
        reason:
            'no pane shows these titles any more: drop them from '
            '_notIndexed',
      );
    });

    test('every entry resolves to a non-empty title', () {
      for (final entry in settingsSearchIndex) {
        expect(entry.label(l10n).trim(), isNotEmpty, reason: entry.id);
      }
    });
  });

  test('"translate" and "email" find Correct a translation', () {
    for (final query in ['translate', 'email']) {
      expect(
        searchSettings(l10n, query: query).map((e) => e.id),
        contains('general.translationFeedback'),
        reason: query,
      );
    }
  });

  group('resultSubtitle', () {
    SettingsSearchEntry entry(String id) =>
        settingsSearchIndex.singleWhere((e) => e.id == id);

    test(
      'names the group where a label is shared, as the maintainer wrote it',
      () {
        expect(resultSubtitle(l10n, entry('collection.cardAuthors')), (
          shown: 'Collection \u25B8 Collection card fields',
          spoken: 'Collection, Collection card fields',
        ));
        expect(
          resultSubtitle(
            l10n,
            entry('collection.cardAuthors'),
            direction: TextDirection.rtl,
          ).shown,
          'Collection \u25C2 Collection card fields',
        );
      },
    );

    test('names only the section where the label is not shared', () {
      expect(resultSubtitle(l10n, entry('collection.sortIgnoreArticles')), (
        shown: 'Collection',
        spoken: 'Collection',
      ));
    });

    test('tells the two Custom Figures settings apart by the manager\'s '
        'subtitle', () {
      expect(
        resultSubtitle(l10n, entry('glossary.showCustomFigures')).shown,
        'Glossary & custom figures',
      );
      expect(
        resultSubtitle(l10n, entry('glossary.manageCustomFigures')).shown,
        'Glossary & custom figures \u25B8 Add, edit and delete your own '
        'figures.',
      );
    });

    for (final locale in AppLocalizations.supportedLocales) {
      test('no two results of any query read alike, by text or by '
          'screen-reader label (${locale.languageCode})', () async {
        final loaded = await AppLocalizations.delegate.load(locale);
        // Every query a caller can type: a section's name, a row's title, a
        // keyword. Visibility is ignored, which is the stricter reading.
        final queries = <String>{
          for (final section in SettingsSection.values)
            settingsSectionLabelOf(loaded, section),
          for (final e in settingsSearchIndex) ...[
            e.label(loaded),
            ...e.keywords,
            ...e.aliasesFor(loaded),
          ],
        };
        final collisions = <String>[];
        for (final query in queries) {
          final seen = <String, String>{};
          for (final e in searchSettings(loaded, query: query)) {
            final sub = resultSubtitle(loaded, e);
            for (final read in [
              'text: ${e.label(loaded)} / ${sub.shown}',
              'spoken: ${e.label(loaded)}\n${sub.spoken}',
            ]) {
              final other = seen[read];
              if (other != null) {
                collisions.add('"$query": ${e.id} and $other read "$read"');
              }
              seen[read] = e.id;
            }
          }
        }
        expect(collisions, isEmpty);
      });
    }

    test('the spoken label never carries the arrow', () {
      for (final e in settingsSearchIndex) {
        expect(resultSubtitle(l10n, e).spoken, isNot(contains('\u25B8')));
      }
    });
  });

  group('visibility', () {
    SettingsSearchEntry entry(String id) =>
        settingsSearchIndex.singleWhere((e) => e.id == id);

    Future<bool> visibleUnder(
      WidgetTester tester,
      DateFormatSetting setting,
      String id,
    ) async {
      final notifier = ValueNotifier(setting);
      addTearDown(notifier.dispose);
      late bool visible;
      await tester.pumpWidget(
        DateFormatScope(
          notifier: notifier,
          child: Builder(
            builder: (context) {
              visible = entry(id).isVisible(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return visible;
    }

    testWidgets('the custom date pattern is offered only while Date format is '
        'Custom', (tester) async {
      // General builds the pattern field only for Custom.
      expect(
        await visibleUnder(
          tester,
          const DateFormatSetting(
            DateFormatPref.custom,
            customPattern: 'yyyy-MM-dd',
          ),
          'general.customDatePattern',
        ),
        isTrue,
      );
      expect(
        await visibleUnder(
          tester,
          DateFormatSetting.system,
          'general.customDatePattern',
        ),
        isFalse,
      );
    });

    testWidgets('the navigation rows are offered only on a desktop', (
      tester,
    ) async {
      // Appearance builds its Navigation rows only on a desktop platform.
      Future<bool> visibleOn(TargetPlatform platform, String id) async {
        late bool visible;
        await tester.pumpWidget(
          Theme(
            data: ThemeData(platform: platform),
            child: Builder(
              builder: (context) {
                visible = entry(id).isVisible(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        return visible;
      }

      for (final id in [
        'appearance.horizontalTopNav',
        'appearance.topNavSize',
      ]) {
        for (final platform in TargetPlatform.values) {
          expect(await visibleOn(platform, id), switch (platform) {
            TargetPlatform.windows ||
            TargetPlatform.macOS ||
            TargetPlatform.linux => isTrue,
            _ => isFalse,
          }, reason: '$id on ${platform.name}');
        }
      }
    });
  });

  group('searchSettings', () {
    List<String> idsFor(String query) => [
      for (final entry in searchSettings(l10n, query: query)) entry.id,
    ];

    test('finds a setting by the name shown on its row', () {
      expect(idsFor('Reduce motion'), contains('general.reduceMotion'));
    });

    test('finds a setting by a synonym it does not display', () {
      expect(idsFor('dark mode'), contains('appearance.theme'));
      expect(idsFor('autosave'), contains('program.autoCommit'));
    });

    for (final query in [
      'row',
      'dance row',
      'dance rows',
      'list details',
      '  DANCE ROW  ',
      'card',
      'list fields',
    ]) {
      test('"$query" finds Collection card fields exactly once', () {
        expect(idsFor(query).where((id) => id == 'collection.cardFields'), [
          'collection.cardFields',
        ]);
      });
    }

    test('bounded guide vocabulary keeps its existing destinations', () {
      for (final (query, id) in [
        ('Times called', 'collection.cardCalledCount'),
        ('Custom fields', 'collection.cardCustomFields'),
        ('next dance', 'experimental.suggestions'),
        ('difficulty curve', 'experimental.suggestionWeights'),
      ]) {
        expect(idsFor(query), contains(id), reason: query);
      }
    });

    test('finds settings by their section name', () {
      final diagnostics = idsFor('Diagnostics');
      expect(diagnostics, contains('diagnostics.clearLog'));
      expect(diagnostics, contains('diagnostics.fullDetail'));
    });

    test('finds Experimental\'s Calling cards and Developer options rows', () {
      expect(idsFor('calling cards'), contains('experimental.callingCards'));
      expect(idsFor('Card size'), contains('experimental.callingCardSize'));
      expect(
        idsFor('Several cards to a page'),
        contains('experimental.callingCardSheets'),
      );
      expect(
        idsFor('Landscape'),
        contains('experimental.callingCardLandscape'),
      );
      expect(idsFor('Card layout'), contains('experimental.callingCardLayout'));
      expect(
        idsFor('Reset database'),
        contains('experimental.developerResetDatabase'),
      );
    });

    test('finds the rows in the Collection and Glossary sections', () {
      expect(idsFor('Tags'), contains('collection.tags'));
      expect(idsFor('Saved searches'), contains('collection.savedSearches'));
      // Moved from Defaults, after Saved searches: each header and its
      // card and share rows are indexed under Collection, so the result opens
      // there. The filter checkboxes are not indexed; only the header is.
      expect(
        idsFor('Collection card fields'),
        contains('collection.cardFields'),
      );
      expect(idsFor('Shared dance fields'), contains('collection.shareFields'));
      expect(idsFor('Collection filters'), contains('collection.filters'));
      for (final id in [
        'collection.cardFields',
        'collection.shareFields',
        'collection.filters',
      ]) {
        expect(
          settingsSearchIndex.singleWhere((e) => e.id == id).section,
          SettingsSection.collection,
          reason: id,
        );
      }
      const movedRowKeys = [
        'collection-tile-field-',
        'collection-share-field-',
      ];
      final movedRows = [
        for (final entry in settingsSearchIndex)
          if (movedRowKeys.any((p) => entry.rowKey?.startsWith(p) ?? false))
            entry,
      ];
      expect(movedRows, isNotEmpty);
      // The index lists entries in the order they are shown, so the moved
      // rows must come after Saved searches, within Collection. The heading
      // rows are found by key, so a saved search with the same name can never
      // stand in for them.
      expect(
        {
          for (final id in [
            'collection.cardFields',
            'collection.shareFields',
            'collection.filters',
          ])
            id: settingsSearchIndex.singleWhere((e) => e.id == id).rowKey,
        },
        {
          'collection.cardFields': 'collection-card-fields-header',
          'collection.shareFields': 'collection-share-fields-header',
          'collection.filters': 'collection-filters-header',
        },
      );
      final order = [for (final entry in settingsSearchIndex) entry.id];
      final savedAt = order.indexOf('collection.savedSearches');
      for (final entry in movedRows) {
        expect(
          order.indexOf(entry.id),
          greaterThan(savedAt),
          reason: '${entry.id} must follow collection.savedSearches',
        );
      }
      expect([
        for (final entry in movedRows)
          if (entry.section != SettingsSection.collection) entry.id,
      ], isEmpty);
      expect(idsFor('Show glossary'), contains('glossary.showGlossary'));
    });

    for (final locale in ['en', 'de']) {
      test(
        'finds Figure counts and each form by their $locale labels',
        () async {
          final localized = await AppLocalizations.delegate.load(
            Locale(locale),
          );
          for (final (label, id) in [
            (
              localized.settingsFigureCountFormatHeader,
              'collection.figureCounts',
            ),
            (localized.commonDanceFormContra, 'collection.figureCountsContra'),
            (localized.commonDanceFormSquare, 'collection.figureCountsSquare'),
            (localized.commonDanceFormEcd, 'collection.figureCountsEcd'),
          ]) {
            expect(
              searchSettings(localized, query: label).map((entry) => entry.id),
              contains(id),
              reason: '$locale: $label',
            );
          }
        },
      );
    }

    test('finds Device Sync\'s rows, in their own section', () {
      expect(idsFor('sync'), contains('deviceSync.enable'));
      expect(idsFor('disconnect'), contains('deviceSync.disconnect'));
      expect(idsFor('Sync now'), contains('deviceSync.now'));
      expect(idsFor('Other devices'), contains('deviceSync.devices'));
      // The section's own name lists its rows, as for any section.
      expect(idsFor('Device Sync'), contains('deviceSync.wifiOnly'));
      expect(
        settingsSearchIndex
            .where((e) => e.id.startsWith('deviceSync.'))
            .map((e) => e.section)
            .toSet(),
        {SettingsSection.deviceSync},
      );
    });

    test('lists results in sidebar order', () {
      // "share" matches Program, Defaults and Diagnostics, whose sidebar order
      // is the opposite of the order the blocks used to sit in.
      final sections = [
        for (final entry in searchSettings(l10n, query: 'share'))
          entry.section.index,
      ];
      expect(sections, isNotEmpty);
      expect(
        sections,
        orderedEquals([...sections]..sort()),
        reason: 'results must follow the sidebar, as the index says they do',
      );
    });

    test('finds Check choreography by its group\'s heading', () {
      expect(
        idsFor(l10n.settingsExperimentalCheckChoreographyHeader),
        contains('experimental.checkChoreography'),
      );
    });

    // These four rows were the Language & region section, whose name matched
    // "region"; they now sit in General, so the words are theirs.
    test('"region" and "regional" still find the language and format rows', () {
      for (final query in ['region', 'regional']) {
        expect(
          idsFor(query),
          containsAll([
            'general.appLanguage',
            'general.dateFormat',
            'general.firstDayOfWeek',
          ]),
          reason: query,
        );
      }
    });

    test('is case-insensitive and ignores surrounding spaces', () {
      expect(idsFor('  reduce MOTION '), contains('general.reduceMotion'));
    });

    test('an empty query lists nothing (the normal navigation stays)', () {
      expect(searchSettings(l10n, query: ''), isEmpty);
      expect(searchSettings(l10n, query: '   '), isEmpty);
    });

    test('a query with no match returns nothing', () {
      expect(searchSettings(l10n, query: 'zzzzz-not-a-setting'), isEmpty);
    });

    // #3122 F16: the caller's own words find the setting.
    test('a longer form of a word finds the setting ("performance")', () {
      // "perform" is a keyword of the Perform rows; the query only contained
      // it, so a substring match found nothing.
      expect(idsFor('performance'), contains('program.autoSizePerform'));
      expect(idsFor('performance timer'), contains('program.performTimer'));
      expect(idsFor('colours'), contains('appearance.formationColours'));
    });

    test('a short word does not stand in for a longer query word', () {
      // The stem rule needs four letters, so "key" (a keyword of Share music)
      // does not answer "keyboard".
      expect(idsFor('keyboard'), isNot(contains('collection.shareMusic')));
    });

    test('role names and dialect presets lead to the dialect list', () {
      for (final query in [
        'larks',
        'Robins',
        'leads',
        'follows',
        'role names',
        'roles',
        'preset',
        'active dialect',
      ]) {
        expect(idsFor(query), contains('dialect.library'), reason: query);
      }
    });

    test(
      '"gents" and "ladies" are search-only aliases of the dialect list',
      () {
        expect(idsFor('gents'), ['dialect.library']);
        expect(idsFor('ladies'), ['dialect.library']);
      },
    );

    test('text-size words find the settings that size text', () {
      for (final query in ['text size', 'font size', 'bigger text']) {
        expect(
          idsFor(query),
          containsAll([
            'program.autoSizePerform',
            'experimental.callingCardLayout',
          ]),
          reason: query,
        );
      }
    });

    test('Import is found by the sources it reads, not only JSON', () {
      for (final query in [
        'csv',
        'spreadsheet',
        "caller's box",
        'callers box',
        'contradb',
        'caller\'s companion',
        'dance organiser',
        'markdown',
      ]) {
        expect(idsFor(query), contains('general.importDances'), reason: query);
      }
    });

    test('the Import subtitle names more than the JSON file', () {
      final subtitle = l10n.settingsGeneralImportDancesSubtitle;
      expect(subtitle, contains("The Caller's Box"));
      expect(subtitle, contains('spreadsheet'));
    });

    test('aliases are localized: each language finds the dialect list by its '
        'own alias', () async {
      for (final locale in AppLocalizations.supportedLocales) {
        final local = await AppLocalizations.delegate.load(locale);
        final entry = settingsSearchIndex.singleWhere(
          (e) => e.id == 'dialect.library',
        );
        final aliases = entry.aliasesFor(local);
        expect(aliases, isNotEmpty, reason: '$locale');
        for (final alias in aliases) {
          expect(
            [for (final e in searchSettings(local, query: alias)) e.id],
            contains('dialect.library'),
            reason: '$locale "$alias"',
          );
        }
      }
    });
  });

  // The guide promises the English words work in every app language
  // (docs/user/settings.md, Finding settings).
  test(
    'every language finds the dialect list by the English role words',
    () async {
      for (final locale in AppLocalizations.supportedLocales) {
        final local = await AppLocalizations.delegate.load(locale);
        for (final query in [
          'larks',
          'robins',
          'leads',
          'follows',
          'role names',
          'roles',
        ]) {
          expect(
            [for (final e in searchSettings(local, query: query)) e.id],
            contains('dialect.library'),
            reason: '$locale "$query"',
          );
        }
      }
    },
  );

  test('"gents" and "ladies" appear in no visible English string', () {
    // They are search-only aliases (#3122, maintainer): the only ARB values
    // that may hold them are the search alias lists, which no widget shows.
    final arb =
        jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
            as Map<String, dynamic>;
    final word = RegExp(r'\b(gents?|gentlemen|ladies)\b', caseSensitive: false);
    final holders = [
      for (final MapEntry(:key, :value) in arb.entries)
        if (!key.startsWith('@') && value is String && word.hasMatch(value))
          key,
    ];
    expect(holders, ['settingsSearchAliasesDialects']);
    // And no source file reads that key except the search index.
    final readers = [
      for (final file in Directory('lib/src').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            file.readAsStringSync().contains('settingsSearchAliasesDialects'))
          file.path,
    ];
    expect(readers, ['lib/src/screens/settings/settings_search.dart']);
  });
}

/// The ARB key of each index entry's label, read from the index's source: a
/// label is a closure, so the key cannot be read back at runtime.
List<String> _indexedKeys() => [
  // An `aliases:`, `heading:` or `detail:` closure names a search-only list, a
  // group's heading or a subtitle, not a label.
  for (final match
      in RegExp(
        r'(?<!aliases: )(?<!heading: )(?<!detail: )\(l\) => l\.(\w+)',
      ).allMatches(
        File(
          'lib/src/screens/settings/settings_search.dart',
        ).readAsStringSync(),
      ))
    match.group(1)!,
];

/// The source of every Settings pane: each `*_section.dart` under
/// `screens/settings/` but the section enum, plus the row widgets a pane
/// embeds from a file of another name.
List<File> _paneSources() {
  final dir = Directory('lib/src/screens/settings');
  return [
    for (final entity in dir.listSync())
      if (entity is File &&
          entity.path.endsWith('_section.dart') &&
          !entity.path.endsWith('settings_section.dart'))
        entity,
    // Embedded in General, Program, Experimental and Defaults respectively.
    File('${dir.path}/regional_settings_tiles.dart'),
    File('${dir.path}/calendar_settings_tiles.dart'),
    File('${dir.path}/suggestion_settings_screen.dart'),
    File('${dir.path}/program_templates_screen.dart'),
  ];
}

/// A row's `title:`, as a `Text(l10n.key)` or a bare `l10n.key`; group 1 is
/// set when it is a [SectionHeader]'s, which heads a group rather than naming
/// a setting.
final _rowTitle = RegExp(
  r'(SectionHeader\(\s*)?\btitle:\s*(?:Text\(\s*)?l10n\.(\w+)',
);

/// Row titles in the pane sources that are deliberately not indexed, and why.
const _notIndexed = <String, String>{
  'appBootstrapEmailLink':
      'the email alternative to Correct a translation, the row above it',
  // Group headings: the rows under them are indexed, with the heading's
  // words among their keywords.
  'settingsExperimentalRepertoireHeader': 'collapsible group heading',
  'settingsExperimentalCheckChoreographyHeader': 'collapsible group heading',
  'settingsSuggestionsHeader': 'collapsible group heading',
  'settingsExperimentalEventRulesHeader': 'collapsible group heading',
  'settingsExperimentalSeriesHeader': 'collapsible group heading',
  'settingsCallingCardsHeader': 'collapsible group heading',
  'settingsDeveloperOptionsHeader': 'collapsible group heading',
  // Status rows and placeholders, not settings.
  'settingsSavedSearchesEmpty': 'placeholder while no search is saved',
  'savedSearchUnreadableItem': 'a damaged saved search, listed for repair',
  'settingsUpdatesDownloadingTitle': 'progress of a download in flight',
  'settingsUpdatesVerifyingTitle': 'progress of a download in flight',
  'settingsUpdatesHandoffTitle': 'progress of a download in flight',
  'settingsUpdatesMacosReadyTitle': 'state of a finished download',
  'settingsUpdatesCompletedTitle': 'state of a finished download',
  'diagnosticsReadFailedTitle': 'error state of the log list',
  'diagnosticsEmptyTitle': 'placeholder while the log is empty',
  'settingsSyncReplacementTitle': 'warning shown after a store vanished',
  'settingsSyncEndpointStatus': 'status line naming the server',
  'syncConflictTitle': 'shown only while conflicts wait, a status row',
  'calendarStartupFailureNotice': 'warning after failed imports',
  'programTemplatesEmptyTitle': 'placeholder on the templates page',
  // A row that lives only in state no scope exposes; found through the row
  // that turns it on (its keywords carry its words).
  'calendarStartupModeTitle': 'under Import calendar when the app starts',
  // Dialog titles and controls inside dialogs or pushed pages.
  'suggestionsNewerVersion': 'warning on the suggestions page',
  'suggestionCurveShapeLabel': 'a control on the suggestions page',
  'collectionFacetWithin': 'a control on the suggestions page',
  'settingsDialectRenameTitle': 'dialog title',
  'commonAdd': 'dialog title',
  'diagnosticsClearLogTitle': 'dialog title',
  'settingsSyncDisconnectConfirmTitle': 'dialog title',
  'settingsDeveloperResetConfirmTitle': 'dialog title',
  'settingsDeveloperResetConfirmCheckbox': 'checkbox in a dialog',
  'programTemplateNew': 'action on the templates page',
  'programTemplateRenameTitle': 'dialog title',
  'programTemplateRulesLabel': 'heading on the template editor',
  'programTemplateEditorTitle': 'page title',
  'programTemplateSlotRuleDialogTitle': 'dialog title',
};
