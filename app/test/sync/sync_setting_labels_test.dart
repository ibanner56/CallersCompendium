import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/sync/sync_setting_labels.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  test('every synced setting has a name the conflict choice can show', () {
    // A conflict on a setting asks the user to pick a version; "Setting"
    // alone gives them nothing to decide with. A key newly classified
    // shareable must get a label in sync_setting_labels.dart in the same
    // change.
    final shareable = [
      for (final key in settingsClassifications.keys)
        if (classifySettingsKey(key)?.egress == EgressClass.shareable) key,
    ];
    expect(
      shareable,
      isNotEmpty,
      reason: 'the registry changed shape; this ratchet would be vacuous',
    );

    final unlabelled = [
      for (final key in shareable)
        if (syncSettingLabel(l10n, key) == null) key,
    ]..sort();

    expect(
      unlabelled,
      isEmpty,
      reason:
          'These settings sync but have no label in syncSettingLabel, so a '
          'conflict on one would be shown as a bare "Setting":\n  '
          '${unlabelled.join('\n  ')}',
    );
  });

  test('the default sort direction settings are named distinctly from the '
      'last-used ones (issue #1841)', () {
    final names = {
      for (final key in [
        'default_collection_sort_direction',
        'default_program_sort_direction',
        'last_used_collection_sort_direction',
        'last_used_program_sort_direction',
      ])
        key: syncSettingLabel(l10n, key),
    };
    expect(names.values, everyElement(isNotNull));
    expect(names.values.toSet(), hasLength(4));
  });

  test('every synced settings prefix has a name for the keys under it', () {
    // The prefix counterpart of the ratchet above: a key under a shareable
    // prefix syncs too, so it needs a label the same way. Probed with a key
    // that is the prefix plus a suffix, as a stored one is.
    final shareable = [
      for (final MapEntry(key: prefix, value: classification)
          in settingsPrefixClassifications.entries)
        if (classification.egress == EgressClass.shareable) prefix,
    ];
    final unlabelled = [
      for (final prefix in shareable)
        if (syncSettingLabel(l10n, '${prefix}probe') == null) prefix,
    ]..sort();
    expect(
      unlabelled,
      isEmpty,
      reason:
          'These settings prefixes sync but have no label in '
          'syncSettingLabel:\n  ${unlabelled.join('\n  ')}',
    );
  });

  test('the whole-collection keys are synced settings with labels', () {
    for (final key in syncWholeCollectionSettingKeys) {
      expect(
        classifySettingsKey(key)?.egress,
        EgressClass.shareable,
        reason: '$key is routed to review by the merge, so it must sync',
      );
      expect(syncSettingLabel(l10n, key), isNotNull, reason: key);
    }
  });

  group('syncSettingValueText', () {
    test('names on/off, empty and scalar values', () {
      expect(syncSettingValueText(l10n, true), 'On');
      expect(syncSettingValueText(l10n, false), 'Off');
      expect(syncSettingValueText(l10n, null), 'Not set');
      expect(syncSettingValueText(l10n, ''), 'Not set');
      expect(syncSettingValueText(l10n, 'dark'), 'dark');
      expect(syncSettingValueText(l10n, 30), '30');
    });

    test('summarises a collection by its entries\' names, never as data', () {
      expect(
        syncSettingValueText(l10n, [
          {'name': 'Larks/Robins', 'roles': <Object?>[]},
          {'name': 'Leads/Follows', 'roles': <Object?>[]},
        ]),
        'Larks/Robins, Leads/Follows',
      );
      expect(
        syncSettingValueText(l10n, [
          for (var i = 1; i <= 6; i++) {'name': 'Dialect $i'},
        ]),
        'Dialect 1, Dialect 2, Dialect 3, Dialect 4 and 2 more',
      );
      expect(
        syncSettingValueText(l10n, [
          {'a': 1},
          {'b': 2},
        ]),
        '2 items',
      );
      expect(syncSettingValueText(l10n, <Object?>[]), 'None');
    });

    test('shows a dialect name as its caller wrote it', () {
      for (final key in [
        'active_dialect_ref',
        'active_dialect_ref_ecd',
        'active_dialect_ref_square',
      ]) {
        expect(
          syncSettingValueText(l10n, 'Gents Night', key: key),
          'Gents Night',
          reason: key,
        );
        expect(syncSettingValueText(l10n, 'Mine', key: key), 'Mine');
      }
      expect(
        syncSettingValueText(l10n, [
          {'name': 'Gents Night', 'roles': <String, Object?>{}},
        ]),
        'Gents Night',
      );
    });

    test(
      'names a saved search by its own name, not by a count of its parts',
      () {
        final value = <String, Object?>{
          'v': 1,
          'name': 'Easy mixers',
          'sort': 'title',
          'facets': {'mixer': true},
        };
        // The same value under another key is just a collection: 4 entries,
        // none of them a named one.
        expect(
          syncSettingValueText(l10n, value, key: 'saved_search:abc'),
          'Easy mixers',
        );
        expect(
          syncSettingValueText(l10n, value, key: 'custom_dialects'),
          '4 items',
        );
        // A value with no usable name falls back to the count.
        expect(
          syncSettingValueText(l10n, {
            ...value,
            'name': '  ',
          }, key: 'saved_search:abc'),
          '4 items',
        );
        expect(
          syncSettingValueText(
            l10n,
            {...value}..remove('name'),
            key: 'saved_search:abc',
          ),
          '3 items',
        );
      },
    );

    test('names the rule order and its choices, not the stored names '
        '(#2341)', () {
      expect(
        syncSettingLabel(l10n, 'event_rule_order'),
        l10n.eventRulesOrderTitle,
      );
      expect(
        syncSettingValueText(l10n, 'manual', key: 'event_rule_order'),
        l10n.eventRulesOrderManual,
      );
      expect(
        syncSettingValueText(l10n, 'mostUsed', key: 'event_rule_order'),
        l10n.eventRulesOrderMostUsed,
      );
      // The same strings under another key are shown as they are.
      expect(syncSettingValueText(l10n, 'mostUsed', key: 'theme'), 'mostUsed');
    });

    test('names the navigation bar and dance page settings, and the bar\'s '
        'sizes, as Settings does, not the stored names', () {
      expect(
        syncSettingLabel(l10n, 'horizontal_top_nav'),
        l10n.settingsAppearanceHorizontalNavTitle,
      );
      expect(
        syncSettingLabel(l10n, 'horizontal_top_nav_size'),
        l10n.settingsAppearanceTopNavSizeTitle,
      );
      expect(
        syncSettingLabel(l10n, 'dance_details_side_panel'),
        l10n.settingsAppearanceDanceSidePanelTitle,
      );
      for (final (stored, label) in [
        ('compact', l10n.settingsAppearanceTopNavSizeCompact),
        ('medium', l10n.settingsAppearanceTopNavSizeMedium),
        ('full', l10n.settingsAppearanceTopNavSizeFull),
      ]) {
        expect(
          syncSettingValueText(l10n, stored, key: 'horizontal_top_nav_size'),
          label,
        );
      }
      // A size this build does not know is shown as stored, and the same
      // word under another key is not renamed.
      expect(
        syncSettingValueText(l10n, 'huge', key: 'horizontal_top_nav_size'),
        'huge',
      );
      expect(syncSettingValueText(l10n, 'full', key: 'theme'), 'full');
    });

    test('names each form\'s figure count format and its choices, not '
        'the stored tokens (#2231)', () {
      expect(
        syncSettingLabel(l10n, 'figure_count_format_square'),
        contains(l10n.commonDanceFormSquare),
      );
      expect(
        syncSettingValueText(
          l10n,
          'parenthesized',
          key: 'figure_count_format_contra',
        ),
        l10n.settingsFigureCountFormatParenthesized,
      );
      expect(
        syncSettingValueText(l10n, 'bar_range', key: 'figure_count_format_ecd'),
        l10n.settingsFigureCountFormatBarRange,
      );
      // A token this build does not know is shown as it is.
      expect(
        syncSettingValueText(l10n, 'roman', key: 'figure_count_format_ecd'),
        'roman',
      );
    });

    test('a saved search\'s setting is labelled as one', () {
      expect(
        syncSettingLabel(l10n, 'saved_search:abc'),
        l10n.syncSavedSearchLabel,
      );
    });

    test('a lesson is labelled as one, and told apart by its line', () {
      expect(
        syncSettingLabel(l10n, 'wording_lesson:abc'),
        l10n.syncWordingLessonLabel,
      );
      expect(
        syncSettingLabel(l10n, 'wording_lesson_used:abc'),
        l10n.syncWordingLessonLabel,
      );
      expect(
        syncSettingValueText(
          l10n,
          '2026-12-31',
          key: 'wording_lesson_used:abc',
        ),
        '2026-12-31',
      );
      final value = <String, Object?>{'v': 1, 'text': 'nbr sw'};
      expect(
        syncSettingValueText(l10n, value, key: 'wording_lesson:abc'),
        'nbr sw',
      );
      // Under another key it is just a collection, and so is one with no line.
      expect(
        syncSettingValueText(l10n, value, key: 'custom_dialects'),
        '2 items',
      );
      expect(
        syncSettingValueText(l10n, {
          ...value,
          'text': ' ',
        }, key: 'wording_lesson:abc'),
        '2 items',
      );
    });
  });
}
