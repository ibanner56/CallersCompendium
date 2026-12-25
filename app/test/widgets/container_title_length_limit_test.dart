import 'package:compendium_app/src/widgets/container_title_length_limit.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// [ContainerTitleLengthLimit] keeps a group title's field to what the model
/// stores, measured as Save stores it.
void main() {
  // The limiter listens for a composing field losing focus.
  TestWidgetsFlutterBinding.ensureInitialized();

  final larksRobins = Dialect.larksRobins;
  final limit = ContainerTitleLengthLimit(
    measure: (text) => canonicalizeText(text.trim(), larksRobins).length,
  );

  TextEditingValue at(String text, int caret) => TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: caret),
  );

  /// The value a keystroke or paste of [inserted] at [caret] in [text] gives.
  (TextEditingValue, TextEditingValue) typed(
    String text,
    int caret,
    String inserted,
  ) => (
    at(text, caret),
    at(
      '${text.substring(0, caret)}$inserted${text.substring(caret)}',
      caret + inserted.length,
    ),
  );

  test('an edit that fits is taken as it is', () {
    final (old, next) = typed('Flutter', 7, 'wheel');
    expect(limit.formatEditUpdate(old, next), next);
  });

  test('typing into the middle of a full field changes nothing, rather than '
      'dropping the last character', () {
    final full = 'x' * kMaxContainerTitleLength;
    final (old, next) = typed(full, 0, 'A');
    final result = limit.formatEditUpdate(old, next);
    expect(result.text, full);
    expect(result.selection, const TextSelection.collapsed(offset: 0));
  });

  test('a paste past the limit keeps what fits of the paste, and the text '
      'after it', () {
    final text = '${'a' * 70}TAIL';
    final (old, next) = typed(text, 70, 'b' * 20);
    final result = limit.formatEditUpdate(old, next);
    expect(result.text, '${'a' * 70}${'b' * 6}TAIL');
    expect(result.text.length, kMaxContainerTitleLength);
    expect(result.selection, const TextSelection.collapsed(offset: 76));
  });

  test('counts UTF-16 units, never splitting a surrogate pair', () {
    final (old, next) = typed('', 0, '\u{1F483}' * 41);
    final result = limit.formatEditUpdate(old, next);
    expect(result.text, '\u{1F483}' * 40);
  });

  test('measures the title as Save stores it: role words grow when '
      'canonicalized', () {
    // "men" is stored as "role1s", three units longer.
    final (old, next) = typed('', 0, 'men ${'x' * 76}');
    expect(next.text.length, kMaxContainerTitleLength);
    final result = limit.formatEditUpdate(old, next);
    final stored = canonicalizeText(result.text.trim(), larksRobins);
    expect(stored.length, lessThanOrEqualTo(kMaxContainerTitleLength));
    // And so the model keeps all of it.
    expect(normalizeContainerTitle(stored), stored);
    expect(result.text, 'men ${'x' * 73}');
  });

  test('an edit that does not lengthen an over-long title is taken', () {
    final long = 'x' * (kMaxContainerTitleLength + 5);
    final shorter = TextEditingValue(
      text: long.substring(1),
      selection: const TextSelection.collapsed(offset: 0),
    );
    expect(limit.formatEditUpdate(at(long, 1), shorter), shorter);
  });

  test('leaves an edit alone while an input method is composing', () {
    final full = 'x' * kMaxContainerTitleLength;
    final composing = TextEditingValue(
      text: '$fullか',
      selection: const TextSelection.collapsed(
        offset: kMaxContainerTitleLength + 1,
      ),
      composing: const TextRange(
        start: kMaxContainerTitleLength,
        end: kMaxContainerTitleLength + 1,
      ),
    );
    expect(
      limit.formatEditUpdate(at(full, kMaxContainerTitleLength), composing),
      composing,
    );
  });

  test('a composition committed past the limit is held to it', () {
    // The field held 78 units; the input method composed four more.
    final committed = '${'x' * 78}かなかな';
    final composing = TextEditingValue(
      text: committed,
      selection: const TextSelection.collapsed(offset: 82),
      composing: const TextRange(start: 78, end: 82),
    );
    final commit = TextEditingValue(
      text: committed,
      selection: const TextSelection.collapsed(offset: 82),
    );
    expect(limit.formatEditUpdate(at('x' * 78, 78), composing), composing);
    final result = limit.formatEditUpdate(composing, commit);
    expect(result.text, '${'x' * 78}かな');
    expect(result.composing.isValid, isFalse);
  });

  test('a paste that starts with a surrogate pair keeps what fits', () {
    final (old, next) = typed('x' * 78, 78, '\u{1F483}abc');
    expect(limit.formatEditUpdate(old, next).text, '${'x' * 78}\u{1F483}');
  });

  test('an insertion that begins like the text after it is cut, not that '
      'text', () {
    final text = 'cat and dog '.padRight(kMaxContainerTitleLength - 3, 'x');
    final (old, next) = typed(text, 0, 'call');
    final result = limit.formatEditUpdate(old, next);
    expect(result.text, 'cal$text');
    expect(result.selection, const TextSelection.collapsed(offset: 3));
  });

  test('a repeated letter refused in the middle leaves the caret there', () {
    final full = 'hello '.padRight(kMaxContainerTitleLength, 'x');
    final (old, next) = typed(full, 3, 'l');
    expect(limit.formatEditUpdate(old, next), at(full, 3));
  });

  test('a phrase of which a part is converted is held to the limit', () {
    final text = 'x' * 76;
    TextEditingValue value(String added, [int? start, int? end]) =>
        TextEditingValue(
          text: '$text$added',
          selection: TextSelection.collapsed(offset: end ?? 84),
          composing: start == null || end == null
              ? TextRange.empty
              : TextRange(start: start, end: end),
        );
    // Between edits the range moves from part to part with no formatter called.
    for (final (old, next) in [
      (at(text, 76), value('kanakana', 76, 84)),
      (value('kanakana', 76, 80), value('KANAkana', 76, 80)),
      (value('KANAkana', 80, 84), value('KANAKANA', 80, 84)),
    ]) {
      expect(limit.formatEditUpdate(old, next), next);
    }
    final result = limit.formatEditUpdate(
      value('KANAKANA', 80, 84),
      value('KANAKANA'),
    );
    expect(result.text, '${text}KANA');
  });

  test('a deletion that would be stored past the limit is refused in a title '
      'that fits, so Save never cuts it', () {
    // "man" is stored as "role1", one longer than "many".
    final text = 'many '.padRight(kMaxContainerTitleLength, 'x');
    int stored(String text) =>
        canonicalizeText(text.trim(), larksRobins).length;
    final next = at(text.replaceFirst('many', 'man'), 3);
    expect(stored(text), kMaxContainerTitleLength);
    expect(stored(next.text), greaterThan(kMaxContainerTitleLength));

    expect(limit.formatEditUpdate(at(text, 4), next), at(text, 4));

    TextEditingValue composing(TextEditingValue value) => value.copyWith(
      composing: TextRange(start: 0, end: value.selection.end),
    );
    expect(
      limit.formatEditUpdate(composing(at(text, 4)), composing(next)),
      composing(next),
    );
    expect(limit.formatEditUpdate(composing(next), next), at(text, 4));
  });

  // Through a real field: Flutter calls no formatter when a keyboard only marks
  // text as composing, as an Android one does to the word under the caret on a
  // tap.
  group('in a title already too long', () {
    Future<TextEditingController> pump(WidgetTester tester, String text) async {
      final controller = TextEditingController(text: text);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Material(
            child: TextField(controller: controller, inputFormatters: [limit]),
          ),
        ),
      );
      await tester.showKeyboard(find.byType(TextField));
      return controller;
    }

    void update(
      WidgetTester tester,
      String text, [
      TextRange composing = TextRange.empty,
    ]) => tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(
          // Flutter ends a composition the caret is outside of.
          offset: composing.isValid ? composing.end : 10,
        ),
        composing: composing,
      ),
    );

    // Not the same text on two platforms, or in two tests.
    String title(String test) =>
        'hello world $test ${defaultTargetPlatform.name} '.padRight(
          kMaxContainerTitleLength + 5,
          'c',
        );

    testWidgets('a tapped word stays', (tester) async {
      final text = title('tap');
      final controller = await pump(tester, text);
      update(tester, text, const TextRange(start: 6, end: 11));
      update(tester, text);
      expect(controller.text, text);
    }, variant: TargetPlatformVariant.all());

    testWidgets('a word is shortened by just what was deleted', (tester) async {
      final text = title('shorten');
      final controller = await pump(tester, text);
      update(tester, text, const TextRange(start: 6, end: 11));
      final shorter = text.replaceFirst('world', 'worl');
      update(tester, shorter, const TextRange(start: 6, end: 10));
      update(tester, shorter);
      expect(controller.text, shorter);
    }, variant: TargetPlatformVariant.all());

    testWidgets('composing does not make it longer', (tester) async {
      final text = title('grow');
      final controller = await pump(tester, text);
      update(tester, 'ab$text', const TextRange(start: 0, end: 2));
      update(tester, 'abc$text', const TextRange(start: 0, end: 3));
      update(tester, 'abc$text');
      expect(controller.text, text);
    }, variant: TargetPlatformVariant.all());

    testWidgets('typing inside a tapped word cuts only what was typed', (
      tester,
    ) async {
      for (final (length, kept) in [(85, ''), (80, ''), (78, 'XX')]) {
        final text = 'hello world $length ${defaultTargetPlatform.name} '
            .padRight(length, 'c');
        final controller = await pump(tester, text);
        update(tester, text, const TextRange(start: 6, end: 11));
        final typed = text.replaceFirst('world', 'worXXXld');
        update(tester, typed, const TextRange(start: 6, end: 14));
        update(tester, typed);
        expect(controller.text, text.replaceFirst('world', 'wor${kept}ld'));
      }
    }, variant: TargetPlatformVariant.all());

    testWidgets('a deletion that is stored longer is taken', (tester) async {
      // "man" is stored as a role, and is longer there; "many" is not.
      final text = 'many ${title('many')}'.substring(
        0,
        kMaxContainerTitleLength + 5,
      );
      final controller = await pump(tester, text);
      update(tester, text, const TextRange(start: 0, end: 4));
      final shorter = text.replaceFirst('many', 'man');
      update(tester, shorter, const TextRange(start: 0, end: 3));
      update(tester, shorter);
      expect(controller.text, shorter);
    }, variant: TargetPlatformVariant.all());

    testWidgets('a word composed as the field was left stays', (tester) async {
      final text = 'left ${defaultTargetPlatform.name} '.padRight(76, 'c');
      final controller = await pump(tester, text);
      final typed = 'NEW hello wo$text';
      update(tester, typed, const TextRange(start: 0, end: 12));
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      expect(controller.text, typed);

      await tester.showKeyboard(find.byType(TextField));
      update(tester, typed, const TextRange(start: 0, end: 12));
      update(tester, typed);
      expect(controller.text, typed, reason: 'composed again');
      update(tester, typed, const TextRange(start: 4, end: 9));
      update(tester, typed);
      expect(controller.text, typed, reason: 'tapped');
      update(tester, typed.substring(1));
      expect(controller.text, typed.substring(1), reason: 'deleted');
    }, variant: TargetPlatformVariant.all());

    testWidgets('a letter can be deleted after leaving it mid-word', (
      tester,
    ) async {
      final text = 'back ${defaultTargetPlatform.name} '.padRight(76, 'c');
      final controller = await pump(tester, text);
      final typed = 'NEW hello wo$text';
      update(tester, typed, const TextRange(start: 0, end: 12));
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      await tester.showKeyboard(find.byType(TextField));
      update(tester, typed.substring(1));
      expect(controller.text, typed.substring(1));
    }, variant: TargetPlatformVariant.all());

    testWidgets('shortening it can be undone', (tester) async {
      final text = title('undo');
      final controller = await pump(tester, text);
      await tester.pump(const Duration(seconds: 1));
      update(tester, text.substring(0, 40));
      await tester.pump(const Duration(seconds: 1));
      expect(controller.text, text.substring(0, 40));
      Actions.invoke(
        tester.element(
          find
              .descendant(
                of: find.byType(EditableText),
                matching: find.byType(Focus),
              )
              .first,
        ),
        const UndoTextIntent(SelectionChangedCause.keyboard),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(controller.text, text);
    }, variant: TargetPlatformVariant.all());
  });
}
