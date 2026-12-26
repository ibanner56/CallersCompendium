import 'dart:io';

import 'package:compendium_app/src/widgets/synced_text_limit.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Text fields with no length limit, each `file controller`, and why.
///
/// Anything a field saves is sent by Device Sync up to a limit, and held back
/// past it (sync-spec §6.9), so a field that saves what is typed takes one of
/// the limits in `synced_text_limit.dart` instead of a line here.
const _notSaved = 'a search box: what is typed is never saved';
const _parsed = 'pasted text that is read into records, not saved as it is';
const _number = 'a number or a date, saved as one';
const _device = 'kept on this device, never synced';
const _unlimited = {
  'screens/calendar_import_screen.dart _addressController': _device,
  'screens/contradb_program_import_screen.dart _urlController': _notSaved,
  'screens/contradb_program_import_screen.dart _searchController': _notSaved,
  'screens/dance_reimport_flow.dart _controller': _notSaved,
  'screens/glossary/compound_editor_screen.dart _beats': _number,
  'screens/glossary/glossary_screen.dart search': _notSaved,
  'screens/import_review_screen.dart _pasteController': _parsed,
  'screens/import_review_screen.dart _urlController': _notSaved,
  'screens/plaintext_program_import_screen.dart _pasteController': _parsed,
  'screens/program_editor_screen.dart _payController': _number,
  'screens/settings/calling_card_section.dart _height': _number,
  'screens/settings/calling_card_section.dart _width': _number,
  'screens/settings/general_section.dart _controller': _parsed,
  'screens/settings/library_manager_list.dart (none)': _notSaved,
  'screens/settings/library_manager_list.dart _search': _notSaved,
  'screens/settings/sync_pairing_screen.dart _connectController': _device,
  'screens/settings/sync_pairing_screen.dart _createController': _device,
  'screens/settings/sync_pairing_screen.dart _endpointController': _device,
  'screens/settings_screen.dart controller': _notSaved,
  'screens/theme_screen.dart _searchController': _notSaved,
  'screens/user_guide/user_guide_find_panel.dart widget.query': _notSaved,
  'screens/venue_manager_screen.dart _searchController': _notSaved,
  'widgets/add_to_program_list.dart _searchController': _notSaved,
  'widgets/bar_timing.dart _controller': _number,
  'widgets/command_palette.dart (none)': _notSaved,
  'widgets/facet_panel.dart _hi': _number,
  'widgets/facet_panel.dart _lo': _number,
  // The author and tune pickers in the filters choose from what is there.
  'widgets/facet_panel.dart controller': _notSaved,
  'widgets/figure_param_editors.dart _query': _notSaved,
  'widgets/figure_text_sheet.dart _textController': _parsed,
  'widgets/import_photo_text_sheet.dart _textController': _parsed,
  'widgets/program_event_rules.dart _search': _notSaved,
  'widgets/program_slot_list_editor.dart _danceMinutes': _number,
  'widgets/program_slot_list_editor.dart _walkthroughMinutes': _number,
  'widgets/published_source_details_dialog.dart _yearController': _number,
};

/// The arguments of the call whose `(` is at [open]. Parentheses are counted,
/// those in strings too, so one unpaired in a string would throw this off.
String _arguments(String source, int open) {
  var depth = 0;
  for (var i = open; i < source.length; i++) {
    if (source[i] == '(') depth++;
    if (source[i] == ')' && --depth == 0) return source.substring(open, i);
  }
  fail('unbalanced parentheses');
}

void main() {
  // The limiter listens for a composing field losing focus.
  TestWidgetsFlutterBinding.ensureInitialized();

  TextEditingValue edit(
    List<TextInputFormatter> limit,
    String before,
    String after,
  ) => limit.fold(
    TextEditingValue(
      text: after,
      selection: TextSelection.collapsed(offset: after.length),
    ),
    (value, formatter) => formatter.formatEditUpdate(
      TextEditingValue(
        text: before,
        selection: TextSelection.collapsed(offset: before.length),
      ),
      value,
    ),
  );

  for (final (name, limit, max) in [
    ('short', kShortTextLimit, maxSyncShortTextLength),
    ('long', kLongTextLimit, maxSyncLongTextLength),
    ('link', kLinkLimit, maxSyncLinkLength),
  ]) {
    test('the $name limit stops typing and cuts a paste at $max', () {
      final full = 'a' * max;
      expect(edit(limit, 'a' * (max - 1), full).text, full);
      expect(edit(limit, full, '${full}b').text, full);
      expect(edit(limit, '', 'c' * (max + 50)).text, 'c' * max);
    });

    test('$name text already longer is kept, and can be shortened', () {
      final longer = 'a' * (max + 50);
      expect(edit(limit, longer, '${longer}b').text, longer);
      final shorter = longer.substring(1);
      expect(edit(limit, longer, shorter).text, shorter);
    });
  }

  // Through a real field: Flutter calls no formatter when a keyboard only marks
  // text as composing, as one does on a tap or to convert it again.
  testWidgets('a word composed again in text already too long stays', (
    tester,
  ) async {
    const max = maxSyncShortTextLength;
    for (final (extra, rewritten) in [(50, null), (2, null), (3, 'word')]) {
      // Not used in any other test, or on another platform.
      final text = 'hello world ${defaultTargetPlatform.name} $extra'.padRight(
        max + extra,
        'c',
      );
      final controller = TextEditingController(text: text);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Material(
            child: TextField(
              key: ValueKey(extra),
              controller: controller,
              inputFormatters: kShortTextLimit,
            ),
          ),
        ),
      );
      await tester.showKeyboard(find.byType(TextField));
      void update(String text, [TextRange composing = TextRange.empty]) =>
          tester.testTextInput.updateEditingValue(
            TextEditingValue(
              text: text,
              selection: const TextSelection.collapsed(offset: 10),
              composing: composing,
            ),
          );
      update(text, const TextRange(start: 6, end: 11));
      expect(controller.text, text);
      if (rewritten == null) {
        update(text);
        expect(controller.text, text);
      } else {
        final shorter = text.replaceFirst('world', rewritten);
        update(shorter, const TextRange(start: 6, end: 10));
        update(shorter);
        expect(controller.text, shorter);
      }
    }
  }, variant: TargetPlatformVariant.all());

  testWidgets('shortening a text already too long can be undone', (
    tester,
  ) async {
    final text =
        'undo ${defaultTargetPlatform.name} ${'a' * (maxSyncShortTextLength + 95)}';
    final controller = TextEditingController(text: text);
    final undo = UndoHistoryController();
    addTearDown(controller.dispose);
    addTearDown(undo.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: TextField(
            controller: controller,
            undoController: undo,
            inputFormatters: kShortTextLimit,
          ),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(TextField));
    await tester.pump(const Duration(seconds: 1));
    final shorter = text.substring(0, 300);
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: shorter,
        selection: const TextSelection.collapsed(offset: 300),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(controller.text, shorter);
    undo.undo();
    await tester.pump(const Duration(seconds: 1));
    expect(controller.text, text);
  }, variant: TargetPlatformVariant.all());

  testWidgets('a replacement in text already too long goes in as far as it '
      'fits the length it had', (tester) async {
    final rest = 'r' * (maxSyncShortTextLength + 20);
    final result = kShortTextLimit.single.formatEditUpdate(
      TextEditingValue(text: 'word $rest'),
      TextEditingValue(text: 'longer $rest'),
    );
    expect(result.text, 'long $rest');
  }, variant: TargetPlatformVariant.all());

  test('an emoji that replaces another is never cut in half', () {
    final text = '${'b' * (maxSyncShortTextLength - 1)}😀';
    final result = kShortTextLimit.single.formatEditUpdate(
      TextEditingValue(text: text),
      TextEditingValue(text: text.replaceFirst('😀', '😁😁')),
    );
    expect(result.text.runes.where((r) => r >= 0xD800 && r <= 0xDFFF), isEmpty);
  });

  // An Android keyboard composes every word, and marks the word under the caret
  // on a tap; the end of that composition reaches the formatters too.
  group('while a keyboard composes', () {
    const max = maxSyncShortTextLength;
    TextEditingValue composing(String text, int start, int end) =>
        TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: end),
          composing: TextRange(start: start, end: end),
        );
    TextEditingValue run(TextEditingValue from, TextEditingValue to) =>
        kShortTextLimit.single.formatEditUpdate(from, to);

    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('typing stops at the limit on Android', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final full = 'a' * max;
      final before = composing(full, max - 3, max);
      expect(run(before, composing('${full}b', max - 3, max + 1)), before);
    });

    test('elsewhere text already too long does not grow', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final text = 'grow ${'a' * (max + 5)}';
      final at = text.length;
      final typed = composing('$textダンス', at, at + 3);
      expect(run(TextEditingValue(text: text), typed), typed);
      final longer = composing('$textダンスを', at, at + 4);
      expect(run(typed, longer), longer);
      expect(run(longer, TextEditingValue(text: longer.text)).text, text);
    });

    test('elsewhere what was composed is cut when it is done', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final text = 'a' * (max - 1);
      final typed = composing('$textダンス', max - 1, max + 2);
      expect(run(TextEditingValue(text: text), typed), typed);
      expect(run(typed, TextEditingValue(text: typed.text)).text, '$textダ');
    });
  });

  test('emoji count as the sync check counts them', () {
    expect(edit(kShortTextLimit, '', '😀' * 400).text, '😀' * 250);
  });

  test('every text field has a length limit, or a reason it needs none', () {
    final field = RegExp(r'(?<!class )\b(?:TextField|TextFormField)\(');
    final controller = RegExp(r'\bcontroller: ([^\n]*?),\n');
    final limit = RegExp(
      r'maxLength:(?!\s*null)|inputFormatters: (?:k(?:Short|Long)TextLimit|'
      r'kLinkLimit|limit\b)|\.\.\.kLongTextLimit|LengthLimit\w*\('
      r'|_nameLengthLimit|LimitInputFormatter\(|_CodeUnitLimitFormatter\('
      r'|SyncedTextLimit\('
      r'|AlternateTitlesInputFormatter\(|FilteringTextInputFormatter\.digits',
    );
    final unlimited = <String>{};
    var fields = 0;
    for (final file
        in Directory('lib/src')
            .listSync(recursive: true)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))) {
      final source = file.readAsStringSync();
      final path = file.path.replaceAll(r'\', '/').substring('lib/src/'.length);
      for (final match in field.allMatches(source)) {
        fields++;
        final arguments = _arguments(source, match.end - 1);
        if (limit.hasMatch(arguments)) continue;
        final name = controller.firstMatch(arguments)?.group(1) ?? '(none)';
        unlimited.add('$path $name');
      }
    }
    expect(fields, greaterThan(100));
    expect(unlimited.difference(_unlimited.keys.toSet()), isEmpty);
    expect(_unlimited.keys.toSet().difference(unlimited), isEmpty);
  });
}
