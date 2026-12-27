import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/source_scan.dart';

/// Every dropdown in the app, form fields and list rows' compact controls
/// alike, file by file in source order, by the source
/// text of its `key` argument and of its `filterable` argument (whether typing
/// filters its menu; `false` when it is left out).
///
/// A dropdown is select-only (no typing, so a tap on touch never raises the
/// keyboard) unless its list is long or grows with the user's own data. Adding
/// a dropdown, or changing one's choice, means updating this table: the choice
/// is made on purpose, not by default.
const _sites = <String, List<(String, String)>>{
  'lib/src/screens/compound_shorthand_editor_screen.dart': [
    ("const ValueKey('compound-shorthand-compound')", 'true'),
  ],
  'lib/src/screens/custom_fields_screen.dart': [
    ("const ValueKey('cf-type')", 'false'),
  ],
  'lib/src/screens/dance_editor/custom_field_editor.dart': [
    (r"ValueKey('custom-${def.id}-choice')", '!appDropdownOnTouch(context)'),
  ],
  'lib/src/screens/dance_editor/dance_editor_form.dart': [
    ("const ValueKey('form-field')", 'false'),
    ("const ValueKey('formation-field')", 'false'),
  ],
  'lib/src/screens/dance_editor/set_fields_tile.dart': [
    ("const ValueKey('set-size-field')", 'false'),
    ("const ValueKey('set-unit-field')", 'false'),
    ("const ValueKey('minor-set-field')", 'false'),
    ("const ValueKey('becket-field')", 'false'),
  ],
  'lib/src/screens/dance_editor/named_phrases_editor.dart': [
    (r"ValueKey('named-phrase-$index-name')", 'false'),
  ],
  'lib/src/screens/dance_editor/editor_fields.dart': [
    (r"ValueKey('$fieldKey-field')", 'false'),
    // The dance editor's drop-downs are picked, never typed, on a phone or
    // tablet; on a computer the long or growing ones filter.
    ("const ValueKey('level-field')", '!appDropdownOnTouch(context)'),
    (r"ValueKey('${widget.fieldKey}-month')", '!appDropdownOnTouch(context)'),
    (r"ValueKey('${widget.fieldKey}-day')", '!appDropdownOnTouch(context)'),
  ],
  'lib/src/screens/dance_editor/links_editor.dart': [
    (r"ValueKey('link-kind-${draft.id}')", 'false'),
  ],
  'lib/src/screens/dialect_editor_screen.dart': [
    // Every move a dialect can rename, plus the user's own figures.
    ("const ValueKey('dialect-add-move')", 'true'),
    ("const ValueKey('dialect-add-move-wording')", 'true'),
    ("const ValueKey('dialect-add-dancer')", 'false'),
  ],
  'lib/src/screens/import_review_screen.dart': [
    // A Dance Organiser file's own formats and styles (#2806): as many as
    // the caller's data holds.
    ("const ValueKey('do-filter-format')", 'true'),
    ("const ValueKey('do-filter-style')", 'true'),
    ("const ValueKey('import-source-select')", 'false'),
  ],
  'lib/src/screens/import_csv_mapping.dart': [
    ("const ValueKey('text-dance-start')", 'false'),
    ("const ValueKey('csv-separator')", 'false'),
    // Three types.
    ("const ValueKey('csv-default-form')", 'false'),
    // Some thirty column targets plus the caller's custom fields.
    (r"ValueKey('csv-column-$index')", 'true'),
  ],
  'lib/src/screens/glossary/compound_editor_screen.dart': [
    ("const ValueKey('glossary-entry-form')", 'false'),
    (r"ValueKey('compound-param-$i-kind')", 'false'),
    (r"ValueKey('compound-binding-$index-$slot')", 'true'),
  ],
  'lib/src/screens/glossary/user_figure_switch_screen.dart': [
    (r"ValueKey('user-figure-switch-param-${param.key}')", 'false'),
    (
      r"ValueKey('user-figure-switch-choice-${param.key}-${choice.id}-$mappedTo',)",
      'false',
    ),
  ],
  'lib/src/screens/program_editor_screen.dart': [
    ("const ValueKey('program-status')", 'false'),
    ("const ValueKey('program-pay-currency')", 'true'),
    ("const ValueKey('program-dialect')", 'true'),
  ],
  'lib/src/screens/settings/calling_card_section.dart': [
    ("const ValueKey('calling-card-size')", 'false'),
    ("const ValueKey('calling-card-unit')", 'false'),
  ],
  'lib/src/screens/settings/event_rules_screen.dart': [
    (
      "const ValueKey('event-rule-search')",
      'searches.length >= appDropdownFilterFrom',
    ),
  ],
  'lib/src/screens/settings/defaults_section.dart': [
    ("const ValueKey('defaults-collection-sort')", 'false'),
    ("const ValueKey('defaults-program-sort')", 'false'),
    ("const ValueKey('defaults-dance-form')", 'false'),
    ("const ValueKey('defaults-dance-formation')", 'false'),
    ("const ValueKey('defaults-dance-progression')", 'false'),
  ],
  'lib/src/screens/settings/general_section.dart': [
    ("const ValueKey('general-undo-prompt-seconds')", 'false'),
    ("const ValueKey('general-soft-delete-retention')", 'false'),
    ("const ValueKey('backup-reminder-cadence')", 'false'),
  ],
  'lib/src/screens/settings/calendar_settings_tiles.dart': [
    ("const ValueKey('calendar-settings-window-field')", 'false'),
    ("const ValueKey('calendar-settings-startup-mode-field')", 'false'),
  ],
  'lib/src/screens/settings/collection_section.dart': [
    // Three formats a form.
    (r"ValueKey('$id-field')", 'false'),
  ],
  'lib/src/screens/settings/experimental_section.dart': [
    ("const ValueKey('experimental-event-rule-order-field')", 'false'),
  ],
  'lib/src/screens/settings/matrix_column_editor.dart': [
    ("const ValueKey('matrix-parameterized-move')", 'true'),
    (r"ValueKey('matrix-compound-step-move-$index')", 'true'),
  ],
  'lib/src/screens/settings/program_templates_screen.dart': [
    ("const ValueKey('defaults-program-template-default')", 'true'),
    // The caller's own saved searches: typing filters once the list is long.
    (
      "const ValueKey('program-template-rule-search')",
      'searches.length >= appDropdownFilterFrom',
    ),
  ],
  'lib/src/screens/settings/program_section.dart': [
    // Three fixed choices: select-only.
    ("const ValueKey('program-repeated-dances')", 'false'),
    ("const ValueKey('program-venue-call-count')", 'false'),
  ],
  'lib/src/screens/settings/regional_settings_tiles.dart': [
    ("const ValueKey('regional-language')", 'false'),
    ("const ValueKey('regional-date-format')", 'false'),
    ("const ValueKey('regional-first-day-of-week-dropdown')", 'false'),
  ],
  'lib/src/screens/settings/suggestion_settings_screen.dart': [
    // Three fixed choices each: select-only.
    ("const ValueKey('suggestion-curve-shape')", 'false'),
    ("const ValueKey('suggestion-venue-window')", 'false'),
  ],
  'lib/src/widgets/advanced_query_builder.dart': [
    (r"ValueKey('group-kind-${group.id}')", 'false'),
    (r"ValueKey('tag-${node.id}')", 'true'),
    (r"ValueKey('fig-group-kind-${group.id}')", 'false'),
    // Grows only through a dance's named phrases, beyond the standard A1 to
    // B2, so it stays a short list: select-only.
    (r"ValueKey('section-${figure.id}')", 'false'),
    (r"ValueKey('param-${figure.id}-$paramKey')", 'false'),
    // A flag's Any, Yes and No: select-only.
    (r"ValueKey('param-${figure.id}-$paramKey')", 'false'),
  ],
  'lib/src/widgets/batch_custom_field_dialog.dart': [
    (r"ValueKey('batch-custom-field-value-${def.id}')", 'true'),
    ("const ValueKey('batch-custom-field-key')", 'true'),
  ],
  'lib/src/widgets/collection_search_controls.dart': [('fieldKey', 'false')],
  'lib/src/widgets/figure_param_editors.dart': [
    // A zig zag's places, ½ and 1 to 5 (#2919): six fixed values, picked.
    ('ValueKey(_key)', 'false'),
    // A figure's parameters and a figure of your own's arguments are picked,
    // never typed, on a phone or tablet, however long the list.
    (
      'ValueKey(_key)',
      '!appDropdownOnTouch(context) && '
          'selectable.length >= appDropdownFilterFrom',
    ),
  ],
  'lib/src/widgets/user_figure_argument_editor.dart': [
    ('ValueKey(_key)', '!appDropdownOnTouch(context)'),
    (
      'ValueKey(_key)',
      '!appDropdownOnTouch(context) && '
          'values.length + 1 >= appDropdownFilterFrom',
    ),
  ],
};

const _wrapper = 'lib/src/widgets/app_dropdown_field.dart';

/// Dropdowns with no name of their own that holds whatever their value:
/// nothing in their decoration names them (`labelText` or `label`) and they
/// have no `semanticLabel`, by file, then the source text of the `key`
/// argument, with why each is left so. A name beside a field is a node of its own, and a
/// `Semantics(label:)` around it is too, so neither names the field (#2906).
/// An entry that gains a name must leave the list.
const _unnamedAllowlist = <String, Map<String, String>>{
  'lib/src/screens/dance_editor/links_editor.dart': {
    r"ValueKey('link-kind-${draft.id}')":
        'A link row\'s kind; found unnamed while fixing #2906, which did not '
        'cover the dance editor, and left for a change of its own.',
  },
  'lib/src/screens/dialect_editor_screen.dart': {
    "const ValueKey('dialect-add-move')":
        'Named by its hint, which the decorator puts on the field\'s node '
        'as its label; the hint always shows, as the field clears after '
        'each pick.',
    "const ValueKey('dialect-add-move-wording')":
        'Named by its hint, which the decorator puts on the field\'s node '
        'as its label; the hint always shows, as the field clears after '
        'each pick.',
    "const ValueKey('dialect-add-dancer')":
        'Named by its hint, which the decorator puts on the field\'s node '
        'as its label; the hint always shows, as the field clears after '
        'each pick.',
  },
  'lib/src/screens/import_csv_mapping.dart': {
    r"ValueKey('csv-column-$index')":
        'Named by the column heading above it, a node of its own; found while '
        'fixing #2906, which did not cover CSV import, and left for a change '
        'of its own.',
  },
};

/// Whether a dropdown's arguments name it for assistive technology.
bool _namesItself(Map<String, String> args) =>
    args.containsKey('semanticLabel') ||
    RegExp(r'\b(labelText|label)\s*:').hasMatch(args['decoration'] ?? '');

/// Files that may still build a plain `DropdownButton`, each with the reason
/// its menu can go without the High contrast outline. A plain
/// `DropdownButton` paints its menu with a fixed decoration that no theme can
/// outline; a list row's trailing control uses `AppDropdownField(compact:
/// true)` instead. Empty: every dropdown in the app is outlined.
const _plainDropdownAllowlist = <String, String>{};

Iterable<File> _dartSources() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'));

void main() {
  test('no DropdownButtonFormField comes back: its menu cannot take the High '
      'contrast outline', () {
    final offenders = [
      for (final file in _dartSources())
        if (_code(file.readAsStringSync()).contains('DropdownButtonFormField'))
          file.path,
    ];
    expect(offenders, isEmpty);
  });

  test('no plain DropdownButton comes back outside the allowlist: its menu '
      'cannot take the High contrast outline', () {
    final offenders = [
      for (final file in _dartSources())
        if (_buildsPlainDropdown(file.readAsStringSync()) &&
            !_plainDropdownAllowlist.containsKey(
              file.path.replaceAll(r'\', '/'),
            ))
          file.path.replaceAll(r'\', '/'),
    ];
    expect(offenders, isEmpty);
    // An allowlisted file that no longer needs its entry loses it, so the
    // list never grows stale.
    for (final path in _plainDropdownAllowlist.keys) {
      expect(
        _buildsPlainDropdown(File(path).readAsStringSync()),
        isTrue,
        reason: '$path no longer builds a plain DropdownButton',
      );
    }
  });

  test('the plain DropdownButton scan finds a use and skips prose', () {
    // Positive controls: a generic or bare construction is a use, wherever it
    // starts a line; the same words in a comment, or another widget whose
    // name merely starts with them, are not.
    expect(
      _buildsPlainDropdown('final d = DropdownButton<int>(value: 1);'),
      isTrue,
    );
    expect(_buildsPlainDropdown('child: DropdownButton(\n  value: 1,'), isTrue);
    expect(_buildsPlainDropdown('const DropdownButton<String>('), isTrue);
    expect(
      _buildsPlainDropdown('/// a [DropdownButton<int>] asserts'),
      isFalse,
    );
    expect(_buildsPlainDropdown('// DropdownButton<int>('), isFalse);
    expect(_buildsPlainDropdown('DropdownButtonHideUnderline('), isFalse);
    expect(_buildsPlainDropdown('DropdownButtonFormField<int>('), isFalse);
  });

  test('the AppDropdownField scan finds every construction', () {
    // With type arguments or without (inferred from its entries), across
    // lines; not in prose or a string, and not the type named elsewhere.
    const src = '''
AppDropdownField<int>(key: a, entries: e);
AppDropdownField(
  key: b,
  entries: e,
);
AppDropdownField<Map<String, int>>(key: c);
// AppDropdownField(key: d)
final s = 'AppDropdownField(key: e)';
final AppDropdownField<int> f = g;
''';
    expect(
      [for (final open in appDropdownCalls(src)) lineAt(src, open)],
      [1, 2, 6],
    );
  });

  test('no Material DropdownMenu is built outside the wrapper: it would skip '
      'the outline and the typing choice the wrapper records', () {
    final offenders = [
      for (final file in _dartSources())
        if (file.path.replaceAll(r'\', '/') != _wrapper &&
            _buildsDropdownMenu(file.readAsStringSync()))
          file.path.replaceAll(r'\', '/'),
    ];
    expect(offenders, isEmpty);
    // Positive control: the wrapper builds one, and the scan sees it.
    expect(_buildsDropdownMenu(File(_wrapper).readAsStringSync()), isTrue);
    expect(_buildsDropdownMenu('DropdownMenu(\n  entries: e,'), isTrue);
    expect(_buildsDropdownMenu('/// a [DropdownMenu] asserts'), isFalse);
    expect(_buildsDropdownMenu('DropdownMenuEntry<int>('), isFalse);
    expect(_buildsDropdownMenu('DropdownMenuThemeData('), isFalse);
  });

  test('the scan sees code, not comments', () {
    // Positive control: the wrapper names the old widget in its doc comment,
    // which the raw text shows and the code-only view does not.
    final src = File(_wrapper).readAsStringSync();
    expect(src, contains('DropdownButtonFormField'));
    expect(_code(src), isNot(contains('DropdownButtonFormField')));
    expect(_code('a; // x\nb'), 'a; \nb');
  });

  test('every dropdown is named for assistive technology, or listed with '
      'why not', () {
    final unnamed = <String, Set<String>>{};
    for (final file in _dartSources()) {
      final path = file.path.replaceAll(r'\', '/');
      if (path == _wrapper) continue;
      final src = file.readAsStringSync();
      for (final open in appDropdownCalls(src)) {
        final args = _topLevelArgs(src, open);
        if (!_namesItself(args)) {
          (unnamed[path] ??= {}).add(args['key'] ?? '');
        }
      }
    }
    expect(unnamed, {
      for (final MapEntry(:key, :value) in _unnamedAllowlist.entries)
        key: value.keys.toSet(),
    });
    for (final reasons in _unnamedAllowlist.values) {
      for (final reason in reasons.values) {
        expect(reason.length, greaterThan(40), reason: 'a reason, not a tag');
      }
    }
  });

  test('the naming scan tells a named dropdown from an unnamed one', () {
    // Positive and negative controls, through the same argument parser.
    bool named(String src) =>
        _namesItself(_topLevelArgs(src, appDropdownCalls(src).single));
    expect(named('AppDropdownField<int>(key: a, semanticLabel: n)'), isTrue);
    expect(
      named('AppDropdownField(decoration: InputDecoration(labelText: t))'),
      isTrue,
    );
    expect(
      named('AppDropdownField(decoration: InputDecoration(label: Text(t)))'),
      isTrue,
    );
    expect(named('AppDropdownField<int>(key: a, compact: true)'), isFalse);
    expect(
      named('AppDropdownField(decoration: InputDecoration(hintText: h))'),
      isFalse,
    );
    expect(
      named('AppDropdownField(\n  // labelText: t\n  key: a,\n)'),
      isFalse,
    );
    // An entry's label is the entry's, not the field's.
    expect(
      named('AppDropdownField(entries: [AppDropdownEntry(label: x)])'),
      isFalse,
    );
  });

  test('every form dropdown has a recorded typing choice', () {
    final found = <String, List<(String, String)>>{};
    for (final file in _dartSources()) {
      final path = file.path.replaceAll(r'\', '/');
      if (path == _wrapper) continue;
      final src = file.readAsStringSync();
      for (final open in appDropdownCalls(src)) {
        final args = _topLevelArgs(src, open);
        (found[path] ??= []).add((
          args['key'] ?? '',
          args['filterable'] ?? 'false',
        ));
      }
    }
    expect(found, _sites);
  });
}

/// The offset of the `(` of each `AppDropdownField` construction in [src],
/// with or without type arguments, in code only (not comments or strings).
List<int> appDropdownCalls(String src) {
  final code = codeOnly(src);
  final opens = <int>[];
  for (final m in RegExp(
    r'(?<![\w.])AppDropdownField\s*(?=[<(])',
  ).allMatches(code)) {
    var i = m.end;
    if (code[i] == '<') {
      var depth = 0;
      for (; i < code.length; i++) {
        if (code[i] == '<') depth++;
        if (code[i] == '>' && --depth == 0) break;
      }
      i++;
      while (i < code.length && code[i].trim().isEmpty) {
        i++;
      }
      // A type annotation (`AppDropdownField<int> f`), not a construction.
      if (i >= code.length || code[i] != '(') continue;
    }
    opens.add(i);
  }
  return opens;
}

/// Whether [src] constructs Material's `DropdownMenu` in code.
bool _buildsDropdownMenu(String src) =>
    RegExp(r'(?<![\w.])DropdownMenu\s*(<|\()').hasMatch(codeOnly(src));

/// Whether [src] constructs a plain `DropdownButton` (with or without type
/// arguments) in code, not in a comment.
bool _buildsPlainDropdown(String src) =>
    RegExp(r'\bDropdownButton\s*(<|\()').hasMatch(_code(src));

/// [src] with its `//` comments blanked, so prose naming a widget is not read
/// as a use of it. Quotes are tracked, so a `//` inside a string is kept.
String _code(String src) {
  final out = StringBuffer();
  String? quote;
  for (var i = 0; i < src.length; i++) {
    final c = src[i];
    if (quote != null) {
      out.write(c);
      if (c == r'\' && i + 1 < src.length) {
        out.write(src[++i]);
      } else if (c == quote) {
        quote = null;
      }
      continue;
    }
    if (c == "'" || c == '"') {
      quote = c;
    } else if (c == '/' && i + 1 < src.length && src[i + 1] == '/') {
      final end = src.indexOf('\n', i);
      if (end < 0) break;
      i = end - 1;
      continue;
    }
    out.write(c);
  }
  return out.toString();
}

/// The named arguments of the call whose `(` is at [open], at the call's own
/// nesting depth only, mapped to their source text with comments removed.
/// Walks delimiters (and skips string literals and line comments), so a
/// multi-line or nested argument is read whole.
Map<String, String> _topLevelArgs(String src, int open) {
  final args = <String, String>{};
  var depth = 0;
  var argStart = open + 1;
  String? quote;
  void finish(int end) {
    final arg = _code(src.substring(argStart, end)).trim();
    final named = RegExp(r'^(\w+)\s*:\s*([\s\S]*)$').firstMatch(arg);
    if (named != null) {
      args[named.group(1)!] = named
          .group(2)!
          .replaceAll(RegExp(r'\s+'), ' ')
          .replaceAll('( ', '(')
          .replaceAll(' )', ')');
    }
  }

  for (var i = open; i < src.length; i++) {
    final c = src[i];
    if (quote != null) {
      if (c == r'\') {
        i++;
      } else if (c == quote) {
        quote = null;
      }
      continue;
    }
    if (c == "'" || c == '"') {
      quote = c;
    } else if (c == '/' && i + 1 < src.length && src[i + 1] == '/') {
      i = src.indexOf('\n', i);
    } else if ('([{'.contains(c)) {
      depth++;
    } else if (')]}'.contains(c)) {
      depth--;
      if (depth == 0) {
        finish(i);
        return args;
      }
    } else if (c == ',' && depth == 1) {
      finish(i);
      argStart = i + 1;
    }
  }
  return args;
}
